#!/usr/bin/env bash
# Erstellt ein komprimiertes Datenbank-Backup und löscht alte Backups.
#   ./scripts/backup-db.sh
# Als Cronjob (täglich 04:30):
#   30 4 * * * /opt/fivem/GTAV-Server/scripts/backup-db.sh >/dev/null 2>&1
source "$(dirname "$0")/lib.sh"
require_db_password

DUMP="mysqldump"
command -v mariadb-dump >/dev/null 2>&1 && DUMP="mariadb-dump"

mkdir -p "$BACKUP_DIR"
FILE="$BACKUP_DIR/${DB_NAME}-$(date +%Y%m%d-%H%M%S).sql.gz"
MYSQL_PWD="$DB_PASSWORD" "$DUMP" -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" \
  --single-transaction --routines --triggers "$DB_NAME" | gzip -9 > "$FILE"
info "Backup: $FILE ($(du -h "$FILE" | cut -f1))"

find "$BACKUP_DIR" -name "${DB_NAME}-*.sql.gz" -mtime +"$BACKUP_KEEP_DAYS" -delete
