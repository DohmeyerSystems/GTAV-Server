#!/usr/bin/env bash
# MariaDB für den Spielserver einstellen (schnellere Schreibvorgänge, größerer Cache).
#   sudo ./scripts/tune-db.sh            -> Einstellungen schreiben und MariaDB neu starten
#   sudo ./scripts/tune-db.sh --zeigen   -> nur anzeigen, was gesetzt würde
#
# innodb_flush_log_at_trx_commit = 2: schreibt das Log einmal pro Sekunde statt nach jeder Änderung.
#   Bei einem normalen Neustart geht nichts verloren, nur bei einem harten Stromausfall evtl. die letzte Sekunde.
# innodb_buffer_pool_size: Cache für Tabellen und Indizes, ca. 25 % des RAM (mind. 256 MB, max. 4 GB).
source "$(dirname "$0")/lib.sh"

ram_mb="$(awk '/MemTotal/ { print int($2 / 1024) }' /proc/meminfo)"
pool_mb=$(( ram_mb / 4 ))
(( pool_mb < 256 )) && pool_mb=256
(( pool_mb > 4096 )) && pool_mb=4096

ziel=/etc/mysql/mariadb.conf.d/90-fivem.cnf
inhalt="# Von GTAV-Server/scripts/tune-db.sh geschrieben (RAM: ${ram_mb} MB)
[mysqld]
innodb_flush_log_at_trx_commit = 2
innodb_buffer_pool_size = ${pool_mb}M
innodb_log_file_size = 256M
"

info "RAM: ${ram_mb} MB -> innodb_buffer_pool_size = ${pool_mb}M"
if [[ "${1:-}" == "--zeigen" ]]; then
  echo "$inhalt"
  exit 0
fi

[[ $EUID -eq 0 ]] || die "Bitte mit sudo ausführen."
[[ -d /etc/mysql/mariadb.conf.d ]] || die "/etc/mysql/mariadb.conf.d fehlt – ist MariaDB installiert?"
echo "$inhalt" > "$ziel"
info "Geschrieben: $ziel"
systemctl restart mariadb
info "MariaDB neu gestartet. Aktuelle Werte:"
mariadb -e "SHOW VARIABLES WHERE Variable_name IN ('innodb_flush_log_at_trx_commit','innodb_buffer_pool_size','innodb_log_file_size');"
warn "Der FiveM-Server verliert beim Neustart von MariaDB kurz die Verbindung – am besten danach auch den Server neu starten."
