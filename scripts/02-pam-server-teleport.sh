#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 02 - Installation de Teleport (Auth + Proxy) sur PAM-SERVER.
# Prérequis : 00-commun.sh pam-server  puis  01-ca-lab.sh
# Usage : sudo ./02-pam-server-teleport.sh
#
# Conforme au cahier des charges :
#   - cluster pam.odc.test, interface web et tsh sur le port 443
#   - port 3025 (service d'authentification) local à PAM-SERVER
#   - les agents se rattachent en sortant vers le 443 (tunnel inversé)
#   - code à usage unique (TOTP) obligatoire pour tous
#   - toutes les sessions enregistrées
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }
[ -f /root/odc-ca/pam-server.crt ] || { echo "Lancer d'abord 01-ca-lab.sh"; exit 1; }
[ -d ../teleport/roles ] || { echo "Dossier ../teleport/roles introuvable (copier tout le dossier Projet3-PAM)"; exit 1; }

echo "[1/5] Installation de Teleport $TELEPORT_VERSION (édition Community)"
curl -fsSL https://cdn.teleport.dev/install.sh | bash -s "$TELEPORT_VERSION" oss
teleport version

echo "[2/5] Certificat de PAM-SERVER"
install -d -m 700 /etc/teleport/tls
install -m 600 /root/odc-ca/pam-server.key /etc/teleport/tls/pam-server.key
install -m 644 /root/odc-ca/pam-server.crt /etc/teleport/tls/pam-server.crt

echo "[3/5] Configuration (/etc/teleport.yaml)"
[ -f /etc/teleport.yaml ] && cp /etc/teleport.yaml "/etc/teleport.yaml.bak.$(date +%s)"
cat > /etc/teleport.yaml <<EOF
version: v3
teleport:
  nodename: pam-server
  data_dir: /var/lib/teleport
  log:
    output: stderr
    severity: INFO
    format:
      output: text

auth_service:
  enabled: true
  cluster_name: $CLUSTER_NAME
  # Le service d'authentification n'écoute que sur la machine elle-même
  listen_addr: 127.0.0.1:3025
  proxy_listener_mode: multiplex
  # Si la session ne peut pas être enregistrée, elle est refusée.
  session_recording: node-sync
  authentication:
    type: local
    # Code à usage unique obligatoire (Google Authenticator, Aegis...)
    second_factors: ["otp"]
  message_of_the_day: |
    ODC DIGITAL - Accès réservé aux administrateurs autorisés.
    Toutes les sessions sont enregistrées.

proxy_service:
  enabled: true
  web_listen_addr: 0.0.0.0:443
  public_addr: $PAM_PUBLIC_NAME:443
  https_keypairs:
    - key_file: /etc/teleport/tls/pam-server.key
      cert_file: /etc/teleport/tls/pam-server.crt

# PAM-SERVER n'est pas un serveur à administrer : pas de service SSH Teleport ici.
ssh_service:
  enabled: false
EOF

echo "[4/5] Pare-feu : seul le port 443 est ouvert (3025 reste local)"
ufw allow from "$LAB_NET" to any port 443 proto tcp
[ "$ADMIN_NET" != "$LAB_NET" ] && ufw allow from "$ADMIN_NET" to any port 443 proto tcp

echo "[5/5] Démarrage"
systemctl enable --now teleport
sleep 10
systemctl --no-pager status teleport | head -5

echo
echo "Import des rôles du cahier des charges"
# temp-access d'abord, car demande-temp y fait référence.
# 'auditor' est un rôle intégré à Teleport : il correspond déjà au cahier
# (lecture du journal d'audit et des sessions, aucun serveur).
for r in temp-access pam-admin sysadmin appops dbops demande-temp; do
  tctl create -f "../teleport/roles/$r.yaml" && echo "  rôle importé : $r"
done
tctl get role/auditor >/dev/null && echo "  rôle intégré présent : auditor"

cat <<EOF

Terminé. Suite (identités nominatives, aucun compte partagé) :
 1) Membres du groupe :
      sudo tctl users add admin.pam --roles=pam-admin
      sudo tctl users add admin.sys   --roles=sysadmin
      sudo tctl users add auditrice.sec   --roles=auditor
 2) Opérateurs fictifs d'ODC DIGITAL :
      sudo tctl users add fatou.app --roles=appops
      sudo tctl users add modou.db  --roles=dbops
 3) Comptes de test :
      sudo tctl users add test.refus --roles=demande-temp   # aucun serveur : prouve les refus
      sudo tctl users add test.temp  --roles=demande-temp   # démonstration de l'accès temporaire
    Chaque commande affiche un lien valable 1 h : l'ouvrir, choisir un mot de passe
    et scanner le QR code avec l'application de codes.
 4) Un jeton par serveur à relier : sudo ./02b-jeton-agent.sh
Interface web : https://$PAM_PUBLIC_NAME
EOF
