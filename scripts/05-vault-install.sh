#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 05 - Installation du coffre-fort Vault. Sur VAULT-SERVER.
# Prérequis : 00-commun.sh vault-server ; ca.crt, vault-server.crt et
#             vault-server.key copiés ici (depuis /tmp/pour-vault de PAM-SERVER).
# À faire AVANT 04-durcissement-cible.sh sur cette machine.
# Usage : sudo ./05-vault-install.sh
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }
for f in ca.crt vault-server.crt vault-server.key; do [ -f "$f" ] || { echo "Il manque $f dans ce dossier"; exit 1; }; done

echo "[1/5] Confiance dans notre autorité + dépôt officiel HashiCorp"
cp ca.crt /usr/local/share/ca-certificates/odc-lab-ca.crt && update-ca-certificates
wget -qO- https://apt.releases.hashicorp.com/gpg | gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  > /etc/apt/sources.list.d/hashicorp.list
apt-get update -q && apt-get install -y -q vault
vault version

echo "[2/5] Certificat de VAULT-SERVER"
install -d -o vault -g vault -m 750 /opt/vault/tls /opt/vault/data /var/log/vault
install -o vault -g vault -m 600 vault-server.key /opt/vault/tls/vault.key
install -o vault -g vault -m 644 vault-server.crt /opt/vault/tls/vault.crt
shred -u vault-server.key   # la clé ne doit plus traîner dans le dossier de scripts

echo "[3/5] Configuration (stockage intégré, connexion chiffrée obligatoire)"
cat > /etc/vault.d/vault.hcl <<EOF
ui            = true
disable_mlock = true

storage "raft" {
  path    = "/opt/vault/data"
  node_id = "vault1"
}

listener "tcp" {
  address       = "0.0.0.0:8200"
  tls_cert_file = "/opt/vault/tls/vault.crt"
  tls_key_file  = "/opt/vault/tls/vault.key"
}

api_addr     = "https://vault-server.$DOMAIN:8200"
cluster_addr = "https://vault-server.$DOMAIN:8201"
EOF
chown vault:vault /etc/vault.d/vault.hcl && chmod 640 /etc/vault.d/vault.hcl

echo "[4/5] Pare-feu : PAM-SERVER, LINUX-SRV01 et postes autorisés (cahier 6.4)"
ufw allow from "$PAM_SERVER_IP"  to any port 8200 proto tcp
ufw allow from "$LINUX_SRV01_IP" to any port 8200 proto tcp
[ "$ADMIN_NET" != "$LAB_NET" ] && ufw allow from "$ADMIN_NET" to any port 8200 proto tcp

echo "[5/5] Démarrage"
systemctl enable --now vault
sleep 5
export VAULT_ADDR="https://vault-server.$DOMAIN:8200"
vault status || true   # "Initialized false / Sealed true" est normal à ce stade

cat <<EOF

Terminé. Il reste à initialiser Vault (une seule fois) :
  export VAULT_ADDR=$VAULT_ADDR
  vault operator init -key-shares=3 -key-threshold=2

La clé principale est coupée en 3 morceaux, et il en faut 2 pour ouvrir le coffre.
Chaque membre du groupe garde UN morceau, chez lui. Rien sur la VM, rien dans
WhatsApp, rien dans les documents.

Ensuite, ouvrir le coffre avec 2 morceaux :  vault operator unseal   (2 fois)
Puis : 07-postgresql-cible.sh sur LINUX-SRV02, et 06-vault-config.sh ici
(avec le jeton root donné par l'initialisation).
EOF
