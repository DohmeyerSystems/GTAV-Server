#!/usr/bin/env bash
# Baut die ox_lib-Oberfläche (Benachrichtigungen, [E]-Hinweise, Fortschritt, Menüs, Dialoge) im Design System „GTAV Server UI“ neu.
# Nach jedem ox_lib-Update ausführen (braucht git, node und npm):
#   bash scripts/build_ox_lib_ui.sh
# Lässt sich der Patch nicht anwenden, hat sich die Upstream-Oberfläche geändert –
# dann scripts/ox_lib_design/design.patch von Hand anpassen.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(grep -oP "^version '\K[^']+" "server-data/resources/[ox]/ox_lib/fxmanifest.lua")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git clone -q --depth 1 --branch "v$VERSION" https://github.com/overextended/ox_lib "$TMP/src"
git -C "$TMP/src" apply "$PWD/scripts/ox_lib_design/design.patch"
(cd "$TMP/src/web" && npm install --silent --no-audit --no-fund && npx vite build)
for target in "overrides/[ox]/ox_lib/web/build" "server-data/resources/[ox]/ox_lib/web/build"; do
    rm -rf "$target"
    mkdir -p "$(dirname "$target")"
    cp -r "$TMP/src/web/build" "$target"
done
echo "ox_lib $VERSION: Oberfläche im Design System „GTAV Server UI“ gebaut."
