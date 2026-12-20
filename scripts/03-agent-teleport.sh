#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 03 - Relie un serveur à Teleport (agent Teleport).
#      Sur LINUX-SRV01, LINUX-SRV02 et VAULT-SERVER.
# Prérequis : 00-commun.sh ; ca.crt copié dans ce dossier.
# Usage : sudo ./03-agent-teleport.sh <nom> <jeton> <ca_pin> "<étiquettes>"
#   ex  : sudo ./03-agent-teleport.sh linux-srv02 1a2b3c... sha256:9f8e... \
#           "env=lab,tier=data,service=database,criticality=high"
# Les étiquettes décident qui peut voir ce serveur (voir teleport/roles).
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }

NOM="${1:?nom}"; TOKEN="${2:?jeton}"; PIN="${3:?ca_pin}"; LABELS="${4:?étiquettes}"
[ -f ./ca.crt ] || { echo "Copier d'abord ca.crt (depuis PAM-SERVER) dans ce dossier"; exit 1; }

echo "[1/4] Confiance dans notre autorité de certification"
cp ./ca.crt /usr/local/share/ca-certificates/odc-lab-ca.crt
update-ca-certificates

echo "[2/4] Installation de Teleport $TELEPORT_VERSION"
curl -fsSL https://cdn.teleport.dev/install.sh | bash -s "$TELEPORT_VERSION" oss

echo "[3/4] Configuration de l'agent"
teleport node configure \
  --output=file:///etc/teleport.yaml \
  --token="$TOKEN" \
  --proxy="$PAM_PUBLIC_NAME:443" \
  --ca-pin="$PIN" \
  --node-name="$NOM" \
  --labels="$LABELS"

echo "[4/4] Pare-feu : rien à ouvrir"
# L'agent appelle lui-même PAM-SERVER sur le 443 (tunnel inversé) :
# aucun port entrant n'est nécessaire pour Teleport sur ce serveur.

systemctl enable --now teleport
sleep 5
systemctl --no-pager status teleport | head -5
echo
echo "Terminé. Sur PAM-SERVER, 'sudo tctl nodes ls' doit afficher $NOM."
