# Captures d'écran du projet

Une action sans capture n'est pas prouvée. On capture au fur et à mesure, pas à la fin.

## Comment capturer

- Windows : `Win + Maj + S`, puis enregistrer l'image.
- Enregistrer d'abord la capture **brute** dans `captures/_brut/` (ce dossier n'est jamais envoyé sur GitHub).
- Faire ensuite une copie **anonymisée** dans le bon dossier ci-dessous. Seules les copies anonymisées sont publiées.

## Anonymiser avant de publier (dépôt public)

Flouter ou recouvrir d'un rectangle, sur chaque capture :

- **les secrets** : mots de passe, jetons, CA pin, morceaux de clé Vault, jeton root ;
- **les personnes** : noms, prénoms, adresses e-mail, comptes réels (compte Proxmox, compte Tailscale, photo de profil) ;
- **l'infrastructure réelle** : adresse du serveur Proxmox et adresses Tailscale (`100.x.x.x`), noms des nœuds Proxmox, barre d'adresse du navigateur si elle les montre.

Peuvent rester visibles : les noms de nos VM (PAM-SERVER…), les comptes fictifs du projet (fatou.ops, modou.dba…), les adresses du labo si ce sont des adresses privées d'exemple.

Outil simple sous Windows : l'Outil Capture d'écran ou Paint (rectangle plein noir). Un flou léger ne suffit pas : on doit ne plus rien pouvoir lire.

## Comment nommer

`AAAAMMJJ-HHMM_machine_etape_description.png`

Exemples :
- `20261217-1345_proxmox_vm-pam-server-materiel.png`
- `20261218-1010_pam-server_teleport-status.png`
- `20261219-1520_linux-srv02_refus-ssh-ops.png`

## Où ranger

| Dossier | Ce qu'on y met | Livrable |
|---|---|---|
| `01-proxmox/` | Création des VM, matériel, snapshots | L3 |
| `02-installation/` | Ubuntu, scripts 00 à 03, Teleport, agents | L3 |
| `03-securisation/` | Rôles, sudo, SSH durci, pare-feu, Vault | L3, L4 |
| `04-tests/` | Un fichier par test (T01 à T30), réussite et refus | L5 |
| `05-audit/` | Sessions rejouées, journal d'audit, auditd, journal Vault | L5, L6 |
| `06-soutenance/` | Les meilleures captures pour les diapos | L8 |

## Les captures indispensables

- [ ] Les 4 VM dans Proxmox (pool group3) et leur onglet Matériel
- [ ] `teleport version` et `systemctl status teleport` sur PAM-SERVER
- [ ] Interface web Teleport : page de connexion avec code à usage unique
- [ ] `tctl nodes ls` avec les 3 serveurs reliés
- [ ] `tsh ls` vu par chaque rôle (chacun ne voit que ses serveurs)
- [ ] Un accès refusé (mauvais serveur, root, commande sudo interdite)
- [ ] Une session enregistrée puis rejouée
- [ ] Une demande d'accès d'urgence et son approbation
- [ ] Un verrouillage (`tctl lock`) qui coupe une session
- [ ] `vault status` (coffre fermé après redémarrage, puis ouvert)
- [ ] Un compte PostgreSQL temporaire créé, puis supprimé par Vault
- [ ] Le résultat de `08-verification.sh` sur chaque machine
