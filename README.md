# Aurelia-Life – FiveM Qbox Roleplay-Server

Website: [aurelia-life.de](https://aurelia-life.de) · Discord: [dsc.gg/aurelia-life](https://dsc.gg/aurelia-life) · Servername, Website und Discord stehen zentral in `server-data/server.cfg` (`setr ds:servername`, `ds:website`, `ds:discord`). Datenbankzugang der Website: `docs/WEBSITE.md`.

Komplettes, versioniertes Setup eines FiveM-Servers auf Basis von **[Qbox](https://docs.qbox.re)** (Nachfolger/Fork von QBCore, mit ox_lib / ox_inventory / ox_target).

Alles, was den Server ausmacht, liegt in diesem Repo:

| Was | Wo |
|---|---|
| Server-Konfiguration (`server.cfg`, `ox.cfg`, `voice.cfg`, …) | `server-data/` |
| Alle Resources (Qbox, ox, Standalone, Voice, Handy) – **eingecheckt** | `server-data/resources/` |
| **Eigenentwicklungen (`ds_*`)** | `server-data/resources/[ds]/` – siehe [README](server-data/resources/%5Bds%5D/README.md) |
| Resources von Dritten | `server-data/resources/[custom]/` |
| Eigene Änderungen an Upstream-Dateien | `overrides/` (überleben Updates) |
| Datenbank-Schema (Ausführungsreihenfolge) | `sql/` |
| Quelle der Resource-Liste (txAdmin-Recipe „Qbox Stable“) | `recipe/qbox-stable.yaml` |
| Exakte Versionen jeder Resource | `recipe/resources.lock.json` |
| Install-/Update-/Backup-Scripts (Linux) | `scripts/` |
| systemd-Service | `systemd/fivem.service` |

**Nicht** im Repo (per `.gitignore`): `server-data/secrets.cfg` (Lizenzkey, DB-Passwort, Admins), `.env`, FXServer-Binaries, txAdmin-Daten, Cache, DB-Backups.

---

## Voraussetzungen

- Linux-Server mit **Ubuntu 22.04/24.04 oder Debian 12**, root/sudo
- Richtwert: 4 vCPU, 8 GB RAM, 40 GB SSD für ~48 Spieler
- **Lizenzkey** von <https://portal.cfx.re> (Server → Registration Keys)
- Ports: `30120/tcp+udp` (Spiel), `40120/tcp` (txAdmin-Webpanel)

## Installation (frischer Server)

```bash
# 1. Repo klonen
sudo mkdir -p /opt/fivem && cd /opt/fivem
sudo git clone https://github.com/dohmeyersystems/gtav-server.git GTAV-Server
cd GTAV-Server

# 2. Umgebungsvariablen anlegen (DB-Passwort setzen!)
sudo cp .env.example .env
sudo nano .env

# 3. Alles installieren: MariaDB, FXServer+txAdmin, Datenbank, systemd-Service
sudo ./scripts/install-linux.sh

# 4. Lizenzkey + Admin eintragen
sudo nano server-data/secrets.cfg

# 5. Starten
sudo systemctl start fivem
journalctl -u fivem -f        # txAdmin-PIN steht im Log
```

Dann im Browser `http://<server-ip>:40120` öffnen:

1. Mit dem PIN aus dem Log anmelden und cfx.re-Account verknüpfen.
2. Deployment-Typ **„Existing Server Data“** wählen.
3. Server Data Folder: `/opt/fivem/GTAV-Server/server-data`, CFG: `server.cfg`.
4. **Kein** Recipe ausführen – die Resources liegen schon im Repo.

Ohne txAdmin (zum Debuggen): `./scripts/start.sh --direct`

## Täglicher Betrieb

| Aufgabe | Befehl |
|---|---|
| Server starten/stoppen | `sudo systemctl start\|stop\|restart fivem` (oder im txAdmin) |
| Logs | `journalctl -u fivem -f` |
| DB-Backup | `./scripts/backup-db.sh` (Cron-Beispiel im Script) |
| MariaDB für den Spielserver einstellen (schneller speichern) | `sudo ./scripts/tune-db.sh` (nur ansehen: `--zeigen`) |
| Änderungen vom Server hochladen + neue holen | `sudo ./scripts/sync.sh "Was ich geändert habe"` (nur holen: `--nur-holen`) |
| FXServer aktualisieren | `sudo -u fivem ./scripts/update-fxserver.sh` |
| Resources aktualisieren | siehe [docs/UPDATE.md](docs/UPDATE.md) |
| Eigene Scripts hinzufügen | siehe [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) |

## Enthaltene Resources (Stand siehe `recipe/resources.lock.json`)

- **Framework:** qbx_core (inkl. qb-core-Bridge), oxmysql, ox_lib, ox_target, ox_inventory, ox_doorlock, ox_fuel
- **Qbox:** qbx_adminmenu, qbx_hud, qbx_spawn, qbx_garages, qbx_vehicles, qbx_customs, qbx_management, qbx_radio, qbx_density, qbx_smallresources, qbx_diving, qbx_divegear, qbx_binoculars, qbx_truckrobbery
- **Standalone:** illenium-appearance, Renewed-Banking, Renewed-Weathersync, xt-prison, vehiclehandler, scully_emotemenu, bob74_ipl, loadscreen, mana_audio, screencapture, MugShotBase64, safecracker, mhacking, ultra-voltlab
- **Voice:** pma-voice
- **Handy:** npwd + qbx_npwd + npwd_qbx_mail
- **Basis:** cfx-server-data (mapmanager, spawnmanager, …)

> Hinweis: Das „Stable“-Recipe enthält bewusst **keine** Polizei-/Rettungsdienst-Jobs (qbx_police, qbx_ambulancejob/qbx_medical sind dort nicht als stabile Releases enthalten). Wie man sie ergänzt: [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md).

## Abweichungen vom Upstream-Recipe

- Sprache: `qb_locale`, `ox:locale`, `illenium-appearance:locale` = **de**
- Geheimnisse aus `server.cfg` nach `secrets.cfg` ausgelagert
- `sv_maxclients 48`, Endpoints `0.0.0.0:30120`
- Zusätzliche Kategorien `[ds]` (Eigenentwicklungen) und `[custom]` (Dritte)
- Charakterauswahl aus qbx_core deaktiviert (`useExternalCharacters`) → `ds_multichar` + `ds_einreise`
- Neue Charaktere: keine Tier-/NPC-Modelle (illenium-appearance)
- Unveränderte Upstream-Configs zum Vergleich: `recipe/upstream/`
