#!/usr/bin/env bash
# Erstinstallation auf einem frischen Ubuntu 22.04/24.04 bzw. Debian 12 Server.
#   sudo ./scripts/install-linux.sh
#
# Macht:
#   1. Pakete installieren (MariaDB, xz, git, python3-yaml, ...)
#   2. Systembenutzer "fivem" anlegen
#   3. FXServer (inkl. txAdmin) herunterladen  -> scripts/update-fxserver.sh
#   4. Datenbank + DB-User anlegen und SQL einspielen -> scripts/setup-db.sh
#   5. secrets.cfg aus Vorlage erzeugen (falls nicht vorhanden)
#   6. systemd-Service installieren (nicht automatisch gestartet)
source "$(dirname "$0")/lib.sh"

[[ $EUID -eq 0 ]] || die "Bitte mit sudo ausführen."
[[ -f "$REPO_DIR/.env" ]] || die "Keine .env gefunden. Erst: cp .env.example .env && .env anpassen"
require_db_password

info "Pakete installieren"
apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  mariadb-server git curl xz-utils tar jq python3 python3-yaml ufw

systemctl enable --now mariadb

info "Systembenutzer 'fivem' anlegen"
id fivem >/dev/null 2>&1 || useradd --system --create-home --home-dir "$FIVEM_DIR" --shell /bin/bash fivem
mkdir -p "$FIVEM_DIR" "$TXDATA_DIR" "$BACKUP_DIR"

"$REPO_DIR/scripts/update-fxserver.sh"
"$REPO_DIR/scripts/setup-db.sh" --create

if [[ ! -f "$SERVER_DATA/secrets.cfg" ]]; then
  info "secrets.cfg aus Vorlage erzeugen"
  sed -e "s#mysql://fivem:CHANGE_ME@127.0.0.1:3306/qbox#mysql://${DB_USER}:${DB_PASSWORD}@${DB_HOST}:${DB_PORT}/${DB_NAME}#" \
    "$SERVER_DATA/secrets.cfg.example" > "$SERVER_DATA/secrets.cfg"
  chmod 600 "$SERVER_DATA/secrets.cfg"
  warn "Lizenzkey + Admins in $SERVER_DATA/secrets.cfg eintragen!"
fi

chown -R fivem:fivem "$FIVEM_DIR" "$SERVER_DATA"

info "systemd-Service installieren"
sed -e "s#@REPO_DIR@#$REPO_DIR#g" -e "s#@FIVEM_DIR@#$FIVEM_DIR#g" \
  "$REPO_DIR/systemd/fivem.service" > /etc/systemd/system/fivem.service
systemctl daemon-reload
systemctl enable fivem

info "Firewall-Ports freigeben (30120 tcp/udp = Spiel, 40120 tcp = txAdmin)"
ufw allow OpenSSH >/dev/null
ufw allow 30120/tcp >/dev/null
ufw allow 30120/udp >/dev/null
ufw allow 40120/tcp >/dev/null
warn "ufw ist konfiguriert, aber nicht aktiviert. Aktivieren mit: sudo ufw enable"

info "Fertig. Nächste Schritte:"
echo "  1. $SERVER_DATA/secrets.cfg ausfüllen (sv_licenseKey, Admins)"
echo "  2. sudo systemctl start fivem"
echo "  3. txAdmin öffnen: http://<server-ip>:40120  (PIN: journalctl -u fivem -n 50)"
echo "     -> Setup: 'Existing Server Data' -> $SERVER_DATA  /  CFG: server.cfg"
