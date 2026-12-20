# 7. Les 30 tests, avec leurs preuves

[← Vault](06-vault.md) · [Sommaire](../README.md) · [Audit et traçabilité →](08-audit-et-tracabilite.md)

Installer des outils ne suffit pas : il faut **prouver** que la sécurité marche. Le cahier des charges prévoyait **30 tests en 5 familles**. Ils ont été joués le **18 décembre**, chaque membre avec son propre compte, et chaque résultat a été capturé.

## Bilan

| Résultat | Nombre | Tests |
|---|---|---|
| ✅ Réussi | **28** | tous les autres |
| ⚠️ Réussi avec écart | **1** | [T16](#t16) |
| ⛔ Non réalisable (limite de l'outil) | **1** | [T03](#t03) |

## Tableau récapitulatif

| Test | Ce qui est vérifié | Résultat |
|---|---|---|
| [T01](#t01) | Mauvais mot de passe ou mauvais code refusé | ✅ |
| [T02](#t02) | Connexion normale : certificat de 8 h au plus | ✅ |
| [T03](#t03) | Code TOTP redemandé à chaque session SSH | ⛔ Teleport 19 : WebAuthn/SSO seulement |
| [T04](#t04) | SSH direct vers un serveur bloqué | ✅ |
| [T05](#t05) | root et compte d'installation refusés en SSH | ✅ |
| [T06](#t06-t07-t08) | appops ne voit que LINUX-SRV01 | ✅ |
| [T07](#t06-t07-t08) | appops refusé sur LINUX-SRV02 | ✅ |
| [T08](#t06-t07-t08) | root refusé par Teleport | ✅ |
| [T09](#t09-t10-t11) | Commande sudo permise | ✅ |
| [T10](#t09-t10-t11) | Commande sudo interdite (`cat /etc/shadow`) | ✅ |
| [T11](#t09-t10-t11) | Évasion par l'afficheur bloquée | ✅ |
| [T12](#t12) | pam-admin et auditrice ne voient aucun serveur | ✅ |
| [T13](#t13) | Session enregistrée | ✅ |
| [T14](#t14) | Session rejouée | ✅ |
| [T15](#t15) | Journal d'audit dans l'interface web | ✅ |
| [T16](#t16) | Commandes root tracées côté système | ⚠️ sudo.log + Teleport oui, auditd non |
| [T17](#t17) | Modification de sudoers tracée | ✅ |
| [T18](#t18) | Vault scellé au redémarrage, rouvert avec 2/3 | ✅ |
| [T19](#t19-t20) | sysadmin lit un secret d'infra | ✅ |
| [T20](#t19-t20) | dbops refusé sur l'infra | ✅ |
| [T21](#t21-t22) | Compte PostgreSQL temporaire (30 min) | ✅ |
| [T22](#t21-t22) | Compte supprimé à la révocation | ✅ |
| [T23](#t23) | Ancien mot de passe technique refusé | ✅ |
| [T24](#t24) | Journal Vault avec valeurs en HMAC | ✅ |
| [T25](#t25-t26) | Demande d'accès temporaire | ✅ |
| [T26](#t25-t26) | Accès approuvé, puis fermé tout seul | ✅ |
| [T27](#t27) | Certificat expiré refusé | ✅ |
| [T28](#t28) | Compte compromis coupé en 1 seconde | ✅ |
| [T29](#t29) | Accès de secours (certificat Vault 30 min) | ✅ |
| [T30](#t30) | Compte sans rôle : rien | ✅ |

---

## Famille 1 : Authentification

### T01

**Mauvais identifiants refusés.** À 14 h 38, une saisie erronée renvoie `invalid credentials`. ✅

### T02

**Connexion normale.** `fatou.app` : mot de passe + TOTP, rôle appops, certificat de **7 h 59** (max 8 h). ✅

```bash
tsh login --proxy=pam.odc.test --user=fatou.app
tsh status
```

![T02 : fatou.app connectée, rôle appops, certificat < 8 h.](../captures/04-tests/20261218-1417_pam-server_T02-fatou.app-connectee-certificat-8h.jpg)
*T02 : fatou.app connectée, rôle appops, certificat < 8 h.*

### T03

**Code TOTP à chaque session SSH.** ⛔ Non réalisable.

Avec `require_session_mfa: true`, Teleport 19 répond : *only WebAuthn, SSO MFA, and Browser MFA methods are supported with per-session MFA*. Plus aucune session n'était possible.

Après accord du groupe, le réglage a été remis à `false`. Le TOTP reste exigé **à chaque `tsh login`**. En entreprise : clés **FIDO2**.

![T03 : Teleport 19 refuse le TOTP pour le MFA par session.](../captures/04-tests/20261218-1418_pam-server_T03-mfa-par-session-totp-refuse-teleport19.jpg)
*T03 : Teleport 19 refuse le TOTP pour le MFA par session.*

### T04

**SSH direct bloqué.** Depuis LINUX-SRV02, le port 22 de LINUX-SRV01 est fermé (le port 80 reste ouvert). ✅

![T04 : SSH direct refusé par le pare-feu.](../captures/04-tests/20261218-1413_linux-srv02_T04-ssh-direct-refuse-pare-feu.jpg)
*T04 : SSH direct refusé par le pare-feu.*

### T05

**root et compte d'installation refusés en SSH**, même depuis PAM-SERVER. ✅

![T05 : root et compte d'installation refusés.](../captures/04-tests/20261218-1046_pam-server_T05-root-et-compte-installation-refuses-en-ssh.png)
*T05 : root et compte d'installation refusés.*

---

## Famille 2 : Moindre privilège

### T06 T07 T08

- **T06** : `tsh ls` → `fatou.app` ne voit **que** linux-srv01. ✅
- **T07** : `tsh ssh appops@linux-srv02` → **access denied**. ✅
- **T08** : `tsh ssh root@linux-srv01` → **access denied**. ✅

![T06, T07, T08 : un seul serveur visible, les autres accès refusés.](../captures/04-tests/20261218-1418_pam-server_T06-T07-T08-fatou.app-srv01-seul-refus.jpg)
*T06, T07, T08 : un seul serveur visible, les autres accès refusés.*

### T09 T10 T11

Sur LINUX-SRV01, en `appops` :

| Test | Commande | Résultat |
|---|---|---|
| T09 | `sudo systemctl restart nginx` | ✅ fonctionne |
| T10 | `sudo cat /etc/shadow` | ✅ refusé et noté |
| T11 | `sudo systemctl status nginx` (sans `--no-pager`) | ✅ refusé : pas d'évasion par `less` |

![T09 à T11 : commande permise acceptée, commandes dangereuses refusées.](../captures/04-tests/20261218-1432_pam-server_T09-T10-T11-fatou.app-session-srv01-sudo.jpg)
*T09 à T11 : commande permise acceptée, commandes dangereuses refusées.*

### T12

**Ceux qui gèrent et contrôlent ne voient aucun serveur.**

- 15 h 03 : `admin.pam` (pam-admin) : aucun serveur, root refusé, mais sessions consultables. ✅
- 16 h 42 : `auditrice.sec` (auditor) : aucun serveur, accès refusé, enregistrements visibles. ✅

![T12 : pam-admin ne voit aucun serveur, mais voit les sessions.](../captures/04-tests/20261218-1503_pam-server_T12-pam-admin-aucun-serveur-voit-sessions.jpg)
*T12 : pam-admin ne voit aucun serveur, mais voit les sessions.*

![T12 : dans l'interface web, aucune ressource pour pam-admin.](../captures/04-tests/20261218-1505_pam-server_T12-pam-admin-interface-web-aucune-ressource.png)
*T12 : dans l'interface web, aucune ressource pour pam-admin.*

![T12 : l'auditrice ne voit aucun serveur, mais la liste des sessions enregistrées.](../captures/04-tests/20261218-1642_pam-server_T12-auditrice.sec-auditrice-aucun-serveur-voit-sessions.png)
*T12 : l'auditrice ne voit aucun serveur, mais la liste des sessions enregistrées.*

#### Contrôle bonus : admin.sys (sysadmin)

![admin.sys connecté avec le rôle sysadmin.](../captures/04-tests/20261218-1539_pam-server_admin.sys-connexion-teleport-sysadmin.png)
*admin.sys connecté avec le rôle sysadmin.*

![admin.sys voit les 3 serveurs, entre en sysadm, et cat /etc/shadow lui est refusé.](../captures/04-tests/20261218-1540_pam-server_admin.sys-3-serveurs-sysadm-sudo.png)
*admin.sys voit les 3 serveurs, entre en `sysadm`, et `cat /etc/shadow` lui est refusé.*

---

## Famille 3 : Traçabilité

### T13

**Chaque session est enregistrée.** `tsh recordings ls` liste la session `e76c5512…`. ✅

![T13 : la session est enregistrée.](../captures/04-tests/20261218-1432_pam-server_T13-session-enregistree-recordings-ls.jpg)
*T13 : la session est enregistrée.*

### T14

**Une session se rejoue comme une vidéo** (`tsh play`). On revoit chaque commande. `fatou.app`, elle, ne peut pas rejouer : access denied. ✅

![T14 : la session rejouée.](../captures/04-tests/20261218-1433_pam-server_T14-session-rejouee-tsh-play.jpg)
*T14 : la session rejouée.*

### T15

**Journal d'audit dans l'interface web** : connexions, refus, verrou. Détails dans la [doc 08](08-audit-et-tracabilite.md). ✅

![T15 : l'Audit Log montre connexions et refus.](../captures/05-audit/20261218-1507_pam-server_T15-audit-log-web-connexions-refus.jpg)
*T15 : l'Audit Log montre connexions et refus.*

### T16

**Commandes root tracées côté système.** ⚠️ Réussi avec écart.

- ✅ `/var/log/sudo.log` contient les commandes d'appops (autorisée + 2 refus).
- ✅ L'enregistrement Teleport contient tout.
- ❌ La règle auditd `cmd_root` ne voit pas ces commandes.

**Pourquoi ?** Les sessions ouvertes par l'agent Teleport n'ont pas d'`auid` (identifiant d'origine). Notre règle filtrait sur `auid>=1000`. **Amélioration :** une règle sans ce filtre.

![T16 : auditd et sudo.log pour des commandes tapées en console.](../captures/04-tests/20261218-1048_linux-srv01_T16-commandes-root-tracees-auditd-sudolog.jpg)
*T16 : auditd et sudo.log pour des commandes tapées en console.*

![T16 : les commandes d'appops (via Teleport) sont bien dans sudo.log.](../captures/04-tests/20261218-1504_linux-srv01_T16-commandes-appops-dans-sudo-log.png)
*T16 : les commandes d'appops (via Teleport) sont bien dans sudo.log.*

### T17

**Une modification des droits sudo est tracée** : création puis suppression d'un fichier dans `/etc/sudoers.d`, vues par auditd (clé `priv_sudoers`). ✅

![T17 : auditd a vu la création et la suppression.](../captures/04-tests/20261218-1048_linux-srv01_T17-modification-sudoers-tracee-auditd.jpg)
*T17 : auditd a vu la création et la suppression.*

---

## Famille 4 : Le coffre-fort

### T18

**Vault scellé au redémarrage, rouvert avec 2 morceaux sur 3.** `Sealed true` → 2 × `vault operator unseal` → `Sealed false`. ✅

![T18 : coffre rouvert avec 2 morceaux.](../captures/06-vault/20261218-1235_vault-server_T18-unseal-sealed-false.jpg)
*T18 : coffre rouvert avec 2 morceaux.*

### T19 T20

- **T19** : `admin.sys` lit `secret/infra/...`. ✅
- **T20** : `modou.db` est **refusé** sur `secret/infra/...`. ✅

![T19 : sysadmin lit l'infra (et la base lui est refusée).](../captures/04-tests/20261218-1041_vault-server_test-8.3-admin.sys-infra-autorise-db-refuse.jpg)
*T19 : sysadmin lit l'infra (et la base lui est refusée).*

![T20 : dbops refusé sur l'infra.](../captures/04-tests/20261218-1046_vault-server_T20-modou.db-infra-refuse.jpg)
*T20 : dbops refusé sur l'infra.*

Pendant ces tests, un **écart de politique** a été trouvé et corrigé : la liste des métadonnées de `secret/secours` était refusée à sysadmin (droit `list` manquant sur le dossier).

![Écart trouvé : 403 sur les métadonnées de secours. Politique corrigée dans la foulée.](../captures/04-tests/20261218-1042_vault-server_metadonnees-secours-refusees-ecart-politique.jpg)
*Écart trouvé : 403 sur les métadonnées de secours. Politique corrigée dans la foulée.*

### T21 T22

- **T21** : Vault crée un compte `v-…` valable 30 min. Il apparaît dans PostgreSQL. ✅
- **T22** : après révocation, le compte **disparaît**. ✅

![T21 : Vault délivre un compte PostgreSQL de 30 minutes.](../captures/04-tests/20261218-1047_vault-server_T21-compte-postgresql-temporaire-30min.jpg)
*T21 : Vault délivre un compte PostgreSQL de 30 minutes.*

![T21 : le compte existe dans PostgreSQL.](../captures/04-tests/20261218-1047_linux-srv02_T21-compte-temporaire-present.jpg)
*T21 : le compte existe dans PostgreSQL.*

![T22 : après révocation, il a disparu.](../captures/04-tests/20261218-1047_linux-srv02_T22-compte-supprime-apres-revocation.jpg)
*T22 : après révocation, il a disparu.*

![T22 : plus tard, toujours aucun compte temporaire qui traîne.](../captures/04-tests/20261218-1326_linux-srv02_T22-plus-aucun-compte-temporaire.jpg)
*T22 : plus tard, toujours aucun compte temporaire qui traîne.*

### T23

**Rotation du mot de passe technique.** L'ancien mot de passe de `vaultadmin` est **refusé**. ✅

![T23 : l'ancien mot de passe ne marche plus.](../captures/04-tests/20261218-1046_vault-server_T23-ancien-mdp-vaultadmin-refuse.jpg)
*T23 : l'ancien mot de passe ne marche plus.*

### T24

**Journal Vault** : chaque accès est noté, les valeurs sont en **HMAC**. ✅

![T24 : journal d'audit Vault, valeurs masquées.](../captures/04-tests/20261218-1048_vault-server_T24-journal-audit-hmac.jpg)
*T24 : journal d'audit Vault, valeurs masquées.*

---

## Famille 5 : Accès temporaires et incidents

### T25 T26

- 14 h 42 : `test.temp` demande `temp-access` (« Ticket 13 », 10 min) → **PENDING**. ✅
- `admin.pam` approuve → **APPROVED**, connexion à LINUX-SRV01. ✅
- 14 h 53 : **EXPIRED**, accès refusé, sans que personne n'intervienne. ✅

```bash
tsh request create --roles=temp-access --reason="Ticket 13"
sudo tctl request approve <id> --reason "Intervention planifiée"
```

![T25 : la demande est en attente.](../captures/04-tests/20261218-1443_pam-server_T25-demande-temp-access-pending.jpg)
*T25 : la demande est en attente.*

![T26 : approuvée, test.temp entre sur LINUX-SRV01.](../captures/04-tests/20261218-1443_pam-server_T26-approuvee-test.temp-connecte-srv01.jpg)
*T26 : approuvée, test.temp entre sur LINUX-SRV01.*

![T26 : à l'échéance, l'accès est refusé.](../captures/04-tests/20261218-1453_pam-server_T26-acces-temporaire-expire-refuse.jpg)
*T26 : à l'échéance, l'accès est refusé.*

### T27

**Certificat expiré.** `modou.db` reçoit un certificat d'**1 minute** : session OK, puis `cert has expired`. ✅

![T27 : certificat d'1 minute, la session marche.](../captures/04-tests/20261218-1447_pam-server_T27-modou.db-certificat-1-minute-session-ok.jpg)
*T27 : certificat d'1 minute, la session marche.*

![T27 : une minute plus tard, refusé.](../captures/04-tests/20261218-1450_pam-server_T27-certificat-expire-session-refusee.jpg)
*T27 : une minute plus tard, refusé.*

### T28

**Compte compromis coupé immédiatement.** ✅

```bash
sudo tctl lock --user=fatou.app --ttl=10m
```

La session ouverte de `fatou.app` est coupée **en 1 seconde** (`lock in force`).

![T28 : le verrou coupe la session.](../captures/04-tests/20261218-1434_pam-server_T28-verrou-fatou.app-session-coupee.jpg)
*T28 : le verrou coupe la session.*

### T29

**Accès de secours** si Teleport est en panne. ✅

- 14 h 55 : `admin.sys` fait signer par Vault un certificat `breakglass` (30 min).
- Connexion `breakglass@linux-srv01` **OK**.
- 15 h 26 : même certificat **refusé**.
- Clé de test détruite, jeton Vault révoqué.

![T29 : connexion de secours avec le certificat Vault.](../captures/04-tests/20261218-1456_pam-server_T29-certificat-secours-30min-connexion-breakglass.jpg)
*T29 : connexion de secours avec le certificat Vault.*

![T29 : 30 minutes plus tard, refusé.](../captures/04-tests/20261218-1526_pam-server_T29-certificat-expire-refuse.jpg)
*T29 : 30 minutes plus tard, refusé.*

### T30

**Compte sans rôle d'accès.** `test.refus` ne voit rien et tout lui est refusé. ✅

![T30 : aucun serveur.](../captures/04-tests/20261218-1436_pam-server_T30-test.refus-aucun-serveur-refus.jpg)
*T30 : aucun serveur.*

---

## Les cinq moments les plus forts

1. **T28** : la session se coupe **sous nos yeux** une seconde après le verrou.
2. **T26** : l'accès temporaire **se referme tout seul** à 14 h 53.
3. **T21-T22** : un compte de base **apparaît, puis disparaît**.
4. **T14** : une session **rejouée comme une vidéo**.
5. **T12** : l'auditrice **voit tout** mais **ne touche à rien**.

[Suite : audit et traçabilité →](08-audit-et-tracabilite.md)
