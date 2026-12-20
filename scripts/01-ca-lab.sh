#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 01 - Notre propre autorité de certification. Sur PAM-SERVER.
# Usage : sudo ./01-ca-lab.sh
#
# Pourquoi : le labo n'a pas de vrai nom de domaine public, donc pas de
# certificat Let's Encrypt possible. On crée notre propre autorité,
# ce qui évite l'option "--insecure" (mauvaise pratique).
#
# Résultat dans /root/odc-ca : ca.crt, pam-server.crt/key, vault-server.crt/key
# ---------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"
source ./config.env
[ "$(id -u)" -eq 0 ] || { echo "Lancer avec sudo"; exit 1; }

CA_DIR=/root/odc-ca
install -d -m 700 "$CA_DIR"
cd "$CA_DIR"

if [ ! -f ca.key ]; then
  echo "Création de l'autorité racine du labo"
  openssl genrsa -out ca.key 4096
  chmod 600 ca.key
  openssl req -x509 -new -key ca.key -sha256 -days 365 \
    -subj "/C=SN/O=ODC DIGITAL/CN=ODC DIGITAL Lab Root CA" -out ca.crt
fi

creer_certificat() {
  local nom="$1" ip="$2" EXTRA_SAN="${3:-}"
  echo "Certificat pour $nom.$DOMAIN ($ip)"
  openssl genrsa -out "$nom.key" 2048
  chmod 600 "$nom.key"
  openssl req -new -key "$nom.key" -subj "/O=ODC DIGITAL/CN=$nom.$DOMAIN" -out "$nom.csr"
  cat > "$nom.ext" <<EOF
basicConstraints=CA:FALSE
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:$nom.$DOMAIN,DNS:$nom,${EXTRA_SAN}IP:$ip,IP:127.0.0.1
EOF
  openssl x509 -req -in "$nom.csr" -CA ca.crt -CAkey ca.key -CAcreateserial \
    -days 180 -sha256 -extfile "$nom.ext" -out "$nom.crt"
}

# PAM-SERVER répond aussi au nom du cluster (pam.odc.test) et à ses sous-domaines
creer_certificat pam-server   "$PAM_SERVER_IP" "DNS:$PAM_PUBLIC_NAME,DNS:*.$PAM_PUBLIC_NAME,"
creer_certificat vault-server "$VAULT_SERVER_IP"

# PAM-SERVER fait confiance à notre autorité
cp ca.crt /usr/local/share/ca-certificates/odc-lab-ca.crt
update-ca-certificates

# Copies faciles à récupérer avec scp, au nom de l'utilisateur courant
U="${SUDO_USER:-root}"
cp ca.crt /tmp/ca.crt && chmod 644 /tmp/ca.crt
install -d -m 700 -o "$U" /tmp/pour-vault
install -m 644 -o "$U" ca.crt vault-server.crt /tmp/pour-vault/
install -m 600 -o "$U" vault-server.key /tmp/pour-vault/

cat <<EOF

Terminé. Fichiers dans $CA_DIR
À copier ensuite :
  - /tmp/ca.crt        -> dossier scripts de LINUX-SRV01, LINUX-SRV02 et de nos PC
  - /tmp/pour-vault/*  -> dossier scripts de VAULT-SERVER
                          puis effacer : rm -r /tmp/pour-vault
Ne jamais copier ca.key ailleurs que sur PAM-SERVER.
EOF
