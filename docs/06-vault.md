# 6. Vault, le coffre-fort de secrets

[← Serveurs cibles](05-serveurs-cibles-et-durcissement.md) · [Sommaire](../README.md) · [Les 30 tests →](07-tests.md)

## Pourquoi un coffre en plus de Teleport ?

- **Teleport** contrôle **qui entre** sur les serveurs et **ce qu'il fait**.
- **Vault** protège **les secrets eux-mêmes** : mot de passe d'un switch, clé d'API, compte de base de données, mot de passe de secours.

Sans coffre, ces secrets finissent dans des fichiers, des e-mails ou des post-it. Vault les garde **chiffrés**, ne les donne qu'aux bonnes personnes, **note chaque accès** et sait en créer de **jetables**.

---

## 6.1 Installation (script 05)

[`05-vault-install.sh`](../scripts/05-vault-install.sh) : Vault **2.2.2**, TLS avec le certificat de la [doc 05](05-serveurs-cibles-et-durcissement.md#51-le-certificat-du-coffre-sans-que-la-clé-voyage), stockage intégré (raft). Port 8200 ouvert seulement à PAM-SERVER et LINUX-SRV01.

![Vault installé. Il démarre scellé (Sealed: true).](../captures/06-vault/20261218-1032_vault-server_script05-vault-installe-scelle.jpg)
*Vault installé. Il démarre **scellé** (Sealed: true).*

---

## 6.2 Le coffre scellé et le partage du secret

Vault chiffre tout avec une **clé principale**. Au démarrage, il est **scellé** : il ne peut rien lire tant qu'on ne lui redonne pas cette clé.

À l'initialisation, la clé est coupée en **3 morceaux** (Shamir). Il en faut **2** pour ouvrir.

| Avantage | Pourquoi |
|---|---|
| Personne n'ouvre seul | Il faut être deux. |
| La perte d'un morceau ne bloque pas tout | Les deux autres suffisent. |

Chaque membre du groupe a reçu **un morceau, sur papier**.

> 🔒 **Comment les morceaux ont été protégés.** À l'initialisation, ils n'ont **jamais été affichés** : écrits dans un fichier réservé à root. Plus tard, dictés au téléphone et recopiés sur papier, puis le fichier a été détruit avec `shred`. Plus aucun secret ne reste sur le serveur.

![Initialisation : 3 morceaux, seuil 2, rien affiché à l'écran.](../captures/06-vault/20261218-1037_vault-server_init-3-morceaux-seuil-2-cles-non-affichees.jpg)
*Initialisation : 3 morceaux, seuil 2, rien affiché à l'écran.*

![Deux morceaux saisis : le coffre est ouvert (Sealed: false).](../captures/06-vault/20261218-1038_vault-server_coffre-ouvert-sealed-false.jpg)
*Deux morceaux saisis : le coffre est ouvert (Sealed: false).*

![Le fichier des morceaux est détruit avec shred, et les fichiers TLS inutiles sont supprimés.](../captures/06-vault/20261218-1247_vault-server_cles-detruites-tls-inutile-supprime.jpg)
*Le fichier des morceaux est détruit avec `shred`, et les fichiers TLS inutiles sont supprimés.*

---

## 6.3 Le jeton root, utilisé puis détruit

L'initialisation donne un **jeton root** : un passe-partout. Il sert **uniquement** à la configuration, puis il est **révoqué**. Ensuite, chacun travaille avec son compte. S'il faut un jour un nouveau jeton root, on le recrée avec 2 morceaux de clé.

![Script 06 terminé, jeton root révoqué.](../captures/06-vault/20261218-1040_vault-server_script06-fini-jeton-root-revoque.jpg)
*Script 06 terminé, jeton root révoqué.*

---

## 6.4 La configuration (script 06)

Script : [`06-vault-config.sh`](../scripts/06-vault-config.sh).

### Les secrets fixes, rangés par équipe (valeurs inventées)

| Chemin | Contenu fictif | Qui peut lire |
|---|---|---|
| `secret/infra/switch-coeur` | Mot de passe du switch cœur de réseau | sysadmin |
| `secret/app/api-paiement` | Clé de l'API de paiement | appops |
| `secret/db/sauvegarde` | Compte de sauvegarde de la base | dbops |
| `secret/secours/<serveur>` | Mot de passe sudo de `breakglass`, par serveur | sysadmin (lecture et écriture) |

![Les mots de passe de breakglass sont rangés dans Vault (on ne voit que les métadonnées).](../captures/03-securisation/20261218-1043_vault-server_breakglass-ranges-dans-vault-metadonnees-v1.jpg)
*Les mots de passe de `breakglass` sont rangés dans Vault (on ne voit que les métadonnées).*

### Les politiques

Une politique = une liste de chemins et de droits.

```hcl
# dbops : ses secrets + un compte PostgreSQL temporaire
path "secret/data/db/*"        { capabilities = ["read"] }
path "secret/metadata/db/*"    { capabilities = ["list"] }
path "database/creds/dba-temp" { capabilities = ["read"] }

# auditor : les métadonnées (qui, quand, quelle version), jamais les valeurs
path "secret/metadata/*"   { capabilities = ["list", "read"] }
```

| Politique | Peut | Ne peut pas |
|---|---|---|
| `sysadmin` | lire l'infra, gérer le secours, signer un certificat breakglass | lire app ou db |
| `appops` | lire `secret/app/*` | le reste |
| `dbops` | lire `secret/db/*`, obtenir un compte PostgreSQL | le reste |
| `auditor` | voir les métadonnées et les politiques | lire une valeur |
| `admin-coffre` | gérer comptes, politiques, audit | lire un secret |
| `mdp-<compte>` | changer **son** mot de passe | changer celui d'un autre |

### Les comptes personnels

Mêmes identités que dans Teleport : `admin.sys` (sysadmin + admin-coffre), `fatou.app` (appops), `modou.db` (dbops), `auditrice.sec` (auditor). Chacun a reçu un mot de passe provisoire et l'a **changé lui-même**.

> 💡 Toujours `vault login -no-print` : le jeton de session ne s'affiche pas à l'écran.

![admin.sys se connecte au coffre (jeton masqué).](../captures/04-tests/20261218-1541_pam-server_admin.sys-vault-login-jeton-masque.png)
*admin.sys se connecte au coffre (jeton masqué).*

![admin.sys change son mot de passe provisoire.](../captures/04-tests/20261218-1542_pam-server_admin.sys-mot-de-passe-vault-change.png)
*admin.sys change son mot de passe provisoire.*

---

## 6.5 Les comptes de base de données jetables

La fonction la plus parlante. Quand `modou.db` tape :

```bash
vault read database/creds/dba-temp
```

1. Vault crée dans PostgreSQL un compte au nom aléatoire (`v-userpass-modou-…`), avec un mot de passe aléatoire ;
2. il le donne à `modou.db` pour **30 minutes** ;
3. à la fin (ou à la révocation), Vault **supprime** le compte.

**Personne ne connaît le vrai mot de passe de la base.**

![modou.db obtient un compte PostgreSQL de 30 min, mais l'infra lui est refusée.](../captures/04-tests/20261218-1040_vault-server_test-8.3-modou.db-compte-pg-30min-infra-refuse.jpg)
*modou.db obtient un compte PostgreSQL de 30 min, mais l'infra lui est refusée.*

![admin.sys lit l'infra, mais la base lui est refusée.](../captures/04-tests/20261218-1041_vault-server_test-8.3-admin.sys-infra-autorise-db-refuse.jpg)
*admin.sys lit l'infra, mais la base lui est refusée.*

---

## 6.6 La rotation automatique

Le mot de passe de `vaultadmin` a été changé **par Vault lui-même** (`rotate-root`). Depuis, **plus aucun humain ne le connaît**. Le test [T23](07-tests.md#t23) prouve que l'ancien est refusé.

---

## 6.7 Les certificats de secours (break-glass)

Vault est aussi une **autorité SSH**. Les serveurs font confiance à sa clé publique (`/etc/ssh/vault-user-ca.pem`).

```bash
# Exemple, sur PAM-SERVER, si Teleport est en panne
ssh-keygen -t ed25519 -f /tmp/bg -N ''
vault write -field=signed_key ssh-client-signer/sign/breakglass \
      public_key=@/tmp/bg.pub valid_principals=breakglass > /tmp/bg-cert.pub
ssh -i /tmp/bg breakglass@linux-srv01        # valable 30 minutes
```

Test [T29](07-tests.md#t29) : connexion à 14 h 56, refus du même certificat à 15 h 26.

---

## 6.8 Le journal du coffre

Chaque accès est noté. Les valeurs sensibles sont remplacées par une empreinte **HMAC** : on sait qui a lu quoi et quand, sans que le journal devienne une fuite (test [T24](07-tests.md#t24)).

---

## 6.9 Deux incidents et leurs leçons

### Un jeton affiché

Une fois, `vault login` a été tapé **sans** `-no-print` : le jeton de session s'est affiché. Il a été **révoqué une minute plus tard** et masqué sur les captures.

**Réflexe adopté :** toujours `-no-print`.

### Un droit oublié

L'auditrice ne pouvait pas changer son propre mot de passe (**403**) : sa politique ne le permettait pas.

**Correction :** une petite politique par personne, `mdp-<compte>`, qui autorise **son** mot de passe et **seulement le sien**.

![L'auditrice ne peut pas changer son mot de passe : 403.](../captures/06-vault/20261218-1651_pam-server_auditrice.sec-vault-mdp-refuse-403.png)
*L'auditrice ne peut pas changer son mot de passe : 403.*

![Correction : une politique mdp-<compte> par personne.](../captures/06-vault/20261218-1655_pam-server_vault-politiques-mdp-par-compte-corrigees.png)
*Correction : une politique `mdp-<compte>` par personne.*

![L'auditrice change maintenant son mot de passe.](../captures/06-vault/20261218-1700_pam-server_auditrice.sec-vault-mdp-change.png)
*L'auditrice change maintenant son mot de passe.*

> 📌 Les tests ont révélé l'oubli : **c'est exactement leur rôle.**

[Suite : les 30 tests →](07-tests.md)
