# 4. La plateforme Teleport (PAM-SERVER)

[← Proxmox et installation](03-proxmox-et-installation.md) · [Sommaire](../README.md) · [Serveurs cibles →](05-serveurs-cibles-et-durcissement.md)

PAM-SERVER est la **porte d'entrée unique**. On y installe l'autorité de certification du labo, Teleport, les rôles et les identités.

---

## 4.1 Notre autorité de certification

Les connexions doivent être chiffrées (HTTPS). Il faut donc des **certificats**, c'est-à-dire des cartes d'identité numériques signées par une autorité de confiance.

Dans un labo fermé, pas de certificat public. Nous avons créé **notre propre autorité** : *ODC DIGITAL Lab Root CA* (script [`01-ca-lab.sh`](../scripts/01-ca-lab.sh)).

- Elle signe le certificat de `pam-server.odc.test`.
- Plus tard, elle signe celui de `vault-server.odc.test`.
- Toutes les machines lui font confiance.

---

## 4.2 Installer Teleport 19 Community

Script : [`02-pam-server-teleport.sh`](../scripts/02-pam-server-teleport.sh).

Deux services tournent sur PAM-SERVER :

| Service | Port | Rôle |
|---|---|---|
| **Auth** | 3025, local seulement | Le cerveau : vérifie les identités, signe les certificats, garde le journal d'audit. Jamais exposé. |
| **Proxy** | 443 | La porte : utilisateurs et agents passent par là. |

Réglages importants :

```yaml
auth_service:
  cluster_name: pam.odc.test
  session_recording: node-sync     # une session non enregistrable est refusée
  authentication:
    type: local
    second_factors: ["otp"]        # code TOTP obligatoire
  message_of_the_day: |            # bannière légale avant chaque connexion
    ODC DIGITAL - Accès réservé aux administrateurs autorisés.
    Toutes les sessions sont enregistrées.
proxy_service:
  web_listen_addr: 0.0.0.0:443
```

![Instantané avant_teleport, par prudence.](../captures/02-installation/20261217-1832_proxmox_instantane-avant-teleport.jpg)
*Instantané `avant_teleport`, par prudence.*

![Teleport 19.0.1 installé : service actif, ports 443 et 3025 (local) à l'écoute.](../captures/02-installation/20261217-1834_pam-server_teleport-version-service-ports.jpg)
*Teleport 19.0.1 installé : service actif, ports 443 et 3025 (local) à l'écoute.*

![Le proxy répond en HTTPS avec notre certificat : « Verify return code: 0 (ok) ».](../captures/02-installation/20261217-1835_pam-server_teleport-ping-https-certificat.jpg)
*Le proxy répond en HTTPS avec notre certificat : « Verify return code: 0 (ok) ».*

![Les 6 rôles sont importés, pare-feu et configuration vérifiés.](../captures/02-installation/20261217-1835_pam-server_teleport-roles-parefeu-config.jpg)
*Les 6 rôles sont importés, pare-feu et configuration vérifiés.*

![Instantané teleport_installe.](../captures/02-installation/20261217-1835_proxmox_instantane-teleport-installe.png)
*Instantané `teleport_installe`.*

---

## 4.3 Les rôles

Chaque rôle est un fichier YAML dans [`teleport/roles/`](../teleport/roles/).

| Rôle | Comptes Linux | Serveurs (étiquettes) | Durée | Particularités |
|---|---|---|---|---|
| `pam-admin` | aucun | aucun | 8 h | Gère utilisateurs, rôles, demandes, verrous. |
| `sysadmin` | `sysadm` | `env=lab` (les 3) | 8 h | |
| `appops` | `appops` | `tier=app` | 8 h | |
| `dbops` | `dbops` | `tier=data` | 8 h | |
| `temp-access` | `appops` | `tier=app` | **1 h** | Seulement après approbation. |
| `demande-temp` | aucun | aucun | 1 h | Peut seulement **demander** `temp-access`. |
| `auditor` | aucun | aucun | 12 h | Rôle intégré à Teleport : lit l'audit et rejoue les sessions. |

Options communes à tous les rôles d'accès :

```yaml
spec:
  options:
    max_session_ttl: 8h            # certificat valable 8 h au plus
    client_idle_timeout: 15m       # session inactive coupée
    disconnect_expired_cert: true  # session coupée quand le certificat expire
    forward_agent: false
    permit_x11_forwarding: false
    record_session:
      ssh: strict                  # pas d'enregistrement = pas de session
  deny:
    logins: ["root"]               # root interdit, toujours
```

> ⚠️ **Teleport 19 et le MFA par session.** `require_session_mfa: true` n'accepte que WebAuthn (clé FIDO2) ou SSO, plus le TOTP. Activé avec le TOTP, plus personne ne pouvait se connecter. Il est donc à `false`. Le code TOTP reste exigé **à chaque `tsh login`**. Voir le test [T03](07-tests.md#t03).

---

## 4.4 Un navigateur dans le labo

L'interface de Teleport est une page web, et tout devait se faire **dans Proxmox**. Nous avons donc installé un mini-bureau sur PAM-SERVER : Xorg + Openbox + un terminal + un navigateur.

Le premier navigateur, **Falkon**, affichait une page blanche avec Teleport 19. Il a été remplacé par **Firefox** (dépôt officiel Mozilla), avec notre autorité ajoutée pour éviter les alertes.

![Le mini-bureau Openbox avec Falkon (page blanche : il sera remplacé).](../captures/02-installation/20261217-1848_pam-server_bureau-openbox-falkon.png)
*Le mini-bureau Openbox avec Falkon (page blanche : il sera remplacé).*

![Firefox dans le labo, avec le journal d'audit de Teleport.](../captures/05-audit/20261217-1915_pam-server_firefox-et-journal-audit-teleport.jpg)
*Firefox dans le labo, avec le journal d'audit de Teleport.*

---

## 4.5 Créer et inscrire les identités

```bash
sudo tctl users add admin.pam   --roles=pam-admin
sudo tctl users add fatou.app   --roles=appops
sudo tctl users add modou.db    --roles=dbops
sudo tctl users add test.refus  --roles=demande-temp
sudo tctl users add test.temp   --roles=demande-temp
sudo tctl users add admin.sys   --roles=sysadmin
sudo tctl users add auditrice.sec --roles=auditor
```

Teleport donne un **lien d'invitation** valable 1 heure. La personne :

1. ouvre le lien ;
2. choisit son mot de passe ;
3. scanne un **QR code** avec une application d'authentification, **sur son propre téléphone** ;
4. tape le premier code.

> 🔒 **Règles appliquées.** Le lien d'invitation est un secret : ouvert directement dans le Firefox du labo, jamais copié ni envoyé. Le QR code contient la clé des codes : il est **noirci** sur toutes les captures. Partager un téléphone serait partager le compte.

![Création du compte pam-admin. Le lien d'invitation est masqué.](../captures/03-securisation/20261217-1849_pam-server_utilisateur-pam-admin-cree.png)
*Création du compte pam-admin. Le lien d'invitation est masqué.*

![Le lien est ouvert dans le Firefox du labo (adresse masquée).](../captures/03-securisation/20261217-1854_teleport_inscription-0-firefox.png)
*Le lien est ouvert dans le Firefox du labo (adresse masquée).*

![Étape 1 : choix du mot de passe.](../captures/03-securisation/20261217-1855_teleport_inscription-1-mot-de-passe.png)
*Étape 1 : choix du mot de passe.*

![Étape 2 : le QR code TOTP (noirci).](../captures/03-securisation/20261217-1856_teleport_inscription-2-totp-qr-masque.png)
*Étape 2 : le QR code TOTP (noirci).*

![Inscription réussie.](../captures/03-securisation/20261217-1857_teleport_inscription-3-reussie.png)
*Inscription réussie.*

![Première connexion de pam-admin : aucun serveur visible, comme prévu.](../captures/03-securisation/20261217-1857_teleport_premiere-connexion-pam-admin.png)
*Première connexion de pam-admin : aucun serveur visible, comme prévu.*

![Les identités fictives et de test sont créées.](../captures/03-securisation/20261217-1900_pam-server_identites-fictives-et-test-creees.png)
*Les identités fictives et de test sont créées.*

![Chaque utilisateur a son propre appareil TOTP.](../captures/03-securisation/20261217-1912_pam-server_mfa-totp-par-utilisateur.png)
*Chaque utilisateur a son propre appareil TOTP.*

![test.temp connecté : aucune ressource. Il doit d'abord demander un accès.](../captures/03-securisation/20261217-1911_teleport_test-temp-aucune-ressource.png)
*`test.temp` connecté : aucune ressource. Il doit d'abord demander un accès.*

### Inscriptions à distance

Les deux autres membres se sont inscrits **à distance**, chacun dans sa console Proxmox, pendant un appel avec partage d'écran, avec **son** mot de passe et **son** téléphone.

![L'invitation de admin.sys ouverte dans le Firefox du labo (lien masqué).](../captures/02-installation/20261218-1400_pam-server_invitation-admin.sys-ouverte-firefox-labo.jpg)
*L'invitation de admin.sys ouverte dans le Firefox du labo (lien masqué).*

![admin.sys inscrit, avec son appareil TOTP.](../captures/03-securisation/20261218-1404_pam-server_admin.sys-inscrit-mfa-add.jpg)
*admin.sys inscrit, avec son appareil TOTP.*

![auditrice.sec inscrite : les 7 identités sont en place.](../captures/03-securisation/20261218-1408_pam-server_auditrice.sec-inscrite-7-identites.jpg)
*auditrice.sec inscrite : les 7 identités sont en place.*

| Compte | Rôle | Inscrit le |
|---|---|---|
| `admin.pam` | pam-admin | 17/12 |
| `fatou.app` | appops | 17/12 |
| `modou.db` | dbops | 17/12 |
| `test.refus` | demande-temp | 17/12 |
| `test.temp` | demande-temp → temp-access | 17/12 |
| `admin.sys` | sysadmin | 18/12, 14 h 04, à distance |
| `auditrice.sec` | auditor | 18/12, 14 h 07, à distance |

---

## 4.6 Premier essai de l'accès temporaire (17/12)

Dès le premier soir, le circuit demande → approbation → accès a été essayé.

![test.temp demande le rôle temp-access.](../captures/04-tests/20261217-1917_T25_test-temp-demande-temp-access.png)
*`test.temp` demande le rôle temp-access.*

![pam-admin examine et approuve.](../captures/04-tests/20261217-1918_T26_pam-admin-examine-et-approuve.jpg)
*pam-admin examine et approuve.*

![test.temp reçoit temp-access pour 1 heure.](../captures/04-tests/20261217-1919_T26_test-temp-role-temp-access-1h.jpg)
*`test.temp` reçoit temp-access pour 1 heure.*

[Suite : les serveurs cibles et le durcissement →](05-serveurs-cibles-et-durcissement.md)
