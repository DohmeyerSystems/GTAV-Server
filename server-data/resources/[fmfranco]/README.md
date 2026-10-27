# [fmfranco]

Gekaufte Resources von **FM Franco** mit gültiger Lizenz im Cfx.re-Keymaster (an den Lizenzschlüssel dieses Servers gebunden).

- Gestartet per `ensure [fmfranco]` in `server.cfg` (nach `[ds]` und `[custom]`).
- **Ins Repo** (privat!) kommen nur `fxmanifest.lua`, offene Lua-Dateien, Configs und Readmes. **Spieldateien und `.fxap`** bleiben nur auf dem Server (`.gitignore`) – das Original-Download-Archiv aus dem Keymaster separat aufbewahren.
- **Escrow:** Verschlüsselte Dateien (in `fxmanifest.lua` unter `escrow_ignore` *nicht* aufgeführt) sind nicht lesbar und werden nicht bearbeitet. Anpassungen nur über die offenen Dateien (meist `config.lua`, Bridge-/Framework-Dateien, Sprachdateien).
- Das Repo darf **nicht öffentlich** werden – die Lizenz erlaubt keine Weitergabe.

## Enthaltene Resources (FM Maps Subscription)

Gestartet wird **einzeln** nach der Anleitung des Herstellers (`server-data/resources/cfx-fm-map-data-sub/readme.md`), nicht per `ensure [fmfranco]` – siehe Block „FM MAPS“ in `server.cfg`.

- **`cfx-fm-map-data-sub`** liegt absichtlich **direkt in `resources/`** (lädt Dateien über den festen Pfad) und startet zuerst. Nach dem Start meldet die Server-Konsole „[FM Maps] All good!“ – sonst steht dort, was fehlt.
- **Rathaus:** Version **Little Seoul** (`cfx-fm-city-hall-*-ls-sub`). Gewerbeamt und Arbeitsamt dorthin verlegen: `/firmenadmin` → „Gewerbeamt hier hinstellen“, `/arbeitsamtsetzen`.
- **PDM:** Version `ph` am Original-Autohaus. Dafür lädt `bob74_ipl` das GTA-eigene PDM (Simeon) nicht mehr (siehe `overrides/README.md`). Die vier drehenden Ausstellungsfahrzeuge stehen in `cfx-fm-pdm-interior-ph-v1-sub/config.lua` (offen).
- **24/7:** nur `supermarkets-interior-v2` (v1 liegt bei, wird nicht gestartet). Keine weiteren Tankstellen-MLOs, die den Shop-Innenraum ersetzen – das Astos-&-Shett-Paket wurde deshalb entfernt.
- **Skripte (offen nur `config/config.lua`, Rest verschlüsselt):** `cfx-fm-lapuerta-pd-elevators` (Aufzüge La-Puerta-Wache), `cfx-fm-medical-center-machines` (Aufzüge, Röntgen, MRT, OP-Tisch im Medical Center) – beide auf **[E]-Hinweis** eingestellt (`Interaction = "drawtext"`, vor dem Aufzug/Gerät stehen → „[E] - Aufzug nach oben“), Texte auf Deutsch. Andere FM-Gebäude (MRPD, Rathaus …) haben **kein** Aufzugsskript – dafür gibt es **`ds_aufzug`** (`/aufzug`, Haltepunkte je Etage ingame anlegen).

| Resource | Ort / Inhalt | Betrifft unsere Skripte |
|---|---|---|
| `city-hall-exterior/interior-ls` | Rathaus Little Seoul | Gewerbeamt (`ds_firmen`), Arbeitsamt (`ds_arbeitsamt`) – ingame verlegen |
| `mrpd-interior-v1` | Mission Row PD (Innen) | Revierpunkte `/pdpunkt` (`ds_police`), Türen `/doorlock` neu setzen |
| `lapuerta-pd-exterior/interior` + `elevators` | Polizeiwache La Puerta (Vespucci) | ggf. als zweites Revier (`/pdpunkt`) |
| `medical-center-v1` + `machines` | Medical Center (Pillbox) | `ds_medical` Respawn, Dienst, Wache – `/orte` |
| `fleeca-banks-v2` | alle Fleeca-Filialen | Bankschalter (`ds_interaktion`), Bankraub-Panel/Schließfächer `/krimi`, Tresortür-Modell (`ds_krimi` `Config.Bank.tuerModelle`) |
| `supermarkets-interior-v2`, `ltd-gasoline-interior` | 24/7, LTD | Shop-Verkäufer (`ox_inventory` shops), Theke (`ds_firmen`), Kassenmodelle Ladenraub (`ds_krimi`) |
| `ammunation-big/small` | Ammu-Nation | Shop-Verkäufer (`ox_inventory` shops) |
| `barber-shops`, `binco`, `suburban`, `ponsonbys` | Friseur, Kleidung | Zonen in `illenium-appearance` |
| `pdm-interior-ph-v1` | Autohaus PDM | `ds_vehicleshop` (Verkäufer, Vorschau-Platz) – `/orte` |
| `tuner-shop`, `rusty-garage` | Tuner-Werkstatt, Rusty Garage | Werkstätten in `ds_mechaniker` (Punkte per `/werkstattpunkt`), danach als Betrieb für Firmen übernehmbar (`ds_firmen/config/betriebe.lua`) |
| `towing-impound-*` | Abschlepphof | ggf. Polizei-/Abschlepp-Punkte |
| `aldente`, `bean-machine`, `beach-club`, `lucky-plucker`, `taco-farmer`, `malibu-club`, `moore-club`, `larrys`, `south-side-square`, `m-houses-01`, `csi-interior`, `grotti-auto`, `jewelry` | Gastronomie, Clubs, Häuser, Juwelier … | Firmen-Standorte (`/firmenadmin`), Immobilien (Makler) |

**Nicht gleichzeitig starten** (doppelte Maps = unsichtbare Wände, fehlende Gebäude): keine zweite Map für dieselben Orte (MRPD, Pillbox, 24/7, Fleeca …). Das alte nteam-MRPD und `vwp_247shop` wurden deshalb entfernt.
