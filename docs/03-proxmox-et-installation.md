# 3. Proxmox et installation des machines

[← Architecture](02-architecture.md) · [Sommaire](../README.md) · [Teleport →](04-teleport.md)

## Le laboratoire

Le labo est un serveur **Proxmox VE 9.3** de l'organisme de formation. Chaque groupe a :

- son **pool** (`group3`) : on ne voit que ses machines ;
- son **réseau virtuel** (`g3`) : 10.10.3.0/24, sortie internet par NAT, **sans DHCP** ;
- un accès par **VPN**.

**Contraintes :** stockage partagé déjà rempli à 74 %, aucun droit sur les autres groupes, et le formateur voit tous les journaux (donc pas d'essais au hasard).

> 💡 Le labo applique à notre groupe ce que nous construisons : nous n'avons que les droits utiles. Proxmox ne nous montre même pas l'adresse IP des VM. C'est du moindre privilège.

Sur toutes les captures, les noms des nœuds Proxmox, le compte Proxmox et les adresses de l'hébergeur sont masqués par des rectangles gris.

---

## 3.1 Créer PAM-SERVER (VM 180)

### Première version refaite

La première VM avait un disque de **30 Go**. Le stockage était presque plein : elle a été supprimée et recréée avec **15 Go**, comme prévu par le cahier des charges.

![Première version : disque de 30 Go, trop gros pour le stockage partagé.](../captures/01-proxmox/20261217-1413_proxmox_vm180-ancienne-config.png)
*Première version : disque de 30 Go, trop gros pour le stockage partagé.*

![VM supprimée. On voit l'utilisation du stockage : 73,9 %.](../captures/01-proxmox/20261217-1414_proxmox_vm180-supprimee.png)
*VM supprimée. On voit l'utilisation du stockage : 73,9 %.*

### L'assistant de création, étape par étape

![Général : VM 180, nom PAM-SERVER, pool group3.](../captures/01-proxmox/20261217-1417_proxmox_creation-vm-1-general.png)
*Général : VM 180, nom PAM-SERVER, pool `group3`.*

![Système d'exploitation : image ISO Ubuntu 22.04.5.](../captures/01-proxmox/20261217-1420_proxmox_creation-vm-2-os.png)
*Système d'exploitation : image ISO Ubuntu 22.04.5.*

![Système : on coche « Agent QEMU » pour que Proxmox dialogue avec la VM.](../captures/01-proxmox/20261217-1422_proxmox_creation-vm-3-systeme-agent-qemu.png)
*Système : on coche « Agent QEMU » pour que Proxmox dialogue avec la VM.*

![Disque : 32 Go proposés par défaut…](../captures/01-proxmox/20261217-1423_proxmox_creation-vm-4-disques-defaut.png)
*Disque : 32 Go proposés par défaut…*

![…ramenés à 15 Go, avec « Abandonner » (discard) coché pour rendre l'espace libéré.](../captures/01-proxmox/20261217-1429_proxmox_creation-vm-4-disques-15go.png)
*…ramenés à 15 Go, avec « Abandonner » (discard) coché pour rendre l'espace libéré.*

![Processeur : 2 cœurs (Teleport en a besoin).](../captures/01-proxmox/20261217-1437_proxmox_creation-vm-5-processeur-2coeurs.png)
*Processeur : 2 cœurs (Teleport en a besoin).*

![Mémoire : 2048 Mo.](../captures/01-proxmox/20261217-1438_proxmox_creation-vm-6-memoire-2048.png)
*Mémoire : 2048 Mo.*

![Réseau : pont g3, pare-feu Proxmox activé.](../captures/01-proxmox/20261217-1439_proxmox_creation-vm-7-reseau-g3.png)
*Réseau : pont `g3`, pare-feu Proxmox activé.*

![Récapitulatif avant création.](../captures/01-proxmox/20261217-1440_proxmox_creation-vm-8-recapitulatif.png)
*Récapitulatif avant création.*

![Matériel final de PAM-SERVER : 2 Gio, 2 cœurs, 15 Go.](../captures/01-proxmox/20261217-1442_proxmox_vm180-materiel-final.png)
*Matériel final de PAM-SERVER : 2 Gio, 2 cœurs, 15 Go.*

### Trouver les adresses sans DHCP

Le réseau `g3` ne distribue pas d'adresses. On lit sa configuration dans Proxmox : **10.10.3.0/24**, passerelle **10.10.3.1**, DNS **8.8.8.8**.

![La zone SDN G3 et son pont g3.](../captures/01-proxmox/20261217-1455_proxmox_zone-g3-pont.png)
*La zone SDN G3 et son pont `g3`.*

![Le VNet g3.](../captures/01-proxmox/20261217-1456_proxmox_zone-g3-vnet.png)
*Le VNet `g3`.*

![La définition du sous-réseau : passerelle, masque, DNS, et dhcp-range vide.](../captures/01-proxmox/20261217-1458_proxmox_sous-reseau-g3-10.10.3.0.jpg)
*La définition du sous-réseau : passerelle, masque, DNS, et `dhcp-range` vide.*

---

## 3.2 Installer Ubuntu sur PAM-SERVER

![Démarrage sur l'ISO.](../captures/02-installation/20261217-1444_pam-server_grub-demarrage-iso.png)
*Démarrage sur l'ISO.*

![Langue : français.](../captures/02-installation/20261217-1451_pam-server_ubuntu-langue.png)
*Langue : français.*

![Sans DHCP, la configuration automatique échoue : c'est normal.](../captures/02-installation/20261217-1454_pam-server_ubuntu-reseau-dhcp-echec.png)
*Sans DHCP, la configuration automatique échoue : c'est normal.*

![On modifie l'IPv4 de l'interface…](../captures/02-installation/20261217-1500_pam-server_ubuntu-reseau-edit-ipv4.png)
*On modifie l'IPv4 de l'interface…*

![…méthode « Manuel »…](../captures/02-installation/20261217-1501_pam-server_ubuntu-reseau-methode-manuelle.png)
*…méthode « Manuel »…*

![…adresse 10.10.3.10/24, passerelle 10.10.3.1, DNS 8.8.8.8.](../captures/02-installation/20261217-1504_pam-server_ubuntu-reseau-ip-fixe-10.10.3.10.png)
*…adresse 10.10.3.10/24, passerelle 10.10.3.1, DNS 8.8.8.8.*

![L'adresse statique est prise.](../captures/02-installation/20261217-1505_pam-server_ubuntu-reseau-statique-ok.png)
*L'adresse statique est prise.*

![Le miroir Ubuntu répond : internet passe par le NAT.](../captures/02-installation/20261217-1507_pam-server_ubuntu-miroir-internet-ok.png)
*Le miroir Ubuntu répond : internet passe par le NAT.*

![Disque entier, sans LVM (plus simple, rien à gérer).](../captures/02-installation/20261217-1511_pam-server_ubuntu-stockage-disque-entier-sans-lvm.png)
*Disque entier, sans LVM (plus simple, rien à gérer).*

![Résumé du stockage.](../captures/02-installation/20261217-1512_pam-server_ubuntu-stockage-resume-15go.png)
*Résumé du stockage.*

![Profil : nom de la machine pam-server (le nom du compte local est masqué).](../captures/02-installation/20261217-1515_pam-server_ubuntu-profil-pam-server.png)
*Profil : nom de la machine `pam-server` (le nom du compte local est masqué).*

![Serveur OpenSSH coché.](../captures/02-installation/20261217-1516_pam-server_ubuntu-openssh-coche.png)
*Serveur OpenSSH coché.*

![Installation en cours.](../captures/02-installation/20261217-1518_pam-server_ubuntu-installation-en-cours.png)
*Installation en cours.*

![Installation terminée.](../captures/02-installation/20261217-1546_pam-server_ubuntu-installation-terminee.png)
*Installation terminée.*

![L'ISO est retirée du lecteur virtuel.](../captures/02-installation/20261217-1553_proxmox_vm180-iso-retiree.png)
*L'ISO est retirée du lecteur virtuel.*

![Première connexion.](../captures/02-installation/20261217-1554_pam-server_premiere-connexion.png)
*Première connexion.*

![Vérification : adresse, passerelle et internet fonctionnent.](../captures/02-installation/20261217-1556_pam-server_verif-reseau-internet.png)
*Vérification : adresse, passerelle et internet fonctionnent.*

### Agent QEMU, fuseau horaire et console série

![Installation de l'agent QEMU.](../captures/02-installation/20261217-1606_pam-server_install-qemu-guest-agent.png)
*Installation de l'agent QEMU.*

![Fuseau horaire et redémarrage.](../captures/02-installation/20261217-1610_pam-server_agent-fuseau-reboot.png)
*Fuseau horaire et redémarrage.*

![Proxmox voit l'agent… mais ne nous montre pas l'IP : nos droits sont limités.](../captures/02-installation/20261217-1612_proxmox_vm180-resume-agent-privilege.png)
*Proxmox voit l'agent… mais ne nous montre pas l'IP : nos droits sont limités.*

La **console série** (xterm.js) permet de copier-coller dans la fenêtre Proxmox. La console graphique ne le permet pas.

![Ajout d'un port série à la VM.](../captures/02-installation/20261217-1658_proxmox_vm180-port-serie.png)
*Ajout d'un port série à la VM.*

![La console xterm.js : copier-coller possible.](../captures/02-installation/20261217-1700_pam-server_console-xtermjs.png)
*La console xterm.js : copier-coller possible.*

### Les instantanés (snapshots)

Avant chaque étape sensible, une « photo » de la VM. En cas d'erreur, retour arrière en un clic. Pris **sans la mémoire vive** pour économiser le stockage.

![Création de l'instantané ubuntu_propre.](../captures/02-installation/20261217-1614_proxmox_instantane-creation.png)
*Création de l'instantané `ubuntu_propre`.*

![L'instantané est prêt.](../captures/02-installation/20261217-1615_proxmox_instantane-ubuntu-propre.png)
*L'instantané est prêt.*

---

## 3.3 Le kit de scripts

Au lieu de taper des centaines de commandes, nous avons écrit des **scripts** (dossier [`scripts/`](../scripts/)).

- On ne se trompe pas de commande.
- On peut refaire l'installation à l'identique.
- Le formateur peut lire exactement ce qui a été fait.
- Tous les réglages sont dans **un seul fichier** : [`config.env`](../scripts/config.env).

**Astuce pour copier le kit dans la VM :** sans réseau vers nos postes, le kit est transformé en un long texte (base64) collé dans la console série, puis reconstruit en fichiers. Une empreinte md5 vérifie que rien n'a été abîmé.

![Le kit est reconstruit dans la VM et vérifié.](../captures/02-installation/20261217-1752_pam-server_kit-scripts-copie-verifie.jpg)
*Le kit est reconstruit dans la VM et vérifié.*

![Après le script 00 : /etc/hosts, heure synchronisée, auditd, pare-feu.](../captures/02-installation/20261217-1915_pam-server_preuve-script-00-hosts-heure-auditd-parefeu.jpg)
*Après le script 00 : /etc/hosts, heure synchronisée, auditd, pare-feu.*

---

## 3.4 Les trois serveurs cibles

### Une erreur instructive : les clones

Pour gagner du temps, les trois serveurs avaient d'abord été **clonés** depuis PAM-SERVER. Mais un clone copie **tout** : nom, adresse IP, clés SSH, comptes, secrets.

![L'historique : la VM 180 a été clonée plusieurs fois.](../captures/01-proxmox/20261218-0657_proxmox_historique-vm180-clonee.jpg)
*L'historique : la VM 180 a été clonée plusieurs fois.*

![Le clone « VAULT-SERVER » démarre en s'appelant… pam-server. Même nom, même IP : conflit.](../captures/01-proxmox/20261218-0657_vault-server_clone-affiche-pam-server-conflit-ip.jpg)
*Le clone « VAULT-SERVER » démarre en s'appelant… `pam-server`. Même nom, même IP : conflit.*

![La note du clone 181 indique l'IP 10.10.3.10 : celle de PAM-SERVER.](../captures/01-proxmox/20261218-0754_proxmox_clone-181-avant-suppression.jpg)
*La note du clone 181 indique l'IP 10.10.3.10 : celle de PAM-SERVER.*

**Décision :** clones arrêtés, supprimés, et réinstallation propre depuis l'ISO.

![Clones supprimés : il ne reste que la VM 180.](../captures/01-proxmox/20261218-0755_proxmox_clones-supprimes-reste-vm180.jpg)
*Clones supprimés : il ne reste que la VM 180.*

> 📌 **Leçon :** on ne clone jamais une machine qui porte des secrets.

### Création propre des VM 181, 182, 183

![VM 181 dans le pool group3, sans haute disponibilité.](../captures/01-proxmox/20261218-0757_proxmox_creation-vm181-1-general-pool-group3-sans-ha.jpg)
*VM 181 dans le pool `group3`, sans haute disponibilité.*

![Même ISO Ubuntu 22.04.5.](../captures/01-proxmox/20261218-0757_proxmox_creation-vm181-2-os-iso-ubuntu-22.04.5.jpg)
*Même ISO Ubuntu 22.04.5.*

![Récapitulatif de la VM 181.](../captures/01-proxmox/20261218-0757_proxmox_creation-vm181-8-recapitulatif.jpg)
*Récapitulatif de la VM 181.*

![VM 182 (LINUX-SRV02) : 12 Go pour la base de données.](../captures/01-proxmox/20261218-0758_proxmox_vm182-linux-srv02-materiel-12go.jpg)
*VM 182 (LINUX-SRV02) : 12 Go pour la base de données.*

![VM 183 (VAULT-SERVER) : 10 Go.](../captures/01-proxmox/20261218-0758_proxmox_vm183-vault-server-materiel-10go.jpg)
*VM 183 (VAULT-SERVER) : 10 Go.*

### Installation d'Ubuntu (même méthode, adresse fixe différente)

![LINUX-SRV01 : pas de DHCP, comme prévu.](../captures/02-installation/20261218-0804_linux-srv01_ubuntu-reseau-dhcp-echec.jpg)
*LINUX-SRV01 : pas de DHCP, comme prévu.*

![LINUX-SRV01 : 10.10.3.20.](../captures/02-installation/20261218-0807_linux-srv01_ubuntu-reseau-ip-fixe-10.10.3.20.jpg)
*LINUX-SRV01 : 10.10.3.20.*

![LINUX-SRV02 : 10.10.3.30.](../captures/02-installation/20261218-0812_linux-srv02_ubuntu-reseau-ip-fixe-10.10.3.30.jpg)
*LINUX-SRV02 : 10.10.3.30.*

![VAULT-SERVER : 10.10.3.40.](../captures/02-installation/20261218-0815_vault-server_ubuntu-reseau-ip-fixe-10.10.3.40.jpg)
*VAULT-SERVER : 10.10.3.40.*

![Le compte créé à l'installation (nom masqué) a tous les droits. Il sera verrouillé à la fin.](../captures/02-installation/20261218-0809_linux-srv01_ubuntu-profil-compte-installation-linux-srv01.jpg)
*Le compte créé à l'installation (nom masqué) a tous les droits. Il sera **verrouillé à la fin**.*

![LINUX-SRV01 : premier login, réseau OK.](../captures/02-installation/20261218-0825_linux-srv01_premier-login-reseau-ok-10.10.3.20.jpg)
*LINUX-SRV01 : premier login, réseau OK.*

![LINUX-SRV02 : premier login, réseau OK.](../captures/02-installation/20261218-0832_linux-srv02_premier-login-reseau-ok-10.10.3.30.jpg)
*LINUX-SRV02 : premier login, réseau OK.*

![VAULT-SERVER : premier login, réseau OK.](../captures/02-installation/20261218-0924_vault-server_premier-login-reseau-ok-10.10.3.40.jpg)
*VAULT-SERVER : premier login, réseau OK.*

![Agent QEMU et console série activés.](../captures/02-installation/20261218-0827_linux-srv01_qemu-guest-agent-et-console-serie-activee.jpg)
*Agent QEMU et console série activés.*

![Clavier français, agent et console série actifs.](../captures/02-installation/20261218-0830_linux-srv01_clavier-fr-agent-console-serie-actifs.jpg)
*Clavier français, agent et console série actifs.*

![VM 181 : 1 Go, port série, ISO retirée.](../captures/01-proxmox/20261218-0826_proxmox_vm181-materiel-1go-port-serie-iso-retiree.jpg)
*VM 181 : 1 Go, port série, ISO retirée.*

### Les instantanés des trois serveurs

| Instantané | Moment |
|---|---|
| `ubuntu_propre` | Ubuntu installé et à jour |
| `base_commune` | Après le script 00 |
| `postgresql_pret` | LINUX-SRV02, après le script 07 |
| `tests_18_12` | Avant les tests |
| `securise` | État final, sur les 4 VM |

![VM 181 : ubuntu_propre puis base_commune.](../captures/01-proxmox/20261218-0939_proxmox_vm181-snapshot-base_commune.jpg)
*VM 181 : `ubuntu_propre` puis `base_commune`.*

![VM 182 : postgresql_pret.](../captures/01-proxmox/20261218-0941_proxmox_vm182-snapshot-postgresql_pret.jpg)
*VM 182 : `postgresql_pret`.*

[Suite : Teleport →](04-teleport.md)
