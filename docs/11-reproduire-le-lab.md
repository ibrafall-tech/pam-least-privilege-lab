# 11. Reproduire le labo

[← Difficultés et leçons](10-difficultes-et-lecons.md) · [Sommaire](../README.md) · [Glossaire →](glossaire.md)

> ⚠️ Labo de **formation**. Ne pas utiliser tel quel en production (voir les [limites](09-securite-ecarts-limites.md#94-les-limites-de-notre-solution)). La licence Teleport Community est réservée aux structures de moins de 100 salariés.

## Ce qu'il faut

- Un hyperviseur (Proxmox, VirtualBox, VMware…).
- 4 VM **Ubuntu Server 22.04** sur un même réseau privé, avec accès internet.
- Un téléphone avec une application TOTP par personne (Aegis, Google Authenticator…).

| VM | vCPU | RAM | Disque |
|---|---|---|---|
| PAM-SERVER | 2 | 2 Go | 15 Go |
| LINUX-SRV01 | 1 | 1 Go | 10 Go |
| LINUX-SRV02 | 1 | 2 Go | 12 Go |
| VAULT-SERVER | 1 | 1 Go | 10 Go |

## Étape 0 : adapter `config.env`

C'est **le seul fichier à modifier** : domaine, nom du cluster, adresses des 4 VM, réseau d'administration, version de Teleport.

```bash
nano scripts/config.env
```

## Étape 1 : installer Ubuntu

Sur chaque VM : adresse fixe, disque entier, OpenSSH coché. Puis :

```bash
sudo apt update && sudo apt -y upgrade
sudo apt install -y qemu-guest-agent     # si Proxmox
```

Prenez un **instantané** à chaque étape.

## Étape 2 : copier le kit sur PAM-SERVER

Copiez les dossiers `scripts/` et `teleport/` dans `~/Projet3-PAM/` sur PAM-SERVER.

## Étape 3 : l'ordre des scripts

| # | Où | Commande |
|---|---|---|
| 1 | les 4 VM | `sudo ./00-commun.sh` |
| 2 | PAM-SERVER | `sudo ./01-ca-lab.sh` |
| 3 | PAM-SERVER | `sudo ./02-pam-server-teleport.sh` |
| 4 | LINUX-SRV02 | `sudo ./07-postgresql-cible.sh` |
| 5 | PAM-SERVER | `sudo ./02b-jeton-agent.sh` (un jeton par serveur) |
| 6 | les 3 serveurs | `sudo ./03-agent-teleport.sh <nom> <jeton> <ca_pin> "<étiquettes>"` |
| 7 | VAULT-SERVER | `sudo ./05-vault-install.sh` |
| 8 | VAULT-SERVER | `vault operator init -key-shares=3 -key-threshold=2` (**sans afficher** les clés), puis `unseal` ×2 |
| 9 | VAULT-SERVER | `export VAULT_TOKEN=…` puis `./06-vault-config.sh`, puis **révoquer** le jeton root |
| 10 | les 3 serveurs | copier `vault-user-ca.pem` dans `/etc/ssh/` |
| 11 | les 3 serveurs | `sudo ./04-durcissement-cible.sh app` / `data` / `secrets` |
| 12 | les 3 serveurs | `sudo ./08-verification.sh` → rapport de preuve |

> 🛟 Avant le script 04 : **instantané**, console Proxmox ouverte, et une connexion par Teleport **déjà testée**. Après lui, le SSH par mot de passe ne marche plus.

## Étape 4 : créer les identités

```bash
sudo tctl users add <nom> --roles=<rôle>
```

Ouvrez le lien d'invitation **dans le navigateur du labo**, choisissez le mot de passe, scannez le QR code **avec votre propre téléphone**.

## Étape 5 : jouer les tests

Suivez la [doc 07](07-tests.md). Quelques commandes utiles :

```bash
tsh login --proxy=pam.odc.test --user=fatou.app
tsh ls
tsh ssh appops@linux-srv01
sudo tctl lock --user=fatou.app --ttl=10m
tsh request create --roles=temp-access --reason="Ticket 13"
vault login -no-print -method=userpass username=modou.db
vault read database/creds/dba-temp
```

## Étape 6 : le verrouillage final

```bash
sudo passwd -l <compte-installation>
sudo chage -E 0 <compte-installation>
```

Puis un dernier instantané : `securise`.

[Glossaire →](glossaire.md)
