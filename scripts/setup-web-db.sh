#!/usr/bin/env bash
# Richtet den Datenbankzugang für die Website (aurelia-life.de) ein – nur lesend auf die Spieldaten.
#   sudo ./scripts/setup-web-db.sh
#
# Was passiert:
#   1. Lese-Views (sql/web/web_views.sql) in der Spieldatenbank anlegen/aktualisieren
#   2. Eigene Web-Datenbank `aurelia_web` mit Tabelle web_bewerbungen anlegen (sql/web/web_datenbank.sql)
#   3. Nutzer `aurelia_web`@localhost anlegen bzw. Passwort setzen:
#        - SELECT nur auf die Views v_web_* der Spieldatenbank (keine Tabellen!)
#        - SELECT/INSERT/UPDATE auf aurelia_web.* (Bewerbungen)
# Erneut ausführen ist gefahrlos (z. B. nach neuen Views oder um das Passwort zu ändern).
# Das Passwort wird abgefragt (oder WEB_DB_PASSWORD setzen) und NICHT gespeichert – trag es in die .env der Website ein.
source "$(dirname "$0")/lib.sh"
require_db_password
MYSQL="$(mysql_cli)"
WEB_USER="${WEB_DB_USER:-aurelia_web}"
WEB_DB="aurelia_web"

[[ $EUID -eq 0 ]] || die "Bitte mit sudo ausführen (Nutzer und Rechte anlegen braucht root-Zugriff auf MariaDB)."

pw="${WEB_DB_PASSWORD:-}"
if [[ -z "$pw" ]]; then
  read -r -s -p "Neues Passwort für den Datenbank-Nutzer '$WEB_USER': " pw; echo
  read -r -s -p "Passwort wiederholen: " pw2; echo
  [[ "$pw" == "$pw2" ]] || die "Passwörter stimmen nicht überein."
fi
[[ ${#pw} -ge 16 ]] || die "Bitte mindestens 16 Zeichen (z. B. mit: openssl rand -base64 24)."
pw_sql="${pw//\'/\'\'}"

info "1/3 Lese-Views in '$DB_NAME' anlegen"
MYSQL_PWD="$DB_PASSWORD" "$MYSQL" -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" < "$REPO_DIR/sql/web/web_views.sql" \
  || die "Views konnten nicht angelegt werden – lief der Spielserver schon einmal mit ds_firmen, ds_gangs und ds_handy?"

info "2/3 Web-Datenbank '$WEB_DB' anlegen"
"$MYSQL" -u root < "$REPO_DIR/sql/web/web_datenbank.sql"

info "3/3 Nutzer '$WEB_USER' und Rechte"
views="$("$MYSQL" -u root -N -B -e "SELECT TABLE_NAME FROM information_schema.VIEWS WHERE TABLE_SCHEMA = '$DB_NAME' AND TABLE_NAME LIKE 'v\\_web\\_%'")"
[[ -n "$views" ]] || die "Keine Views v_web_* gefunden."
{
  echo "CREATE USER IF NOT EXISTS '$WEB_USER'@'localhost' IDENTIFIED BY '$pw_sql';"
  echo "ALTER USER '$WEB_USER'@'localhost' IDENTIFIED BY '$pw_sql';"
  echo "REVOKE ALL PRIVILEGES, GRANT OPTION FROM '$WEB_USER'@'localhost';"
  while read -r v; do echo "GRANT SELECT ON \`$DB_NAME\`.\`$v\` TO '$WEB_USER'@'localhost';"; done <<<"$views"
  echo "GRANT SELECT, INSERT, UPDATE ON \`$WEB_DB\`.* TO '$WEB_USER'@'localhost';"
  echo "FLUSH PRIVILEGES;"
} | "$MYSQL" -u root

info "Fertig. Rechte von '$WEB_USER':"
"$MYSQL" -u root -N -B -e "SHOW GRANTS FOR '$WEB_USER'@'localhost'" | sed -E "s/IDENTIFIED BY PASSWORD '[^']*'/IDENTIFIED BY PASSWORD '***'/; s/^/  /"
echo
info "Für die .env der Website (Passwort selbst eintragen):"
echo "  DB_HOST=127.0.0.1"
echo "  DB_PORT=$DB_PORT"
echo "  DB_USER=$WEB_USER"
echo "  DB_PASSWORD=<dein eben gesetztes Passwort>"
echo "  DB_NAME=$DB_NAME          # Spieldaten (nur Views v_web_*)"
echo "  DB_WEB_NAME=$WEB_DB       # Bewerbungen"
