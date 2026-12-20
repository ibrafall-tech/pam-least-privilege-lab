# 9. Sécurité : failles corrigées, écarts, limites

[← Audit et traçabilité](08-audit-et-tracabilite.md) · [Sommaire](../README.md) · [Difficultés et leçons →](10-difficultes-et-lecons.md)

## 9.1 Les dix failles de départ, corrigées

| N° | Faille de départ | Ce qu'on a mis en place | Preuve |
|---|---|---|---|
| V1 | Mots de passe partagés | Un compte personnel par personne | T02, T12, T30 |
| V2 | root autorisé en SSH | root interdit partout ; secours encadré par Vault | T05, T08, T29 |
| V3 | Connexion par mot de passe | Certificats courts + code TOTP | T01, T02, T27 |
| V4 | sudo trop large | Commandes exactes, avec `--no-pager` | T09 à T11 |
| V5 | Aucune trace | Sessions enregistrées, sudo.log, auditd, journaux Teleport et Vault | T13 à T17, T24 |
| V6 | Secrets en clair | Coffre Vault, comptes jetables | T19 à T21 |
| V7 | Secrets jamais changés | Rotation automatique, durées courtes | T22, T23 |
| V8 | SSH ouvert à tout le réseau | Pare-feu, tunnel inversé | T04 |
| V9 | Compte d'installation oublié | Verrouillé et expiré sur les 3 serveurs | `chage -l` |
| V10 | sudo « tout sans mot de passe » | Interdit partout | Script 08 |

## 9.2 Les écarts (prévu ≠ obtenu)

Nous les décrivons tous, avec la décision prise.

### E1 : le code n'est pas redemandé à chaque session SSH (T03)

| | |
|---|---|
| **Prévu** | Un nouveau code TOTP à chaque session (`require_session_mfa: true`). |
| **Constaté** | Teleport 19 refuse le TOTP pour ce réglage. Plus personne ne pouvait ouvrir de session. |
| **Décision** | Réglage à `false` dans 5 rôles, après accord. TOTP toujours exigé à chaque `tsh login`. |
| **Risque restant** | Pendant le certificat (8 h max), un poste volé et déverrouillé peut ouvrir des sessions sans nouveau code. |
| **En entreprise** | Clés FIDO2 (WebAuthn) : le contrôle par session redevient possible. |

### E2 : auditd ne voit pas les commandes passées par Teleport (T16)

| | |
|---|---|
| **Constaté** | Pas d'`auid` dans les sessions de l'agent ; la règle filtre `auid>=1000`. |
| **Trace existante** | sudo.log, enregistrement Teleport, journal d'audit Teleport : **3 fois**. |
| **Amélioration** | Règle auditd sans filtre `auid` pour `euid=0` (journaux plus gros). |

### E3 : impossible de changer son propre mot de passe Vault

| | |
|---|---|
| **Constaté** | 403 pour l'auditrice : sa politique n'avait pas ce droit. Oubli de conception. |
| **Correction** | Une politique `mdp-<compte>` par personne. Reportée dans le script 06. |

### E4 : jeton Vault affiché à l'écran

| | |
|---|---|
| **Constaté** | `vault login` sans `-no-print`. |
| **Mesure** | Jeton révoqué une minute après, masqué sur les captures. Toujours `-no-print` ensuite. |

### E5 : remise des morceaux de clé à distance

| | |
|---|---|
| **Prévu** | Remise en main propre. |
| **Constaté** | Membres éloignés : dicté au téléphone, recopié sur papier. Rien dans une messagerie. |
| **Mesure** | Mots de passe provisoires changés par leurs propriétaires. |
| **En entreprise** | Enveloppe scellée, ou ouverture automatique par module matériel (HSM). |

### E6 : morceaux de clé restés temporairement sur le serveur

| | |
|---|---|
| **Constaté** | De 10 h 37 à 12 h 47, dans un fichier lisible par root seulement. |
| **Mesure** | Fichier détruit avec `shred`, vérifié ; coffre scellé puis rouvert avec 2 morceaux (T18). |

## 9.3 Les règles de sécurité que nous avons suivies

- Aucun mot de passe, jeton, clé ou lien dans une messagerie, un drive, Git ou un document.
- **Un compte, une personne** : personne n'a utilisé le compte d'un autre ni tapé le mot de passe d'un autre.
- Le QR code TOTP est noirci sur toutes les captures.
- Les fichiers temporaires contenant des secrets sont détruits avec `shred`.
- Un instantané avant chaque étape sensible.
- Seulement des données inventées.

## 9.4 Les limites de notre solution

| N° | Limite | Conséquence | Ce qu'il faudrait en entreprise |
|---|---|---|---|
| F1 | Un seul bastion | S'il tombe, plus personne n'entre | Deux bastions (en attendant : secours par Vault, T29) |
| F2 | Vault sur une seule machine | Secrets indisponibles si elle tombe | Trois machines Vault en grappe |
| F3 | Ouverture manuelle de Vault | Lourd ; un morceau peut se perdre | Ouverture automatique (module matériel ou service cloud) |
| F4 | Enregistrements stockés sur PAM-SERVER | Un admin de PAM-SERVER pourrait les effacer | Stockage externe non modifiable |
| F5 | Approbation par une seule personne | Pas de double validation | Teleport Enterprise (approbation à plusieurs) |
| F6 | Le compte de secours a tous les droits sudo | Risque d'abus pendant 30 min | Revue de chaque usage, alerte, mot de passe changé après |
| F7 | Comptes locaux dans Teleport et Vault | Identités gérées en double | Annuaire d'entreprise (Keycloak, Entra ID) |
| F8 | Codes TOTP seulement | Hameçonnage possible ; pas de MFA par session (E1) | Clés FIDO2 |
| F9 | Licence Teleport Community | Moins de 100 salariés seulement | Teleport Enterprise |
| F10 | Journaux dispersés | Difficile de relier les événements | Outil central (Wazuh) |
| F11 | Compte Proxmox du labo partagé par le groupe | On ne sait pas qui a fait quoi dans Proxmox | Un compte Proxmox par personne |
| F12 | Bureau graphique et navigateur sur PAM-SERVER | Plus de surface d'attaque sur la machine la plus sensible | Poste d'administration séparé et durci |

## 9.5 Nos recommandations, dans l'ordre

1. Une **revue mensuelle** des accès et des sessions.
2. La **centralisation des journaux**, une alerte à chaque accès de secours ou temporaire, et une règle auditd sans filtre `auid` (E2).
3. Des **clés FIDO2**, puis réactiver le contrôle à chaque session.
4. Relier Teleport et Vault à l'**annuaire** de l'entreprise.
5. **Doubler** le bastion et mettre Vault **en grappe** avec ouverture automatique.
6. **Étendre** la solution aux bases de données et aux équipements réseau.

[Suite : difficultés et leçons →](10-difficultes-et-lecons.md)
