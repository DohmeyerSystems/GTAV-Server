# Karte, Adressen und Postleitzahlen (`ds_karte`)

Eigene Karte mit Straßennamen und 5-stelligen Postleitzahlen wie in Deutschland.

## Was es gibt

| Wo | Was |
|---|---|
| HUD (im Fahrzeug, Kompassband) | Straße / Kreuzung · **PLZ Stadtteil**, z. B. `Strawberry Ave / Davis Ave · 20095 Strawberry` |
| Handy → App **Karten** | Eigene Straßenkarte: Gelände, Wasser, Straßen nach Art (Autobahn gelb), Straßennamen, PLZ-Gebiete. Suche nach Straße, PLZ oder Stadtteil, Antippen zeigt die Adresse, **Wegpunkt setzen**, eigene Position mit Blickrichtung. Kostet ca. 1 MB mobile Daten pro Minute, über WLAN (zu Hause) nichts |
| Tablet (F6) → **Karte** | Dieselbe Karte, ohne Datenkosten (OOC) |
| `/plz 10115` | Wegpunkt in die Mitte des PLZ-Gebiets. `/plz` ohne Nummer zeigt die eigene PLZ |
| `/adresse` | Aktuelle Adresse mit Hausnummer, z. B. `Strawberry Ave 24, 20095 Los Santos (Strawberry)` |
| Karte: Antippen / Suche | Zeigt die Hausnummer, Suche nach „Strawberry Ave 24“ springt zur Adresse |
| Immobilien | Postanschrift automatisch aus der Haustür: Klingelschild, Türmenü, Exposé, Maklerliste, Einbruchsalarm |
| Notrufe | Polizei (`/notruf`, Handy 110), Rettungsdienst (Handy 112, [G] bewusstlos) bekommen die Adresse mit PLZ |
| Pausemenü (Taste P/ESC) | Optional: eigene Textur mit Straßen und PLZ – siehe unten, braucht einmal OpenIV unter Windows |

## Hausnummern

Wie in Deutschland, berechnet aus den Scandaten:
- Die Zählung beginnt am Straßenende, das näher am Ortszentrum liegt (Los Santos: Legion Square; außerdem Sandy Shores, Paleto Bay, Grapeseed, Harmony, Chumash).
- In Zählrichtung gesehen liegen links die ungeraden, rechts die geraden Nummern.
- Je Straßenseite gibt es alle 15 m eine neue Nummer (`Config.Hausnummern.abstand`).
- Gleichnamige Straßenstücke, die mehr als 400 m auseinanderliegen, werden getrennt gezählt (z. B. gleicher Straßenname in zwei Orten).
- Autobahnen und Highways (Fwy, Hwy, Route …) bekommen statt einer Hausnummer eine Kilometerangabe: `Olympic Fwy, km 3,4`.
- Mehr als 70 m von jeder Straße entfernt gibt es keine Hausnummer, dann zeigt die Adresse Straße / Kreuzung.

Die Nummern werden nach dem Kartenscan automatisch berechnet. Nach einer Änderung von `Config.Hausnummern` rechnet `/hausnummern` (Team) neu; danach `restart ds_karte` und die neue `data/karte.json` ins Repository übernehmen.
Ältere Scans ohne Hausnummern rüstet der Server beim Start automatisch nach.

**Server-Export:** `exports.ds_karte:Adresse(coords)` → `{ strasse, nr, km, plz, ort, teil, text }` (aus den Scandaten, z. B. für Immobilien).

## Postleitzahlen

Jede GTA-Zone (Stadtteil) hat eine eigene PLZ. Die erste Ziffer ist die Region. Auf dem Meer gibt es keine PLZ.
Die Tabelle steht in `ds_karte/data/plz.json` (gilt für Lua und Karte zugleich).

**1xxxx – Los Santos – Innenstadt**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 10115 | Pillbox Hill | Los Santos | `PBOX` |
| 10117 | Legion Square | Los Santos | `LEGSQU` |
| 10119 | Downtown | Los Santos | `DOWNT` |
| 10178 | Mission Row | Los Santos | `SKID` |
| 10179 | Textile City | Los Santos | `TEXTI` |
| 10243 | Little Seoul | Los Santos | `KOREAT` |
| 10245 | Alta | Los Santos | `ALTA` |

**2xxxx – Los Santos – Süden, Osten, Hafen, Flughafen**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 20095 | Strawberry | Los Santos | `STRAW` |
| 20097 | Davis | Los Santos | `DAVIS` |
| 20099 | Chamberlain Hills | Los Santos | `CHAMH` |
| 20144 | Rancho | Los Santos | `RANCHO` |
| 20146 | Banning | Los Santos | `BANNING` |
| 20148 | Maze Bank Arena | Los Santos | `STAD` |
| 20249 | La Mesa | Los Santos | `LMESA` |
| 20251 | Cypress Flats | Los Santos | `CYPRE` |
| 20253 | El Burro Heights | Los Santos | `EBURO` |
| 20255 | Murrieta Heights | Los Santos | `MURRI` |
| 20457 | Hafen Süd | Los Santos | `ZP_ORT` |
| 20459 | Elysian Island | Los Santos | `ELYSIAN` |
| 20537 | Terminal | Los Santos | `TERMINA` |
| 22335 | Flughafen LSIA | Los Santos | `AIRP` |

**3xxxx – Los Santos – Westen und Küste**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 30159 | Vespucci | Los Santos | `VESP` |
| 30161 | Vespucci Canals | Los Santos | `VCANA` |
| 30163 | Vespucci Beach | Los Santos | `BEACH` |
| 30165 | Del Perro | Los Santos | `DELPE` |
| 30167 | Del Perro Beach | Los Santos | `DELBE` |
| 30169 | La Puerta | Los Santos | `LOSPUER` |
| 30171 | Puerto Del Sol | Los Santos | `DELSOL` |
| 30173 | Morningwood | Los Santos | `MORN` |
| 30175 | Richman | Los Santos | `RICHM` |
| 30177 | Richman Glen | Los Santos | `RGLEN` |
| 30179 | Rockford Hills | Los Santos | `ROCKF` |
| 30181 | Burton | Los Santos | `BURTON` |
| 30183 | Richards Majestic | Los Santos | `MOVIE` |
| 30185 | Pacific Bluffs | Los Santos | `PBLUFF` |
| 30187 | Golfclub | Los Santos | `GOLF` |

**4xxxx – Los Santos – Vinewood und Norden (mit Umland)**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 40210 | Vinewood | Los Santos | `VINE` |
| 40212 | Downtown Vinewood | Los Santos | `DTVINE` |
| 40213 | West Vinewood | Los Santos | `WVINE` |
| 40215 | East Vinewood | Los Santos | `EAST_V` |
| 40217 | Hawick | Los Santos | `HAWICK` |
| 40219 | Mirror Park | Los Santos | `MIRR` |
| 40221 | Vinewood Hills | Los Santos | `CHIL` |
| 40223 | Vinewood Racetrack | Los Santos | `HORS` |
| 40225 | Land Act Reservoir | Los Santos County | `LACT` |
| 40227 | Land Act Dam | Los Santos County | `LDAM` |
| 40229 | Tongva Hills | Los Santos County | `TONGVAH` |
| 40231 | Tongva Valley | Los Santos County | `TONGVAV` |
| 40233 | Banham Canyon Drive | Los Santos County | `BANHAMC` |
| 40235 | Banham Canyon | Los Santos County | `BHAMCA` |
| 40237 | N.O.O.S.E. | Los Santos County | `NOOSE` |
| 40239 | Palomino Highlands | Los Santos County | `PALHIGH` |
| 40241 | Tataviam Mountains | Los Santos County | `TATAMO` |

**5xxxx – Blaine County – Süden und Westen**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 50667 | Chumash | Chumash | `CHU` |
| 50668 | North Chumash | Chumash | `NCHU` |
| 50670 | Zancudo River | Blaine County | `ZANCUDO` |
| 50672 | Lago Zancudo | Blaine County | `LAGO` |
| 50674 | Fort Zancudo | Blaine County | `ARMYB` |
| 50676 | Great Chaparral | Blaine County | `GREATC` |
| 50678 | Grand Senora Desert | Blaine County | `DESRT` |
| 50680 | Harmony | Harmony | `HARMO` |
| 50682 | Redwood Lights Track | Blaine County | `RTRAK` |
| 50684 | Bolingbroke Penitentiary | Blaine County | `JAIL` |
| 50686 | Palmer-Taylor Kraftwerk | Blaine County | `PALMPOW` |
| 50688 | Windpark | Blaine County | `WINDF` |
| 50690 | Davis Quartz | Blaine County | `ZQ_UAR` |
| 50692 | San Chianski | Blaine County | `SANCHIA` |
| 50694 | Humane Labs | Blaine County | `HUMLAB` |
| 50696 | Raton Canyon | Blaine County | `CANNY` |
| 50698 | Cassidy Creek | Blaine County | `CCREAK` |
| 50699 | Mount Josiah | Blaine County | `MTJOSE` |

**6xxxx – Blaine County – Norden**

| PLZ | Stadtteil | Ort | GTA-Zone |
|---|---|---|---|
| 60311 | Sandy Shores | Sandy Shores | `SANDY` |
| 60313 | Alamo Sea | Blaine County | `ALAMO` |
| 60315 | Stab City | Sandy Shores | `SLAB` |
| 60317 | Grapeseed | Grapeseed | `GRAPES` |
| 60319 | Galilee | Galilee | `GALFISH` |
| 60321 | Mount Gordo | Blaine County | `MTGORDO` |
| 60323 | El Gordo Leuchtturm | Blaine County | `ELGORL` |
| 60325 | Braddock Pass | Blaine County | `BRADP` |
| 60327 | Braddock Tunnel | Blaine County | `BRADT` |
| 60329 | Mount Chiliad | Blaine County | `MTCHIL` |
| 60331 | Chiliad Wilderness | Blaine County | `CMSW` |
| 60333 | Paleto Bay | Paleto Bay | `PALETO` |
| 60335 | Paleto Forest | Paleto Bay | `PALFOR` |
| 60337 | Paleto Cove | Paleto Bay | `PALCOV` |
| 60339 | Procopio Beach | Paleto Bay | `PROCOB` |
| 60341 | Calafia Bridge | Blaine County | `CALAFB` |

**Für andere Resources (Client-Exports):**
- `exports.ds_karte:PLZ(coords?)`: `{ plz, ort, teil, zone }` oder `nil`
- `exports.ds_karte:Adresse(coords?)`: `{ strasse, nr, km, kreuzung, plz, ort, teil, text, kurz }`. `text` = „Strawberry Ave 24, 20095 Los Santos (Strawberry)“, `kurz` = „Strawberry Ave 24 · 20095 Strawberry“
- `exports.ds_karte:PlzMitte(plz)`: Punkt in der Mitte des Gebiets (für Wegpunkte)

## Einmalig: Karte aus dem Spiel auslesen (`/kartescan`, Team)

Die Straßenkarte wird nicht mitgeliefert, sondern aus den Spieldaten erzeugt (kein fremdes Kartenbild, keine Lizenzfragen).

1. Ingame als Admin `/kartescan` eingeben. Der Scan liest:
   - Höhenkarte, Wasser und Zonen im 50-m-Raster
   - alle Straßenknoten mit Straßennamen (blockweise geladen, Fortschritt oben)

   Dauer: einige Minuten. Nochmal `/kartescan` bricht ab.
2. Blöcke, deren Straßendaten aus der Ferne nicht laden, fliegt der eigene Charakter automatisch an (unsichtbar, eingefroren) und kommt am Ende zurück. `/kartescan teleport` fliegt gleich jeden Block an (langsamer, aber am zuverlässigsten).
3. Der Server speichert `ds_karte/data/karte.json`. Danach `restart ds_karte` in der Konsole (oder Server-Neustart), damit die Spieler die Karte herunterladen.
4. **Wichtig:** `data/karte.json` vom Server ins Repository kopieren und committen. Sonst überschreibt das nächste Deploy die Datei mit dem leeren Platzhalter.

**„No such file or directory“:** Auf dem Server fehlt der Ordner `ds_karte/data` (dann fehlt auch `plz.json` – PLZ funktionieren nicht). Der Server versucht ihn anzulegen; prüfen mit `ls -la "/opt/fivem/GTAV-Server/server-data/resources/[ds]/ds_karte/"` und ggf. `git status` / `git pull` im Repo.

**„Speichern fehlgeschlagen“:** Der Server (Benutzer `fivem`) darf nicht in den Resource-Ordner schreiben, meist weil Dateien per `git pull` als root angelegt wurden. Abhilfe:
```
sudo chown -R fivem:fivem /opt/fivem/GTAV-Server/server-data
```
Danach ingame `/kartespeichern`: Das speichert den letzten Scan aus dem Speicher, ohne neu zu scannen. Nach einem Server-Neustart ist er weg, dann `/kartescan` wiederholen. Die Meldung nennt den genauen Pfad und Grund.
Reine Meeresblöcke werden beim Scan übersprungen. Die Warnung „Blöcke ohne geladene Straßendaten“ betrifft daher nur Land.

Bis zum ersten Scan zeigt die Karten-App einen Hinweis. PLZ, `/plz`, `/adresse`, HUD und Notruf-Adressen funktionieren auch ohne Scan.

## Optional: Pausemenü-Karte ersetzen

Die Pausemenü-Karte ist eine Spieltextur. Sie lässt sich nur als `.ytd`-Datei austauschen, und die kann man unter Linux nicht packen.

1. Nach dem Scan auf einem PC mit Node.js im Repository:
   ```
   npm i -D playwright && npx playwright install chromium
   node scripts/karte/pausemap.js --kalibrierung
   ```
   Ergebnis in `scripts/karte/ausgabe/`: Gesamtbild mit Koordinatengitter + 6 Kacheln `minimap_sea_<zeile>_<spalte>.png`.
2. In **OpenIV** je Kachel ein Texture Dictionary (`.ytd`) mit gleichem Namen anlegen (`minimap_sea_0_0.ytd` mit der Textur `minimap_sea_0_0`), PNG importieren.
3. Die `.ytd`-Dateien nach `ds_karte/stream/` legen und den Server neu starten. Dateien im Ordner `stream/` werden automatisch gestreamt.
4. Ingame das Pausemenü öffnen und das Gitter mit bekannten Orten vergleichen: Legion Square liegt bei etwa x 195 / y −933, der Flughafen um x −1040 / y −2740.
5. Passen Lage oder Maßstab nicht, oben in `scripts/karte/pausemap.js` `WELT` (Weltausschnitt) und `KACHELN` (Raster, Dateinamen) anpassen und Schritt 1 wiederholen. Wenn alles stimmt, ohne `--kalibrierung` rendern und neu packen.

**Unsicher:** Die Texturnamen (`minimap_sea_*`, 2×3 Kacheln) und welchen Weltausschnitt sie abdecken, sind nicht offiziell dokumentiert. Das Skript ist dafür einstellbar, deshalb Schritt 4 nicht überspringen.

## Navi (`html/navi.js`)

- Route mit A* über die Kanten der Karte (gleiche Verknüpfung wie beim Zeichnen). Kosten je Meter: Feldweg 1,8 · Nebenstraße 1,0 · Hauptstraße 0,85 · Schnellstraße 0,7; Fahrzeit mit 25/45/60/100 km/h.
- Abbiegehinweise an Straßenwechseln (Kreuzungsstücke unter 25 m zählen nicht), Winkel → geradeaus / leicht / abbiegen / wenden.
- Abweichung über 45 m → Neuberechnung (höchstens alle 4 s). Ziel erreicht unter 30 m.
- Einbahnstraßen kennt der Scan nicht – die Route kann eine Einbahnstraße in Gegenrichtung nutzen.
- Nachrichten ans Elternfenster: `navi` (an/aus, angekommen), `naviHinweis` (Pfeil, Meter, Text), `ortMerken`, `ortLoeschen`, `teilen`. Vom Elternfenster: `faehig` ({ orte, teilen }), `orte` (Liste), `ziel` ({ x, y, text }).
