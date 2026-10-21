# Server anpassen

## Eigene Resource hinzufügen

1. Ordner nach `server-data/resources/[custom]/<name>` kopieren (ohne `.git`-Ordner).
2. Benötigt sie SQL? Datei nach `sql/custom/<name>.sql` legen und `./scripts/setup-db.sh` ausführen.
3. Items für ox_inventory? In `server-data/resources/[ox]/ox_inventory/data/items.lua` ergänzen
   (Hinweis aus docs/UPDATE.md zu überschriebenen Dateien beachten).
4. Im txAdmin „Restart Server“ oder in der Live-Konsole `refresh` + `ensure <name>`.
5. Committen.

Startreihenfolge: `[custom]` startet nach `[ox]`, `[qbx]`, `[standalone]`, `[voice]`. Braucht eine Resource eine bestimmte Reihenfolge, statt `ensure [custom]` einzelne `ensure`-Zeilen in `server.cfg` verwenden.

## QBCore-/ESX-Scripts auf Qbox

- **QBCore-Scripts** laufen meist direkt, da `qbx_core` eine qb-core-Bridge mitbringt (`setr qbx:enableBridge "true"`). Bei Problemen zuerst nach einer Qbox-Version des Scripts suchen. Scripts, die `qb-inventory`, `qb-target` oder `qb-menu` hart voraussetzen, brauchen Anpassung auf `ox_inventory` / `ox_target` / `ox_lib`.
- **ESX-Scripts** laufen **nicht** ohne Anpassung. Viele Scripts haben jedoch Framework-Auswahl in der Config (`Config.Framework = 'qbx'` oder `'qb'`).
- Mehrere Frameworks gleichzeitig auf einem Server sind nicht vorgesehen (getrennte Spieler-/Job-/Item-Datenbanken).

## Polizei- und Rettungsdienst-Jobs nachrüsten

Im „Stable“-Recipe nicht enthalten. Quellen (im vollständigen Qbox-Recipe verwendet):

- `https://github.com/Qbox-project/qbx_police`
- `https://github.com/Qbox-project/qbx_ambulancejob` + `https://github.com/Qbox-project/qbx_medical`
- `https://github.com/Qbox-project/qbx_vehiclekeys`

Am saubersten als zusätzliche Tasks in `recipe/qbox-stable.yaml` (Format wie die vorhandenen `download_github`-Einträge, Ziel z. B. `./resources/[qbx]/qbx_police`) und dann `python3 scripts/fetch_resources.py`. So stehen sie auch im Lockfile.

## Häufige Einstellungen

| Was | Wo |
|---|---|
| Max. Spieler | `server-data/server.cfg` → `sv_maxclients` |
| Servername, Beschreibung, Tags, Banner | <https://portal.cfx.re> (nicht mehr in `server.cfg`) |
| Discord-Link | `server.cfg` → `qbx:discordLink` |
| Inventar-Slots/-Gewicht | `server-data/ox.cfg` → `inventory:slots`, `inventory:weight` |
| Voice-Tasten/-Lautstärke | `server-data/voice.cfg` |
| Admin-Rechte | `server-data/secrets.cfg` (`add_principal`) + `server-data/permissions.cfg` |
| Jobs, Gangs, Startgeld | `server-data/resources/[qbx]/qbx_core/shared/*.lua`, `config/*.lua` |
| Loadscreen-Logo | `server-data/myLogo.png` → wird beim Fetch nach `loadscreen/html/assets/logo.png` kopiert |
