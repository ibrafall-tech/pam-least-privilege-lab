#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 00 - Préparation commune, à lancer sur CHAQUE machine virtuelle.
# Prérequis : Ubuntu Server 22.04 installé avec son adresse fixe (réseau g3).
# Usage : sudo ./00-commun.sh <pam-server|linux-srv01|linux-srv02|vault-server>
#
# Ce que fait le script :
#   - donne son nom à la machine (et son adresse fixe si SET_STATIC_IP=oui)
#   - déclare les autres machines du labo (/etc/hosts)
#   - met le système à jour et règle l'heure
#   - active la journalisation des actions sensibles (auditd)
#   - ferme le pare-feu, sauf SSH depuis le labo et notre réseau d'admin
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }

HN="${1:?Indiquer le nom : pam-server | linux-srv01 | linux-srv02 | vault-server}"
case "$HN" in
  pam-server)   MY_IP="$PAM_SERVER_IP" ;;
  linux-srv01)  MY_IP="$LINUX_SRV01_IP" ;;
  linux-srv02)  MY_IP="$LINUX_SRV02_IP" ;;
  vault-server) MY_IP="$VAULT_SERVER_IP" ;;
  *) echo "Nom inconnu : $HN"; exit 1 ;;
esac

echo "[1/7] Nom de la machine : $HN.$DOMAIN"
hostnamectl set-hostname "$HN"

if [ "$SET_STATIC_IP" = "oui" ]; then
  echo "[2/7] Adresse fixe $MY_IP sur $LAB_IFACE (lancer depuis la console Proxmox)"
  ip link show "$LAB_IFACE" >/dev/null 2>&1 || {
    echo "Carte $LAB_IFACE introuvable : vérifier avec 'ip -br a' et corriger LAB_IFACE"; exit 1; }
  cat > /etc/netplan/60-odc-lab.yaml <<EOF
network:
  version: 2
  ethernets:
    $LAB_IFACE:
      dhcp4: false
      addresses: [$MY_IP/$LAB_PREFIX]
      routes:
        - to: default
          via: $LAB_GATEWAY
      nameservers:
        addresses: [$LAB_DNS]
EOF
  chmod 600 /etc/netplan/60-odc-lab.yaml
  netplan apply
else
  echo "[2/7] Adresse posée à l'installation : rien à changer ($(hostname -I | awk '{print $1}'))"
  ip -br a | grep -q "$MY_IP" || echo "  ATTENTION : l'adresse $MY_IP de config.env n'est pas sur cette machine. Corriger config.env."
fi

echo "[3/7] Déclaration des machines du labo"
sed -i '/# ODC-LAB/,/# FIN ODC-LAB/d' /etc/hosts
cat >> /etc/hosts <<EOF
# ODC-LAB
$PAM_SERVER_IP $PAM_PUBLIC_NAME pam-server.$DOMAIN pam-server
$LINUX_SRV01_IP linux-srv01.$DOMAIN linux-srv01
$LINUX_SRV02_IP linux-srv02.$DOMAIN linux-srv02
$VAULT_SERVER_IP vault-server.$DOMAIN vault-server
# FIN ODC-LAB
EOF
# L'installateur Ubuntu écrit « 127.0.1.1 <nom> » : sans le domaine, hostname -f
# renvoie le nom court. On met le nom complet en premier (correctif du 18/12).
if grep -q '^127\.0\.1\.1' /etc/hosts; then
  sed -i "s/^127\.0\.1\.1 .*/127.0.1.1 $(hostname).$DOMAIN $(hostname)/" /etc/hosts
else
  echo "127.0.1.1 $(hostname).$DOMAIN $(hostname)" >> /etc/hosts
fi

echo "[4/7] Mises à jour et outils de base"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get -y -q upgrade
apt-get install -y -q curl wget gnupg jq ca-certificates lsb-release \
  chrony auditd audispd-plugins ufw unzip openssl qemu-guest-agent
systemctl enable --now qemu-guest-agent 2>/dev/null || true

echo "[5/7] Heure synchronisée (indispensable pour les certificats et les journaux)"
timedatectl set-timezone Africa/Dakar
systemctl enable --now chrony

echo "[6/7] Journalisation des actions sensibles (auditd)"
cat > /etc/audit/rules.d/50-odc-pam.rules <<'EOF'
## Changements de droits et de comptes
-w /etc/sudoers -p wa -k priv_sudoers
-w /etc/sudoers.d/ -p wa -k priv_sudoers
-w /etc/passwd -p wa -k identite
-w /etc/shadow -p wa -k identite
-w /etc/group -p wa -k identite
## Changements de la configuration SSH
-w /etc/ssh/sshd_config -p wa -k ssh_config
-w /etc/ssh/sshd_config.d/ -p wa -k ssh_config
## Toute commande lancée en root par une vraie personne (via sudo)
-a always,exit -F arch=b64 -S execve -F euid=0 -F auid>=1000 -F auid!=4294967295 -k cmd_root
EOF
systemctl enable --now auditd
augenrules --load || true

echo "[7/7] Pare-feu : tout est fermé, sauf SSH depuis le labo et le réseau d'admin"
ufw default deny incoming
ufw default allow outgoing
ufw allow from "$LAB_NET" to any port 22 proto tcp
[ "$ADMIN_NET" != "$LAB_NET" ] && ufw allow from "$ADMIN_NET" to any port 22 proto tcp
ufw --force enable

echo
echo "Terminé. Vérifier : hostname -f ; ping -c1 pam-server ; sudo ufw status"
