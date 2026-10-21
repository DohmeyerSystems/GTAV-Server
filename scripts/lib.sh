#!/usr/bin/env bash
# Gemeinsame Helfer für alle Scripts. Wird per "source" geladen.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DATA="$REPO_DIR/server-data"

if [[ -f "$REPO_DIR/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$REPO_DIR/.env"
  set +a
fi

FIVEM_DIR="${FIVEM_DIR:-/opt/fivem}"
FXSERVER_DIR="${FXSERVER_DIR:-$FIVEM_DIR/fxserver}"
TXDATA_DIR="${TXDATA_DIR:-$FIVEM_DIR/txData}"
FX_BUILD="${FX_BUILD:-recommended}"
DB_HOST="${DB_HOST:-127.0.0.1}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-qbox}"
DB_USER="${DB_USER:-fivem}"
DB_PASSWORD="${DB_PASSWORD:-}"
BACKUP_DIR="${BACKUP_DIR:-$FIVEM_DIR/backups}"
BACKUP_KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"

info() { printf '\e[1;34m[info]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m[warn]\e[0m %s\n' "$*" >&2; }
die()  { printf '\e[1;31m[fehler]\e[0m %s\n' "$*" >&2; exit 1; }

require_db_password() {
  [[ -n "$DB_PASSWORD" && "$DB_PASSWORD" != "CHANGE_ME" ]] \
    || die "DB_PASSWORD ist nicht gesetzt. Erst: cp .env.example .env && .env anpassen"
}

mysql_cli() {
  if command -v mariadb >/dev/null 2>&1; then echo mariadb; else echo mysql; fi
}
