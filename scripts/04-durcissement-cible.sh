#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 04 - Moindre privilège et durcissement SSH.
#      Sur LINUX-SRV01, LINUX-SRV02 et VAULT-SERVER.
# Prérequis : 03-agent-teleport.sh fait, ET connexion par Teleport testée
#             (ex. tsh ssh ops@linux-srv01) avant de lancer ce script.
# Usage : sudo ./04-durcissement-cible.sh <web|db|coffre>
#   web    = LINUX-SRV01 (nginx)
#   db     = LINUX-SRV02 (PostgreSQL)
#   coffre = VAULT-SERVER
#
# Attention : garder la console Proxmox de la VM ouverte pendant ce script.
# Après lui, SSH par mot de passe ne fonctionne plus.
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }
TYPE="${1:?Indiquer web, db ou coffre}"
case "$TYPE" in
  web)    COMPTE="ops" ;;
  db)     COMPTE="dbadmin" ;;
  coffre) COMPTE="vaultops" ;;
  *) echo "Type inconnu : $TYPE (web, db ou coffre)"; exit 1 ;;
esac

systemctl is-active --quiet teleport || { echo "Teleport ne tourne pas : arrêt, sinon risque de se bloquer dehors"; exit 1; }

echo "[1/5] Comptes de la machine : $COMPTE et breakglass, sans mot de passe"
# On entre uniquement avec un certificat (Teleport ou Vault), jamais avec un mot de passe.
for u in "$COMPTE" breakglass; do
  id "$u" &>/dev/null || useradd -m -s /bin/bash "$u"
  passwd -l "$u" >/dev/null
done
groupadd -f ssh-breakglass
usermod -aG ssh-breakglass breakglass

echo "[2/5] sudo : le compte n'a droit qu'aux commandes de son métier"
# Piège classique : 'systemctl status' et 'journalctl' ouvrent un afficheur (less)
# depuis lequel on peut lancer un shell root avec "!sh". On fige donc les
# commandes exactes, avec --no-pager, et sans joker.
case "$TYPE" in
  web)    SVC="nginx" ;;
  db)     SVC="postgresql" ;;
  coffre) SVC="vault" ;;
esac
cat > /etc/sudoers.d/10-odc-pam <<EOF
Defaults use_pty
Defaults logfile=/var/log/sudo.log
Defaults log_input, log_output
Defaults iolog_dir=/var/log/sudo-io/%{user}

# $COMPTE : exploitation du service $SVC uniquement
$COMPTE ALL=(root) NOPASSWD: /usr/bin/systemctl --no-pager status $SVC, \\
                         /usr/bin/systemctl restart $SVC, \\
                         /usr/bin/systemctl reload $SVC, \\
                         /usr/bin/journalctl --no-pager -u $SVC -n 200

# breakglass : tous les droits, mais seulement pendant un accès d'urgence approuvé
breakglass ALL=(ALL:ALL) NOPASSWD: ALL
EOF
chmod 440 /etc/sudoers.d/10-odc-pam
visudo -cf /etc/sudoers.d/10-odc-pam

if [ "$TYPE" = "web" ]; then
  echo "  installation de nginx (le service web de démonstration)"
  apt-get install -y -q nginx
  systemctl enable --now nginx
  ufw allow from "$LAB_NET" to any port 80 proto tcp
fi

echo "[3/5] Message d'avertissement à la connexion"
cat > /etc/issue.net <<'EOF'
ODC DIGITAL - Système réservé aux personnes autorisées.
Toute connexion est enregistrée et peut être contrôlée.
EOF

echo "[4/5] Durcissement d'OpenSSH (le port 22 ne sert plus qu'en secours)"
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
# Seul le compte d'urgence peut entrer par ici, avec un certificat signé par Vault
AllowGroups ssh-breakglass
$LIGNE_CA
EOF
sshd -t
systemctl reload ssh 2>/dev/null || systemctl reload sshd

echo "[5/5] Pare-feu : le port 22 n'est ouvert qu'à PAM-SERVER"
ufw allow from "$PAM_SERVER_IP" to any port 22 proto tcp
ufw delete allow from "$LAB_NET" to any port 22 proto tcp || true
[ "$ADMIN_NET" != "$LAB_NET" ] && { ufw delete allow from "$ADMIN_NET" to any port 22 proto tcp || true; }
ufw status numbered

echo
echo "Terminé. Tester tout de suite : tsh ssh $COMPTE@$(hostname)"
[ -z "$LIGNE_CA" ] && echo "Rappel : relancer ce script après l'étape Vault (06) pour activer l'accès de secours."
exit 0
