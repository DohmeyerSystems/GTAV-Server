# Test-Checkliste (Ingame)

Für die Testrunde nach den großen Updates: Körperpflege, Kochen, Grundstück, Handy Phase 3, Dienst-Tablet und Kriminalität.
Abhaken mit `[x]`. Fehler bitte mit **Nummer, kurzer Beschreibung und F8-Konsole bzw. Server-Konsole** melden, z. B. „B4: Dusche – Animation fehlt, Konsole: …“.

**Zeichen:** ⚠ = vorab unsicher, bitte genau hinsehen · 👥 = braucht einen zweiten Spieler, vorerst überspringen

---

## 0. Vorbereitung

- [X] **0.1** Server aktualisieren: `sudo ./scripts/sync.sh`, dann den Server neu starten. Ein Neustart ist sicherer als einzelne Restarts, weil sich Items und Datenbanktabellen geändert haben.
- [X] **0.2** Server-Konsole beim Start: **keine roten Fehler** bei `ds_alltag`, `ds_immobilien`, `ds_firmen`, `ds_handy`, `ds_diensttablet`, `ds_krimi`, `ds_medical`, `ds_mechaniker`, `ds_vehicleshop`, `ox_inventory`, `qbx_smallresources`, `qbx_hud`
- [X] **0.3** F8-Konsole nach dem Einloggen: keine `SCRIPT ERROR`
- [X] **0.4** **Alleine testen:** In `ds_krimi/config.lua` vorübergehend alle Werte unter `Config.Polizei` auf `0` setzen und danach `restart ds_krimi`. **Nach dem Test wieder zurücksetzen!**

Nützliche Befehle (Team): `/giveitem [ID] [Item] [Menge]`, `/setjob [ID] [Job] [Rang]`, `/givemoney [ID] cash [Betrag]`, `/tpm` (zum Wegpunkt), `/id` (eigene ID).

---

## A. HUD

- [X] **A1** Ringe für Hygiene (hellblau) und Blase (gelb) erscheinen. Hygiene unter 60 oder Blase über 40 erreichst du schneller durch Sprinten und Trinken.
- [X] **A2** Die übrigen Ringe, der Tacho und das Kompassband laufen wie vorher.

## B. Körperpflege (`ds_alltag`)

- [X] **B1** `/alltag` → „Öffentliche Toilette hier setzen“ vor einer Toilette (z. B. 24/7, Tankstelle). Das Target-Auge zeigt „Toilette benutzen ($1)“.
- [X] **B2** Toilette benutzen: Geld wird abgezogen, Blase geht auf 0 und ein Fortschrittsbalken erscheint. ⚠ Animation männlich und weiblich prüfen.
- [X] **B3** `/alltag` → öffentliche Dusche setzen und benutzen: Hygiene geht auf 100, Blut und Schmutz verschwinden. ⚠ Steht die Figur in der Dusche? Kommt Wasser? Läuft die Animation?
- [X] **B4** In einer Wohnung mit Möbel-Dusche, Badewanne, Toilette und Waschbecken (`/einrichten`) die Funktion am Möbel testen. ⚠ Blickrichtung in Dusche und Wanne.
- [X] **B5** `/ausstattung` in einem möblierten Innenraum: Bad-Einbauten setzen (vor Toilette und Waschbecken stehen; in Dusche und Wanne hineinstellen, Blick nach draußen). Danach benutzen.
- [X] **B6** Hygiene unter 20: Hinweis kommt, für andere sind Fliegen um die Figur sichtbar (👥).
- [X] **B7** Blase ab 90: Sprinten ist gesperrt. Bei 100 kommt die „Malheur“-Meldung, die Hygiene fällt auf 10.
- [X] **B8** Getränk trinken (z. B. Wasser): Die Blase steigt um etwa 12.

## C. Kochen (`ds_alltag`, `ds_firmen`)

- [X] **C1** Im 24/7 gibt es Zutaten zu kaufen (Ei, Nudeln, Hack, Steak …), und die Icons werden angezeigt.
- [X] **C2** Am Herd (Möbel oder `/ausstattung` → Herd) erscheint „Kochen“ mit Rezeptliste. Fehlende Zutaten sind grau.
- [X] **C3** Minigame Spaghetti Bolognese: Schneiden (Leertaste), Braten (Leertaste halten, **E** bei „Wenden!“), Rühren (A/D), Abschmecken. Das Ergebnis zeigt 1–3 Sterne.
- [X] **C4** Das Gericht im Inventar zeigt die Beschreibung „★★☆ Selbst gekocht von …“.
- [X] **C5** Absichtlich anbrennen lassen (dauerhaft zu heiß): Es entsteht „Verkohltes Essen“.
- [X] **C6** Esc innerhalb von 8 s: Die Zutaten kommen zurück.
- [X] **C7** Gericht essen: Hunger steigt, 3 Sterne bauen zusätzlich Stress ab. ⚠ Wie sieht der **Teller in der Hand** aus?
- [X] **C8** Grill im Garten (Möbel) und ein öffentlicher Grill in der Welt (z. B. Strand Vespucci): „Grillen“ erscheint **nur einmal** im Menü.
- [X] **C9** Firma Imbiss/Restaurant (`/firmenadmin`, dann Dienst beginnen): An der Küche läuft bei Burger und Spaghetti das Minigame, beim Bier der Fortschrittsbalken.
- [X] **C10** Burger aus dem Laden oder der Firma ist weiterhin essbar.

## D. Grundstück (`ds_immobilien`)

- [X] **D1** Als Makler oder Admin: Tür-Menü → „Makler: Objekt verwalten“ → „Grundstück“ → „Grenze ziehen“. Ecken ablaufen und mit **E** setzen, **Rücktaste** nimmt eine zurück, **Enter** speichert. Grüne und blaue Linien sind sichtbar.
- [X] **D2** Überschneidung mit einem Nachbargrundstück wird abgelehnt. Nachbargrenzen werden rot angezeigt.
- [X] **D3** Ein alter Garten mit Radius ist automatisch ein Achteck.
- [X] **D4** Als Besitzer im Garten `/einrichten`: Die Grenze wird angezeigt, Gartenmöbel nur innerhalb.
- [X] **D5** „Tor einrichten“ → auf ein Gartentor zielen → **E**. Das Tor ist abgeschlossen. ⚠ Prüfen, ob Flügel- und Schiebetore gesperrt sind.
- [X] **D6** Tor per Target-Auge und per **Pos1** (Fernbedienung, auch im Auto) auf- und zuschließen. ⚠ Öffnet sich ein Schiebetor nach dem Aufschließen?
- [X] **D7** „Objekte entfernen“ → auf Busch oder Mülltonne zielen → **E**: Das Objekt ist weg, auch nach erneutem Einloggen. „Entfernte Objekte“ → wiederherstellen.

## E. Handy – neue Apps (`ds_handy`)

Alle Apps zuerst im **App Store** laden (über WLAN zu Hause kostenlos).

- [X] **E1** **Garage:** Eigene Fahrzeuge mit Status, Zustand und Papieren werden angezeigt. „Orten“ setzt einen Wegpunkt. ⚠ Funktioniert das GPS bei einem draußen abgestellten Auto?
- [X] **E2** **Arbeit:** Job, Laufbahn, Bewerbungen und Stellenangebote werden angezeigt. Eine Bewerbung vom Handy senden: Die Antwort kommt per Mail.
- [X] **E3** **Dienste** (`/setjob [ID] police 0`, dann Dienst beginnen): Notrufe erscheinen. Übernehmen setzt Status 3 und einen Wegpunkt, der Status ist auch im MDT (F7) sichtbar.
- [X] **E4** **Taxi** ohne Fahrer im Dienst: „Taxi rufen“, das NPC-Taxi kommt. ⚠
- [X] **E5** **Taxi** mit Fahrer (👥): Bestellen, Fahrer nimmt in Dienste-App oder Dienst-Tablet an, Kunde sieht Name und Nummer.
- [X] **E6** **Marktplatz:** Anzeige mit Foto aufgeben, ansehen, löschen.
- [X] **E7** **Birdy:** Profil anlegen, Beitrag mit Foto schreiben, liken, antworten, löschen (Antworten verschwinden mit).
- [X] **E8** **Weazel News:** `/setjob [ID] reporter 0` → Stift-Symbol → Artikel als Eilmeldung schreiben: Die Mitteilung erscheint.
- [X] **E9** Ohne WLAN ist bei Bildern „Foto laden · 0,3 MB“ zu sehen, das Datenvolumen sinkt.

## F. Dienst-Tablet (`ds_diensttablet`, Taste F4)

- [X] **F1** `/setjob [ID] ambulance 0` + Dienst: **F4** öffnet das Tablet, die Tablet-Animation ist zu sehen. F4 öffnet nicht zusätzlich das Werkstatt-Tablet.
- [X] **F2** Status 1–6 setzen, Schwarzes Brett: Aushang schreiben und löschen.
- [X] **F3** Einsätze: Sich selbst bewusstlos machen (`/bewusstlos` bzw. Testhilfe) und den Notruf absetzen, dann zweiter Charakter oder 👥: Einsatz erscheint, übernehmen.
- [X] **F4** Patientenakten: Suchen, Eintrag schreiben, Eintrag erscheint.
- [X] **F4b** Eigenen Eintrag „bearbeiten“ → Text ändern → Speichern. Darunter steht „Geändert … von …“, „1 frühere Fassung“ zeigt den alten Text. Fremde Einträge haben (ohne Leitung) keinen Bearbeiten-Link.
- [X] **F5** Untersuchung (👥): Vitalwerte und Verletzungen werden angezeigt, „In Akte übernehmen“ funktioniert.
- [X] **F6** Rechnungen: „Personen in der Nähe“ (👥), Vorlage wählen, Rechnung stellen, stornieren.
- [X] **F7** `/setjob [ID] taxi 0` + Dienst, im Fahrzeug: Taxameter starten, fahren, der Betrag steigt (auch bei geschlossenem Tablet rechts sichtbar). Beenden → „Bar kassiert“ → Eintrag im Fahrtenbuch.
- [X] **F8** `/setjob [ID] cardealer 0` + Dienst: Katalog mit Suche und Kategorie. Verkauf an Kunden (👥), danach Eintrag im Verkaufsbuch.
- [X] **F9** `/setjob [ID] realestate 0` + Dienst: Objektliste mit Navi.

## G. Kriminalität (`ds_krimi`)

Vorher **0.4** erledigen, also `Config.Polizei` auf 0 setzen.

- [X] **G1** `/krimi` → Geldwäscher an einem passenden Ort setzen. Der NPC steht da und raucht.
- [X] **G2** `/giveitem [ID] black_money 5000` → am Geldwäscher „Geld waschen lassen“: 30 % Gebühr, Bargeld kommt. Das Tageslimit von $25.000 greift.
- [X] **G3** Geldwäscher → „Ware kaufen“: Samen, Kokain-Ziegel und Laptop mit Schwarzgeld kaufen, das Tageslimit greift.
- [X] **G4** Cannabis-Samen benutzen (draußen, auf Erde/Gras): Die Pflanze erscheint. ⚠ Prüfen, ob die Pflanzen-Modelle sichtbar sind.
- [X] **G5** Pflanze gießen (Item `water`) und düngen. „Pflanze ansehen“ zeigt Wachstum und Wasser. Zum Testen evtl. `Config.Pflanzen.wachstumMin` auf 3 setzen.
- [X] **G6** Ernten: Blüten und eventuell ein Samen. Nach Server-Neustart sind Pflanzen noch da.
- [X] **G7** Feinwaage (YouTool) benutzen: Gras abpacken (Tütchen im 24/7). Kokain strecken (Backpulver im 24/7).
- [X] **G8** Passanten mit dem Target-Auge → „Etwas anbieten“: Kauf, „Kein Interesse“ oder Polizeiruf. Jede Person nur einmal. ⚠ Erscheint die Option überhaupt an Passanten?
- [X] **G9** Mit Schusswaffe in der Hand an der Kasse eines 24/7 → „Kasse ausrauben“. Beute in Schwarzgeld, Alarm im MDT bzw. in der Dienste-App, Kasse danach 30 Min. leer.
- [X] **G10** Tresor im Laden mit Bohrmaschine aufbohren, mit Geschicklichkeitstest. ⚠ Bohr-Animation.
- [X] **G11** `/krimi` → Hehler-Abgabe setzen. Mit dem Hehler sprechen: Auftrag mit Modell und Wegpunkt. Passendes NPC-Auto knacken (Dietrich) und kurzschließen, an der Abgabe **E** drücken. Bezahlung je nach Zustand. Ein eigenes zugelassenes Auto wird abgelehnt.
- [X] **G12** `/krimi` → Bank am Hacking-Panel einer Fleeca setzen, dann Schließfächer. Mit Laptop hacken (mhacking-Minispiel). ⚠ Öffnet sich die **Tresortür** nach 60 s sichtbar? Schließfächer aufbohren.
- [X] **G13** Beim Respawn im Krankenhaus gehen Drogen, Schwarzgeld und Laptop verloren.
- [ ] **G15** Juwelier: `/krimi` → „Juwelier“ setzen, dann mehrere Vitrinen. Mit Waffe in der Hand „Vitrine einschlagen“: Splitter, Animation, Beute (Ring/Kette/Uhr/Diamant mit Icons). ⚠ Läuft die Alarmsirene? Einsatz im MDT? Ohne Waffe kein Einschlagen. Nach 3 Min. Sirene aus, Laden 2 Std. leer.
- [ ] **G16** Beim Hehler „Schmuck anbieten“: Liste mit Preisen, Verkauf gegen Schwarzgeld.
- [X] **G14** **`Config.Polizei` wieder auf die Originalwerte setzen** und `restart ds_krimi`.

---

## H. Gangs und Gebiete (`ds_gangs`, siehe `docs/GANGS.md`)

Vorher: `refresh` und `ensure ds_gangs` (neue Resource), `restart ds_handy`, `restart ds_admin`, `restart ds_karte`, `restart ds_krimi`, `restart ds_medical`, `restart ox_inventory`. Die Gebiete brauchen einen Kartenscan (`/kartescan`).

- [ ] **H1** App Store → **Crew** laden → „Eigene Gang gründen“: Name, Kürzel, Farbe, Konzept (≥ 150 Zeichen) → Senden. Das Team bekommt eine Benachrichtigung.
- [ ] **H2** Admin-Tablet (F10) → **Gangs**: Der Antrag steht mit Badge da. **Ablehnen** mit Grund → Mail im Handy. Neuer Antrag geht erst nach 3 Tagen (zum Testen in der DB `ds_gang_antraege` löschen).
- [ ] **H3** Antrag **genehmigen** → Mail, Crew-App zeigt die Gang, du bist **Boss**. Server-Konsole ohne Fehler.
- [ ] **H4** `/gangs` → Gang → „Versteck hier setzen“. Am Ort per Target-Auge **Lager** und **Kasse** (Bar- und Schwarzgeld ein- und auszahlen). Buchungen erscheinen am Crew-Tablet unter „Kasse“.
- [ ] **H5** Crew-Tablet → Gebiete: Liste der Stadtteile. In einem Gebiet (z. B. Davis) 10 Min. stehen → Einfluss steigt (je 5 Min. +0,4).
- [ ] **H6** Spraydose (YouTool) benutzen → Vorschau an der Wand → **E**. ⚠ Steht das Tag richtig herum an der Wand (nicht gespiegelt/verdreht/liegend)? Sonst `Config.Graffiti.drehung` anpassen und melden. Einfluss +5.
- [ ] **H7** Graffiti-Entferner benutzen (Target-Auge am Tag) → Tag weg, Mitteilung „Eins eurer Tags wurde entfernt“.
- [ ] **H8** Drogen im eigenen Gebiet (≥ 40 Einfluss, notfalls Verfall abwarten bzw. mehrere Tags) verkaufen: Preis +20 %. Karte (Pause-Menü): Gebiet als farbiger Kreis.
- [ ] **H9** 👥 Tablet (F6) → App „Crew“ (oder Item crew_tablet benutzen) → Einladen (Person neben mir oder Handynummer), Annehmen in der Crew-App, Rang ändern, Rauswerfen, Boss übergeben, Austreten.
- [ ] **H9a** Crew-Tablet allein testbar: Übersicht, Gebiete-Filter + Navi, Kasse, Ansage schreiben und löschen. Ohne Gang → „keine Crew eingerichtet“. Crew-App im Handy zeigt nur noch die Kurzinfo.
- [ ] **H10** 👥 Gegnerisches Gangmitglied im Gebiet bewusstlos machen → Einfluss +3.
- [ ] **H11** Admin-Tablet → Gangs → **Auflösen** → alle raus, Tags weg, Gebiete frei.

---

## I. FM-Maps (`[fmfranco]`, siehe dessen README)

Vorher: Server stoppen, Ordner `server-data/cache` löschen, Server starten.

- [ ] **I1** Server-Konsole: „[FM Maps] All good! …“ (grün). Bei Rot steht dort, was fehlt. Keine „You lack the required entitlement“-Fehler.
- [ ] **I2** Rathaus Little Seoul ansehen: `/gewerbeamtsetzen` (oder `/firmenadmin` → „Gewerbeamt hier hinstellen“) und `/arbeitsamtsetzen` an passenden Schaltern im Rathaus.
- [ ] **I3** MRPD: Revierpunkte mit `/pdpunkt` neu setzen (Umkleide, Waffenkammer, Asservaten, Zellen, Garage), Türen mit `/doorlock` (die alten Türen gehörten zum nteam-MRPD).
- [ ] **I0** **`/orte`**: Gruppe → Punkt → „Hinteleportieren“ zeigt den alten Punkt (blaue Markierung, Linie = Blickrichtung). „Hier setzen“ an der richtigen Stelle, danach oben im Menü „Neu starten: …“. Punkt danach geprüft? Wichtig: `sudo ./scripts/sync.sh "Orte gesetzt"`, damit `ds_orte/data/orte.json` gesichert ist.
- [ ] **I4** Medical Center: Respawn nach Bewusstlosigkeit, Dienst, Wache-Punkte (`ds_medical`) – alles mit `/orte` → Krankenhaus setzbar. Aufzüge, Röntgen, MRT, OP-Tisch per **[E]**-Hinweis davor.
- [ ] **I5** Fleeca: Bankschalter, Bankraub (`/krimi` Panel und Schließfächer neu setzen). ⚠ Dreht sich die Tresortür? Wenn nicht: Modellname der Tür melden.
- [ ] **I6** 24/7, LTD, Ammu-Nation: Steht der Verkäufer hinter der Theke (nicht in einem Regal)? Sonst `/orte` → Läden (Verkäufer). Kasse ausrauben erkennt die Kasse?
- [ ] **I7** Friseur, Binco, Suburban, Ponsonbys: Umkleide/Friseurstuhl öffnet sich im Laden.
- [ ] **I8** PDM: Verkäufer, Vorschau-Fahrzeug (kollidiert es mit den Ausstellungsautos?), Auslieferung – `/orte` → Autohaus (PDM).
- [ ] **I9** **`/aufzug`** (z. B. MRPD oder Rathaus): „Neuer Aufzug hier“ vor der Aufzugstür im EG, dann in jede weitere Etage gehen (Treppe/Noclip) → Aufzug → „Etage hier hinzufügen“. Danach als Spieler: [E] am Haltepunkt → Etage wählen → Abblenden, Ankunft vor der Tür der Zieletage, Blick vom Aufzug weg. Eine Etage per „Zugang“ auf `police` + „Nur im Dienst“ stellen → außer Dienst ausgegraut. Danach `sudo ./scripts/sync.sh "Aufzüge angelegt"`.
- [ ] **I9** Umgebung jeder Map: keine fehlenden Gebäude, unsichtbaren Wände oder schwebenden Objekte.
- [ ] **I10** **`/werkstattpunkt`** → Tuner-Werkstatt: alle Punkte vor Ort setzen (Ausparkplatz im Fahrzeug) → „In Betrieb“, Blip erscheint, Stempeluhr/Lager/Spind/Firmenfahrzeuge funktionieren für Mechaniker. Dasselbe für Rusty Garage. Danach Büro-PC einer Werkstatt-Firma → Betriebe: beide „Übernehmen“ möglich (vorher Hinweis „Noch nicht eingerichtet“). Tore: als Inhaber der Betreiber-Firma an der Stempeluhr → „Tore einrichten“ → „Tor eintragen“, auf das Rolltor zielen, [E] → Tor schließt. Mechaniker dieser Firma im Dienst öffnen per Target und [Pos1]; Mechaniker einer anderen Werkstatt bekommen „Nur das Personal dieser Werkstatt“. Steht das Tor trotz „abgeschlossen“ offen → „Richtung umkehren“.

---

## J. Zellen im Revier (`ds_zellen`)

Einrichten geht allein, Einsperren braucht eine zweite Person (gefesselt).

- [ ] **J1** **`/zellen`** im MRPD: „Neue Zelle hier“ mitten in der Zelle (roter Kreis = Bewegungsraum). „Ausgang hier setzen“ vor der Zellentür (grün). Optional Zellentür vorher mit `/doorlock` anlegen, davor stellen → „Tür verknüpfen“.
- [ ] **J2** Zweite Person fesseln, zur Zelle führen → Target **„In Zelle sperren“** (Zelle, Minuten, Grund, „Gegenstände abnehmen“). Person steht in der Zelle, Handschellen ab, oben „Zelle · mm:ss“.
- [ ] **J3** Inventar der Person ist leer; Waffen/Drogen/Schwarzgeld liegen im angezeigten Asservatenfach (Asservatenkammer → Fachnummer). MDT: neuer Eintrag im Strafregister.
- [ ] **J4** Person versucht rauszulaufen/noclip → wird zurückgesetzt. Ausloggen, warten, einloggen → sitzt wieder in der Zelle mit derselben Restzeit.
- [ ] **J5** Zeit abgelaufen oder Target „Aus der Zelle entlassen“ → Person steht am Ausgang, Sachen (ohne Beschlagnahmtes) sind zurück. `/zellen` → Belegung zeigt alles.
- [ ] **J6** Danach `sudo ./scripts/sync.sh "Zellen angelegt"` (sichert `ds_zellen/data/zellen.json`).

## K. Funk (`ds_funk`)

Allein prüfbar: Oberfläche, Kanalwahl, Akku. Empfang, Rauschen und Sprecher-Anzeige brauchen einen zweiten Spieler.

- [ ] **K1** Funkgerät (YouTool 150 $, Polizei-Waffenkammer oder `/giveitem <ID> radio 1`) benutzen oder **Bild↑** → Gerät unten rechts. Ein/Aus, Kanal ‹ › und Eingabe (z. B. `145,5`), Lautstärke.
- [ ] **K2** Als Zivilist Kanal 1–10 → „Geschützter Kanal – keine Berechtigung“. Als Polizist **im Dienst** → Dienstkanäle als Schnellwahl, Status 1–6 setzt den Funkstatus (MDT zeigt ihn), Notruftaste 1 s halten → Notruf in der Leitstelle.
- [ ] **K3** Dienst beenden, während man auf Kanal 2 ist → nach spätestens 10 s „Kein Zugang mehr … Funk getrennt“.
- [ ] **K4** Zwei Spieler auf Kanal 2: Display zeigt „▸ Funkrufname · Name“ des Sprechers, auch bei geschlossenem Gerät als kleine Anzeige über dem Tacho. Einer fährt weit raus (Wüste/Berge) oder in eine Tiefgarage → abgehackt, dann nichts; Sender hört „Kein Netz“-Töne.
- [ ] **K5** Zwei Spieler auf Kanal 145,5: nah klar, ab ~1 km rauschiger, ab ~2 km stark gestört, darüber nichts. Beim Loslassen kurzes Rauschen.
- [ ] **K6** Gefesselt oder bewusstlos → kein Senden/Empfangen. Akku: im Fahrzeug mit laufendem Motor lädt er (⚡), sonst sinkt er langsam; bei 0 % geht das Gerät aus.

## L Sprache (ds_sprache) – braucht zwei Spieler

- [ ] **L1** A sitzt in einem Auto mit geschlossenen Türen und Scheiben, B steht daneben: B hört A dumpf und leiser. Fenster runter oder Tür auf → sofort normal. Beide im selben Auto → normal.
- [ ] **L2** A im Gebäude (MLO/Interior), B draußen vor der Tür: dumpf. Beide drinnen → normal.
- [ ] **L3** A in einem Polizeiauto (Fahrer), **Bild↓** halten und sprechen: B hört A in ~50 m mit Lautsprecher-Klang. Loslassen → normale Reichweite. Auf der Rückbank oder in einem Zivilauto → nichts.
- [ ] **L4** Team: `/buehne` → Mikrofon aufstellen. Draufstellen → Hinweis „[Bild↓] Ins Mikrofon sprechen“, halten → große Reichweite. `/buehne` → Löschen.
- [ ] **L5** A fesseln, Target „Knebeln“ → A nur noch direkt daneben als Murmeln hörbar. „Knebel abnehmen“ oder Handschellen ab → wieder normal.
- [ ] **L6** A bewusstlos oder taucht unter → nicht mehr zu hören. Wiederbelebt/aufgetaucht → normal.
- [ ] **L0** **^** drücken → Meldung „Flüstern/Normal/Rufen · x m“ und ein Kreis am Boden für 2,5 s. Bild↓ im Polizeiauto halten → Klicken + leises Rauschen (nur für dich), Kreis 60 m bleibt sichtbar; Loslassen → Klicken, Rauschen aus.
- [ ] **L7** Funk: A und B auf demselben Kanal, A im geschlossenen Auto → Funk bleibt klar (nicht gedämpft).

## M Streifenwagen (ds_streife, ds_mdt) – allein testbar

Vorher: `refresh`, `ensure ds_streife`, `restart ds_mdt`, `restart ds_police`, `restart ds_vehiclekeys`. Polizei im Dienst, Streifenwagen aus dem Fuhrpark.

- [ ] **M1** F7 zu Fuß draußen → Meldung „gibt es im Streifenwagen und am Laptop im Revier“. Im Streifenwagen und am Laptop im Revier öffnet sich das MDT.
- [ ] **M2** Num 5 (oder Y → Streife → Scanner) → Panel rechts. Hinter ein NPC-Auto fahren → Kennzeichen vorn mit „Kein Eintrag“, eigenes Privatauto davor parken → „Keine Auffälligkeit“.
- [ ] **M3** Im MDT eine Fahrzeug-Fahndung auf das eigene Privatauto anlegen, nach 90 s wieder ranfahren → roter Treffer, Doppelton, Meldung, Eintrag unter „Letzte Treffer“. Num 8 → MDT öffnet direkt die Fahrzeugabfrage.
- [ ] **M4** Privatauto ohne Versicherung bzw. mit abgelaufener HU → oranger/gelber Treffer.
- [ ] **M5** NPC-Auto kurzschließen, 10 Min. warten (Carjacking: 1 Min.), mit dem Streifenwagen dahinter → „Als gestohlen gemeldet“.
- [ ] **M6** Num 9 hinter einem Auto → Meldung „an die Leitstelle gemeldet, Status 4“ mit Abfrageergebnis, Kontrolle-Leiste mit Zeit. MDT → Leitstelle zeigt „Verkehrskontrolle“, Kollegen sehen Kartensymbol (Streifenwagen, blau). Num 9 erneut (auch zu Fuß) → Ergebnis + Notiz → Status 1. MDT → Fahrzeugabfrage des Kennzeichens → „Verkehrskontrollen“ mit dem Eintrag.
- [ ] **M7** Am Heck des Dienstfahrzeugs Target „Einsatzausrüstung“ → Leitkegel nehmen: Kegel in der Hand, halbtransparente Vorschau am Boden. Mausrad dreht, [E] stellt ab. 3 Kegel aufstellen, einen mit dem Auto umfahren (Kegel kippen). Target „Einsammeln“ → wieder in der Hand → am Heck „Zurücklegen“ → Vorrat wieder voll.
- [ ] **M8** Fackel aufstellen → Flamme und rotes Flackerlicht (nachts testen). Einsammeln = löschen (kommt nicht zurück). Nach 15 Min. verschwindet sie von selbst.
- [ ] **M9** Nagelband auslegen (quer zur Straße drehen) und mit einem Auto drüberfahren → Reifen platt (Reifen prüfen über ds_mechaniker zeigt „platt“).
- [ ] **M10** Verband / Munition aus dem Kofferraum nehmen → Items im Inventar, Vorrat sinkt. „Auffüllen“ weg von der Wache → Fehlermeldung, am Fuhrpark → alles voll.
- [ ] **M11** Im Streifenwagen Y → Streife → Waffenhalterung → Schrotflinte entnehmen (geladen, Seriennummer POL-Kennzeichen). Karabiner mit Rang 0 gesperrt. Fahrzeug im Fuhrpark zurückgeben → abgelehnt („fehlt noch in der Halterung“). Zurücklegen → Rückgabe klappt.
- [ ] **M12** Im Streifenwagen (Fahrer): Q → Blaulicht ohne Ton. R mehrfach → Wail, Yelp, Priority, aus. E halten → Presslufthorn (keine normale Hupe, GTA-Sirene springt nicht an). Q aus → Ton aus. Aussteigen → Blaulicht läuft weiter.
- [ ] **M13** Nachts: Num 1 Flutlicht nach vorn, Num 3 Seitenlicht links/rechts, Num 2 Suchscheinwerfer → Kamera drehen, Lichtkegel folgt (Fahrer und Beifahrer).
- [ ] **M14** Num 4 → Radar oben mittig: eigene Geschwindigkeit, vorn/hinten Ziel + schnellstes. Hinter einem fahrenden NPC → Werte passen ungefähr zum eigenen Tacho. Num 6 → „Festgehalten“. Danach Num 9 (Kontrolle) beim selben Auto → Meldung und Protokoll enthalten „Radar: … km/h“.
- [ ] **M15** 👥 Zweiter Spieler hört Sirene/Horn und sieht Blaulicht und Lichtkegel.

## N Firmen 2.0 (ds_firmen Phase 3)

Vorher: Backup (`scripts/backup-db.sh`), `refresh`, `restart ds_firmen`, `restart ds_diensttablet`, `restart ds_immobilien`. Konsole: „Migration 1/2/3 ausgeführt“, keine roten Fehler. Danach `sudo ./scripts/setup-web-db.sh` (Website-View).

- [ ] **N1** Bestehende Firma: Büro-PC am Standort → Übersicht mit Konto, Personal, Pacht, Lager. Personal und Ränge sind übernommen (Rollen mit gleichen Namen und Löhnen), Mitarbeiter haben dieselben Rechte wie vorher.
- [ ] **N2** Gewerbeamt → Firma gründen → Kurierdienst, Name „Test Kurier“ (Live-Prüfung „frei“), „LSPD Kurier“ (gesperrt), Sitz „ohne“ → Startkapital 1000 → Gründen. Geld weg, Firmenkonto 1000, Firma im Umschalter.
- [ ] **N3** Gewerbeamt → Business-Center → Test Kurier: Tagespass $50 vom Firmenkonto, Büro-PC-Modus. Erneut öffnen: kein zweiter Abzug.
- [ ] **N4** Unterwegs `/firma` bzw. F4 → Tablet-Modus (Übersicht, Kasse, Firma). Personal/Rollen fehlen und werden serverseitig abgelehnt.
- [ ] **N5** Rolle bearbeiten: Rechte an/aus, speichern. Mitarbeiter mit dieser Rolle sieht sofort andere Bereiche/Tresen-Optionen.
- [ ] **N6** Zweite Firma mit Sitz in eigener Immobilie gründen → drinnen `/firma` = Büro-PC.
- [ ] **N7** Firma aufgeben → Name wieder frei, Firma verschwindet aus Website und Umschalter.
- [ ] **N8** 👥 Einstellen (Person daneben stimmt zu), Rolle zuweisen, entlassen; Mitarbeiter kann nicht über sich selbst befördern. Kassieren über das Tablet.

## Firmen 2.0 – so testet ihr O bis W (Phase 12)

**Testserver:** In `server.cfg` `setr ds_firmen_testmodus 1` setzen und neu starten – **nur auf einem Testserver**, der Testmodus erzeugt Testgeld und Waren aus dem Nichts. Auf dem Live-Server bleibt der Wert `0`. Das Protokoll funktioniert auch ohne Testmodus.

**Ergebnisse festhalten:** `/testprotokoll` zeigt alle Punkte O–W mit Fortschritt je Abschnitt. Punkt antippen → Bestanden, Fehler melden (mit Beobachtung), Übersprungen. Die Ergebnisse gelten für das ganze Team. Zum Schluss „Bericht speichern“ (oder `/testbericht`) → `resources/[ds]/ds_firmen/testbericht.md` an die Entwicklung schicken (Fehler stehen oben).

**Abkürzungen (`/firmentest …`, Team, nur im Testmodus):**

| Befehl | Wozu | Hilft bei |
|---|---|---|
| `firma <branche>` | Testfirma mit 50.000 $ Testgeld; Fläche an deiner Position (falls die Branche eine braucht), Großhandelsware im Lager, Verkaufspreise, Speisekarte (Gastro) | alle Abschnitte – keine Gründung, kein Gewerbeamt nötig |
| `npc` | Kundenanfrage sofort statt alle 12 Minuten | S1–S6, W9 |
| `bewerbung` | Teststelle + Bewerbung einer Testperson | W4–W8 (alleine) |
| `anlass <firmaId>` | du darfst eine fremde Firma sofort bewerten | T9–T12 |
| `faellig pacht\|kredit\|vertrag\|frist\|auftrag` | Termin der eigenen Firma auf jetzt, danach `/firmentakt …` | S (Kredite), T5–T8, U, Pacht |
| `ruf <0–100>` | Ruf setzen (Preise der Kundenaufträge, Sterne) | S |
| `aufraeumen` | alle Testfirmen auflösen (Testgeld verschwindet), Testflächen und Testbewerbungen löschen | nach dem Test |

Branchen-Schlüssel: `/firmentest firma` ohne Branche zeigt die Liste. Echte Abläufe (Gründung im Gewerbeamt, Verkauf an die Stadt) trotzdem einmal ohne Abkürzung testen – dafür sind die Punkte selbst da.

## O Firmen 2.0 Phase 4 (Finanzen, Kunden, Angebote, Aufträge, Rechnungen)

Vorher: Backup (`scripts/backup-db.sh`), `refresh`, `restart ds_billing`, `restart ds_firmen`. Konsole: „Migration 4/5/6/7 ausgeführt“, keine roten Fehler. Bestehende Rollen haben neue Rechte nach `Config.RechteErgaenzung` bekommen (im Rollen-Editor prüfen).

- [ ] **O1** Büro-PC → Finanzen: Kontostand stimmt mit der Bank-App überein, Journal zeigt „Eröffnungssaldo“ (bestehende Firma) bzw. „Startkapital“ (neue Firma), Abgleich-Hinweis fehlt.
- [ ] **O2** Einzahlen $500 von der Bank → Bestätigen → Bank −500, Firmenkonto +500, Journal-Eintrag. Doppelklick auf „Jetzt ausführen“ → nur eine Buchung.
- [ ] **O3** Am Tresen etwas verkaufen (Selbstbedienung oder Kasse) → Journal „Verkauf“ mit „davon USt.“, GuV der aktuellen Woche steigt.
- [ ] **O4** In der Bank-App direkt $100 vom Firmenkonto abheben → Büro-PC zeigt „Abgleich: $100 abgebucht …“. `/firmenabgleich` (Team) nennt die Firma.
- [ ] **O5** Kunden → Firma suchen und hinzufügen. Überweisen an diese Firma $200 → beide Firmenkonten und beide Journale stimmen.
- [ ] **O6** Angebot mit zwei Positionen anlegen, Summe passt, Senden → Mail im Handy des Kunden (bzw. Inhabers). „Angenommen“ + Auftrag anlegen → Auftrag erscheint unter Aufträge.
- [ ] **O7** Auftrag: In Arbeit nehmen → Zur Abnahme → Abnehmen & abschließen → Rechnung stellen. Status „Abgerechnet“, Rechnung unter Rechnungen → Ausgang.
- [ ] **O8** Rechnung an eine Firma (eigene Zweitfirma) → in der Zweitfirma Rechnungen → Eingang → Bezahlen → Ausstellerfirma +90 % (10 % USt. an den Staat).
- [ ] **O9** Rechnung stornieren → Auftrag wieder „Abgeschlossen“, Kunde bekommt Storno-Mail.
- [ ] **O10** Rolle mit Tageslimit $100 und Recht „Auszahlen“: $150 → abgelehnt, $80 → ok, weitere $30 → abgelehnt.
- [ ] **O11** 👥 Kunde (Person) zahlt die Rechnung per `/rechnungen` → Firmenkonto +Betrag−USt., Journal „Rechnung bezahlt (Kunde)“, Auftrag „Bezahlt“.
- [ ] **O12** 👥 Mitarbeiter am Tablet: sieht nur eigene Aufträge, kann Status setzen, fremde nicht. Person als Kunde anlegen (sie stimmt zu, Handynummer wird übernommen).

## P Firmen 2.0 Phase 5 (Lager, Einkauf bei Firmen, Filialen, Fuhrpark)

Vorher: Backup (`scripts/backup-db.sh`), `refresh`, `restart ds_firmen`, `restart ds_vehicleshop`. Konsole: „Migration 8/9/10/11 ausgeführt“, keine roten Fehler.

- [ ] **P1** Bestehende Firma: Lager-Tab zeigt Bestand aus Lager und Regal; Ladenpreise sind die alten Regalpreise. Selbstbedienung am Tresen verkauft weiter zu diesen Preisen.
- [ ] **P2** Lager am Standort öffnen, Ware einlegen und herausnehmen → beide Bewegungen mit deinem Namen unter „Lagerbewegungen“.
- [ ] **P3** Rolle ohne „Ware entnehmen“: Einräumen geht, Herausnehmen wird abgelehnt (Hinweis).
- [ ] **P4** Inventur (Fläche wählen) → „Anfangsbestand“. 2 Stück aus dem Lager nehmen, dann erneut Inventur: keine Abweichung (die Entnahme ist gebucht). Ware per Admin-Befehl aus dem Lager löschen → nächste Inventur zeigt die Differenz.
- [ ] **P5** Artikel bearbeiten: Mindestbestand über den Bestand setzen → Übersicht/ Lager zeigen „unter Mindestbestand“.
- [ ] **P6** Einkauf → Großhandel mit Lieferfläche → Ware im gewählten Lager, Buchung „Großhandel“, EK im Artikel.
- [ ] **P7** Zweitfirma (z. B. Brauerei) setzt Firmenpreis für Bier. Erste Firma: Einkauf → Bei Firmen bestellen → Warenkorb → senden. Zweitfirma: Eingehende Bestellungen → Annehmen → Liefern → Ware wechselt das Lager, Rechnung erscheint beim Käufer unter Rechnungen → Eingang → bezahlen.
- [ ] **P8** Liefern mit zu wenig Bestand → Meldung, nichts bewegt, keine Rechnung.
- [ ] **P9** Standorte → freie Fläche kaufen → Punkte (Tresen, Lager, Büro-PC, Arbeitsplatz) an der Filiale funktionieren, Shop der Filiale verkauft aus ihrem eigenen Regal. Rückgabe mit Ware → abgelehnt; leer → 50 % aufs Firmenkonto.
- [ ] **P10** Autohaus: Fahrzeug → „Auf Firma kaufen“ → Firmenkonto belastet, Fahrzeug im Fuhrpark, Halter = Inhaber.
- [ ] **P11** Eigenes Fahrzeug einbringen → Fuhrpark. Am Firmenparkplatz einparken und wieder ausparken → Schlüssel-Hinweis.
- [ ] **P12** 👥 Fahrzeug einem Mitarbeiter zuweisen → nur er (und Fuhrpark-Verwalter) bekommt beim Ausparken / am Büro-PC den Schlüssel; ein anderer Mitarbeiter bekommt „kein Schlüssel“.

## Q Firmen 2.0 Phase 6a (Restaurant, Logistik)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ox_inventory` (neues Item `frachtkiste`), `restart ds_firmen`. Konsole: „Migration 12 ausgeführt“.

- [ ] **Q1** Imbiss: Lager → Burger und eCola bearbeiten → „Auf der Speisekarte“ (Speisen/Getränke). Service zeigt beide mit Preis.
- [ ] **Q2** Im Dienst im Lokal: Service → 2× Burger („ohne Zwiebeln“), 1× eCola, Tisch 4 → An die Küche. Zweites Personal sieht den Bon sofort in der Küche.
- [ ] **Q3** Küche: Zubereiten → Fertig melden ohne Burger im Inventar → Meldung „Es fehlt …“. Burger kochen, eCola im Lager → Fertig melden klappt, eCola im Lagerjournal.
- [ ] **Q4** Service → Servieren (ohne Gast) → Gerichte beim Kellner. Tisch 4 abrechnen ist danach unter „Offene Tische“.
- [ ] **Q5** 👥 Gast am Tisch: Bon mit Gast → Servieren → Gerichte beim Gast. Abrechnen sofort mit $5 Trinkgeld → Gast bestätigt, Firmenkonto + Summe − 10 % USt., Kellner +$5.
- [ ] **Q6** 👥 Abrechnen als Rechnung → Gast hat sie unter /rechnungen; bezahlen → Firmenjournal „Rechnung bezahlt“.
- [ ] **Q7** Bon nach „fertig“ stornieren → Gerichte wieder im Lager.
- [ ] **Q8** Spedition gründen (Branche „Spedition / Logistik“). Brauerei verkauft Bier an eine Firma (Phase 5) → Eingehende Bestellung → „Per Spedition“ → Spedition, $150.
- [ ] **Q9** Spedition: Logistik → Annehmen → zum Lager der Brauerei → Abholen → Frachtkiste im Inventar (Gewicht passt), Brauerei-Lager weniger.
- [ ] **Q10** Zum Lager des Käufers → Zustellen → Ware im Käuferlager; Käufer hat Warenrechnung, Brauerei hat Frachtrechnung im Eingang.
- [ ] **Q11** Zweite Fracht abholen, Kiste im Inventar benutzen → Abfrage → Inhalt im Inventar, alle drei Firmen bekommen eine Meldung, Bestellung „verloren“.
- [ ] **Q12** Frachtauftrag zurückziehen (vor Abholung) → Bestellung wieder offen, direkt liefern möglich.

## R Firmen 2.0 Phase 6b (Werkstatt-Übernahme)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, **Server neu starten** (`qbx:max_jobs_per_player` ist jetzt 2 – Convars greifen erst nach dem Neustart). Konsole: „Migration 13 ausgeführt“. Test-Charakter mit eigenem Job (z. B. `/setjob [ID] police 0`), nicht `mechanic`.

- [ ] **R1** Gewerbeamt: Firma gründen, Branche „Kfz-Werkstatt“, ohne Gewerbefläche, Startkapital ≥ 200.000. Rollen-Vorlage: Auszubildende/r, Mechaniker/in, Meister/in, Werkstattleitung.
- [ ] **R2** Büro-PC (Business-Center) → Betriebe → LS Customs Burton übernehmen → $180.000 vom Firmenkonto, Journal „Betriebe“, Karte „eigener Betrieb“. Standorte zeigt die Pacht inkl. $1.800.
- [ ] **R3** Burton, Stempeluhr: „[E] Stempeluhr“ sichtbar (auch ohne Job), Titel „… · Firmenname“ → Dienst beginnen → Job Mechaniker, Rang „Meister/in“ (Inhaber), im Dienst; F4 öffnet das Werkstatt-Tablet, Kontostand = Firmenkonto.
- [ ] **R4** Lager Burton öffnen geht. Nach Sandy fahren: Lager/Fahrzeuge dort nicht sichtbar; über ox_inventory erzwungen → „gehört einem anderen Betrieb“.
- [ ] **R5** Großhandel: Teil kaufen → Firmenkonto belastet, Journal „Großhandel“ mit deinem Namen. Teilebestellung (Lieferung) → nur Burton als Ziel; Lieferung kommt im Lager Burton an.
- [ ] **R6** Reparatur in der Halle Burton bis 100 %, Rechnung über das Tablet an dich selbst → Rechnung „Firmenname“, bezahlen → Journal „Rechnung bezahlt“ inkl. 10 % USt.
- [ ] **R7** Tuning im LS-Customs-Menü in Burton → Teil vom Firmenkonto. In Sandy (Staat) Tuning-Menü: abgelehnt.
- [ ] **R8** Nach 10 Min. Dienst: Lohn kommt von der Firma (Journal „Löhne“), **kein** Qbox-Gehalt „Paycheck“ zusätzlich.
- [ ] **R9** Stempeluhr → Dienst beenden → wieder Polizei als Hauptjob, Job „mechanic“ weg (`/job`). Dasselbe über Büro-PC „Dienst beenden“ und Werkstatt-Tablet.
- [ ] **R10** Im Dienst Verbindung trennen (F8 `quit`), neu einloggen → wieder Polizei, kein Mechaniker-Job. Dasselbe mit `restart ds_firmen` während des Dienstes.
- [ ] **R11** Rollen → Rolle bearbeiten → „Rang in der übernommenen Werkstatt“ ändern, während jemand im Dienst ist → Rang ändert sich innerhalb ~20 s, Dienst läuft weiter. Recht „In übernommenen Werkstätten arbeiten“ entziehen → Dienst endet, Job zurück.
- [ ] **R12** 👥 Staatsmechaniker (Qbox-Job `mechanic`) an der Stempeluhr Burton → abgelehnt; in Sandy wie bisher (Staatskonto, Karriere zählt). Betriebe → Burton zurückgeben → $90.000 zurück, Personal ausgestempelt, Burton wieder „Stadt“.

## S Firmen 2.0 Phase 7 (Kundenaufträge, Ruf, Kredite, Anteile)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ds_firmen`, `restart ds_bank`. Konsole: „Migration 14 ausgeführt“. Zum schnellen Testen in `ds_firmen/config/wachstum.lua` vorübergehend `neuAlleMin = 1` setzen.

- [ ] **S1** Kurierdienst: Dienst beginnen → nach ein paar Minuten Meldung „Neue Kundenanfrage“, Firmen-Tablet → Kundenaufträge zeigt sie mit Preis, Frist und zwei Schritten.
- [ ] **S2** Annehmen → orange Markierung + Route. Am Abholort [E] → Frachtkiste im Inventar (Gewicht passt). Am Ziel [E] → Kiste weg, Meldung mit Betrag, Firmenkonto + Betrag − 10 %, Journal „Kundenaufträge (Stadt)“.
- [ ] **S3** Übersicht: Ruf 52 (Sterne). Auftrag abbrechen → Ruf −3, Kiste verschwindet.
- [ ] **S4** Auftrag annehmen und die Frist verstreichen lassen, dann erledigen → 60 % Bezahlung. Doppelte Frist → „gescheitert“, Ruf −5.
- [ ] **S5** Kiste eines Kundenauftrags im Inventar benutzen → Abfrage → Auftrag gescheitert, Ruf −8.
- [ ] **S6** Reinigungsfirma: Auftrag „Büroreinigung“ → am Ort [E] → 90 s Fortschrittsbalken (Abbrechen geht, danach neu ansetzen) → erledigt.
- [ ] **S7** Imbiss mit Speisekarte: Catering verlangt Gerichte – ohne genug im Inventar „Dir fehlt …“, mit genug werden sie abgegeben.
- [ ] **S8** Büro-PC → Kredite: Rahmen erst nach Einnahmen (4 Wochen); Antrag unter $50.000 → sofort ausgezahlt (Firmenkonto +, Staatskasse −, Mail). Zweiter Antrag → „Erst den laufenden Kredit tilgen“.
- [ ] **S9** Fälligkeit testen (DB: `UPDATE ds_kredite SET faellig = 0 WHERE id = …`) → nach ≤ 5 Min. Rate eingezogen, Journal: Tilgung und Kreditzinsen getrennt. Mit leerem Konto → Mahn-Mail, Verzugszins.
- [ ] **S10** Am Bankschalter → Reiter „Kredit“ (am Geldautomaten nicht sichtbar): ohne Job „kein Kredit“, mit Job Rahmen 5.000 + 2 × Guthaben. Antrag → Geld auf dem Privatkonto, „Komplett tilgen“ funktioniert.
- [ ] **S11** Antrag über $50.000 (Firma) → „in Prüfung“; Team `/kredite` → bewilligen → Auszahlung und Mail; ablehnen mit Begründung → Mail.
- [ ] **S12** Büro-PC → Anteile → Umwandeln ($2.500) → 100 Anteile beim Inhaber. Firma verkaufen (Reiter Firma) ist jetzt gesperrt.
- [ ] **S13** 👥 30 Anteile an eine Person neben dir verkaufen → sie bestätigt, Geld wechselt, `/anteile` zeigt ihr Depot. Weitere 25 verkaufen → sie ist Inhaber/in, du bleibst mit der höchsten Rolle.
- [ ] **S14** 👥 Neuer Inhaber schüttet $1.000 aus → 550/450 auf die Bankkonten, Mails. Der frühere Inhaber kann nicht ausschütten.

## T Firmen 2.0 Phase 8 (Lieferverträge, Lieferkette, Bewertungen)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ox_inventory` (neue Items Getreide, Saatgut, Tierfutter), `restart ds_firmen`. Konsole: „Migration 15 ausgeführt“. Mit `/firmenadmin` je einen Standort vom Typ „Landwirtschaft / Hof“ und „Mühle / Mälzerei“ anlegen (Punkte: Tresen, Lager, Büro-PC, Arbeitsplatz).

- [ ] **T1** Gewerbeamt: Branche „Landwirtschaft / Hof“ gründen. Einkauf → Großhandel: Saatgut und Tierfutter (Icons sichtbar).
- [ ] **T2** Am Arbeitsplatz „Hof“: Getreide säen und ernten (1 Saatgut → 12 Getreide), Milch, Eier, Trauben, Hopfen, Gemüse.
- [ ] **T3** Zweite Firma „Mühle / Mälzerei“: Mahlwerk → Mehl (6 Getreide → 3 Mehl), Malz (4 → 2).
- [ ] **T4** Mühle → Lieferkette: Mehl/Malz mit „Zutaten fehlen“, Getreide-Karte zeigt Großhandel 1,50 $ und „Stellt her: Hof …“. Hof setzt Getreide-Firmenpreis 1 $ → erscheint bei der Mühle unter „Firmen mit Firmenpreis“; beim Hof steht die Mühle unter „Wer eure Waren braucht“.
- [ ] **T5** Mühle → Lieferkette → „Liefervertrag“ (oder Verträge → „Vertrag anbieten“): 30 Getreide alle 1 Tag à 1 $, 2 Wochen, 20 % Strafe → Hof bekommt Mail und Meldung.
- [ ] **T6** Hof → Verträge → Annehmen → sofort Bestellung unter Einkauf → Eingehende Bestellungen (Status „angenommen“, Notiz „Liefervertrag #…“). Direkt liefern → Rechnung an die Mühle.
- [ ] **T7** Ausfall testen (DB: `UPDATE ds_firmen_vertraege SET naechste = 0 WHERE id = …`, nach ≤ 5 Min. neue Bestellung; dann `UPDATE … SET frist = 1 WHERE id = …`) → Bestellung „ausgefallen“, 6 $ Vertragsstrafe vom Hof an die Mühle (Journal „Vertragsstrafen“), Ruf des Hofs −3, Mails an beide.
- [ ] **T8** Vertrag kündigen → keine neuen Bestellungen, Partner bekommt Mail. Angebot ablehnen/zurückziehen funktioniert.
- [ ] **T9** 👥 Kunde kauft im Regal einer Firma ein → Meldung „Bewerte uns mit /bewerten“. `/bewerten` → Firma, 5 Sterne, Kommentar → Ruf +2, Personal im Dienst sieht die Bewertung.
- [ ] **T10** 👥 Gleiche Person bewertet dieselbe Firma in derselben Woche noch einmal → abgelehnt bzw. die Firma steht nicht mehr in der Liste.
- [ ] **T11** 👥 Restaurant (Kasse) und bezahlte Rechnung lösen ebenfalls „bewerten“ aus; Mitarbeiter können die eigene Firma nicht bewerten.
- [ ] **T12** Firmen-Oberfläche → Bewertungen: Schnitt, Verteilung, Kommentare. Übersicht zeigt „Kunden 4,5 (n)“ neben dem Ruf.

## U Firmen 2.0 Phase 9 (Stabilität und Sicherheit)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ds_billing`, `restart ds_firmen`.

- [ ] **U1** `/firmenstatus` (Team) → Meldung „alles in Ordnung“; Serverkonsole zeigt Schema 15/15 und alle Takte (Lohn, Pacht, Kreditraten, Lieferverträge, Kundenaufträge, Betriebsdienst, Wartung). Nach ~1 Min.: „Kundenaufträge: Ablauf“ mit Läufen > 0.
- [ ] **U2** Firma mit laufendem Kredit → Verkauf an die Stadt → abgelehnt („erst tilgen“). Kredit tilgen → Verkauf klappt.
- [ ] **U3** Team entzieht eine Firma mit Kredit (`/firmenadmin`) → Mail „Kredit … Firma aufgelöst“, Kredit getilgt bzw. abgeschrieben; Inhaber bekommt nur den Rest.
- [ ] **U4** Firma mit offenem Kundenauftrag, Liefervertrag und Bestellung auflösen → Fahrer verliert die Kiste mit Meldung, Partnerfirma bekommt Mail „Vertrag beendet ohne Strafe“, Bestellung „storniert“.
- [ ] **U5** Verkaufen-Knopf (Stadt) schnell mehrfach drücken → nur eine Gutschrift (Bank-Verlauf prüfen).
- [ ] **U6** 👥 Anteile verkaufen, Knopf doppelt → nur ein Handel; Depot beider Personen zusammen 100 Anteile.
- [ ] **U7** Regal-Firma verkauft einen Rucksack an jemanden, der schon einen trägt → Kauf scheitert, Ware wieder im Regal, **kein** Umsatz im Journal.
- [ ] **U8** Wasser-Firmenpreis auf 1.000 $ → neue Warenlieferung (Kundenauftrag) bleibt im üblichen Rahmen (wenige Hundert $).
- [ ] **U9** Kellner ohne Recht „Lager entnehmen“: Bon ohne Gast fertig → „servieren“ abgelehnt; mit erfasstem Gast klappt es.
- [ ] **U10** Bankschalter: Kredit-Antrag doppelt klicken → nur ein Antrag. Person im Inkasso mit Bargeld → Pfändung nimmt auch Bargeld.

## V Firmen 2.0 Phase 10 (Inbetriebnahme)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ds_firmen`. Konsole: „Migration 16 ausgeführt“.

- [ ] **V1** `/firmenadmin` → „Vorlagen importieren (31 neu)“ → 31 Entwürfe oben in der Liste (Stift-Symbol, „Entwurf, Punkte fehlen“). Nochmal importieren → „Alle Vorlagen sind schon angelegt“.
- [ ] **V2** Gewerbeamt: Entwürfe erscheinen **nicht** als Gewerbefläche.
- [ ] **V3** Entwurf „Yellow Jack Inn“ → „Zur Vorlage teleportieren“ → du stehst vor der Bar (± 30 m, auf dem Boden). Bei „grob“-Vorlagen (Hof, Mühle) das Gebäude in der Nähe suchen.
- [ ] **V4** „Freigeben“ ist ausgegraut, Eintrag oben zeigt „Fehlt: Theke, Lager, Büro, Arbeitsplatz“. Punkte einzeln setzen → Menü neu öffnen → „Bereit zur Freigabe“ → Freigeben → Gewerbeamt zeigt die Fläche.
- [ ] **V5** Einen Punkt absichtlich 100 m entfernt setzen → Freigabe abgelehnt („Punkte liegen … m auseinander“).
- [ ] **V6** MLO-Vorlage (z. B. Tokyo Sushi): kein Teleport, Notiz zeigt die MLO-Resource → Lage selbst anfahren, Punkte setzen, freigeben.
- [ ] **V7** Freie, freigegebene Fläche „Zurück auf Entwurf“ → verschwindet aus dem Gewerbeamt; belegte Fläche lässt sich nicht zurückstellen.
- [ ] **V8** `/firmenstatus` → Zeile „Standorte: … freigegeben, … Entwürfe, 0 Vorlagen noch nicht importiert“; Mängel bei NPC-Läden? (nur, wenn Pflichtpunkte fehlen).
- [ ] **V9** `/firmentakt` → Liste der Takte. `/firmentakt lohn` → Lohn sofort (Personal im Dienst bekommt Meldung), `/firmentakt pacht`, `/firmentakt wartung`.
- [ ] **V10** Neue Firma gründen → Rollen „Mitarbeiter/in“ mit 180 $ je 10 Min.; Kundenauftrag „Warenlieferung“ bietet rund 550–700 $.
- [ ] **V11** Tore an Gewerbeflächen: Als Inhaber an der eigenen Fläche `/firmentore` → „Tor eintragen“, auf das Rolltor zielen, [E] → Tor schließt. Ein Mitarbeiter öffnet per Target und [Pos1]; ein Fremder sieht keine Option. Tor weiter als 40 m von der Fläche → abgelehnt. Nach Serverneustart ist der Zustand gleich.
- [ ] **V12** Gründungskredit: Arbeitsloser Charakter mit $40.000 → Imbiss auf einer Fläche für $90.000, Startkapital 30.000, Kredit 120.000, Zuschuss an → Prüfen zeigt „Du zahlst $30.250“, Firmenkonto zum Start $63.000. Gründen → Bank −30.250; Büro-PC → Auszahlen wird abgelehnt („Gründungskredit“). Zweite Gründung: Zuschuss ausgegraut („nur einmal“).
- [ ] **V13** `/firmenflaeche` als Inhaber an der eigenen Fläche → „Büro hierher“ an einem Schreibtisch → [E] Büro-PC erscheint dort, Büro-Modus nur dort. Theke verschieben → Kasse/Regal an der neuen Stelle. Über 30 m → abgelehnt. Mitarbeiter ohne Recht: Befehl meldet „keine eigene Fläche“.

## W Firmen 2.0 Phase 11 (Handy-App „Firmen“, Stellen, Website)

Vorher: Backup, `sudo ./scripts/sync.sh --nur-holen`, `refresh`, `restart ds_firmen`, `restart ds_handy`. Konsole: „Migration 17 ausgeführt“. Danach `sudo ./scripts/setup-web-db.sh` (neue Views).

- [ ] **W1** Handy → App Store → „Firmen“ laden. Branchenbuch zeigt alle Firmen mit geöffnet/geschlossen und Bewertung; Suche „caf“ filtert.
- [ ] **W2** Firma antippen → Profil mit Beschreibung, Öffnungszeiten (Profil im Büro-PC gepflegt), Ruf, „Navi hierher“ setzt den Wegpunkt.
- [ ] **W3** Büro-PC oder Tablet → Reiter „Stellen“ → „Stelle ausschreiben“ mit Rolle → erscheint im Handy unter „Jobs“ mit Lohn je Stunde.
- [ ] **W4** 👥 Zweite Person bewirbt sich im Handy → Inhaber bekommt Mitteilung aufs Handy und eine Mail; Reiter „Stellen“ zeigt Name, Nummer, Text.
- [ ] **W5** 👥 Inhaber: Handy → Mein Betrieb → Bewerbungen → „Zum Gespräch einladen“ mit Nachricht → Bewerber bekommt Mail; Status „Gespräch“ in seiner App.
- [ ] **W6** 👥 Zusage → Mail „Komm in unser Büro“; Person ist **nicht** automatisch eingestellt. Einstellen im Büro wie bisher.
- [ ] **W7** 👥 Gleiche Stelle nochmal bewerben → abgelehnt; vierte offene Bewerbung → abgelehnt; zurückziehen geht.
- [ ] **W8** Stelle schließen → offene Bewerbungen bekommen automatisch eine Absage-Mail.
- [ ] **W9** Mein Betrieb (im Dienst): Kundenaufträge → Anfrage antippen → annehmen → Ziel auf der Karte. Gastro: Bons sichtbar.
- [ ] **W10** Handy ohne Datenvolumen und ohne WLAN → „Kein Datenvolumen“; im WLAN (zu Hause) kostenlos.
- [ ] **W11** Website (nach `setup-web-db.sh`): `SELECT * FROM v_web_stellen`, `v_web_bewertungen`, `v_web_firmen` als Nutzer `aurelia_web` – Daten da, `SELECT * FROM ds_firmen` verweigert.

## Handy – Telefonate (`ds_handy`)

Vorher: `restart ds_handy`. Für alles außer TEL1 braucht man 2–4 Personen mit Handy und SIM.

- [ ] **TEL1** Konsole: keine roten Fehler bei `ds_handy`.
- [ ] **TEL2** 👥 A ruft B an, B nimmt an: beide hören sich. Stumm bei A → B hört A nicht mehr, Stumm aus → wieder hörbar (auch auf Entfernung).
- [ ] **TEL3** 👥 Lautsprecher bei A: C steht neben A (ohne eigenes Telefonat) und hört B; B hört C. C geht 5 m weg → hört nichts mehr. A hält das Handy vor sich statt ans Ohr.
- [ ] **TEL4** 👥 Tasten: A drückt 1-2-3 → B hört die Töne.
- [ ] **TEL5** 👥 Halten bei A → B hört Wartemusik, Status „Du wirst gehalten“. Fortsetzen → beide hören sich.
- [ ] **TEL6** 👥 C ruft A während A–B an → A hört Anklopfen, „Halten & annehmen“ → A spricht mit C, B wartet. „Wechseln“ → zurück zu B. „Zusammenführen“ → alle drei hören sich.
- [ ] **TEL7** 👥 Konferenz: B legt auf → A und C reden weiter. Neue Konferenz, A (Gastgeber) legt auf → für alle vorbei.
- [ ] **TEL8** 👥 „Hinzufügen“, Angerufener lehnt ab → erstes Gespräch geht automatisch weiter.
- [ ] **TEL9** 👥 Minimieren: Balken unten rechts mit Name/Dauer/„stumm“. Handy-Taste → Anrufbildschirm, Notiz und Kontakt speichern gehen sofort (Face ID).
- [ ] **TEL10** 👥 Verpasster Anruf → Mitteilung „Zurückrufen“ → antippen ruft zurück.
- [ ] **TEL11** 👥 Video: A tippt Video, B nimmt an → nach wenigen Sekunden flüssiges Live-Bild im Display. Frontkamera: B sieht As Gesicht (A sieht die Selfie-Ansicht). „Rückkamera“ → B sieht live, was A sieht, A spielt normal weiter. Oben rechts das eigene Sendebild. Einmal nah, einmal weit weg. Handy wegstecken → Bild pausiert, Gespräch läuft. Steht „Langsame Verbindung“: TURN prüfen (`setup-turn.sh`, Ports beim Hoster).
- [ ] **TEL12** 👥 Funkloch (Tunnel) während des Gesprächs → nach ca. 5 s „Verbindung abgebrochen“.

## Aufzüge (`ds_aufzug`)

Vorher: `restart ox_inventory` (neues Item), `restart ds_immobilien`, `restart ds_aufzug`. Einen Aufzug mit `/aufzug` anlegen (mind. 3 Etagen).

- [ ] **AUF1** An einer Etage [E]: Bedienfeld mit Etagenanzeige. Ruftaste → Anzeige zählt Etage für Etage herunter, Pfeil blinkt, bei Ankunft Gong, „Türen offen – einsteigen“.
- [ ] **AUF2** E bzw. „Einsteigen“ → Bildschirm schwarz, Kabinen-Tasten. Etage wählen → Türen schließen, Fahrt, an der Etage aussteigen. Nach ca. 7 s ohne Einstieg schließen die Türen.
- [ ] **AUF3** 👥 Zwei Personen steigen zusammen ein, hören sich in der Kabine, wählen verschiedene Etagen → Zwischenhalt, jeder steigt an seiner Etage aus. Umstehende hören den Gong.
- [ ] **AUF4** 👥 Person A ruft im EG, während B oben einsteigt und nach unten fährt → Kabine holt A auf dem Weg ab.
- [ ] **AUF5** Team: Etage → „Schlüsselkarte nötig“ an, „Karten ausstellen“ → Item im Inventar. Ohne Karte: Etage mit Schloss, Wahl abgelehnt. Mit Karte: geht. „Alle Karten sperren“ → alte Karte geht nicht mehr.
- [ ] **AUF6** Team: Etage einer Firma zuordnen (ID). Firmenmitglied darf hin, Fremder nicht. Inhaber am Bedienfeld „Etage verwalten“: „Für alle offen“, Karten ausstellen, Person in der Nähe freigeben, Freigabe entfernen.
- [ ] **AUF7** Wie AUF6 mit einer Immobilie: Schlüsselinhaber dürfen hin, Besitzer verwaltet.
- [ ] **AUF8** In der Kabine ohne Wahl ca. 40 s warten → steigt automatisch an der aktuellen Etage aus. `restart ds_aufzug` während der Fahrt → man steht wieder sichtbar am Einstiegspunkt.

## Notfallversorgung (`ds_medical`)

Allein testbar mit `/medtest` (Rechte Rettungsdienst) und `/notfallpuppe <szenario>`. Material aus dem Materialschrank: Verband, Infusion, Defibrillator, Adrenalin, Leichensack, Notfallrucksack, Rollstuhl.

- [ ] **EMS1** `/notfallpuppe stabil` → Puppe liegt vor dir, „[E] Notfallversorgung“ erscheint. Menü öffnet sich neben dem Körper, Pfeiltasten/Maus wählen, Esc schließt.
- [ ] **EMS2** Ohne `/medtest` und ohne Dienst: nur Puls, Atmung, Blutung, Herzdruckmassage (und Aufhelfen) im Menü.
- [ ] **EMS3** Puls fühlen bei `stabil`: Druck mit Mausrad finden, 15 s zählen → ca. 70–90/min, Befund wird gespeichert (Notify, in der Untersuchung sichtbar). Bei `blutung` am Handgelenk kein Puls, am Hals schnell.
- [ ] **EMS4** Atmung prüfen: `stabil` normal, `blutung` flach, `pea` keine.
- [ ] **EMS5** `/notfallpuppe blutung` → Untersuchen (mit `/medtest`): Draufsicht von oben, Zonen mit Linien, Brust „blutet“, Liste rechts. Blutung stillen (Minispiel) → Brust blutet nicht mehr, Verband weg.
- [ ] **EMS6** `/notfallpuppe pea` → Defi: Analyse „PEA – kein Schock empfohlen“. Schock bewirkt nichts. Blutung stillen, 2× Infusion, Adrenalin, Herzdruckmassage (mehrere gute Zyklen) → irgendwann Puls tastbar.
- [ ] **EMS7** Nach Rückkehr des Kreislaufs und 30 s Stabilität: Menü zeigt „Aufhelfen“ → Puppe steht auf und geht weg.
- [ ] **EMS8** `/notfallpuppe kammerflimmern` → Analyse „Kammerflimmern – Schock empfohlen“, Leertaste halten lädt, S schockt. Nach 1–3 Schocks Rhythmus normal.
- [ ] **EMS9** Adrenalin bei tastbarem Puls wird abgelehnt; zweite Gabe innerhalb von 3 Minuten wird abgelehnt.
- [ ] **EMS10** `/notfallpuppe asystolie` 10 Minuten liegen lassen → „Tod feststellen“ im Menü, Leichensack-Prop erscheint, Puppe verschwindet.
- [ ] **EMS11** Zweiter Spieler (`-cl2`, `/bewusstlos`): gleiche Abläufe am Spieler. Während der Versorgung kein automatischer Krankenhaus-Respawn; ist er ansprechbar, kann er selbst mit [E] aufstehen.
- [ ] **EMS12** Notfallrucksack einmal öffnen, Verband hineinlegen, „Abstellen“ → Vorschau, Linksklick setzt ab. Verband aus dem Inventar nehmen: Blutung stillen geht trotzdem (Material aus dem Rucksack). Aufheben → Inhalt und Gewicht bleiben. Server-Neustart → abgestellter Rucksack liegt noch da.
- [ ] **EMS13** Rollstuhl benutzen → steht vor dir. Hinsetzen, mit W/S fahren, X aufstehen. Zweiter Spieler: „Person hineinsetzen“ (Zustimmung), Schieben, G loslassen, Zusammenklappen → Item zurück. Sitzposition/Schiebeposition notieren, falls versetzt (Offsets in `Config.Notfall.rollstuhl`).

## Klinik (`ds_medical`, Teil 2)

Vorbereitung: Krankenhaus-Job Rang 2 im Dienst (oder `/medtest`), im Materialschrank Blutkonserven (verschiedene Gruppen), Bedside-Test, Narkosemittel, Nahtset, Verband, Gips, Trage.

- [ ] **KLI1** `/klinikpunkt op OP 1` am OP-Tisch → liegende Vorschau, Mausrad/Bild↑↓ passen, Linksklick speichert. Genauso `roentgen` und `schockraum`. `/klinikpunkte` zeigt alle, Löschen geht.
- [ ] **KLI2** Liegt der Patient sauber auf dem Tisch? Sonst Platz löschen und neu setzen (Höhe!). Infusionsständer daneben (falls ein Modell gefunden wurde).
- [ ] **KLI3** Trage-Item benutzen → Trage steht, du schiebst. Unten Hinweis „E Anhalten · G Zusammenklappen“. E hält an, G klappt zusammen (Item zurück). Am RTW mit freiem Trageplatz landet sie im Fahrzeug.
- [ ] **KLI4** Zweiter Spieler bewusstlos auf der Trage → „Auf Behandlungsplatz umlagern“ → liegt auf dem OP-Tisch.
- [ ] **KLI5** Wacher Spieler (`/verletzen bein_l bruch 3`): am Röntgen-Platz „Patient hinlegen“ → Zustimmung → liegt. [G] steht selbst auf.
- [ ] **KLI6** Bedside-Test → Blutgruppe im Menü und in der Untersuchung sichtbar (entspricht `metadata.bloodtype`).
- [ ] **KLI7** Passende Konserve (oder 0 negativ) → „Konserve läuft“, nach ca. 60 s +12 % Blut. Unpassende → Transfusionsreaktion beim Patienten (Effekt, Schaden).
- [ ] **KLI8** `/notfallpuppe blutung` auf den Schockraum → Ultraschall: Schallkopf auf alle 6 Punkte, Bild wird klar, Befund POS/NEG, danach Behandlungsplan (rot zuerst).
- [ ] **KLI9** Röntgen: Bein → Bruch sichtbar, Bauch/Brust → Projektil (falls Steckschuss). Danach in der Untersuchung „Reponieren und gipsen“ bzw. „Operieren“.
- [ ] **KLI10** OP am OP-Tisch (Puppe oder Spieler): alle Schritte durchspielen, Blutverlust steigt beim Absaugen/Schneiden, am Ende „OP erfolgreich“, Schusswunde versorgt. Wacher Spieler: Bildschirm schwarz während der OP, danach wieder hell.
- [ ] **KLI11** OP unter 40 s (z. B. sofort beenden) wird abgelehnt; Esc 2× bricht ab, die Wunde bleibt offen.
- [ ] **KLI12** Gips: reponieren, polstern, wickeln, aushärten → Bruch hat Gips (F3 zeigt „Gips“).
- [ ] **KLI13** Rechte: Rettungsdienst Rang 1 kann Blutgruppe bestimmen, aber nicht transfundieren/schallen/operieren; Notarzt (Rang 3) schallt mit dem tragbaren Gerät am Einsatzort.

## Fleeca Bank (`ds_bank`)

Vorbereitung: `restart ds_bank` legt die Tabellen an. Zweiter Spieler hilfreich (`-cl2`).

- [ ] **BANK1** Einloggen → Hinweis „Willkommen bei der Fleeca Bank“, im Inventar Bankkarte + Brief. Brief benutzen → gelber Zettel mit Inhaber, Konto, PIN.
- [ ] **BANK2** Bankschalter → Menü „Fleeca Bank / Dein Konto: …“. Kontoübersicht (mit Karte) → Karten wählen, PIN eintippen (auch Tastatur) → Online-Banking.
- [ ] **BANK3** Übersicht: Guthaben, rein/raus, nächste Auszahlung zählt herunter, Kontostand-Verlauf, Statistik. Nach einem Gehalt steht „Gehalt: Job · Rang“ unter Eingänge.
- [ ] **BANK4** Zahlungen: Filter nach Kategorie, Suche. Einkauf im 24/7 mit Karte erscheint als „Kartenzahlung …“.
- [ ] **BANK5** Überweisen: Kontonummer von Spieler 2 eintippen → Name erscheint; Betrag, Zweck, „Überweisung prüfen“ → „Jetzt verbindlich überweisen“. Spieler 2 bekommt eine Meldung. Unbekannte Nummer → „Konto nicht gefunden“.
- [ ] **BANK6** Überweisung an einen Charakter, der offline ist → Geld ist beim nächsten Login da.
- [ ] **BANK7** PIN ändern am Schalter (alt, neu, wiederholen). Dreimal falsche PIN → Karte gesperrt; Ersatzkarte mit Ausweis ($25) → neue Karte + Brief.
- [ ] **BANK8** Geldautomat: Karte + PIN, Abheben $100 (Bargeld steigt), Einzahlen, Tageslimit $5.000.
- [ ] **BANK9** Spieler 2 nimmt die Karte von Spieler 1 + kennt die PIN → am Automaten geht Abheben, am Schalter nicht („nur Karteninhaber“). In der App „Karte sperren“ → Automat lehnt ab.
- [ ] **BANK10** Ohne Karte im Inventar und ohne Bargeld im Laden einkaufen → nicht möglich. Mit Karte → „mit der Karte bezahlt“.
- [ ] **BANK11** Handy-App Fleeca: PIN → Übersicht, Überweisen per Kontonummer, offene Rechnung bezahlen, Konten & Karten.
- [ ] **BANK12** MDT (Polizei Rang ≥ 2): Person öffnen → „Konto einfrieren“ mit Grund. Betroffener: Banner „Eingefroren über das MDT“, kein Gehalt, keine Kartenzahlung, keine Überweisung. „Konto freigeben“ hebt es auf.
- [ ] **BANK13** Firmenkonto: Schalter → Geschäftskunden: <Firma> → Firmenkarte ausstellen, mit dieser Karte Firmenkonto öffnen. Konto einfrieren/freigeben durch die Organisation; MDT-Sperre kann die Organisation nicht lösen.
- [ ] **BANK14** Finanzen am Schalter: Kreditrahmen sichtbar, Kredit beantragen; Bonität zeigt Punkte und Faktoren.

## Tablet (`ds_tablet`) und Handy-Home (`ds_handy`)

Vorbereitung: `restart ds_handy`, dann `restart ds_tablet` (das Tablet lädt die Home-Engine aus `ds_handy`).

- [ ] **TAB1** F6 → Tablet in der Hand, Sperrbildschirm mit Uhr, Datum und Hinweisen. Klick oder nach oben wischen → Home.
- [ ] **TAB2** Home zeigt Widgets (Uhr, Dienst) und Apps; Dock unten mit Profil, Karte, Rechnungen, Einstellungen. Badges an Rechnungen/Support stimmen.
- [ ] **TAB3** Job-Apps: als Rettungsdienst → „Rettungsdienst“; als Mechaniker → „Werkstatt“; als Polizist → „MDT“; Firmenmitglied → „Firma“; Gang → „Crew“; Team mit `ds.admin.support` → „Admin“. Ohne Job keine dieser Apps. Jobwechsel → nach erneutem Öffnen passt die Auswahl.
- [ ] **TAB4** Karriere und HUD öffnen ihre eigene Oberfläche; das iPad schließt sich dabei.
- [ ] **TAB25** MDT-App als Polizist außer Dienst: Hinweis „Außer Dienst“ mit „Zum Dienst melden“ → danach Leitstelle. Personen/Fahrzeuge/Fahndungen/Berichte/Strafe verhängen wie im Streifenwagen. ESC → Home-Bildschirm. „Dienst beenden“ im MDT legt das Tablet weg.
- [ ] **TAB26** Im Streifenwagen: Kennzeichen-Abfrage (Num 8) und Revier-Laptop öffnen weiterhin das eigene MDT. `exports.ds_mdt:Oeffnen()` ohne Fahrzeug öffnet die App im Tablet.
- [ ] **TAB27** Admin-App (Team mit `ds.admin.support`): gleiche Bereiche und Rechte wie F10; Zuschauen/Teleport/Inventar öffnen legen das Tablet weg. Ohne Recht: Hinweis „Keine Berechtigung“. F10 funktioniert weiter.
- [ ] **TAB28** Crew-App als Gang-Mitglied: Übersicht, Mitglieder (Boss: Rang über die Auswahl ändern, mit Rückfrage), Person neben dir/per Nummer einladen, Einladung zurückziehen, Rauswerfen (Rückfrage), Gebiete mit Filter und Navi, Kasse, Ansagen senden/löschen. Item „crew_tablet“ benutzen öffnet die App. Mit `itemNoetig = true` ohne Item: Hinweis „Kein Tablet dabei“.
- [ ] **TAB19** Werkstatt-App: Übersicht (Konto, Aufträge, Bestellungen, Kollegen), Dienst melden/beenden. Diagnose: „Fahrzeug anschließen“ → Tablet geht weg, Fortschritt, Tablet kommt auf der Diagnose zurück; Bauteile mit Ring und Zustand.
- [ ] **TAB20** Diagnose: „Arbeit beginnen“ startet die Arbeitsschritte (Tablet weg, Checkliste rechts, Minispiele); danach Tablet wieder auf der Diagnose. Probefahrt und HU wie bisher. Ziel-Auge am Auto „Diagnose“ öffnet direkt die App.
- [ ] **TAB21** Aufträge: „Auftrag anlegen“ (auch aus der Diagnose mit vorangekreuzten Arbeiten und Befund-Notiz), Übernehmen, Fertig melden, Rechnung, Abschließen (Rückfrage). Pannenrufe annehmen (Route), erledigen.
- [ ] **TAB22** Teile bestellen: Stückzahl mit +/−, Lieferung/Abholung, Lieferadresse, Summe und Firmenkonto, Rückfrage, Bestellung erscheint mit Restzeit. Lager zeigt Bestand je Werkstatt, „Knapp“ unter 3. Rechnung: Vorschlag aus erfassten Arbeiten, Kunde suchen (auch offline), Rückfrage.
- [ ] **TAB23** Firma-App: Firmen-Oberfläche im Tablet ohne Gerätrahmen; unterwegs Tablet-Umfang, im eigenen Büro voller Umfang. Kasse/Verkauf mit Personen in der Nähe, Firmenwechsel oben links. ESC in der Firma → zurück zum Home-Bildschirm. Neuer Gastro-Bon aktualisiert Service/Küche im Tablet.
- [ ] **TAB24** Preise/Großhandel aus der Firma-App → Tablet geht weg, Kontextmenü öffnet. Büro-PC und Gewerbeamt öffnen weiterhin die eigene Oberfläche; `/firma` öffnet die Firma-App im Tablet.
- [ ] **TAB13** Rettungsdienst/Klinik: App öffnet im Tablet (Seitenleiste). Zum Dienst melden/beenden (mit Rückfrage), Status 1–6 setzen. Einsätze: Notruf 112 erscheint, „Übernehmen“ → Status 3 + Wegpunkt, „Erledigt“.
- [ ] **TAB14** Patientenakten: suchen, Akte öffnen, Eintrag speichern, „Bearbeiten“ öffnet das Formblatt, „frühere“ zeigt alte Fassungen. Untersuchung neben einem Patienten (auch `/notfallpuppe`) → Vitalwerte und Befunde, „In Akte übernehmen“.
- [ ] **TAB15** Taxi: Fahrtanfrage aus der Handy-App annehmen (Wegpunkt). Taxameter starten, fahren, Tablet weglegen → Anzeige rechts läuft weiter. Fahrt beenden: bar oder Rechnung an den Fahrgast; Fahrtenbuch zeigt die Fahrt.
- [ ] **TAB16** Autohaus: Katalog filtern, Fahrzeug antippen → Angebot an Kunden in der Nähe (Rabatt max. 15 %), Verkaufsbuch. Immobilien: Objektliste mit Status und Navi.
- [ ] **TAB17** Rechnungen: Personen in der Nähe laden, Vorlage wählen, Rückfrage mit Betrag und Name, Rechnung erscheint unter „Offene Rechnungen“, Stornieren mit Rückfrage. Team & Brett: Aushang anlegen/löschen.
- [ ] **TAB18** `/diensttablet` öffnet das Tablet direkt in der App des eigenen Jobs; ohne Dienst-Job kommt ein Hinweis.
- [ ] **TAB5** F4 und F7 tun nichts mehr (in den FiveM-Tastenbelegungen nicht mehr gelistet). F10 öffnet weiter das Admin-Tablet.
- [ ] **TAB6** App gedrückt halten → Bearbeiten (wackeln, „–“, „+“, „Fertig“). App auf andere ziehen und kurz halten → Ordner; Ordner öffnen, umbenennen. App an den Rand ziehen → nächste Seite.
- [ ] **TAB7** „+“ → Widget-Galerie: Wetter mittel hinzufügen. „–“ an einer App → verschwindet, in der App-Mediathek (letzte Seite) noch da und von dort wieder hinzufügbar.
- [ ] **TAB8** Tablet weglegen und neu öffnen, dann Relog → Anordnung, Ordner, Widgets, Hintergrund bleiben (pro Charakter verschieden).
- [ ] **TAB9** Kontrollzentrum (oben rechts): Streamer-Modus verdeckt im Profil Bürger-ID, Nummer, Geld. Hell-Modus → Apps hell, Statusleiste dunkel lesbar. Helligkeitsregler dunkelt ab.
- [ ] **TAB10** ESC: im Dialog → schließt Dialog; in einer App-Unterseite → zurück; im Bearbeiten → beendet es; sonst Tablet weg. Maus danach frei.
- [ ] **TAB11** Rechnungen bezahlen, Support-Anfrage senden und Antwort im Verlauf, Karte mit eigener Position und Wegpunkt, Einstellungen → Home zurücksetzen.
- [ ] **TAB12** Im Fahrzeug öffnen: keine Animation, Tablet funktioniert.
- [ ] **HOME1** Handy: auf dem Home-Bildschirm App gedrückt halten → Bearbeiten; verschieben, Seite wechseln, Ordner bilden, Widgets (Mobilfunk, Uhr, Akku, Wetter, Kalender, Notizen) hinzufügen. Handy zu und auf → Anordnung bleibt; anderes Handy (andere IMEI) hat eigene Anordnung.

## Übungen mit NPCs (`ds_uebung`)

Vorbereitung: `restart ds_mdt`, `restart ds_medical`, `restart ds_police`, dann `ensure ds_uebung`. Als Admin mit Polizei-Job im Dienst testen (für die Rettungs-Notrufe zusätzlich einen Rettungs-Charakter).

- [ ] **UEB1** `/uebung` öffnet das Menü (Testperson, Testnotruf, aktive Übungen, entfernen, MDT-Testdaten löschen). Ohne `group.admin` → Befehl nicht erlaubt.
- [ ] **UEB2** `/testperson unauffaellig` → NPC vor dir. Ziel-Auge: „Ausweis verlangen“ zeigt Name, Geburtsdatum, Bürger-ID `UEB…`, Führerschein.
- [ ] **UEB3** MDT → Personen → Bürger-ID oder Name suchen → Akte „(Übung)“. Strafe aus dem Katalog verhängen → Eintrag im Strafregister, **keine** Rechnung, keine Haft.
- [ ] **UEB4** `/testperson drogen` → Ausweis mehrmals verlangen: in etwa 40 % rennt die Person los → „Festhalten / zu Boden bringen“ → Handschellen → Durchsuchen zeigt Kokain, Joints, Schwarzgeld; Gegenstände lassen sich herausnehmen.
- [ ] **UEB5** `/testperson bewaffnet` → erstes Fesseln scheitert („wehrt sich“), zweites klappt. Eskortieren, in den Streifenwagen setzen, über das Fahrzeug „Übungsperson aussteigen lassen“, „Abführen (Übung beenden)“ → NPC weg.
- [ ] **UEB6** `/testperson fahndung` → beim Annähern auf etwa 14 m läuft die Person weg; Ausweis/MDT zeigt „FAHNDUNG AKTIV“.
- [ ] **UEB7** `/testperson betrunken` → torkelt; Atemalkoholtest etwa 1,9 ‰.
- [ ] **UEB8** `/testperson fahrer` → Auto fährt los. Hinterherfahren mit Blaulicht → hält an, Warnblinker. Kennzeichen-Scanner/„Halter abfragen“ zeigt Halter (Übung), Verkehrskontrolle (ds_streife) protokolliert. `/testperson raser` → fährt bei Polizei-Nähe davon, Kennzeichen hat Fahndung.
- [ ] **UEB9** `/testnotruf ladendiebstahl` → Leitstelle/MDT zeigt „Notruf 110: Ladendiebstahl (Übung)“ mit Straße; beim Hinfahren (< 140 m) entsteht der NPC.
- [ ] **UEB10** `/testnotruf unfall` → Polizei und Rettung alarmiert (Blip + Wegpunkt). Vor Ort: zwei beschädigte Autos, betrunkener Fahrer ohne Führerschein, Übungspuppe mit Blutung (Rettungsablauf wie bei `/notfallpuppe`).
- [ ] **UEB11** `/testnotruf herz` (nur Rettung) → Patient mit Kammerflimmern am Einsatzort.
- [ ] **UEB12** `/uebung` → Aktive Übungen → Wegpunkt/Entfernen; „Alle Übungen entfernen“; nach 45 Minuten räumt der Server selbst auf. „Testdaten im MDT löschen“ entfernt Strafregister, Notizen, Fahndungen und Kontrollen mit `UEB`.

## Immobilien – Verwaltung, Vermietung, Versorgung, Hypothek (`ds_immobilien`)

- [ ] **IMV1** Eigentümer: Tür → Verwaltung → Kosten & Vertrag zeigt Grundsteuer, Grundgebühren, Zählerstand (Grundlast steigt mit der Zeit), nächste Abbuchung.
- [ ] **IMV2** Drinnen Innenmenü → Licht ausschalten: Lampen aus (auch für eine zweite Person im Objekt); Licht an → wieder hell. Raus und rein: Zustand bleibt.
- [ ] **IMV3** Duschen/Herd im Objekt → Zähler Wasser/Strom steigt (Verwaltung → Kosten & Vertrag).
- [ ] **IMV4** Ohne Internet: `/zuhause` → Objekt → Ab-/Aufschließen und Licht ausgegraut. Internet bestellen → aus der Ferne abschließen und Licht schalten geht; Tür ist danach wirklich zu.
- [ ] **IMV5** Abrechnung erzwingen (DB: `faellig` auf jetzt, Server-Neustart oder 30 Min.): Mail mit Aufstellung (Grundsteuer, Grundgebühren, Stadtwerke mit kWh/Liter), Zähler zurückgesetzt.
- [ ] **IMV6** Abrechnung bei leerem Konto, zweimal: Rückstand 2 → Strom/Wasser gesperrt (Licht aus, Dusche verweigert mit Meldung). „Rückstand bezahlen“ → Sperre weg.
- [ ] **IMV7** (2 Personen) Eigentümer → Verwaltung → Vermieten an B ($500, 2 Wochen Kaution): B bekommt Angebot, zahlt $1.500, Eigentümer +$500. Eigentümer kommt nicht mehr hinein, B schon; B kann Schlüssel vergeben; alte Schlüssel ungültig.
- [ ] **IMV8** Mieter B stellt ein Möbelstück auf, Eigentümer hatte vorher eins stehen. B kündigt → B steht vor der Tür, B bekommt sein Möbelstück ins Möbellager und $1.000 Kaution zurück; Möbel des Eigentümers bleiben stehen.
- [ ] **IMV9** Eigentümer kündigt den Mieter → Mail an B mit Termin in 7 Tagen; zweiter Versuch → „Bereits gekündigt“. Termin in der DB vorziehen → Auszug wie IMV8.
- [ ] **IMV10** Mieter mit leerem Konto: Mietabrechnung 2× fehlgeschlagen → Sperre, Eigentümer bekommt Hinweis und darf fristlos kündigen; bei 4 → automatische Räumung, Kaution an den Eigentümer.
- [ ] **IMV11** Vermietetes Objekt an Person C verkaufen → Mietvertrag läuft weiter, Miete geht ab jetzt an C.
- [ ] **IMV12** Freies Objekt → „Kaufen mit Finanzierung“: arbeitslos → abgelehnt mit Grund. Mit Job: 20 % Eigenkapital, 26 Wochen → Konto −(Eigenkapital+Steuer), Staatskasse −Darlehen, Firmenkonto Immobilien +Kaufpreis, Mail; Online-Banking (`ds_bank`) zeigt den Kredit „Hypothek …“.
- [ ] **IMV13** Hypothek: Rate fällig (DB `ds_kredite.faellig`) → Abbuchung durch ds_firmen. Sondertilgung über Verwaltung → Kredit „getilgt“, Verwaltung zeigt keine Hypothek mehr.
- [ ] **IMV14** Hypothek mit Mahnstufe 4 + Inkasso (DB setzen) → nach max. 30 Min. Zwangsversteigerung: Objekt frei, Kredit getilgt bzw. abgeschrieben, Mail vom Amtsgericht.
- [ ] **IMV15** Verkauf an die Stadt mit Hypothek: Restschuld > 70 % → abgelehnt mit Meldung; kleinere Restschuld → abgelöst, Rest aufs Konto.
- [ ] **IMV16** Mit laufender Hypothek am Bankschalter einen Privatkredit beantragen → möglich (Hypothek sperrt nicht).
- [ ] **IMQ1** Konsole beim Start: keine „No such export AddFurniture“-Fehler; Möbelhaus zeigt Quasar-Möbel mit Bild (z. B. „Gaming-Stuhl – Schwarz“, „Anime-Regal“). Fehlende Modelle (stream/ nicht auf dem Server) blendet der Katalog aus.
- [ ] **IMQ2** Quasar-Dusche/-Toilette kaufen und aufstellen → Target-Auge bietet Duschen/Toilette, Zähler Wasser steigt.
- [ ] **IMQ3** Makler legt ein Objekt mit Shell „Modernes Haus (SP M9)“ an → Betreten: Shell erscheint; Dusche, Waschbecken, Herd, Toilette über das Target-Auge an der richtigen Stelle (sonst mit /ausstattung korrigieren). Alle 17 Shells einmal betreten, Eingang mit /immo_ausgang setzen, Bezeichnung prüfen.
- [ ] **IMQ4** Makler → Verkaufsschild aufstellen → Schild steht an der Straße; Target-Auge: Exposé, Route. Objekt verkaufen → Schild verschwindet; wieder frei → Schild ist zurück.
- [ ] **IMQ5** Tablet → App „Immobilien“: Angebote mit Filtern, Exposé, Navi setzt Wegpunkt. „Meine Immobilien“: mit Internet Aufschließen/Licht aus der Ferne; „Mehr …“ schließt das Tablet und öffnet die Verwaltung.
- [ ] **IMQ6** Platzierte Quasar-Lagermöbel aus einem DLC-Paket nach Server-Neustart öffnen → Inhalt noch da.
- [ ] **IMA1** Verwaltung → Ausbauten: jede Option zeigt Preis; Kauf bucht vom Konto ab, Firmenkonto Immobilien +. Mieter sieht nur Klingelton.
- [ ] **IMA2** Kameras: Verwaltung → Kameras ansehen → Türkamera zeigt den Bereich vor der Tür (Blickrichtung prüfen!), Kamera-Möbel im Garten als Kamera 2 …; Q/E, Pfeiltasten, Rücktaste. Von weit weg ohne Internet → abgelehnt.
- [ ] **IMA3** Bewegungsmelder: zweite Person ohne Schlüssel an die Tür → Bewohner bekommt Mitteilung + Ton; Schlüsselinhaber löst nichts aus.
- [ ] **IMA4** Wandtresor drinnen einbauen → Target „Code einstellen“ → „Öffnen“ mit Code; 3× falsch → 2 Min. gesperrt. Zweite Person ohne Code kommt nicht ran.
- [ ] **IMA5** Codeschlösser: Schrank → „PIN einstellen“ → Öffnen fragt die PIN; leer speichern entfernt sie. Bild an einem Rahmen ändern löscht keine PIN.
- [ ] **IMA6** Stellfläche Stufe 1 → Möbel-Maximum +50 (Meldung beim Überschreiten nennt die neue Zahl).
- [ ] **IMA7** Klingelton wählen → Besucher klingelt → gewählter Ton (Summer, Glocke, Piepen, Melodie; Ton prüfen, die Namen sind GTA-Sounds).
- [ ] **IMA8** Bett → Hinlegen: Animation liegt auf dem Bett (Höhe prüfen), Stress sinkt alle 10 s, Rücktaste steht auf.
- [ ] **IME1** (2 Personen) Einbruch per Dietrich → drinnen Target „Abbauen und mitnehmen“ an einem Möbel → Fortschritt, Item Diebesgut im Inventar, Möbel weg (auch beim Bewohner), Bewohner-Mail. Schrank mit Inhalt → „Erst ausräumen“.
- [ ] **IME2** Hehler (ds_krimi) → „Schmuck und Diebesgut anbieten“ kauft Diebesgut gegen Schwarzgeld.
- [ ] **IME3** Einbrecher mit Bohrer am Wandtresor → „Aufbohren“: Alarm/Dispatch sofort, nach 45 s + Test öffnet sich der Tresor.
- [ ] **IME4** Polizist im Dienst mit Rammbock an fremder abgeschlossener Tür: ohne MDT-Fahndung nur mit Begründung; mit Fahndung gegen den Bewohner zeigt der Dialog den Befehl. Danach offen, Bewohner-Mail, Abschließen verweigert. Verwaltung → Tür reparieren → wieder zu.
- [ ] **IME5** Polizist drinnen: Hinterzimmer-Möbel (z. B. Kokain-Deko) → „Beschlagnahmen“; normale Möbel bieten das nicht an.
- [ ] **IME6** Hausschlüssel nachmachen → zweite Person bekommt das Item → kommt hinein, kann ab-/aufschließen. Schloss tauschen → Item passt nicht mehr.
- [ ] **IME7** Zugriff für Job „police“ ab Rang 0 → Polizist ohne Schlüssel kann betreten; entfernen → nicht mehr.
- [ ] **IML1** Innenmenü zeigt Raumtemperatur und Außentemperatur (Wetter wechseln → Wert ändert sich). Klimaanlage aufstellen → Wunschtemperatur setzen → Raumtemperatur = Sollwert, Stromzähler steigt schneller.
- [ ] **IML2** Kamin (Quasar „Kamin“) → nur heizen; bei Schnee/Nacht wird es mit Feuer wärmer.
- [ ] **IML3** Dreck: länger drinnen sein/kochen → Sauberkeit sinkt; ab 60 % Dreck Müllsäcke am Eingang; Putzen → sauberer, Säcke verschwinden. Saugroboter aufstellen → Dreck sinkt von allein.
- [ ] **IML4** Teleskop im Garten/Wohnung mit Fenster → Durchschauen, Zoom, Rücktaste.
- [ ] **IML5** Lieferpunkt setzen → im Einrichtungsmodus ein Möbel bestellen → nach 2–4 Min. Mitteilung, Lieferwagen + Paket am Lieferpunkt; annehmen → im Möbellager, Wagen fährt weg. Ausloggen vor Ankunft → nach Login steht er trotzdem da.
- [ ] **IML6** Gast per Server-ID einladen (1 h) → Gast kommt ohne Klingeln hinein, kann nicht abschließen/einrichten; ausladen → kommt nicht mehr hinein.
- [ ] **IMH1** Verwaltung → Haustiere → Hund im Garten holen → Korb + Hund erscheinen, Hund läuft herum, legt sich in den Korb. Zweite Person in der Nähe sieht ihn auch.
- [ ] **IMH2** Katze drinnen holen → nur in der Wohnung sichtbar. Kaninchen drinnen → abgelehnt („nur Garten“).
- [ ] **IMH3** Füttern ohne Futter → Meldung; Haustierfutter im 24/7 kaufen → füttern, Sattheit +50.
- [ ] **IMH4** Gassi gehen → Hund folgt, steigt ins Auto mit, zweiter Spieler sieht ihn. Am Hund „nach Hause bringen“ → wieder am Korb. Ausloggen während Gassi → Tier wieder zu Hause.
- [ ] **IMH5** Sattheit in der DB auf 0 und leerSeit 3 Tage zurück → beim nächsten stündlichen Durchlauf Mail vom Tierheim, Tier weg.
- [ ] **IMG1** Staatsbetrieb: Makler macht Kaufangebot → Käufer zahlt Preis + Steuer + 3 % Courtage; Makler bekommt 25 % der Courtage aufs Konto, Rest Job-Konto `realestate`. Mietangebot → Mieter zahlt zusätzlich 1 Wochenmiete Vermittlung.
- [ ] **IMG2** Firma (Branche Immobilienmakler) übernimmt im Büro-PC → Betriebe die Agentur → Mitarbeiter stempelt an der Stempeluhr (Dynasty 8; Lage prüfen) → Job realestate im Rang der Rolle. Courtage landet jetzt auf dem Firmenkonto (Journal „Verkauf“).
- [ ] **IMG3** Inserat schreiben → im Tablet-Portal sichtbar mit Name/Telefon; leer speichern entfernt es.
- [ ] **IMG4** Verkaufsauftrag: Makler bietet dem Eigentümer an → Eigentümer nimmt an → Portal zeigt „Privatverkauf“ → Makler-Angebot an Käufer → Geldflüsse (Käufer −, Eigentümer +Preis, Agentur Courtage, Makler Provision), Möbel des Verkäufers im Möbellager, Mietvertrag läuft weiter. Mit Hypothek > Preis → abgelehnt.
- [ ] **IMG5** `/agentur`: Abschlüsse der letzten 30 Tage, Summen je Makler (Chef sieht alle, Makler nur sich), Verkaufsaufträge mit Route.

## Bekannte offene Punkte aus früheren Runden

- [X] Fury-Shells: Eingang mit `/immo_ausgang` setzen, doppelte Fury-Dateien klären
- [X] Penthouse-Stile umschalten (Innenarchitekt)
- [X] Würfelpark und Gebäude da (nach Entfernen der nteam-Mapdaten)
