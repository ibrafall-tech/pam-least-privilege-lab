#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 07 - Base de données à protéger (données inventées). Sur LINUX-SRV02.
# Usage : sudo ./07-postgresql-cible.sh
# Crée la base odc_rh et le compte technique 'vaultadmin' dont Vault se sert
# pour créer et supprimer les comptes temporaires.
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }

echo "[1/4] Installation de PostgreSQL"
apt-get install -y -q postgresql
PGV=$(ls /etc/postgresql | sort -V | tail -1)
CONF=/etc/postgresql/$PGV/main

echo "[2/4] Écoute sur le réseau du labo et règles d'accès"
sed -i "s/^#\?listen_addresses.*/listen_addresses = 'localhost,$LINUX_SRV02_IP'/" "$CONF/postgresql.conf"
sed -i '/# ODC-LAB/,/# FIN ODC-LAB/d' "$CONF/pg_hba.conf"
cat >> "$CONF/pg_hba.conf" <<EOF
# ODC-LAB
# Vault : gestion des comptes temporaires
host  odc_rh  vaultadmin  $VAULT_SERVER_IP/32  scram-sha-256
# Comptes temporaires créés par Vault (depuis le serveur lui-même ou l'appli web)
host  odc_rh  all         127.0.0.1/32         scram-sha-256
host  odc_rh  all         $LINUX_SRV01_IP/32   scram-sha-256
# FIN ODC-LAB
EOF
systemctl restart postgresql

echo "[3/4] Base fictive et compte technique de Vault"
read -rsp "Mot de passe provisoire pour 'vaultadmin' (Vault le changera ensuite) : " PW; echo
sudo -u postgres psql -v ON_ERROR_STOP=1 -q <<EOF
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'vaultadmin') THEN
    CREATE ROLE vaultadmin WITH LOGIN CREATEROLE PASSWORD '$PW';
  ELSE
    ALTER ROLE vaultadmin WITH LOGIN CREATEROLE PASSWORD '$PW';
  END IF;
END \$\$;
SELECT 'CREATE DATABASE odc_rh OWNER vaultadmin'
  WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'odc_rh')\gexec
EOF
unset PW
sudo -u postgres psql -v ON_ERROR_STOP=1 -q -d odc_rh <<'EOF'
CREATE TABLE IF NOT EXISTS employes (
  id SERIAL PRIMARY KEY, nom VARCHAR(50), service VARCHAR(30), salaire INT);
INSERT INTO employes (nom, service, salaire)
  SELECT 'Employe Fictif A','Finance',900000 WHERE NOT EXISTS (SELECT FROM employes);
INSERT INTO employes (nom, service, salaire)
  SELECT 'Employe Fictif B','RH',750000 WHERE (SELECT count(*) FROM employes) < 2;
ALTER TABLE employes OWNER TO vaultadmin;
ALTER SCHEMA public OWNER TO vaultadmin;
EOF

echo "[4/4] Pare-feu : seuls VAULT-SERVER et LINUX-SRV01 joignent la base"
ufw allow from "$VAULT_SERVER_IP" to any port 5432 proto tcp
ufw allow from "$LINUX_SRV01_IP"  to any port 5432 proto tcp

echo "Terminé (PostgreSQL $PGV). Lancer maintenant 06-vault-config.sh sur VAULT-SERVER."
