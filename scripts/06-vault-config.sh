#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 06 - Configuration du coffre Vault. Sur VAULT-SERVER, coffre ouvert.
# Prérequis : 05 fait, coffre initialisé et ouvert (unseal),
#             07-postgresql-cible.sh déjà fait sur LINUX-SRV02.
# Usage :
#   export VAULT_ADDR=https://vault-server.odc.test:8200
#   export VAULT_TOKEN=<jeton root donné par l'initialisation>
#   ./06-vault-config.sh
# À la fin : vault token revoke -self   (on supprime le jeton root)
#
# Conforme au cahier des charges (matrice 7.4) : secrets rangés par
# chemins (application, base de données, infrastructure, secours) et
# une politique par rôle.
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
: "${VAULT_ADDR:?faire d'abord : export VAULT_ADDR=https://vault-server.$DOMAIN:8200}"
: "${VAULT_TOKEN:?faire d'abord : export VAULT_TOKEN=<jeton root>}"

echo "[1/6] Journal d'audit (chaque accès à un secret est noté)"
vault audit enable file file_path=/var/log/vault/audit.log 2>/dev/null || echo "  déjà actif"

echo "[2/6] Secrets fixes, rangés par chemins (données inventées)"
vault secrets enable -path=secret kv-v2 2>/dev/null || echo "  déjà actif"
vault kv put secret/infra/switch-coeur login=admin-reseau password="$(openssl rand -base64 18)"
vault kv put secret/app/api-paiement   cle_api="$(openssl rand -hex 24)"
vault kv put secret/db/sauvegarde      login=sauvegarde password="$(openssl rand -base64 18)"
echo "  Le mot de passe sudo de breakglass se range à la main, serveur par serveur :"
echo "    vault kv put secret/secours/linux-srv01 password=-    (puis taper le mot de passe)"

echo "[3/6] Certificats SSH de secours (valables 30 minutes)"
vault secrets enable -path=ssh-client-signer ssh 2>/dev/null || echo "  déjà actif"
vault write ssh-client-signer/config/ca generate_signing_key=true 2>/dev/null || echo "  autorité déjà créée"
vault write ssh-client-signer/roles/breakglass - <<'JSON'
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
JSON
vault read -field=public_key ssh-client-signer/config/ca > vault-user-ca.pem
echo "  -> copier vault-user-ca.pem dans /etc/ssh/ sur LINUX-SRV01, LINUX-SRV02 et VAULT-SERVER,"
echo "     puis y relancer 04-durcissement-cible.sh."

echo "[4/6] Comptes PostgreSQL temporaires + changement du mot de passe technique"
vault secrets enable database 2>/dev/null || echo "  déjà actif"
read -rsp "Mot de passe du compte 'vaultadmin' choisi à l'étape 07 : " DBPASS; echo
vault write database/config/odc-postgresql \
  plugin_name=postgresql-database-plugin \
  connection_url="postgresql://{{username}}:{{password}}@$LINUX_SRV02_IP:5432/odc_rh?sslmode=disable" \
  allowed_roles="dba-temp" \
  username="vaultadmin" password="$DBPASS"
unset DBPASS
# Après cette commande, plus personne ne connaît le mot de passe de vaultadmin.
vault write -force database/rotate-root/odc-postgresql

vault write database/roles/dba-temp db_name=odc-postgresql \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO \"{{name}}\"; GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl=30m max_ttl=1h

echo "[5/6] Politiques : une par rôle du cahier"
# pam-admin n'a aucune politique : il gère Teleport, pas le coffre (séparation des tâches).
vault policy write sysadmin - <<'HCL'
# Infrastructure + procédure de secours (usage tracé dans le journal d'audit)
path "secret/data/infra/*"               { capabilities = ["read"] }
path "secret/metadata/infra"             { capabilities = ["list"] }
path "secret/metadata/infra/*"           { capabilities = ["list", "read"] }
path "secret/data/secours/*"             { capabilities = ["read", "create", "update"] }
path "secret/metadata/secours"           { capabilities = ["list"] }
path "secret/metadata/secours/*"         { capabilities = ["list", "read"] }
path "ssh-client-signer/sign/breakglass" { capabilities = ["update"] }
HCL
vault policy write appops - <<'HCL'
# Application : ses secrets uniquement
path "secret/data/app/*"     { capabilities = ["read"] }
path "secret/metadata/app/*" { capabilities = ["list"] }
HCL
vault policy write dbops - <<'HCL'
# Base de données : ses secrets et un compte PostgreSQL temporaire
path "secret/data/db/*"        { capabilities = ["read"] }
path "secret/metadata/db/*"    { capabilities = ["list"] }
path "database/creds/dba-temp" { capabilities = ["read"] }
HCL
vault policy write auditor - <<'HCL'
# Métadonnées seulement : voit quels secrets existent et leurs versions,
# jamais leur valeur
path "secret/metadata/*"   { capabilities = ["list", "read"] }
path "sys/policies/acl"    { capabilities = ["list"] }
path "sys/policies/acl/*"  { capabilities = ["read"] }
HCL
vault policy write admin-coffre - <<'HCL'
# Administration du coffre (comptes, politiques, audit) sans lire les secrets
path "sys/policies/acl/*"    { capabilities = ["create","read","update","delete","list"] }
path "auth/userpass/users/*" { capabilities = ["create","read","update","delete","list"] }
path "sys/audit*"            { capabilities = ["read","list","sudo"] }
path "sys/mounts*"           { capabilities = ["read","list"] }
HCL

echo "[6/6] Comptes personnels (mêmes identités que dans Teleport)"
vault auth enable userpass 2>/dev/null || echo "  déjà actif"
for pair in "admin.sys:sysadmin,admin-coffre" "fatou.app:appops" "modou.db:dbops" "auditrice.sec:auditor"; do
  u="${pair%%:*}"; p="${pair##*:}"
  # 18/12 : chacun peut changer SON mot de passe, et seulement le sien (politique mdp-<compte>)
  echo "path \"auth/userpass/users/$u/password\" { capabilities = [\"update\"] }" | vault policy write "mdp-$u" -
  p="$p,mdp-$u"
  read -rsp "Mot de passe pour $u : " PW; echo
  vault write "auth/userpass/users/$u" password="$PW" token_policies="$p" token_ttl=1h token_max_ttl=8h
done
unset PW

cat <<EOF

Terminé. Petits tests (matrice 7.4) :
  vault login -no-print -method=userpass username=modou.db
  vault read database/creds/dba-temp        # compte PostgreSQL valable 30 minutes
  vault kv get secret/infra/switch-coeur    # doit être REFUSÉ pour modou.db
  vault login -no-print -method=userpass username=auditrice.sec
  vault kv metadata get secret/db/sauvegarde   # autorisé (métadonnées)
  vault kv get secret/db/sauvegarde            # REFUSÉ (valeur)
Pour finir, avec le jeton root : vault token revoke -self
EOF
