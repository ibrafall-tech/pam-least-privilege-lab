#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 06 - Configuration du coffre Vault. Sur VAULT-SERVER, coffre ouvert.
# Prérequis : 05 fait, coffre initialisé et ouvert (unseal),
#             07-postgresql-cible.sh déjà fait sur LINUX-SRV02.
# Usage :
#   export VAULT_ADDR=https://vault-server.odc.lab:8200
#   export VAULT_TOKEN=<jeton root donné par l'initialisation>
#   ./06-vault-config.sh
# À la fin : vault token revoke -self   (on supprime le jeton root)
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
: "${VAULT_ADDR:?faire d'abord : export VAULT_ADDR=https://vault-server.$DOMAIN:8200}"
: "${VAULT_TOKEN:?faire d'abord : export VAULT_TOKEN=<jeton root>}"

echo "[1/6] Journal d'audit (chaque accès à un secret est noté)"
vault audit enable file file_path=/var/log/vault/audit.log 2>/dev/null || echo "  déjà actif"

echo "[2/6] Coffre pour les secrets fixes (avec historique des versions)"
vault secrets enable -path=secret kv-v2 2>/dev/null || echo "  déjà actif"
# Exemple inventé : le mot de passe partagé d'un équipement réseau, désormais rangé ici
vault kv put secret/infra/switch-coeur login=admin-reseau password="$(openssl rand -base64 18)"

echo "[3/6] Certificats SSH de secours (valables 30 minutes)"
vault secrets enable -path=ssh-client-signer ssh 2>/dev/null || echo "  déjà actif"
vault write ssh-client-signer/config/ca generate_signing_key=true 2>/dev/null || echo "  autorité déjà créée"
vault write ssh-client-signer/roles/breakglass - <<'EOF'
{
  "algorithm_signer": "rsa-sha2-256",
  "allow_user_certificates": true,
  "allowed_users": "breakglass",
  "default_user": "breakglass",
  "allowed_extensions": "permit-pty",
  "default_extensions": { "permit-pty": "" },
  "key_type": "ca",
  "ttl": "30m",
  "max_ttl": "1h"
}
EOF
vault read -field=public_key ssh-client-signer/config/ca > vault-user-ca.pem
echo "  -> copier vault-user-ca.pem dans /etc/ssh/ sur LINUX-SRV01, LINUX-SRV02 et VAULT-SERVER,"
echo "     puis y relancer 04-durcissement-cible.sh."

echo "[4/6] Comptes PostgreSQL temporaires + changement du mot de passe technique"
vault secrets enable database 2>/dev/null || echo "  déjà actif"
read -rsp "Mot de passe du compte 'vaultadmin' choisi à l'étape 07 : " DBPASS; echo
vault write database/config/odc-postgresql \
  plugin_name=postgresql-database-plugin \
  connection_url="postgresql://{{username}}:{{password}}@$LINUX_SRV02_IP:5432/odc_rh?sslmode=disable" \
  allowed_roles="app-lecture,dba-temp" \
  username="vaultadmin" password="$DBPASS"
unset DBPASS
# Après cette commande, plus personne ne connaît le mot de passe de vaultadmin.
vault write -force database/rotate-root/odc-postgresql

vault write database/roles/app-lecture db_name=odc-postgresql \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl=1h max_ttl=4h
vault write database/roles/dba-temp db_name=odc-postgresql \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO \"{{name}}\"; GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl=30m max_ttl=1h

echo "[5/6] Politiques : chacun n'accède qu'à ce qui le concerne"
vault policy write ops - <<'EOF'
path "secret/data/infra/*"     { capabilities = ["read"] }
path "secret/metadata/infra/*" { capabilities = ["list"] }
EOF
vault policy write dba - <<'EOF'
path "database/creds/dba-temp"    { capabilities = ["read"] }
path "database/creds/app-lecture" { capabilities = ["read"] }
EOF
vault policy write urgence - <<'EOF'
path "ssh-client-signer/sign/breakglass" { capabilities = ["update"] }
EOF
vault policy write admin-coffre - <<'EOF'
# Gère le coffre (comptes, politiques, audit) sans pouvoir lire les secrets
path "sys/policies/acl/*"    { capabilities = ["create","read","update","delete","list"] }
path "auth/userpass/users/*" { capabilities = ["create","read","update","delete","list"] }
path "sys/audit*"            { capabilities = ["read","list","sudo"] }
path "sys/mounts*"           { capabilities = ["read","list"] }
EOF

echo "[6/6] Comptes personnels (données inventées)"
vault auth enable userpass 2>/dev/null || echo "  déjà actif"
for pair in "fatou.ops:ops" "modou.dba:dba" "cheikh.rssi:urgence" "awa.coffre:admin-coffre"; do
  u="${pair%%:*}"; p="${pair##*:}"
  read -rsp "Mot de passe pour $u : " PW; echo
  vault write "auth/userpass/users/$u" password="$PW" token_policies="$p" token_ttl=1h token_max_ttl=8h
done
unset PW

cat <<EOF

Terminé. Petit test :
  vault login -method=userpass username=modou.dba
  vault read database/creds/dba-temp        # compte PostgreSQL valable 30 minutes
  vault kv get secret/infra/switch-coeur    # doit être refusé pour modou.dba
Pour finir, avec le jeton root : vault token revoke -self
EOF
