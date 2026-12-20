# Preuves du script 08

Rapports produits le **18/12/2026 vers 13 h** par [`scripts/08-verification.sh`](../scripts/08-verification.sh) sur les trois serveurs cibles. Le script contrôle l'état **réel** de chaque machine : services, réglages SSH appliqués, comptes UID 0, état des mots de passe, règles sudo, règles auditd, pare-feu, ports ouverts.

| Fichier | Serveur |
|---|---|
| [preuve-linux-srv01-2026-12-18.txt](preuve-linux-srv01-2026-12-18.txt) | LINUX-SRV01 (nginx) |
| [preuve-linux-srv02-2026-12-18.txt](preuve-linux-srv02-2026-12-18.txt) | LINUX-SRV02 (PostgreSQL) |
| [preuve-vault-server-2026-12-18.txt](preuve-vault-server-2026-12-18.txt) | VAULT-SERVER |

À noter : ces rapports datent d'**avant** le verrouillage du compte d'installation (17 h 14). On y voit donc `installateur : P` (mot de passe actif). Il a été verrouillé et expiré ensuite : voir [docs/05](../docs/05-serveurs-cibles-et-durcissement.md#57-la-touche-finale--le-compte-dinstallation-verrouillé).

Anonymisation : le nom réel du compte d'installation est remplacé par `installateur`.
