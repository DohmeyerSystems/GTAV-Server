#!/usr/bin/env bash
# Lädt das FXServer-Linux-Artifact (enthält txAdmin) nach $FXSERVER_DIR.
#   ./scripts/update-fxserver.sh              -> Build aus .env (FX_BUILD)
#   ./scripts/update-fxserver.sh 17000        -> fester Build
#   FX_URL=https://... ./scripts/update-fxserver.sh  -> direkte fx.tar.xz-URL
source "$(dirname "$0")/lib.sh"

BUILD="${1:-$FX_BUILD}"
API="https://changelogs-live.fivem.net/api/changelog/versions/linux/server"
ARTIFACTS="https://runtime.fivem.net/artifacts/fivem/build_proot_linux/master"

if [[ -z "${FX_URL:-}" ]]; then
  case "$BUILD" in
    recommended|latest|optional)
      FX_URL="$(curl -fsSL "$API" | jq -r ".${BUILD}_download")" \
        || die "Build-Info nicht abrufbar. Manuell: FX_URL=<link zu fx.tar.xz> $0  (Liste: $ARTIFACTS/)"
      ;;
    *)
      # Ordnernamen haben das Format <build>-<commit-hash>; daher aus der Liste suchen
      DIR="$(curl -fsSL "$ARTIFACTS/" | grep -oE "${BUILD}-[0-9a-f]{40}" | head -n1)" \
        || die "Build $BUILD nicht gefunden: $ARTIFACTS/"
      FX_URL="$ARTIFACTS/$DIR/fx.tar.xz"
      ;;
  esac
fi
[[ "$FX_URL" == http* ]] || die "Ungültige Download-URL: $FX_URL"

info "Lade FXServer: $FX_URL"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fL --retry 4 -o "$TMP/fx.tar.xz" "$FX_URL"

if [[ -d "$FXSERVER_DIR" ]]; then
  mv "$FXSERVER_DIR" "$FXSERVER_DIR.old-$(date +%Y%m%d-%H%M%S)"
  info "Alter Build gesichert unter $FXSERVER_DIR.old-*"
fi
mkdir -p "$FXSERVER_DIR"
tar -xJf "$TMP/fx.tar.xz" -C "$FXSERVER_DIR"
echo "$FX_URL" > "$FXSERVER_DIR/.build-url"
id fivem >/dev/null 2>&1 && chown -R fivem:fivem "$FXSERVER_DIR" || true
info "FXServer installiert in $FXSERVER_DIR"
