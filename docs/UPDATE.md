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
