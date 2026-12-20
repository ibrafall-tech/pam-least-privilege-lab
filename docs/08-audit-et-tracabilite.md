# 8. Audit et traçabilité

[← Les 30 tests](07-tests.md) · [Sommaire](../README.md) · [Sécurité →](09-securite-ecarts-limites.md)

**Objectif :** pouvoir répondre, **avec des preuves**, à la question : *qui a fait quoi, où et quand ?*

Il faut pour cela trois choses :

1. des **comptes personnels** (sinon, « root » ne dit rien) ;
2. des **horloges à l'heure** (chrony sur les 4 machines) ;
3. des **journaux** que la personne surveillée ne peut pas effacer.

## Les cinq sources de trace

| Source | Où | Ce qu'elle garde | Qui la lit |
|---|---|---|---|
| Enregistrements Teleport | PAM-SERVER | Chaque session SSH, rejouable comme une vidéo | auditor, pam-admin |
| Journal d'audit Teleport | PAM-SERVER | Connexions, refus, certificats, demandes, verrous | auditor, pam-admin |
| `sudo.log` + `sudo-io` | chaque serveur | Chaque commande sudo, acceptée ou refusée, et sa sortie | root |
| auditd | chaque serveur | Changements de sudoers, passwd, shadow, SSH ; commandes root | root |
| Journal d'audit Vault | VAULT-SERVER | Chaque accès au coffre, valeurs en HMAC | root du coffre |

> 📌 **Plusieurs sources, c'est voulu.** Quand auditd a raté les sessions Teleport (écart [T16](07-tests.md#t16)), la trace existait encore deux fois ailleurs.

## Dans l'interface web de Teleport

![Audit Log : certificats délivrés, connexions, et un refus (root n'est pas un principal autorisé).](../captures/05-audit/20261218-1507_pam-server_T15-audit-log-web-connexions-refus.jpg)
*Audit Log : certificats délivrés, connexions, et un refus (root n'est pas un principal autorisé).*

![Audit Log filtré sur « lock » : le verrou du test T28.](../captures/05-audit/20261218-1507_pam-server_T15-audit-log-web-verrou-T28.jpg)
*Audit Log filtré sur « lock » : le verrou du test T28.*

![Session Recordings : toutes les sessions, avec leur durée.](../captures/05-audit/20261218-1507_pam-server_T15-session-recordings-web.jpg)
*Session Recordings : toutes les sessions, avec leur durée.*

## En ligne de commande

```bash
# Teleport (auditrice ou pam-admin)
tsh recordings ls
tsh play <id-de-session>

# Sur un serveur
sudo tail -n 20 /var/log/sudo.log
sudo ausearch -k priv_sudoers -ts today -i
sudo ausearch -k cmd_root -ts today -i

# Vault
sudo tail -n 5 /var/log/vault/audit.log
```

## Qui surveille le surveillant ?

- `admin.pam` (pam-admin) **gère** les droits mais **ne voit aucun serveur**. Ses actions (création de comptes, approbations, verrous) sont dans le journal d'audit.
- `auditrice.sec` (auditor) **lit** ce journal et rejoue les sessions, mais **ne peut rien modifier**.
- Personne ne peut agir **et** effacer ses traces.

## Revue recommandée (mensuelle)

- Liste des comptes Teleport et Vault : chacun correspond à une personne présente ?
- Demandes `temp-access` : chacune a un motif (ticket) et une approbation ?
- Accès de secours `breakglass` : chacun justifié, mot de passe changé après ?
- Échantillon de sessions rejouées sur les serveurs `criticality=high`.

[Suite : sécurité, écarts et limites →](09-securite-ecarts-limites.md)
