# 5. Serveurs cibles et durcissement

[← Teleport](04-teleport.md) · [Sommaire](../README.md) · [Vault →](06-vault.md)

Trois serveurs à administrer : **LINUX-SRV01** (site web), **LINUX-SRV02** (base de données), **VAULT-SERVER** (coffre). Leur installation est décrite dans la [doc 03](03-proxmox-et-installation.md#34-les-trois-serveurs-cibles). Ici : comment ils ont été reliés et verrouillés.

---

## 5.1 Le certificat du coffre, sans que la clé voyage

VAULT-SERVER a besoin d'un certificat signé par notre autorité, qui est sur PAM-SERVER.

**Méthode naïve (refusée) :** créer la clé sur PAM-SERVER et l'envoyer. Une clé privée qui voyage peut être copiée.

**Méthode suivie :**

```mermaid
sequenceDiagram
    participant V as VAULT-SERVER
    participant P as PAM-SERVER (autorité)
    V->>V: crée sa clé privée (ne sort jamais)
    V->>V: crée une demande de certificat (CSR, pas secrète)
    V-->>P: la CSR est servie une seule fois
    P->>P: contrôle la CSR, la signe (SAN vault-server.odc.test)
    P-->>V: renvoie le certificat signé
    V->>V: vérifie que le certificat correspond à sa clé
```

L'ancienne clé, créée la veille sur PAM-SERVER, a été détruite avec `shred`.

![Sur VAULT-SERVER : clé privée et CSR créées.](../captures/03-securisation/20261218-0929_vault-server_cle-privee-et-demande-csr-creees.jpg)
*Sur VAULT-SERVER : clé privée et CSR créées.*

![La CSR est servie une seule fois, puis le partage est fermé.](../captures/03-securisation/20261218-0930_vault-server_csr-servie-une-fois-puis-partage-ferme.jpg)
*La CSR est servie une seule fois, puis le partage est fermé.*

![Sur PAM-SERVER : la CSR est récupérée et contrôlée.](../captures/03-securisation/20261218-0930_pam-server_csr-recuperee-et-controlee.png)
*Sur PAM-SERVER : la CSR est récupérée et contrôlée.*

![Certificat signé, noms (SAN) vérifiés.](../captures/03-securisation/20261218-1024_pam-server_certificat-vault-signe-verifie-san.png)
*Certificat signé, noms (SAN) vérifiés.*

![L'ancienne clé est détruite avec shred.](../captures/03-securisation/20261218-1025_pam-server_ancienne-cle-vault-detruite.png)
*L'ancienne clé est détruite avec `shred`.*

![Le certificat (public) est envoyé à VAULT-SERVER.](../captures/03-securisation/20261218-1025_pam-server_certificat-envoye-a-vault-server.png)
*Le certificat (public) est envoyé à VAULT-SERVER.*

![Sur VAULT-SERVER : le certificat correspond bien à la clé.](../captures/03-securisation/20261218-1031_vault-server_certificat-verifie-correspond-a-la-cle.jpg)
*Sur VAULT-SERVER : le certificat correspond bien à la clé.*

---

## 5.2 Le kit et le socle commun (script 00)

Le kit de scripts et le certificat de l'autorité sont envoyés depuis PAM-SERVER par **scp** (copie chiffrée), puis vérifiés par **empreinte md5** : si un seul caractère change, l'empreinte change.

![Empreintes md5 de référence sur PAM-SERVER.](../captures/03-securisation/20261218-0930_pam-server_kit-et-ca-presents-empreintes-md5.png)
*Empreintes md5 de référence sur PAM-SERVER.*

![Envoi par scp vers les 3 serveurs.](../captures/03-securisation/20261218-0932_pam-server_envoi-kit-et-ca-par-scp-vers-les-3-serveurs.png)
*Envoi par scp vers les 3 serveurs.*

![LINUX-SRV01 : empreintes identiques, kit extrait.](../captures/03-securisation/20261218-0933_linux-srv01_kit-verifie-md5-extrait-correctif-06-present.jpg)
*LINUX-SRV01 : empreintes identiques, kit extrait.*

![LINUX-SRV02 : idem.](../captures/03-securisation/20261218-0933_linux-srv02_kit-verifie-md5-extrait-correctif-06-present.jpg)
*LINUX-SRV02 : idem.*

![VAULT-SERVER : idem.](../captures/03-securisation/20261218-0933_vault-server_kit-verifie-md5-extrait-correctif-06-present.jpg)
*VAULT-SERVER : idem.*

Le script [`00-commun.sh`](../scripts/00-commun.sh) pose le socle : nom complet, `/etc/hosts`, mises à jour, heure de Dakar synchronisée (chrony), auditd, pare-feu.

Un défaut a été corrigé au passage : le nom complet de la machine était mal déclaré dans `/etc/hosts`. **On corrige le script, pas seulement la machine.**

![Script 00 terminé sur LINUX-SRV01, vérifications OK.](../captures/03-securisation/20261218-0938_linux-srv01_script00-termine-verifications-5.1.jpg)
*Script 00 terminé sur LINUX-SRV01, vérifications OK.*

![Script 00 sur LINUX-SRV02.](../captures/03-securisation/20261218-0938_linux-srv02_script00-termine-verifications-5.1.jpg)
*Script 00 sur LINUX-SRV02.*

![Script 00 sur VAULT-SERVER.](../captures/03-securisation/20261218-0938_vault-server_script00-termine-verifications-5.1.jpg)
*Script 00 sur VAULT-SERVER.*

---

## 5.3 La base de données fictive (script 07)

Sur LINUX-SRV02 ([`07-postgresql-cible.sh`](../scripts/07-postgresql-cible.sh)) :

- PostgreSQL ;
- une base **`odc_rh`** avec une table d'employés **inventés** ;
- un compte technique **`vaultadmin`**, que Vault utilisera pour créer les comptes temporaires ;
- le port **5432** n'est ouvert qu'à **VAULT-SERVER**.

![PostgreSQL installé, base fictive créée, vérifications OK.](../captures/03-securisation/20261218-0942_linux-srv02_script07-postgresql-verifications-7.1.jpg)
*PostgreSQL installé, base fictive créée, vérifications OK.*

---

## 5.4 Relier les serveurs à Teleport (scripts 02b et 03)

Un agent a besoin d'un **jeton à usage unique** (30 minutes) pour rejoindre le cluster.

- Trois jetons créés sur PAM-SERVER, écrits dans des fichiers protégés, **jamais affichés**.
- Chacun envoyé à son serveur par scp, avec le **CA pin** (empreinte publique de l'autorité Teleport). Le CA pin permet à l'agent de vérifier qu'il parle au **vrai** PAM-SERVER.
- Les jetons restants sont supprimés : un jeton qui traîne pourrait inscrire une machine pirate.

![3 jetons créés sans être affichés, CA pin calculé.](../captures/03-securisation/20261218-1026_pam-server_rdv2-3-jetons-crees-non-affiches-ca-pin.png)
*3 jetons créés sans être affichés, CA pin calculé.*

![Jetons et CA pin envoyés par scp.](../captures/03-securisation/20261218-1027_pam-server_rdv2-jetons-et-pin-envoyes-par-scp.png)
*Jetons et CA pin envoyés par scp.*

![10 h 29 : tctl nodes ls affiche les 3 serveurs avec leurs étiquettes.](../captures/03-securisation/20261218-1029_pam-server_tctl-nodes-ls-3-agents-relies.png)
*10 h 29 : `tctl nodes ls` affiche les 3 serveurs avec leurs étiquettes.*

![Plus aucun jeton d'inscription ne reste.](../captures/03-securisation/20261218-1030_pam-server_plus-aucun-jeton-node.png)
*Plus aucun jeton d'inscription ne reste.*

---

## 5.5 Le durcissement (script 04)

« Durcir », c'est **fermer tout ce qui n'est pas nécessaire**. Script : [`04-durcissement-cible.sh`](../scripts/04-durcissement-cible.sh).

### 1. Des comptes de métier sans mot de passe

`sysadm`, `appops`, `dbops` sont créés **verrouillés** (`passwd -l`). On n'y entre qu'avec un **certificat Teleport**. Il n'y a rien à voler sur le serveur.

### 2. sudo par commandes exactes

```sudoers
Defaults use_pty
Defaults logfile=/var/log/sudo.log
Defaults log_input, log_output

appops ALL=(root) NOPASSWD: /usr/bin/systemctl --no-pager status nginx, \
                            /usr/bin/systemctl restart nginx, \
                            /usr/bin/systemctl reload nginx, \
                            /usr/bin/journalctl --no-pager -u nginx -n 200

breakglass ALL=(ALL:ALL) ALL     # secours : tout, mais AVEC mot de passe (rangé dans Vault)
```

`appops` peut redémarrer nginx. Il **ne peut pas** lire `/etc/shadow`.

> 🪤 **Le piège de l'afficheur.** `systemctl status` et `journalctl` ouvrent `less`. Depuis `less`, on tape `!sh` et on obtient un **shell root**. C'est une évasion classique. Ces commandes ne sont donc autorisées **qu'avec `--no-pager`**. Le test [T11](07-tests.md#t11) prouve que l'évasion est bloquée.

### 3. SSH fermé

```text
PermitRootLogin no
PasswordAuthentication no
AuthenticationMethods publickey
MaxAuthTries 3
AllowGroups ssh-breakglass               # seul le compte de secours
TrustedUserCAKeys /etc/ssh/vault-user-ca.pem   # certificats signés par Vault
```

### 4. Pare-feu

Refus par défaut. Port 22 ouvert **seulement depuis PAM-SERVER** (10.10.3.10).

### 5. Journaux

- Chaque commande sudo dans `/var/log/sudo.log` (et la session complète dans `/var/log/sudo-io/`).
- auditd surveille `/etc/sudoers`, `/etc/passwd`, `/etc/shadow`, la config SSH, et les commandes lancées en root.

![LINUX-SRV01 durci, vérifications OK.](../captures/03-securisation/20261218-1045_linux-srv01_script04-durci-verifications-10.1.jpg)
*LINUX-SRV01 durci, vérifications OK.*

![LINUX-SRV02 durci.](../captures/03-securisation/20261218-1045_linux-srv02_script04-durci-verifications-10.1.jpg)
*LINUX-SRV02 durci.*

![VAULT-SERVER durci.](../captures/03-securisation/20261218-1045_vault-server_script04-durci-verifications-10.1.jpg)
*VAULT-SERVER durci.*

---

## 5.6 Les preuves (script 08)

[`08-verification.sh`](../scripts/08-verification.sh) contrôle l'état **réel** : SSH, comptes, sudo, auditd, pare-feu, certificat de secours. Il écrit un rapport.

**Résultat du 18/12 : 8 contrôles OK sur chacun des 3 serveurs, aucun échec.** Rapports dans [`preuves/`](../preuves/).

![Fin du rapport du script 08 sur LINUX-SRV01 : règles auditd, pare-feu, ports ouverts.](../captures/05-audit/20261218-1326_linux-srv01_script08-preuves-fin.jpg)
*Fin du rapport du script 08 sur LINUX-SRV01 : règles auditd, pare-feu, ports ouverts.*

![Le même rapport sur VAULT-SERVER.](../captures/05-audit/20261218-1248_vault-server_script08-preuves-fin.jpg)
*Le même rapport sur VAULT-SERVER.*

---

## 5.7 La touche finale : le compte d'installation verrouillé

Le compte créé à l'installation d'Ubuntu avait encore **tous les droits**. Une fois les tests réussis, il a été neutralisé sur les 3 serveurs (18/12, 17 h 14 → 17 h 21) :

```bash
sudo passwd -l installateur      # le mot de passe ne marche plus
sudo chage -E 0 installateur     # compte expiré : aucune connexion, même avec une clé
```

Juste après, `sudo` lui-même refuse : *account validation failure*. `chage -l` affiche une date d'expiration au **1er janvier 1970**.

*(Dans ce dépôt, le compte d'installation s'appelle `installateur` ; son vrai nom est masqué sur les captures.)*

![passwd -l : mot de passe verrouillé.](../captures/03-securisation/20261218-1714_linux-srv01_V9-compte-installation-passwd-l.png)
*`passwd -l` : mot de passe verrouillé.*

![Après chage -E 0 : sudo refuse, « account validation failure ».](../captures/03-securisation/20261218-1715_linux-srv01_V9-compte-installation-expire-sudo-refuse.png)
*Après `chage -E 0` : sudo refuse, « account validation failure ».*

![chage -l : expiration au 1er janvier 1970.](../captures/03-securisation/20261218-1716_linux-srv01_V9-compte-installation-expire-1970.png)
*`chage -l` : expiration au 1er janvier 1970.*

![Même chose sur LINUX-SRV02.](../captures/03-securisation/20261218-1717_linux-srv02_V9-compte-installation-verrouille-expire.png)
*Même chose sur LINUX-SRV02.*

![Et sur VAULT-SERVER.](../captures/03-securisation/20261218-1721_vault-server_V9-compte-installation-verrouille-expire.png)
*Et sur VAULT-SERVER.*

Désormais, on n'entre sur les serveurs **que par Teleport**, ou par l'accès de secours. Instantané final : **`securise`**, sur les 4 machines.

[Suite : Vault →](06-vault.md)
