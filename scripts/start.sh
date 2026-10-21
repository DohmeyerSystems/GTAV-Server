#!/usr/bin/env bash
# Startet den Server.
#   ./scripts/start.sh          -> mit txAdmin (Web-Panel auf Port 40120, empfohlen)
#   ./scripts/start.sh --direct -> ohne txAdmin, direkt mit server.cfg (Debug)
source "$(dirname "$0")/lib.sh"

[[ -x "$FXSERVER_DIR/run.sh" ]] || die "FXServer fehlt. Erst: ./scripts/update-fxserver.sh"
[[ -f "$SERVER_DATA/secrets.cfg" ]] || die "server-data/secrets.cfg fehlt (Vorlage: secrets.cfg.example)"

if [[ "${1:-}" == "--direct" ]]; then
  cd "$SERVER_DATA"
  exec "$FXSERVER_DIR/run.sh" +exec server.cfg
fi

exec "$FXSERVER_DIR/run.sh" +set txDataPath "$TXDATA_DIR"
