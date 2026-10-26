# Resources aktualisieren

Die Resources sind im Repo eingecheckt. Ein Update läuft daher immer über Git, damit jede Änderung nachvollziehbar und rückgängig zu machen ist.

## Ablauf

```bash
# 1. Eigenen Branch anlegen
git checkout -b update/resources-$(date +%Y%m%d)

# 2. Optional: neuere Recipe-Version übernehmen
#    -> in recipe/qbox-stable.yaml den "ref:" des txAdminRecipe-Downloads (erste Task)
#       auf den neuen Commit von https://github.com/Qbox-project/txAdminRecipe setzen

# 3. Alle Resources neu laden (benötigt python3 + python3-yaml + git)
python3 scripts/fetch_resources.py

# 4. Änderungen prüfen
git diff --stat
git diff recipe/resources.lock.json      # welche Versionen haben sich geändert?
git diff --no-index recipe/upstream/server.cfg server-data/server.cfg   # neue Convars upstream?

# 5. Testen (am besten auf einem Testserver mit DB-Kopie), dann committen
git add -A && git commit -m "Resources aktualisiert"
```

## Einzelne Resource von Hand aktualisieren (z. B. ox_lib, ox_inventory)

Wer eine Resource direkt auf dem Server ersetzt (Release-Zip entpacken), **überschreibt die Overrides**: eigene Items, Shops, Oberflächen (Körper-Panel, Glass-&-Motion-Design), Icons. Danach immer:

1. Prüfen, welche überschriebenen Dateien upstream wirklich geändert wurden (alte und neue Version vergleichen). Geänderte Lua-Dateien mit unserem Override **zusammenführen** (3-Wege-Merge: alte Upstream-Version, neue Upstream-Version, `overrides/…`), nicht blind zurückkopieren.
2. `overrides/[ox]/<resource>/` wieder über die Resource kopieren; bei `web/build` den ganzen Ordner ersetzen.
3. Hat sich die Oberflächen-Quelle (`web/src`) upstream geändert: `bash scripts/build_ox_inventory_ui.sh` bzw. `bash scripts/build_ox_lib_ui.sh` neu bauen.
4. Neue Abhängigkeiten im `fxmanifest.lua` prüfen. Beispiel ox_lib 3.41.0: braucht die Resource `require` (`[ox]/require`, cfxlua-require) – fehlt sie, startet ox_lib und damit fast nichts.

Einfacher: Claude fragen – das Zusammenführen geht dann automatisch.

## Was das Script tut – und was nicht

- Ersetzt **nur** die Kategorien, die das Recipe liefert: `[cfx-default]`, `[ox]`, `[qbx]`, `[standalone]`, `[voice]`, `[npwd]`, `[npwd-apps]`.
- `[custom]` und alle anderen eigenen Ordner bleiben unangetastet.
- `server-data/*.cfg` werden **nicht** überschrieben. Neue Upstream-Configs landen in `recipe/upstream/`.
- Danach werden alle Dateien aus `overrides/` wieder drübergelegt (siehe `overrides/README.md`).
- **Achtung:** Hast du Dateien *innerhalb* einer verwalteten Resource geändert, ohne sie in `overrides/` abzulegen (z. B. `[qbx]/qbx_core/config/*.lua`), werden diese Änderungen überschrieben. `git diff` zeigt sie – übernimm sie danach wieder (z. B. mit `git checkout -p`). Besser: Configs, die du anpasst, in `docs/CUSTOMIZING.md` notieren.
- Versionen mit `latest` im Recipe ziehen immer das neueste Release. Die tatsächlich geladene Version steht danach im Lockfile.

## Datenbank-Migrationen

`sql/` enthält nur das **Anfangsschema** (`CREATE TABLE IF NOT EXISTS`). Bringt ein Update Schemaänderungen mit (steht in den Release-Notes der Resource), muss die Migration manuell eingespielt werden – vorher `./scripts/backup-db.sh` ausführen.

## FXServer (Artifact) aktualisieren

```bash
sudo systemctl stop fivem
sudo -u fivem ./scripts/update-fxserver.sh            # "recommended" Build
sudo -u fivem ./scripts/update-fxserver.sh 17000      # fester Build
sudo systemctl start fivem
```

Der vorherige Build bleibt als `fxserver.old-<datum>` erhalten (Rollback: Ordner zurückbenennen).

`sv_enforceGameBuild` in `server.cfg` (aktuell 3258) bestimmt die GTA-DLC-Version für Clients – nur erhöhen, wenn alle Resources/MLOs damit kompatibel sind.
