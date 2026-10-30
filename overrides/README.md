# overrides/

Eigene Änderungen an **mitgelieferten** Resources (Upstream). Pfade spiegeln `server-data/resources/`.

`scripts/fetch_resources.py` kopiert nach jedem Update alles aus diesem Ordner über die frisch geladenen Dateien. Damit gehen Config-Anpassungen bei Updates nicht verloren.

Regeln:
- Änderung an einer Upstream-Datei? → Datei **hier** ändern **und** nach `server-data/resources/` kopieren (bzw. `python3 scripts/fetch_resources.py` laufen lassen).
- Kommentare mit `[ds_...]` markieren, warum geändert wurde.
- Nach einem Update `git diff` prüfen: Hat Upstream die Originaldatei geändert, müssen die Änderungen hier nachgezogen werden.

| Datei | Änderung | Grund |
|---|---|---|
| `[qbx]/qbx_core/config/client.lua` | `useExternalCharacters = true` | Charakterauswahl kommt aus `ds_multichar` |
| `[standalone]/illenium-appearance/shared/config.lua` | `NewCharacterSections.Ped = false` | Seriöses RP: keine Tier-/NPC-Modelle bei Erstellung |
| `[qbx]/qbx_core/config/shared.lua` | `starterItems = {}` | Upstream setzt `qbx_idcard` voraus (nicht installiert → SCRIPT ERROR); Ausweis + Handy vergibt `ds_einreise` |
| `[qbx]/qbx_core/server/character.lua` | `createCharacter`-Callback und `deleteCharacter`-Event bei `useExternalCharacters` gesperrt | Sonst könnten Clients an `ds_multichar` (Prüfung, Einreise) vorbei Charaktere erstellen |
| `[ox]/ox_inventory/data/shops.lua` | Medizinschrank (EMS): `firstaid` statt nicht existentem `medikit`, Target-Zone ergänzt; Polizei-Waffenkammer kostenlos, ohne Waffenschein, nach Rang | Früher für das Wiederbeleben (`ds_medical`); `firstaid` bleibt im Sortiment |
| `[ox]/ox_inventory/data/items.lua` | Item `fahrzeugschluessel` ergänzt | Schlüssel als Item (`ds_vehiclekeys`) |
| `[qbx]/qbx_core/config/server.lua` | `giveVehicleKeys`/`setVehicleLock` → `ds_vehiclekeys`; Startgeld $500/$2.500; `properties` aus `characterDataTables` entfernt (Tabelle existiert nicht) | `qbx_vehiclekeys` ist nicht installiert (`/car` warf einen Fehler) |
| `[qbx]/qbx_core/config/client.lua` | zusätzlich `hasKeys` → `ds_vehiclekeys` | QB-Bridge fragt Schlüssel ab |
| `[qbx]/qbx_adminmenu/server/main.lua` | Fahrzeug-Spawn gibt temporären Schlüssel über `ds_vehiclekeys` | wie oben |
| `[ox]/ox_inventory/data/licenses.lua` | leer | Waffenschein war für $5.000 ohne Prüfung bei Ammu-Nation kaufbar; Lizenzen laufen über `ds_dokumente` |
| `[qbx]/qbx_core/shared/jobs.lua` | Gehälter laut `docs/WIRTSCHAFT.md`; Polizei/Rettungsdienst `defaultDuty = false`; Müllabfuhr/Busfahrer/LKW-Fahrer deutsch + Dienst nur in der Schicht; neuer Job `paketdienst` | Wirtschaft; Gehalt nur nach Dienstbeginn |
| `[qbx]/qbx_garages/config/server.lua` | Abschleppgebühr aus dem Autohauspreis (`ds_vehicleshop`), max. $5.000; Teilkasko halbiert, Vollkasko erlässt sie (`ds_zulassung`) | Qbox-Listenpreise passen nicht mehr; Versicherung soll etwas bringen |
| `[qbx]/qbx_smallresources/qbx_crouch/client.lua` | Ducken-Taste (K) entfernt | K öffnet in ox_inventory Kofferraum/Handschuhfach; Ducken gibt es über scully_emotemenu (Strg) |
| `[qbx]/qbx_hud/config/client.lua`, `[qbx]/qbx_hud/html/styles.css` | km/h statt MPH; Stress ohne Gurt ab 80 km/h | Deutsche Einheiten |
| `[qbx]/qbx_garages/config/client.lua` | `engineOn = false` | Realismus: Motor startet man selbst mit [G] |
| `[standalone]/Renewed-Banking/client/main.lua` | `openBankUI` öffnet `ds_bank`, wenn gestartet | Eigene Bank-Oberfläche; Renewed blendete Einzahlen am Geldautomaten aus |
| `[standalone]/Renewed-Banking/server/main.lua` | Überweisung sucht den **Empfänger** (`getPlayerData(false, stateid)`), Überweisung an sich selbst gesperrt | Original übergab `source` → Geld landete beim Absender, Log „Konto nicht gefunden (…)“ |
| `[qbx]/qbx_customs/config/shared.lua`, `client/zones.lua`, `client/menus/main.lua`, `server/main.lua` | Tuning nur für Mechaniker im Dienst (auch serverseitig geprüft); Teile zahlt das Firmenkonto; Reparatur-Option entfernt | Reparaturen laufen über `ds_mechaniker` (Diagnose + Ersatzteile) |
| `[qbx]/qbx_core/shared/jobs.lua` | Mechaniker: deutsche Ränge, `defaultDuty = false` | Dienst über die Stempeluhr (`ds_mechaniker`) |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua` | Ersatzteile, Werkzeugkasten, OBD-Diagnosegerät, Pannen-Notfallset (im 24/7) | `ds_mechaniker` |
| `[ox]/ox_inventory/data/items.lua` | Lebensmittel/Getränke ergänzt (Brezel, Käsetoast, Hotdog, Döner, Pommes, Donut, Schokoriegel, eCola, Orangensaft, Energy-Drink), Labels deutsch | Realistische Läden; vorher verkaufte der 24/7 das nicht existierende Item `cola` |
| `[ox]/ox_inventory/data/shops.lua` | Sortimente: 24/7 (Supermarkt), Getränkemarkt, Getränke-/Snack-/Kaffeeautomat, Imbiss; Preise wie im echten Leben | Realismus |
| `[ox]/ox_inventory/web/images/*.png` (48 Dateien) | Eigene Item-Bilder im Glass-&-Motion-Stil (Ausweise, Schlüssel, Werkstatt, Medizin, Essen/Getränke); Quelle `scripts/item_icons/` (`python3 icons.py`, dann `node render.js`) | Eigene Items hatten kein Bild |
| `[ox]/ox_inventory/data/items.lua` | Labels Personalausweis, Führerschein, Waffenschein, Anwaltsausweis auf Deutsch; `repairkit` = Reparaturkit (Komplettreparatur über `ds_mechaniker`, nur Großhandel) | Einheitlich deutsch; Kit für Mechaniker |
| `[qbx]/qbx_garages/config/server.lua` | Abschlepphof/Verwahrstellen deutsch benannt | Einheitlich deutsch |
| `[qbx]/qbx_customs/client/utils.lua` | Nach dem Kauf eines Tuningteils meldet `InstallMod` den Einbau an `ds_mechaniker` (Arbeitsschritte, bis dahin Motor gesperrt) | Tuning mit Einbau statt sofort |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua` | `autoscheibe` (Großhandel), `autoshampoo` (24/7), `autobatterie` (YouTool/Großhandel), `starthilfekabel` (24/7, YouTool) | Scheiben tauschen, Waschen, Batterie |
| `[ox]/ox_inventory/modules/shops/server.lua` | Kartenzahlung: reicht das Bargeld nicht, wird vom Bankkonto bezahlt | Realismus |
| `[ox]/ox_inventory/data/shops.lua`, `modules/shops/client.lua` | Verkäufer-NPCs hinter der Theke (24/7, Getränkemarkt, YouTool, Ammu-Nation) statt unsichtbarer Mini-Zonen; Verkäufer zusätzlich mit [E] ansprechbar | Läden waren kaum auffindbar/bedienbar |
| `[qbx]/qbx_smallresources/qbx_consumables/config.lua` | Alle Lebensmittel/Getränke verzehrbar (Sättigung, Animation, Stress, Alkohol-Wirkung) | Kaffee, Bier usw. waren vorher nicht benutzbar |
| `[ox]/ox_fuel/client/init.lua` | [E] an der Zapfsäule öffnet `ds_tankstelle` (Sorte, Literpreis, Bar/Karte) | Realismus |
| `[ox]/ox_fuel/server.lua` | `ox_fuel:pay` deaktiviert, wenn `ds_tankstelle` läuft; Kanisterpreis serverseitig | Preis kam vorher vom Client (Betrug möglich) |
| `[ox]/ox_fuel/config.lua` | Kanister $45 / Nachfüllen $36 | Realistische Preise |
| `[standalone]/illenium-appearance/shared/config.lua`, `client/client.lua`, `server/server.lua`, `locales/de.lua` | Preis je geändertem Kleidungsstück (Ketten Discount/Binco/Suburban/Ponsonbys), Friseur je Leistung, Schönheitsklinik, Tattoo je Körperstelle; Bar oder Karte; Bezahlen + Speichern in einem Schritt | Realismus; vorher wurde trotz fehlgeschlagener Zahlung gespeichert und der Tattoo-Preis kam vom Client |
| `[qbx]/qbx_core/shared/jobs.lua` | Deutsche Ränge für Polizei, BCSO, SASP, Rettungsdienst, Mechaniker, Taxi, Autohaus, Immobilien; Taxi/Autohaus/Immobilien `defaultDuty = false` (Dienst im Karriere-Tablet) | `ds_karriere` |
| `[qbx]/qbx_management/server/main.lua` | Beförderung im Boss-Menü nur mit erfüllten Karriere-Anforderungen (Herabstufen immer) | Prüfungen sollen nicht umgangen werden |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua` | `kleidungsstueck`, Medizin (Pflaster, Verband, Kühlpack, Schmerzmittel, Brandsalbe, Erste-Hilfe-Set, Schiene, Infusion, Nahtset, Gips); Erste Hilfe im 24/7, Behandlungsmaterial im Medizinschrank (auch Krankenhaus) | `ds_koerper` |
| `[qbx]/qbx_core/shared/jobs.lua` | Neuer Job `krankenhaus` (Typ `ems`) | Arzt/MFA (`ds_koerper`, `ds_karriere`) |
| `[standalone]/illenium-appearance/server/server.lua` | Im Kleidungsladen ersetzte Teile kommen als Kleidungsstück ins Inventar | `ds_koerper` |
| `[ox]/ox_inventory/web/build/*`, `fxmanifest.lua`, `client_ds_koerper.lua` | Inventar-Oberfläche im **Glass-&-Motion-Design** mit **Körper-Panel** (Kleidung, Verletzungen, Drag & Drop) – neu gebaut aus dem Upstream-Quellcode + `scripts/ox_inventory_koerper/koerper-panel.patch` | Körper soll im Standard-Inventar sein. **Nach jedem ox_inventory-Update:** `bash scripts/build_ox_inventory_ui.sh` |
| `[qbx]/qbx_garages/server/main.lua`, `client/main.lua` | Stellplatz-Limit: Garagen mit `maxSlots` nehmen nur so viele Fahrzeuge auf; der Grund („Garage voll“) wird angezeigt | Immobilien-Garagen (`ds_immobilien`) |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua`, `web/images/rucksack_*.png` | Rucksäcke `rucksack_klein` / `_mittel` / `_gross` (24/7, YouTool, Ammu-Nation) | `ds_rucksack` |
| `[ox]/ox_inventory/client_ds_rucksack.lua`, `fxmanifest.lua`, `web/build/*` (Patch in `scripts/ox_inventory_koerper/koerper-panel.patch`) | Drittes Fenster im Inventar (getragener Rucksack, rechts unten); Rechtsklick auf einen Rucksack im Kofferraum/Handschuhfach/Boden/Lager zeigt ihn dort | `ds_rucksack` |
| `[ox]/ox_inventory/modules/inventory/server.lua` | „Zweites Inventar“ je Spieler (`exports.ox_inventory:SetZweit(spieler, invId)`), Verschieben mit Typ `zweit` in `swapItems`, wird beim Schließen mit geschlossen | Drei Inventare gleichzeitig (`ds_rucksack`). **Nach jedem ox_inventory-Update** die markierten `[ds_rucksack]`-Stellen neu einpflegen |
| `[qbx]/qbx_core/config/server.lua` | `checkDuplicateLicense` per Convar `ds_testclient` abschaltbar (Standard an) | Zweiter Testclient auf demselben PC (`ds_medical`-Tests) |
| `[standalone]/illenium-appearance/shared/config.lua` | Dienstkleidung des Rettungsdienstes auch für den Job `krankenhaus` | `ds_medical` Umkleide |
| `[ox]/ox_inventory/data/shops.lua` | Materialschrank (Medicine) zusätzlich in Sandy Shores und Paleto Bay | `ds_medical` Wachen |
| `[ox]/ox_inventory/modules/shops/server.lua` | Shops mit `firmenkonto = true` buchen vom Konto des Jobs des Käufers ab (Renewed-Banking, mit Kontoauszug) | Materialschrank/Waffenkammer zahlt die Behörde (`ds_haushalt`) |
| `[ox]/ox_inventory/data/shops.lua` | Materialschrank und Waffenkammer mit `firmenkonto = true` und Einkaufspreisen | `ds_haushalt` |
| `[ox]/ox_inventory/data/shops.lua`, `data/stashes.lua`, `data/evidence.lua`, `modules/shops/server.lua` | Waffenkammer (`PoliceArmoury`), Polizei-Spinde (`policelocker`) und Asservatenkammer ohne festen Ort; `firmenkonto` gilt auch für Shops ohne Ort | Revier-Punkte werden ingame mit `/pdpunkt` gesetzt (auch für ein späteres Revier-MLO) (`ds_police` öffnet und prüft die Entfernung) |
| `[qbx]/qbx_hud/client/main.lua`, `html/index.html`, `html/app.js`, `html/styles.css` | Kompassband zeigt zusätzlich PLZ und Stadtteil (`exports.ds_karte:PLZ`) | `ds_karte` |
| `[ox]/ox_inventory/data/items.lua`, `web/images/phone.png`, `simkarte.png`, `ladekabel.png`, `powerbank.png` | `phone` = „iFruit 18“ (öffnet `ds_handy`, npwd-Hooks entfernt), neue Items `simkarte`, `ladekabel`, `powerbank` | `ds_handy` |
| `[ox]/ox_inventory/data/items.lua`, `web/images/*.png` | 16 Zutaten/Rohstoffe (Brötchen, Rinderhack, Salat, Tomate, Käse, Kartoffeln, Frittieröl, Würstchen, Kaffeebohnen, Milch, Mehl, Zucker, Hopfen, Malz, Trauben, Bierfass) mit Icons | `ds_firmen` |
| `[qbx]/qbx_hud/html/*`, `client/main.lua` | Neues HUD im Design System „GTAV Server UI“ (dunkle Flächen, Akzent Sunset; vorher Glass-&-Motion): Status-Ringe neben der Minikarte, Tacho mit Drehzahl, Gang, Tank, Gurt-/Motor-/Lichtanzeige, Kompassband mit Straßen, Geldanzeige bei Änderungen, deutsches Einstellungsmenü (Taste I). Lua liefert zusätzlich Drehzahl, Gang, Motor an/aus, Licht (`ds_licht`) und Motorzustand | Einheitliches, schöneres Design |
| `[ox]/ox_lib/web/build/*` (Patch `scripts/ox_lib_design/design.patch`) | ox_lib-Oberfläche neu gebaut: Farbschema/Schrift Outfit, Benachrichtigungen mit farbiger Kante, [E]-Hinweise mit Tasten-Kappe, Fortschrittsbalken mit Verlauf, Menüs und Dialoge im Glass-Stil. **Nach jedem ox_lib-Update:** `bash scripts/build_ox_lib_ui.sh` | Einheitliche Nachrichten- und Interaktionsfenster |
| `[ox]/ox_target/web/style.css` | Linke-Alt-Auswahl im Design System „GTAV Server UI“: dunkle Kacheln, Akzent Sunset beim Überfahren, Auge wird orange | Einheitliches Design (wie ox_lib-Hinweise und Inventar) |
| `[standalone]/Renewed-Banking/server/main.lua` (`CreateJobAccount`) | Fehler behoben: Upstream schrieb das Konto ohne `await` in die Datenbank, wertete die leere Rückgabe als Fehler und verwarf das Konto (Staatskasse, Firmenkonten fehlten bis zum Neustart). Jetzt wird ein vorhandener Datensatz übernommen, sonst sauber angelegt | `ds_haushalt`, `ds_firmen`, `ds_billing`, `ds_steuern`, `ds_vehicleshop` |
| `[standalone]/Renewed-Weathersync/server/weather.lua` | Wetterliste zusätzlich als `GlobalState.ds_wettervorhersage` ({ weather, ab, wind }, ca. 12 h) | Vorhersage in der Wetter-App (`ds_handy`) |
| `[standalone]/Renewed-Banking/server/main.lua` (`darfKonto`) | Abheben/Überweisen von Firmen-/Gemeinschaftskonten nur mit Berechtigung (wie in `initalizeBanking`), gesperrte Konten blockiert; Privatkonto ist immer das eigene | Sicherheitslücke: jeder Client konnte z. B. vom Konto `police` abheben |
| `[qbx]/qbx_hud/client/main.lua` | HUD aus, solange `LocalPlayer.state.ds_hudAus` gesetzt ist | Kamera-App (`ds_handy`): kein HUD im Sucher und auf Fotos |
| `[qbx]/qbx_garages/server/main.lua`, `client/main.lua` | Export `UnregisterGarage`; Zonen/Blips je Garage gemerkt und beim erneuten Registrieren bzw. Abmelden entfernt | `ds_immobilien`: verlegte oder entfernte Garagen ließen die alten Markierungen stehen |
| `[qbx]/qbx_hud/client/main.lua`, `html/app.js` | Ringe für Hygiene und Blase (Statebags `hygiene`/`blase` aus `ds_alltag`), erscheinen erst wenn relevant | Körperpflege |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua`, `web/images/*.png` | Kochen: Zutaten `ei`, `nudeln`, `reis`, `haehnchen`, `zwiebel`, `paprika`, `speck`, `butter`, `steak` und Gerichte `ruehrei`, `pfannkuchen`, `spaghetti_bolognese`, `bratkartoffeln`, `haehnchen_reis`, `steak_gegrillt`, `verkohltes_essen` mit Icons; Zutaten im 24/7. `burger` ohne ox-Statuswerte (verzehrbar über qbx_consumables) | `ds_alltag` Kochen |
| `[qbx]/qbx_smallresources/qbx_consumables/config.lua`, `server.lua` | Gerichte und `burger` verzehrbar (Teller in der Hand); Qualität `metadata.qualitaet` (1–3) ändert Sättigung (85/100/120 %) und gibt bei 3 Sternen mehr Stressabbau | Selbst gekochtes Essen (`ds_alltag`) |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua`, `web/images/*.png` | `black_money` heißt „Schwarzgeld“ (Gewicht 0); neue Items `cannabis_samen`, `cannabis_knospe`, `gras_tuete`, `koks_ziegel`, `koks_tuete`, `backpulver`, `tuetchen`, `feinwaage`, `duenger`, `bohrer`, `hackgeraet` mit Icons; Backpulver/Tütchen im 24/7, Dünger/Feinwaage/Bohrmaschine bei YouTool | `ds_krimi` |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua`, `web/images/*.png` | Neue Items `spraydose` (Benutzen: Gang-Tag sprühen) und `graffiti_entferner` mit Icons, beide bei YouTool | `ds_gangs` Graffiti |
| `[ox]/ox_inventory/data/items.lua`, `web/images/*.png` | Qbox-Items `diamond`, `diamond_ring`, `rolex`, `goldchain`: deutsche Namen, realistische Gewichte (1–150 g statt 1,5 kg), Beschreibung und Icons | `ds_krimi` Juwelierraub |
| `[ox]/ox_inventory/data/shops.lua` (Ende) | Verkäufer/Laden-Punkte, die das Team mit `/orte` verschoben hat, werden beim Laden übernommen (`ds_orte/data/orte.json` bzw. `GlobalState.ds_orte`) | `ds_orte` |
| `[qbx]/qbx_divegear/locales/de.json`, `[standalone]/xt-prison/locales/de.json` | Deutsche Sprachdateien ergänzt (fehlten, Konsole meldete „could not load locales/de.json“) | Deutsch |
| `[standalone]/bob74_ipl/client.lua` | `Simeon.LoadDefault()` und `CriminalEnterpriseSmeonFix.LoadDefault()` auskommentiert (GTA-eigenes PDM-Interior und dessen Umbau) | FM-PDM (`cfx-fm-pdm-interior-ph-v1-sub`) am selben Ort – sonst liegen zwei Autohäuser übereinander |
| `[standalone]/illenium-appearance/shared/config.lua` | `Config.ClothingRooms = {}` (Standard-Polizei-Kleiderzimmer am alten Vanilla-MRPD entfernt) | Umkleiden kommen von `ds_police` (`/pdpunkt`) und `ds_medical` (`/orte`); in der FM-MRPD-Map hing sonst ein „[E] Kleiderzimmer“ im Raum |
| `[qbx]/qbx_garages/config/server.lua` | Job-Garage `police` entfernt | Dienstfahrzeuge über den Fuhrpark von `ds_police` (`/pdpunkt`); die Qbox-Garage lag am alten Vanilla-MRPD und zeigte in der FM-Tiefgarage zwei Kegel |
| `[ox]/ox_inventory/data/items.lua` | Item `radio`: „Funkgerät“, 350 g, nicht stapelbar, öffnet `ds_funk` (export `ds_funk.benutzen`) | `qbx_radio` entfernt, eigenes Funkgerät `ds_funk` |
| `[ox]/ox_inventory/data/shops.lua` | YouTool verkauft das Funkgerät (`radio`, 150 $) und das Crew-Tablet (`crew_tablet`, 450 $) | Jedermannfunk (`ds_funk`), Gang-Verwaltung (`ds_gangs`) |
| `[ox]/ox_inventory/data/items.lua` | Item `crew_tablet`: „Tablet“, 600 g, öffnet das Crew-Tablet (export `ds_gangs.tablet`) | `ds_gangs` |
| `[ox]/ox_inventory/data/items.lua` | Item `frachtkiste` (versiegelte Kiste, Server-Export `ds_firmen.frachtkiste` zum Aufbrechen) | Logistik zwischen Firmen (`ds_firmen`) |
| `[ox]/ox_inventory/data/items.lua` | Item `aufzugkarte` (Schlüsselkarte mit Code in den Metadaten) | Aufzug-Etagen mit Karte (`ds_aufzug`) |
| `[qbx]/qbx_core/config/server.lua` (`sendPaycheck`) | Kein Staats-Gehalt für Personal im übernommenen Betrieb (`exports.ds_firmen:BetriebsDienst`) – den Lohn zahlt die Firma | Firmen 2.0 Phase 6b (LS Customs als Spielerfirma), sonst doppelter Lohn |
| `[qbx]/qbx_customs/server/main.lua` | Tuningteile bezahlt `exports.ds_mechaniker:TeileBezahlen` (Konto des Arbeitgebers: Stadt oder Firma); Tunen in einer Werkstatt eines anderen Betreibers gesperrt (`DarfHierArbeiten`) | Firmen 2.0 Phase 6b |
| `[ox]/ox_inventory/data/items.lua`, `web/images/getreide.png`, `saatgut.png`, `tierfutter.png` | Items Getreide, Saatgut, Tierfutter (Icons aus `scripts/item_icons/set_landwirtschaft.py`) | Lieferkette Hof → Mühle (`ds_firmen` Phase 8) |
| `[voice]/pma-voice/shared.lua` | Fünf Sprechstufen mit deutschen Namen: Flüstern 1,5 · Leise 2,5 · Normal 4 · Laut 7 · Rufen 12 (Native-Audio-Einheiten); Standard in `voice.cfg` auf Stufe 3 | Feinere Abstufung, Rufen trägt weiter |
| `[qbx]/qbx_customs/client/zones.lua`, `server/main.lua` | Tuning-Plätze der Werkstätten aus `ds_mechaniker` (`GlobalState.ds_tuningzonen`, Punkt „Tuning-Platz“ in `/werkstattpunkt`) als zusätzliche Zonen hinter den festen; Zonen-Index statt lib.zones-ID | Tuner-Werkstatt, Rusty Garage u. a. haben keine eigene Customs-Zone |
| `[qbx]/qbx_core/config/server.lua` | `sendPaycheck`: kein Arbeitslosengeld (`unemployed`) für Inhaber/Mitglieder einer aktiven Firma (`ds_firmen:HatFirma`) | Einkommen kommt aus Firmenlohn bzw. Geschäftsführergehalt |
| `[ox]/ox_inventory/data/items.lua`, `shops.lua`, `web/images/defibrillator.png`, `adrenalin.png`, `leichensack.png`, `notfallrucksack.png`, `rollstuhl.png` | Items Defibrillator, Adrenalin, Leichensack, Notfallrucksack (Knopf „Abstellen“), Rollstuhl; im Materialschrank (Medicine) | Notfallversorgung (`ds_medical`) |
