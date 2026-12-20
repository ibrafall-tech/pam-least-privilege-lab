#!/usr/bin/env bash
# ---------------------------------------------------------------------
# 08 - Contrôle de l'état de la machine (ne modifie rien). Sur chaque VM.
# Usage : sudo ./08-verification.sh > preuve-$(hostname)-$(date +%F).txt
# Le fichier obtenu sert de preuve pour les livrables Tests et Sécurité.
# ---------------------------------------------------------------------
ok(){ echo "  [OK]    $*"; }; ko(){ echo "  [ECHEC] $*"; }
echo "=== $(hostname -f) - $(date '+%F %T') ==="

echo "-- Services"
for s in teleport vault auditd chrony ssh postgresql nginx; do
  systemctl cat "$s.service" &>/dev/null || continue
  systemctl is-active --quiet "$s" && ok "$s tourne" || ko "$s arrêté"
done

echo "-- Réglages SSH réellement appliqués"
sshd -T 2>/dev/null | grep -Ei '^(permitrootlogin|passwordauthentication|allowgroups|maxauthtries|x11forwarding|allowtcpforwarding|trustedusercakeys) ' | sed 's/^/  /'
sshd -T 2>/dev/null | grep -qi '^permitrootlogin no' && ok "root interdit en SSH" || ko "root autorisé en SSH"
sshd -T 2>/dev/null | grep -qi '^passwordauthentication no' && ok "mots de passe SSH refusés" || ko "mots de passe SSH acceptés"

echo "-- Comptes avec les droits root (UID 0) : seul root doit apparaître"
awk -F: '$3==0{print "  "$1}' /etc/passwd

echo "-- État des mots de passe des comptes (L = verrouillé, P = actif)"
for u in $(awk -F: '$3>=1000 && $1!="nobody"{print $1}' /etc/passwd); do
  echo "  $u : $(passwd -S "$u" | awk '{print $2}')"
done

echo "-- Droits sudo accordés"
grep -rhv '^\s*#' /etc/sudoers.d/ 2>/dev/null | grep -v '^\s*$' | sed 's/^/  /'
grep -rEq 'NOPASSWD:\s*ALL\s*$' /etc/sudoers /etc/sudoers.d/ 2>/dev/null && ko "règle « tout sans mot de passe » présente" || ok "aucune règle « tout sans mot de passe »"

echo "-- Règles de journalisation auditd"
auditctl -l | sed 's/^/  /'

echo "-- Pare-feu"
ufw status | sed 's/^/  /'

echo "-- Ports ouverts"
ss -tlnp | awk 'NR>1{print "  "$4" "$6}'
