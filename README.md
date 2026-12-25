# 🔐 PAM et moindre privilège : laboratoire Teleport + HashiCorp Vault

![Teleport](https://img.shields.io/badge/Teleport-19.0.1%20Community-512FC9)
![Vault](https://img.shields.io/badge/HashiCorp%20Vault-2.2.2-FFD814?logoColor=black)
![Ubuntu](https://img.shields.io/badge/Ubuntu%20Server-22.04.5-E95420)
![Proxmox](https://img.shields.io/badge/Proxmox%20VE-9.3-E57000)
![Tests](https://img.shields.io/badge/tests-28%2F30%20r%C3%A9ussis-2ea44f)
![Captures](https://img.shields.io/badge/captures-199-blue)

Projet de groupe réalisé pendant une formation en cybersécurité (module **IAM**, projet n°3 : *PAM et moindre privilège*).

Un laboratoire complet de **gestion des accès à privilèges** : 4 machines virtuelles, un bastion **Teleport**, un coffre-fort **Vault**, des serveurs durcis, **30 tests** joués et prouvés par des captures d'écran.

> L'entreprise **ODC DIGITAL** est **fictive**. Toutes les données sont inventées. Les noms des personnes, les comptes réels et les adresses de l'infrastructure d'hébergement ont été **retirés ou masqués** (voir [Anonymisation](#-anonymisation)).

---

## 📌 Le problème en 30 secondes

Chez ODC DIGITAL, quatre administrateurs se partagent le compte **root**. Le mot de passe est sur un post-it. Un matin, la base de données est effacée. Les journaux disent seulement « root ». **Impossible de savoir qui.**

**La question du projet :**

> Comment laisser les administrateurs travailler, **sans comptes partagés ni droits permanents**, tout en gardant **une trace fiable de chaque action** ?

## ✅ La réponse en une phrase

**Teleport** est la seule porte d'entrée vers les serveurs : il vérifie l'identité (mot de passe + code TOTP), limite chaque rôle à ses serveurs et **enregistre chaque session**. **Vault** range les secrets, crée des **comptes de base de données jetables** et **change seul** les mots de passe techniques.

> **Une personne, un compte. Des droits limités. Des accès qui expirent. Une trace de tout.**

---

## 📚 Sommaire

| # | Document | Ce qu'on y trouve |
|---|---|---|
| 1 | [Contexte et objectifs](docs/01-contexte-et-objectifs.md) | Le problème, le PAM, les 10 idées clés, les 9 objectifs, l'équipe |
| 2 | [Architecture](docs/02-architecture.md) | Les 4 VM, les flux, les rôles, les 4 parcours (schémas) |
| 3 | [Proxmox et installation](docs/03-proxmox-et-installation.md) | Création des VM, Ubuntu sans DHCP, l'erreur des clones |
| 4 | [Teleport](docs/04-teleport.md) | Autorité de certification, Teleport 19, rôles, inscriptions MFA |
| 5 | [Serveurs cibles et durcissement](docs/05-serveurs-cibles-et-durcissement.md) | Certificat sans que la clé voyage, agents, sudo, SSH, pare-feu |
| 6 | [Vault](docs/06-vault.md) | Coffre scellé 2 sur 3, politiques, comptes jetables, secours |
| 7 | [**Les 30 tests**](docs/07-tests.md) | Chaque test, sa commande, sa preuve en capture |
| 8 | [Audit et traçabilité](docs/08-audit-et-tracabilite.md) | Les 5 sources de trace, qui surveille le surveillant |
| 9 | [Sécurité, écarts, limites](docs/09-securite-ecarts-limites.md) | 10 failles corrigées, 6 écarts, 12 limites, recommandations |
| 10 | [Difficultés et leçons](docs/10-difficultes-et-lecons.md) | Ce qui a coincé, ce qu'on en retient, questions du jury |
| 11 | [Reproduire le labo](docs/11-reproduire-le-lab.md) | L'ordre des scripts, pas à pas |
| — | [Glossaire](docs/glossaire.md) | Les mots techniques en simple |
| — | [Galerie des captures](captures/README.md) | Les 199 captures, rangées par étape |

---

## 🏗️ Architecture

4 VM **Ubuntu Server 22.04.5** sur Proxmox, réseau privé **10.10.3.0/24** sans DHCP.

```mermaid
flowchart LR
    U["Administrateurs<br/>mot de passe + TOTP"] -- "443" --> PAM
    subgraph Lab["Réseau privé 10.10.3.0/24"]
        PAM["PAM-SERVER<br/>10.10.3.10<br/>Teleport (bastion)"]
        S1["LINUX-SRV01<br/>10.10.3.20<br/>nginx"]
        S2["LINUX-SRV02<br/>10.10.3.30<br/>PostgreSQL"]
        V["VAULT-SERVER<br/>10.10.3.40<br/>Vault"]
    end
    S1 -. "tunnel inversé" .-> PAM
    S2 -. "tunnel inversé" .-> PAM
    V -. "tunnel inversé" .-> PAM
    V -- "comptes jetables 5432" --> S2
    PAM -- "8200" --> V
```

| Machine | Adresse | Rôle |
|---|---|---|
| PAM-SERVER | 10.10.3.10 | Teleport 19 Community (Auth + Proxy), cluster `pam.odc.test` |
| LINUX-SRV01 | 10.10.3.20 | Serveur web nginx (`tier=app`) |
| LINUX-SRV02 | 10.10.3.30 | Base PostgreSQL fictive (`tier=data`) |
| VAULT-SERVER | 10.10.3.40 | HashiCorp Vault 2.2.2 (`tier=secrets`) |

Les **agents** Teleport appellent PAM-SERVER (tunnel inversé) : les serveurs **n'ouvrent aucun port d'administration** aux postes.

## 👥 Qui a accès à quoi

| Identité | Rôle | Entre comme | Voit | Durée max |
|---|---|---|---|---|
| `admin.pam` | pam-admin | — | **aucun serveur** (gère la plateforme) | 8 h |
| `admin.sys` | sysadmin | `sysadm` | les 3 serveurs | 8 h |
| `fatou.app` *(fictive)* | appops | `appops` | LINUX-SRV01 | 8 h |
| `modou.db` *(fictif)* | dbops | `dbops` | LINUX-SRV02 | 8 h |
| `auditrice.sec` | auditor | — | **aucun serveur** (lit l'audit, rejoue les sessions) | 12 h |
| `test.temp` | temp-access (sur demande approuvée) | `appops` | LINUX-SRV01 | **1 h** |
| `test.refus` | demande-temp | — | rien | — |

---

## 🧪 Résultats : 30 tests

**28 réussis**, 1 réussi avec écart (T16), 1 non réalisable à cause d'une limite de l'outil (T03). Détail et preuves : [docs/07-tests.md](docs/07-tests.md).

| Famille | Tests | Exemples |
|---|---|---|
| Authentification | T01-T05 | identifiants faux refusés, certificat 8 h, SSH direct bloqué |
| Moindre privilège | T06-T12 | un seul serveur visible, `cat /etc/shadow` refusé, évasion `less` bloquée |
| Traçabilité | T13-T17 | session enregistrée puis rejouée, journal d'audit, sudo.log, auditd |
| Coffre-fort | T18-T24 | scellé 2/3, compte PostgreSQL de 30 min, rotation, journal HMAC |
| Accès temporaires et incidents | T25-T30 | accès 1 h approuvé puis fermé seul, session coupée par un verrou, secours 30 min |

### Quelques preuves

**T28 : la session d'un compte compromis est coupée par un verrou**

![T28](captures/04-tests/20261218-1434_pam-server_T28-verrou-fatou.app-session-coupee.jpg)

**T06-T08 : `fatou.app` ne voit qu'un serveur, tout le reste est refusé**

![T06-T08](captures/04-tests/20261218-1418_pam-server_T06-T07-T08-fatou.app-srv01-seul-refus.jpg)

**T21 : Vault crée un compte PostgreSQL valable 30 minutes**

![T21](captures/04-tests/20261218-1047_vault-server_T21-compte-postgresql-temporaire-30min.jpg)

**T15 : le journal d'audit de Teleport**

![T15](captures/05-audit/20261218-1507_pam-server_T15-audit-log-web-connexions-refus.jpg)

**Les 3 serveurs reliés au bastion**

![tctl nodes ls](captures/03-securisation/20261218-1029_pam-server_tctl-nodes-ls-3-agents-relies.png)

👉 Toutes les captures : [galerie](captures/README.md).

---

## 🗂️ Contenu du dépôt

```
.
├── README.md                    ce fichier
├── docs/                        la documentation complète (11 chapitres + glossaire)
├── captures/                    199 captures anonymisées, rangées par étape
│   ├── 01-proxmox/              création des VM, réseau, instantanés
│   ├── 02-installation/         Ubuntu, kit de scripts, Teleport
│   ├── 03-securisation/         identités, certificats, agents, durcissement
│   ├── 04-tests/                les 30 tests
│   ├── 05-audit/                journal d'audit, sessions, preuves du script 08
│   └── 06-vault/                initialisation, scellement, politiques
├── scripts/                     le kit d'installation (bash)
│   ├── config.env               le SEUL fichier à modifier (adresses, noms, versions)
│   ├── 00-commun.sh             les 4 VM : socle, heure, auditd, pare-feu
│   ├── 01-ca-lab.sh             PAM-SERVER : autorité de certification du labo
│   ├── 02-pam-server-teleport.sh PAM-SERVER : Teleport Auth + Proxy, rôles
│   ├── 02b-jeton-agent.sh       PAM-SERVER : jeton à usage unique pour un agent
│   ├── 03-agent-teleport.sh     3 serveurs : agent Teleport + étiquettes
│   ├── 04-durcissement-cible.sh 3 serveurs : comptes, sudo exact, SSH, pare-feu, audit
│   ├── 05-vault-install.sh      VAULT-SERVER : installation (TLS, raft)
│   ├── 06-vault-config.sh       VAULT-SERVER : secrets, politiques, comptes, secours
│   ├── 07-postgresql-cible.sh   LINUX-SRV02 : base fictive + compte technique
│   └── 08-verification.sh       3 serveurs : contrôles automatiques → preuve
├── teleport/roles/              les 6 rôles Teleport (YAML)
└── preuves/                     rapports du script 08 (anonymisés)
```

## 🚀 Installer

Tout est expliqué dans [docs/11-reproduire-le-lab.md](docs/11-reproduire-le-lab.md). En bref :

1. 4 VM Ubuntu 22.04 avec adresse fixe ;
2. adapter `scripts/config.env` ;
3. lancer les scripts 00 → 08 dans l'ordre indiqué ;
4. créer les identités (`tctl users add`) et les inscrire avec un téléphone chacun ;
5. jouer les 30 tests.

## ⚠️ Points à connaître

- **Teleport 19 et le MFA à chaque session :** `require_session_mfa: true` n'accepte que WebAuthn ou SSO, pas le TOTP. Il est donc à `false`. Le TOTP reste exigé à chaque `tsh login`. Avec des clés FIDO2, remettez-le à `true`.
- **sudo et les afficheurs :** `systemctl status` et `journalctl` ouvrent `less`, d'où l'on lance un shell root avec `!sh`. Ils ne sont autorisés qu'avec `--no-pager`.
- **Vault :** toujours `vault login -no-print`. Chaque compte a une politique `mdp-<compte>` pour changer **son** mot de passe, et seulement le sien.
- **auditd :** les sessions de l'agent Teleport n'ont pas d'`auid`. Une règle filtrée sur `auid>=1000` ne les voit pas. La trace reste dans `sudo.log` et dans l'enregistrement Teleport.
- **Ne clonez pas** une VM qui porte des secrets : nom, IP, clés et secrets sont copiés.
- **Licence Teleport Community :** réservée aux structures de moins de 100 salariés.

---

## 🕶️ Anonymisation

| Élément | Dans ce dépôt |
|---|---|
| Noms des membres du groupe | Remplacés par `admin.pam`, `admin.sys`, `auditrice.sec` dans le texte ; **masqués par un rectangle gris** sur les captures |
| Compte créé à l'installation d'Ubuntu | Appelé `installateur` dans le texte ; masqué sur les captures |
| Compte Proxmox, noms des nœuds, adresses de l'hébergeur et du VPN | Masqués |
| Mots de passe, jetons, QR codes TOTP, liens d'invitation, morceaux de clé Vault | **Jamais publiés** ; noircis sur les captures |
| `fatou.app`, `modou.db`, `test.temp`, `test.refus`, base `odc_rh` | Fictifs, laissés visibles |
| Adresses 10.10.3.x, domaine `odc.test` | Réseau privé de labo, laissés visibles |

Le masquage a été fait par détection automatique du texte (OCR), puis **relu capture par capture**. Si vous trouvez un oubli, ouvrez une *issue*.

Les livrables officiels (rapport, procédures…) ne sont pas publiés ici, car ils contiennent les noms réels. Ce dépôt reprend tout leur contenu technique.

## 👥 Auteurs

Groupe de trois apprenants, en formation cybersécurité :

| Membre | Rôle |
|---|---|
| Membre 1 | Chef de groupe : coordination, documentation, audit |
| Membre 2 | Plateforme PAM : PAM-SERVER, autorité de certification, Teleport, rôles, tests |
| Membre 3 | Socle Linux et secrets : serveurs cibles, PostgreSQL, Vault, durcissement |

Projet réalisé du 16 au 19 décembre 2026, entièrement à distance.
