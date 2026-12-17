# Projet 3 PAM : gestion des accès à privilèges

Notre projet du module IAM (ODC), réalisé sur le Proxmox de l'ODC.

## Par où commencer

1. **00 - Présentation du projet.pdf** : le sujet, ce qu'on construit, comment on s'organise.
2. **02 - Fiche infrastructure (formateur).pdf** : nos 4 VM, ressources, flux réseau, besoins. À envoyer au formateur.
3. **01 - Guide installation.pdf** : le montage, étape par étape.
4. Le dossier **livrables** : à compléter au fur et à mesure.

## L'infrastructure

| VM | Rôle | Installé en plus | IP (exemple) |
|---|---|---|---|
| PAM-SERVER | Bastion | Teleport (Auth + Proxy) | 10.10.30.10 |
| LINUX-SRV01 | Serveur web à protéger | OpenSSH, agent Teleport, nginx | 10.10.30.11 |
| LINUX-SRV02 | Serveur de base à protéger | OpenSSH, agent Teleport, PostgreSQL | 10.10.30.12 |
| VAULT-SERVER | Coffre-fort | Vault, agent Teleport | 10.10.30.20 |

Les adresses sont des exemples : on les change dans `scripts/config.env`, et nulle part ailleurs.

## Contenu du dossier

```
Projet3-PAM/
├── 00 - Présentation du projet.pdf
├── 01 - Guide installation.pdf
├── 02 - Fiche infrastructure (formateur).pdf
├── captures/                      captures d'écran rangées par étape (voir captures/README.md)
├── livrables/
│   ├── L1 - Cahier des charges.docx
│   ├── L2 - Architecture.docx
│   ├── L3 - Déploiement.docx
│   ├── L4 - Procédures techniques.docx
│   ├── L5 - Tests.docx
│   ├── L6 - Sécurité.docx
│   ├── L7 - Rapport final.docx
│   ├── L8 - Soutenance.docx
│   ├── L8 - Soutenance (diapositives).pptx
│   ├── Politique des comptes à privilèges.docx
│   └── Inventaire des comptes à privilèges.xlsx
├── scripts/
│   ├── config.env                 adresses et réglages (seul fichier à modifier)
│   ├── 00-commun.sh               les 4 VM
│   ├── 01-ca-lab.sh               PAM-SERVER : autorité de certification
│   ├── 02-pam-server-teleport.sh  PAM-SERVER : Teleport Auth + Proxy
│   ├── 02b-jeton-agent.sh         PAM-SERVER : jeton pour relier un serveur
│   ├── 03-agent-teleport.sh       LINUX-SRV01, LINUX-SRV02, VAULT-SERVER
│   ├── 04-durcissement-cible.sh   LINUX-SRV01, LINUX-SRV02, VAULT-SERVER
│   ├── 05-vault-install.sh        VAULT-SERVER : installation
│   ├── 06-vault-config.sh         VAULT-SERVER : secrets, politiques, comptes
│   ├── 07-postgresql-cible.sh     LINUX-SRV02 : base de démonstration
│   └── 08-verification.sh         les 4 VM : preuves pour le rapport
└── teleport/roles/                ops-admin, dba, coffre-admin, auditeur-odc, urgence
```

## Dépôt public et anonymisé

Projet réalisé dans le cadre d'une formation en cybersécurité. L'entreprise (ODC DIGITAL) est fictive, toutes les données sont inventées, et les identités, comptes et adresses réels de l'infrastructure ont été retirés ou masqués.

Le fichier `.gitignore` bloque les clés, les certificats, les sorties de Vault, les captures brutes (`captures/_brut/`) et les preuves brutes. Avant chaque envoi : aucune donnée réelle dans les fichiers, et seules des captures anonymisées (voir `captures/README.md`).

## Trois règles

- Données inventées uniquement.
- Aucun mot de passe, jeton ou morceau de clé dans WhatsApp, Git ou les documents.
- Une capture d'écran à chaque étape importante.
