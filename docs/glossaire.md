# Glossaire

[← Sommaire](../README.md)

| Mot | En simple |
|---|---|
| **Agent (Teleport)** | Petit programme sur chaque serveur. Il appelle le bastion et garde la ligne ouverte (tunnel inversé). |
| **auditd** | Le système d'audit de Linux : note les changements de fichiers sensibles et certaines commandes. |
| **auid** | « Audit user ID » : l'identité d'origine d'une session pour auditd. |
| **Bastion** | Le point d'entrée unique, très surveillé, vers les serveurs. Ici : PAM-SERVER. |
| **Break-glass** | « Briser la vitre » : l'accès d'urgence, rare, encadré et tracé. |
| **CA (autorité de certification)** | Celle qui signe les certificats. Nous en avons créé une pour le labo. |
| **CA pin** | L'empreinte de l'autorité Teleport. L'agent vérifie qu'il parle au vrai bastion. |
| **Certificat** | Une carte d'identité numérique signée, avec une **date de fin**. |
| **CSR** | Demande de certificat. Pas secrète : la clé privée reste chez le demandeur. |
| **Durcissement** | Fermer tout ce qui n'est pas nécessaire sur un serveur. |
| **Étiquette (label)** | Un « autocollant » sur un serveur (`tier=app`). Les rôles s'en servent pour filtrer. |
| **HMAC** | Une empreinte qui remplace une valeur secrète dans un journal. |
| **Instantané (snapshot)** | Une photo d'une VM à un moment donné, pour revenir en arrière. |
| **Juste-à-temps (JIT)** | Un droit demandé, approuvé, et qui expire tout seul. |
| **MFA** | Authentification à plusieurs facteurs : ce qu'on sait + ce qu'on a. |
| **Moindre privilège** | Seulement les droits nécessaires au travail, rien de plus. |
| **PAM** | *Privileged Access Management* : la gestion des accès à privilèges. |
| **Politique (Vault)** | Liste de chemins et de droits (lire, écrire, lister). |
| **Proxmox** | Le logiciel qui fait tourner les machines virtuelles du labo. |
| **Rôle (Teleport)** | Ce qu'une personne peut voir et faire : serveurs, comptes Linux, durée. |
| **Rotation** | Changer un secret, idéalement de façon automatique. |
| **Scellé (Vault)** | État où le coffre ne peut rien lire tant qu'on ne lui donne pas sa clé. |
| **Séparation des tâches** | Celui qui contrôle ne doit pas pouvoir agir, et inversement. |
| **Shamir** | Méthode qui coupe une clé en morceaux ; il en faut un minimum pour la reconstruire. |
| **shred** | Commande qui efface un fichier sans possibilité de récupération. |
| **sudo** | Lancer une commande avec les droits de root. |
| **TOTP** | Le code à 6 chiffres qui change toutes les 30 secondes. |
| **Tunnel inversé** | Le serveur appelle le bastion, et non l'inverse : aucun port d'administration ouvert. |
| **Vault** | Le coffre-fort de secrets de HashiCorp. |
| **VM** | Machine virtuelle : un ordinateur simulé dans un vrai ordinateur. |
