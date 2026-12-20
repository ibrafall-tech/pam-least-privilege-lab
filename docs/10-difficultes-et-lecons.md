# 10. Difficultés et leçons

[← Sécurité](09-securite-ecarts-limites.md) · [Sommaire](../README.md) · [Reproduire le labo →](11-reproduire-le-lab.md)

Un projet réel ne se passe jamais comme prévu. Voici ce qui a coincé, ce que nous avons fait, et ce que nous en retenons.

| Difficulté | Solution | Leçon |
|---|---|---|
| Disque de 30 Go alors que le stockage partagé était presque plein | VM recréée avec 15 Go | Respecter les ressources partagées |
| Pas de DHCP sur le réseau | Lecture du sous-réseau dans Proxmox, adresses fixes | Comprendre son réseau avant d'installer |
| Proxmox ne montre pas l'IP des VM | Travail par la console série | Le moindre privilège s'applique aussi à nous |
| Falkon : page blanche avec Teleport 19 | Remplacé par Firefox | Tester tôt les outils annexes |
| Clones avec la même IP et les mêmes secrets | Clones supprimés, réinstallation propre | **Ne jamais cloner une machine qui porte des secrets** |
| Nom de machine mal déclaré dans `/etc/hosts` | Correctif dans le script 00 | Corriger le script, pas seulement la machine |
| MFA par session refusé avec TOTP par Teleport 19 | Réglage désactivé après accord | Lire les notes de version |
| auditd ne voit pas les sessions Teleport | La trace existe dans sudo.log et Teleport | Avoir plusieurs sources de trace |
| Auditrice bloquée pour changer son mot de passe | Politique `mdp-<compte>` | Les tests révèlent les oublis |
| Jeton Vault affiché | Révoqué en 1 minute, masqué | Toujours `-no-print` |
| Liens d'inscription visibles sur des captures | Masqués partout avant la remise | **Relire chaque capture comme un attaquant** |
| Membres éloignés, jamais rencontrés | Appels avec partage d'écran, secrets dictés au téléphone | Une bonne règle tient même à distance |

## Les cinq leçons à retenir

1. **Une personne, un compte.** Sans cela, aucune trace n'a de sens.
2. **Des droits limités.** Chacun son serveur, ses commandes, et jamais root.
3. **Des accès qui expirent.** Un certificat de 8 h vaut mieux qu'une clé éternelle.
4. **Une trace de tout.** Et plusieurs sources, car l'une peut manquer.
5. **Tester pour de vrai.** Les tests ont trouvé deux oublis de politique Vault et une limite de Teleport.

## Questions qu'un jury peut poser

**Pourquoi des certificats plutôt que des clés SSH ?**
Un certificat expire tout seul et n'est jamais déposé sur les serveurs. Une clé reste valable tant que personne ne la retire.

**Que se passe-t-il si Teleport tombe en panne ?**
Accès de secours : certificat de 30 min signé par Vault, utilisable seulement depuis PAM-SERVER, noté dans le journal du coffre.

**Qui surveille l'administrateur de Teleport ?**
Il ne voit aucun serveur, et ses actions sont dans le journal relu par l'auditrice.

**Pourquoi Vault en plus de Teleport ?**
Teleport contrôle les accès aux serveurs ; Vault protège les secrets eux-mêmes et les change.

**Pourquoi 3 morceaux de clé et un seuil de 2 ?**
Personne n'ouvre le coffre seul, et la perte d'un morceau ne bloque pas tout.

**Pourquoi `--no-pager` dans sudo ?**
Sans lui, `less` permet d'obtenir un shell root.

**Pourquoi `sysadm`, `appops`, `dbops` n'ont pas de mot de passe ?**
On n'y entre qu'avec un certificat Teleport : il n'y a rien à voler sur le serveur.

**Pourquoi ne pas avoir cloné les machines ?**
Un clone copie l'adresse, les clés et les secrets. Nous l'avons appris à nos dépens.

[Suite : reproduire le labo →](11-reproduire-le-lab.md)
