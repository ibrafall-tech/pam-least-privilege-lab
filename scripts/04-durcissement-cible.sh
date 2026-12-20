#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 04 - Comptes Linux, sudo limité et durcissement SSH (cahier, sections 7.3 et 9).
#      Sur LINUX-SRV01, LINUX-SRV02 et VAULT-SERVER.
# Prérequis : 03-agent-teleport.sh fait, ET connexion par Teleport testée
#             avant de lancer ce script.
# Usage : sudo ./04-durcissement-cible.sh <app|data|secrets>
#   app     = LINUX-SRV01  : comptes sysadm, appops, breakglass (+ nginx)
#   data    = LINUX-SRV02  : comptes sysadm, dbops, breakglass
#   secrets = VAULT-SERVER : comptes sysadm, breakglass
#
# Attention : garder la console Proxmox de la VM ouverte pendant ce script
# et prendre un instantané avant. Après lui, SSH par mot de passe ne
# fonctionne plus et le port 22 n'est ouvert qu'au compte de secours.
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }
TIER="${1:?Indiquer app, data ou secrets}"
case "$TIER" in
  app)     OPERATEUR="appops"; SVC="nginx" ;;
  data)    OPERATEUR="dbops";  SVC="postgresql" ;;
  secrets) OPERATEUR="";       SVC="vault" ;;
  *) echo "Valeur inconnue : $TIER (app, data ou secrets)"; exit 1 ;;
esac

systemctl is-active --quiet teleport || { echo "Teleport ne tourne pas : arrêt, sinon risque de se bloquer dehors"; exit 1; }

echo "[1/6] Comptes Linux du cahier : sysadm ${OPERATEUR:+, $OPERATEUR} et breakglass"
# sysadm et l'opérateur n'ont pas de mot de passe : ils entrent uniquement
# avec un certificat Teleport.
for u in sysadm $OPERATEUR; do
  id "$u" &>/dev/null || useradd -m -s /bin/bash "$u"
  passwd -l "$u" >/dev/null
done
id breakglass &>/dev/null || useradd -m -s /bin/bash breakglass
groupadd -f ssh-breakglass
usermod -aG ssh-breakglass breakglass
# Le mot de passe de breakglass ne sert qu'à sudo (jamais à SSH).
# Il est rangé dans Vault (secret/secours/<serveur>) et changé après chaque usage.
if passwd -S breakglass | awk '{exit !($2=="L" || $2=="NP")}'; then
  echo "  Choisir le mot de passe sudo de breakglass (à ranger ensuite dans Vault) :"
  passwd breakglass
fi

echo "[2/6] Service de démonstration"
if [ "$TIER" = "app" ]; then
  apt-get install -y -q nginx
  systemctl enable --now nginx
  ufw allow from "$LAB_NET" to any port 80 proto tcp
fi

echo "[3/6] sudo : chaque compte n'a droit qu'aux commandes de son métier"
# Piège classique : 'systemctl status' et 'journalctl' ouvrent un afficheur (less)
# depuis lequel on peut lancer un shell root avec "!sh". On fige donc les
# commandes exactes, avec --no-pager, et sans joker.
{
cat <<EOF
Defaults use_pty
Defaults logfile=/var/log/sudo.log
Defaults log_input, log_output
Defaults iolog_dir=/var/log/sudo-io/%{user}

# sysadm : liste limitée de commandes d'administration système
Cmnd_Alias SYSADM_CMDS = /usr/bin/apt-get update, \\
                         /usr/bin/apt-get -y upgrade, \\
                         /usr/bin/systemctl --no-pager status $SVC, \\
                         /usr/bin/systemctl restart $SVC, \\
                         /usr/bin/systemctl --no-pager status teleport, \\
                         /usr/bin/journalctl --no-pager -n 200, \\
                         /usr/sbin/ufw status, \\
                         /usr/bin/df -h, \\
                         /usr/bin/free -h, \\
                         /usr/sbin/reboot
sysadm ALL=(root) NOPASSWD: SYSADM_CMDS
EOF
if [ -n "$OPERATEUR" ]; then
cat <<EOF

# $OPERATEUR : le service $SVC uniquement
$OPERATEUR ALL=(root) NOPASSWD: /usr/bin/systemctl --no-pager status $SVC, \\
                         /usr/bin/systemctl restart $SVC, \\
                         /usr/bin/systemctl reload $SVC, \\
                         /usr/bin/journalctl --no-pager -u $SVC -n 200
EOF
fi
cat <<EOF

# breakglass : procédure de secours. Tous les droits, mais AVEC mot de passe
# (rangé dans Vault). La règle « tout sans mot de passe » est interdite.
breakglass ALL=(ALL:ALL) ALL
EOF
} > /etc/sudoers.d/10-odc-pam
chmod 440 /etc/sudoers.d/10-odc-pam
visudo -cf /etc/sudoers.d/10-odc-pam

echo "[4/6] Message d'avertissement à la connexion"
cat > /etc/issue.net <<'EOF'
ODC DIGITAL - Système réservé aux personnes autorisées.
Toute connexion est enregistrée et peut être contrôlée.
EOF

echo "[5/6] Durcissement d'OpenSSH (le port 22 ne sert plus qu'au compte de secours)"
LIGNE_CA=""
[ -f /etc/ssh/vault-user-ca.pem ] && LIGNE_CA="TrustedUserCAKeys /etc/ssh/vault-user-ca.pem"
cat > /etc/ssh/sshd_config.d/10-odc-durcissement.conf <<EOF
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowTcpForwarding no
AllowAgentForwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
LogLevel VERBOSE
Banner /etc/issue.net
# Liste d'utilisateurs autorisés : seul le compte de secours entre par ici,
# avec un certificat signé par Vault (valable 30 minutes)
AllowGroups ssh-breakglass
$LIGNE_CA
EOF
sshd -t
systemctl reload ssh 2>/dev/null || systemctl reload sshd

echo "[6/6] Pare-feu : le SSH direct est fermé aux postes d'administration"
# Le compte de secours passe par PAM-SERVER (rebond), jamais depuis un poste.
ufw allow from "$PAM_SERVER_IP" to any port 22 proto tcp
ufw delete allow from "$LAB_NET" to any port 22 proto tcp || true
[ "$ADMIN_NET" != "$LAB_NET" ] && { ufw delete allow from "$ADMIN_NET" to any port 22 proto tcp || true; }
ufw status numbered

echo
echo "Terminé. Tester tout de suite : tsh ssh sysadm@$(hostname)"
[ -n "$OPERATEUR" ] && echo "                              tsh ssh $OPERATEUR@$(hostname)"
[ -z "$LIGNE_CA" ] && echo "Rappel : relancer ce script après l'étape Vault (06) pour activer l'accès de secours."
echo "Rappel : le compte créé à l'installation d'Ubuntu doit ensuite être verrouillé (voir L4)."
exit 0
