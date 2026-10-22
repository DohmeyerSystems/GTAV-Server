#!/usr/bin/env bash
# Spielt alle SQL-Dateien aus sql/ (in Reihenfolge) in die Datenbank ein.
#   sudo ./scripts/setup-db.sh --create   -> legt zusätzlich DB + User an (braucht root-Zugriff auf MariaDB)
#   ./scripts/setup-db.sh                 -> nur SQL einspielen
#   ./scripts/setup-db.sh --only <datei>  -> genau eine SQL-Datei einspielen (z. B. eine Reparatur)
#
# Die Dateien nutzen "CREATE TABLE IF NOT EXISTS" – erneutes Ausführen ist
# für neue Tabellen gedacht, ersetzt aber KEINE Migrationen bei Updates
# (siehe docs/UPDATE.md).
source "$(dirname "$0")/lib.sh"
require_db_password
MYSQL="$(mysql_cli)"

if [[ "${1:-}" == "--create" ]]; then
  info "Datenbank '$DB_NAME' und User '$DB_USER' anlegen"
  "$MYSQL" -u root <<SQL
CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
CREATE USER IF NOT EXISTS '$DB_USER'@'127.0.0.1' IDENTIFIED BY '$DB_PASSWORD';
GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'localhost';
GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL
fi

if [[ "${1:-}" == "--only" ]]; then
  [[ -f "${2:-}" ]] || die "Datei nicht gefunden: ${2:-}"
  info "SQL: $2"
  MYSQL_PWD="$DB_PASSWORD" "$MYSQL" -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" < "$2"
  info "Fertig."
  exit 0
fi

shopt -s nullglob
for f in "$REPO_DIR"/sql/[0-9][0-9]_*.sql "$REPO_DIR"/sql/custom/*.sql; do
  info "SQL: ${f#$REPO_DIR/}"
  MYSQL_PWD="$DB_PASSWORD" "$MYSQL" -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" < "$f"
done
info "Datenbank bereit."
