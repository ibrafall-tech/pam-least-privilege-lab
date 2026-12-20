#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 02b - Crée un jeton pour relier UN serveur à Teleport. Sur PAM-SERVER.
# Usage : sudo ./02b-jeton-agent.sh
# Le jeton ne sert qu'une fois et expire au bout de 30 minutes.
# ---------------------------------------------------------------------
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }
TOKEN=$(tctl tokens add --type=node --ttl=30m --format=text)
PIN=$(tctl status | awk '/CA pin/ {print $3}')

cat <<EOF

Jeton  : $TOKEN
CA pin : $PIN

À lancer sur le serveur à relier (un nouveau jeton pour chaque serveur).
Étiquettes du cahier des charges (section 7.2) :
  LINUX-SRV01  : sudo ./03-agent-teleport.sh linux-srv01  $TOKEN $PIN "env=lab,tier=app,service=web,criticality=medium"
  LINUX-SRV02  : sudo ./03-agent-teleport.sh linux-srv02  <jeton> $PIN "env=lab,tier=data,service=database,criticality=high"
  VAULT-SERVER : sudo ./03-agent-teleport.sh vault-server <jeton> $PIN "env=lab,tier=secrets,criticality=high"

Ne pas coller ce jeton dans WhatsApp ni dans un document.
EOF
