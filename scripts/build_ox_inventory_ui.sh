#!/usr/bin/env bash
# Baut die ox_inventory-Oberfläche mit dem Körper-Panel (ds_koerper) und dem Rucksack-Rechtsklick (ds_rucksack) neu.
# Nach jedem ox_inventory-Update ausführen (braucht git, node und pnpm):
#   bash scripts/build_ox_inventory_ui.sh
# Lässt sich der Patch nicht anwenden, hat sich die Upstream-Oberfläche geändert –
# dann scripts/ox_inventory_koerper/koerper-panel.patch von Hand anpassen.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(grep -oP "^version '\K[^']+" "server-data/resources/[ox]/ox_inventory/fxmanifest.lua")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git clone -q --depth 1 --branch "v$VERSION" https://github.com/overextended/ox_inventory "$TMP/src"
git -C "$TMP/src" apply "$PWD/scripts/ox_inventory_koerper/koerper-panel.patch" # Körper-Panel + Design System „GTAV Server UI“
(cd "$TMP/src/web" && pnpm install --silent && pnpm build)
for target in "overrides/[ox]/ox_inventory/web/build" "server-data/resources/[ox]/ox_inventory/web/build"; do
    lizenz=$(cat "$target/LICENSE" 2>/dev/null || true)
    rm -rf "$target"
    cp -r "$TMP/src/web/build" "$target"
    [ -n "$lizenz" ] && [ ! -f "$target/LICENSE" ] && printf '%s\n' "$lizenz" > "$target/LICENSE"
done
echo "ox_inventory $VERSION: Oberfläche mit Körper-Panel gebaut."
