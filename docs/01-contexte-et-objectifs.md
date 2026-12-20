# 1. Contexte et objectifs

[← Retour au sommaire](../README.md) · [Architecture →](02-architecture.md)

## Une histoire pour commencer

ODC DIGITAL est une entreprise **fictive**. Elle a un site web, une base de données avec les salaires des employés et un coffre de mots de passe réseau. Quatre administrateurs s'en occupent.

Pour aller vite, ils utilisent tous le même compte **root**. Le mot de passe est dans un fichier partagé et sur un post-it.

Un lundi, la base est effacée. Qui l'a fait ? Les journaux disent seulement « root ». Les quatre connaissaient le mot de passe. Impossible de savoir si c'est une erreur, un employé mécontent ou un pirate.

**C'est ce problème que le projet résout.**

## Qu'est-ce qu'un compte à privilèges ?

Un compte qui peut **changer les choses importantes** :

- `root` sur Linux : il peut tout faire ;
- un compte avec `sudo` : il lance des commandes comme root ;
- l'administrateur d'une base de données ;
- le compte `admin` d'un switch ou d'un pare-feu.

C'est la **cible n°1 des pirates** : voler un compte normal ne donne presque rien, voler un compte à privilèges donne les clés de toute la maison.

## Le PAM en une image

**PAM** = *Privileged Access Management*, la gestion des accès à privilèges.

C'est l'accueil d'un bâtiment sécurisé :

| À l'accueil | Dans le PAM | Dans notre projet |
|---|---|---|
| On montre sa carte | On prouve son identité (mot de passe + téléphone) | Teleport + code TOTP |
| On reçoit un badge qui n'ouvre que certaines portes | On ne voit que ses serveurs et ses commandes | Rôles Teleport + sudo limité |
| Le badge ne marche que pour la journée | L'accès expire tout seul | Certificats de 8 h, 1 h, 30 min |
| Les caméras filment les couloirs | Tout est enregistré | Sessions rejouables, journaux |

## Les dix idées clés

| # | Idée | Dans le projet |
|---|---|---|
| 1 | **Une personne, un compte** | Chaque membre a son compte Teleport et Vault. Personne n'utilise root. |
| 2 | **Moindre privilège** | `fatou.app` peut redémarrer nginx, mais ne voit pas la base de données. |
| 3 | **Séparation des tâches** | L'auditrice voit tout mais ne touche à rien. L'admin de la plateforme gère les droits mais ne voit aucun serveur. |
| 4 | **Bastion** (point d'entrée unique) | PAM-SERVER avec Teleport. Les serveurs refusent le reste. |
| 5 | **MFA** (deux facteurs) | Mot de passe + code à 6 chiffres sur le téléphone. |
| 6 | **Certificats qui expirent** | 8 h maximum. Rien à retirer, rien à oublier. |
| 7 | **Coffre-fort de secrets** | HashiCorp Vault sur VAULT-SERVER. |
| 8 | **Secrets jetables** | Un compte PostgreSQL créé pour 30 minutes, puis supprimé. |
| 9 | **Juste-à-temps et secours** | `temp-access` 1 h après approbation ; `breakglass` 30 min signé par Vault. |
| 10 | **Traçabilité** | Sessions rejouables, `sudo.log`, auditd, journaux Teleport et Vault. |

## La question du cahier des charges

> Comment laisser les administrateurs travailler sur les serveurs sensibles, **sans comptes partagés ni droits permanents**, tout en gardant **une trace fiable de chaque action** ?

## Les neuf objectifs

| N° | Objectif | Atteint ? |
|---|---|---|
| O1 | Connaître tous les comptes à privilèges | ✅ Oui (inventaire) |
| O2 | Supprimer les comptes partagés | ✅ Oui |
| O3 | Un seul point d'entrée | ✅ Oui |
| O4 | Authentification forte | ✅ Oui (sans le code à chaque session, voir T03) |
| O5 | Moindre privilège | ✅ Oui |
| O6 | Secrets protégés | ✅ Oui |
| O7 | Traçabilité complète | ✅ Oui (écart auditd, voir T16) |
| O8 | Accès limités dans le temps | ✅ Oui |
| O9 | Changement régulier des secrets | ✅ Oui |

## L'équipe et la méthode

Trois apprenants, **jamais rencontrés en personne**. Tout s'est fait à distance, en appel avec partage d'écran.

| Membre | Rôle |
|---|---|
| Membre 1 | Chef de groupe : coordination, documentation, **audit** |
| Membre 2 | **Plateforme PAM** : PAM-SERVER, autorité de certification, Teleport, rôles, tests Teleport |
| Membre 3 | **Socle Linux et secrets** : serveurs cibles, PostgreSQL, agents, Vault, durcissement |

Règle d'or : un secret à transmettre (morceau de clé Vault, mot de passe provisoire) était **dicté au téléphone et noté sur papier**. Jamais écrit dans une messagerie ni dans un document.

## Le planning réel

| Jour | Travail |
|---|---|
| Mardi 16/12 | Cahier des charges |
| Mercredi 17/12 | PAM-SERVER et Teleport. Architecture. |
| Jeudi 18/12 | Matin : 3 serveurs, PostgreSQL, Vault, durcissement. Après-midi : inscriptions, 30 tests, verrouillage final. |
| Vendredi 19/12 | Fusion des documents, relecture, remise. |

## Les huit livrables du projet

| N° | Livrable | Contenu |
|---|---|---|
| L1 | Cahier des charges | Contexte, objectifs, règles, 30 tests prévus |
| L2 | Architecture | Machines, réseau, qui a accès à quoi |
| L3 | Déploiement | Installation de A à Z (161 captures, 111 pages) |
| L4 | Procédures | 20 procédures pas à pas (P-01 à P-20) |
| L5 | Tests | Les 30 tests et leurs preuves |
| L6 | Sécurité | Failles corrigées, écarts, limites |
| L7 | Rapport final | Synthèse |
| L8 | Soutenance | Présentation et démonstration |

Les livrables complets ne sont pas publiés ici (ils contiennent les noms réels). Ce dépôt en reprend tout le contenu technique, sous forme anonymisée.

[Suite : l'architecture →](02-architecture.md)
