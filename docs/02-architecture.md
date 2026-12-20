# 2. Architecture

[← Contexte](01-contexte-et-objectifs.md) · [Sommaire](../README.md) · [Proxmox et installation →](03-proxmox-et-installation.md)

## Vue d'ensemble

```mermaid
flowchart LR
    subgraph Postes["Postes des administrateurs (VPN)"]
        A1["admin.pam<br/>pam-admin"]
        A2["admin.sys<br/>sysadmin"]
        A3["auditrice.sec<br/>auditor"]
        A4["fatou.app / modou.db<br/>(fictifs)"]
    end

    subgraph Lab["Réseau privé g3 — 10.10.3.0/24 (Proxmox)"]
        PAM["PAM-SERVER<br/>10.10.3.10<br/>Teleport 19 Auth + Proxy<br/>cluster pam.odc.test"]
        S1["LINUX-SRV01<br/>10.10.3.20<br/>nginx · tier=app"]
        S2["LINUX-SRV02<br/>10.10.3.30<br/>PostgreSQL · tier=data"]
        V["VAULT-SERVER<br/>10.10.3.40<br/>Vault 2.2 · tier=secrets"]
    end

    Postes -- "443 (tsh / web)<br/>mot de passe + TOTP" --> PAM
    S1 -. "agent : tunnel inversé 443" .-> PAM
    S2 -. "agent : tunnel inversé 443" .-> PAM
    V  -. "agent : tunnel inversé 443" .-> PAM
    PAM -- "22 : secours breakglass seulement" --> S1
    PAM -- "8200 : API Vault" --> V
    S1 -- "8200" --> V
    V -- "5432 : comptes jetables" --> S2
```

## Les quatre machines

Toutes sous **Ubuntu Server 22.04.5**, sans DHCP (adresses fixes), domaine interne fictif **`odc.test`**.

| VM | Machine | Adresse | Rôle | Ressources |
|---|---|---|---|---|
| 180 | **PAM-SERVER** | 10.10.3.10 | Bastion : Teleport 19.0.1 Community (Auth + Proxy) | 2 vCPU, 2 Go, 15 Go |
| 181 | **LINUX-SRV01** | 10.10.3.20 | Serveur d'application : nginx | 1 vCPU, 1 Go, 10 Go |
| 182 | **LINUX-SRV02** | 10.10.3.30 | Serveur de données : PostgreSQL, base fictive `odc_rh` | 1 vCPU, 2 Go, 12 Go |
| 183 | **VAULT-SERVER** | 10.10.3.40 | Coffre-fort : HashiCorp Vault 2.2.2 | 1 vCPU, 1 Go, 10 Go |

## Le tunnel inversé : aucun port d'administration ouvert

D'habitude, on ouvre le port SSH 22 d'un serveur et on s'y connecte.

Avec Teleport, c'est **l'inverse** : l'**agent** installé sur chaque serveur appelle lui-même PAM-SERVER (port 443) et garde la ligne ouverte. Les administrateurs passent par cette ligne.

**Résultat :** les serveurs n'exposent aucun port d'administration aux postes de travail.

## Les flux réseau autorisés

Tout le reste est fermé par `ufw` (refus par défaut).

| De → Vers | Port | Pourquoi |
|---|---|---|
| Postes → PAM-SERVER | 443 | Teleport : interface web et `tsh` |
| Agents des 3 serveurs → PAM-SERVER | 443 | Tunnel inversé |
| PAM-SERVER → serveurs | 22 | Accès de secours (`breakglass`) uniquement |
| PAM-SERVER et LINUX-SRV01 → VAULT-SERVER | 8200 | Utiliser le coffre |
| VAULT-SERVER → LINUX-SRV02 | 5432 | Créer les comptes PostgreSQL temporaires |
| Réseau du labo → LINUX-SRV01 | 80 | Le site web de démonstration |

## Les étiquettes des serveurs

Chaque serveur porte des **étiquettes** (labels). Un rôle Teleport dit quelles étiquettes il peut voir.

| Serveur | Étiquettes |
|---|---|
| linux-srv01 | `env=lab`, `tier=app`, `service=web`, `criticality=medium` |
| linux-srv02 | `env=lab`, `tier=data`, `service=database`, `criticality=high` |
| vault-server | `env=lab`, `tier=secrets`, `criticality=high` |

## Qui a accès à quoi

| Identité | Rôle Teleport | Entre comme | Voit | Durée max |
|---|---|---|---|---|
| `admin.pam` | pam-admin | — | **aucun serveur** (gère la plateforme) | 8 h |
| `admin.sys` | sysadmin | `sysadm` | les 3 serveurs | 8 h |
| `fatou.app` *(fictive)* | appops | `appops` | LINUX-SRV01 | 8 h |
| `modou.db` *(fictif)* | dbops | `dbops` | LINUX-SRV02 | 8 h |
| `auditrice.sec` | auditor | — | **aucun serveur** (lit l'audit) | 12 h |
| `test.temp` | demande-temp → temp-access | `appops` | LINUX-SRV01, après approbation | 1 h |
| `test.refus` | demande-temp | — | rien (prouve les refus) | — |

### Trois règles de séparation des tâches

1. Celui qui **gère les droits** (pam-admin) ne voit **aucun serveur**.
2. Celle qui **contrôle** (auditor) ne peut **rien modifier**.
3. Ceux qui **travaillent** sur les serveurs ne peuvent **pas changer leurs propres droits**.

## Les quatre parcours

### 1. Une connexion normale

```mermaid
sequenceDiagram
    actor F as fatou.app
    participant T as Teleport (PAM-SERVER)
    participant S as LINUX-SRV01
    F->>T: tsh login (mot de passe + code TOTP)
    T-->>F: certificat signé, 8 h
    F->>T: tsh ls
    T-->>F: seulement linux-srv01
    F->>T: tsh ssh appops@linux-srv01
    T->>S: session via le tunnel de l'agent
    Note over T,S: session enregistrée (rejouable)
```

### 2. Un accès temporaire

```mermaid
sequenceDiagram
    actor U as test.temp
    actor A as admin.pam
    participant T as Teleport
    U->>T: tsh request create --roles=temp-access --reason="Ticket 13"
    T-->>A: demande en attente (PENDING)
    A->>T: tctl request approve
    T-->>U: rôle temp-access, 1 heure
    Note over U,T: à l'échéance : accès refusé, session coupée
```

### 3. Un accès à la base de données

```mermaid
sequenceDiagram
    actor M as modou.db
    participant V as Vault
    participant P as PostgreSQL (LINUX-SRV02)
    M->>V: vault read database/creds/dba-temp
    V->>P: CREATE ROLE v-userpass-modou-… (mot de passe aléatoire)
    V-->>M: identifiants valables 30 min
    Note over V,P: après 30 min (ou révocation) : DROP ROLE
```

### 4. L'accès de secours (break-glass)

Si Teleport tombe en panne :

1. l'administrateur crée une clé temporaire sur PAM-SERVER ;
2. Vault la signe pour le compte `breakglass`, **30 minutes** ;
3. connexion SSH **depuis PAM-SERVER seulement** ;
4. pour `sudo`, le mot de passe de `breakglass` est lu dans Vault (`secret/secours/...`) ;
5. tout est noté, et le mot de passe est changé après usage.

[Suite : Proxmox et installation →](03-proxmox-et-installation.md)
