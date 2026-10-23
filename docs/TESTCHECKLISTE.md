# Test-Checkliste (Ingame)

Für die Testrunde nach den großen Updates: Körperpflege, Kochen, Grundstück, Handy Phase 3, Dienst-Tablet und Kriminalität.
Abhaken mit `[x]`. Fehler bitte mit **Nummer, kurzer Beschreibung und F8-Konsole bzw. Server-Konsole** melden, z. B. „B4: Dusche – Animation fehlt, Konsole: …“.

**Zeichen:** ⚠ = vorab unsicher, bitte genau hinsehen · 👥 = braucht einen zweiten Spieler, vorerst überspringen

---

## 0. Vorbereitung

- [ ] **0.1** Server aktualisieren: `sudo ./scripts/sync.sh`, dann den Server neu starten. Ein Neustart ist sicherer als einzelne Restarts, weil sich Items und Datenbanktabellen geändert haben.
- [ ] **0.2** Server-Konsole beim Start: **keine roten Fehler** bei `ds_alltag`, `ds_immobilien`, `ds_firmen`, `ds_handy`, `ds_diensttablet`, `ds_krimi`, `ds_medical`, `ds_mechaniker`, `ds_vehicleshop`, `ox_inventory`, `qbx_smallresources`, `qbx_hud`
- [ ] **0.3** F8-Konsole nach dem Einloggen: keine `SCRIPT ERROR`
- [ ] **0.4** **Alleine testen:** In `ds_krimi/config.lua` vorübergehend alle Werte unter `Config.Polizei` auf `0` setzen und danach `restart ds_krimi`. **Nach dem Test wieder zurücksetzen!**

Nützliche Befehle (Team): `/giveitem [ID] [Item] [Menge]`, `/setjob [ID] [Job] [Rang]`, `/givemoney [ID] cash [Betrag]`, `/tpm` (zum Wegpunkt), `/id` (eigene ID).

---

## A. HUD

- [ ] **A1** Ringe für Hygiene (hellblau) und Blase (gelb) erscheinen. Hygiene unter 60 oder Blase über 40 erreichst du schneller durch Sprinten und Trinken.
- [ ] **A2** Die übrigen Ringe, der Tacho und das Kompassband laufen wie vorher.

## B. Körperpflege (`ds_alltag`)

- [ ] **B1** `/alltag` → „Öffentliche Toilette hier setzen“ vor einer Toilette (z. B. 24/7, Tankstelle). Das Target-Auge zeigt „Toilette benutzen ($1)“.
- [ ] **B2** Toilette benutzen: Geld wird abgezogen, Blase geht auf 0 und ein Fortschrittsbalken erscheint. ⚠ Animation männlich und weiblich prüfen.
- [ ] **B3** `/alltag` → öffentliche Dusche setzen und benutzen: Hygiene geht auf 100, Blut und Schmutz verschwinden. ⚠ Steht die Figur in der Dusche? Kommt Wasser? Läuft die Animation?
- [ ] **B4** In einer Wohnung mit Möbel-Dusche, Badewanne, Toilette und Waschbecken (`/einrichten`) die Funktion am Möbel testen. ⚠ Blickrichtung in Dusche und Wanne.
- [ ] **B5** `/ausstattung` in einem möblierten Innenraum: Bad-Einbauten setzen (vor Toilette und Waschbecken stehen; in Dusche und Wanne hineinstellen, Blick nach draußen). Danach benutzen.
- [ ] **B6** Hygiene unter 20: Hinweis kommt, für andere sind Fliegen um die Figur sichtbar (👥).
- [ ] **B7** Blase ab 90: Sprinten ist gesperrt. Bei 100 kommt die „Malheur“-Meldung, die Hygiene fällt auf 10.
- [ ] **B8** Getränk trinken (z. B. Wasser): Die Blase steigt um etwa 12.

## C. Kochen (`ds_alltag`, `ds_firmen`)

- [ ] **C1** Im 24/7 gibt es Zutaten zu kaufen (Ei, Nudeln, Hack, Steak …), und die Icons werden angezeigt.
- [ ] **C2** Am Herd (Möbel oder `/ausstattung` → Herd) erscheint „Kochen“ mit Rezeptliste. Fehlende Zutaten sind grau.
- [ ] **C3** Minigame Spaghetti Bolognese: Schneiden (Leertaste), Braten (Leertaste halten, **E** bei „Wenden!“), Rühren (A/D), Abschmecken. Das Ergebnis zeigt 1–3 Sterne.
- [ ] **C4** Das Gericht im Inventar zeigt die Beschreibung „★★☆ Selbst gekocht von …“.
- [ ] **C5** Absichtlich anbrennen lassen (dauerhaft zu heiß): Es entsteht „Verkohltes Essen“.
- [ ] **C6** Esc innerhalb von 8 s: Die Zutaten kommen zurück.
- [ ] **C7** Gericht essen: Hunger steigt, 3 Sterne bauen zusätzlich Stress ab. ⚠ Wie sieht der **Teller in der Hand** aus?
- [ ] **C8** Grill im Garten (Möbel) und ein öffentlicher Grill in der Welt (z. B. Strand Vespucci): „Grillen“ erscheint **nur einmal** im Menü.
- [ ] **C9** Firma Imbiss/Restaurant (`/firmenadmin`, dann Dienst beginnen): An der Küche läuft bei Burger und Spaghetti das Minigame, beim Bier der Fortschrittsbalken.
- [ ] **C10** Burger aus dem Laden oder der Firma ist weiterhin essbar.

## D. Grundstück (`ds_immobilien`)

- [ ] **D1** Als Makler oder Admin: Tür-Menü → „Makler: Objekt verwalten“ → „Grundstück“ → „Grenze ziehen“. Ecken ablaufen und mit **E** setzen, **Rücktaste** nimmt eine zurück, **Enter** speichert. Grüne und blaue Linien sind sichtbar.
- [ ] **D2** Überschneidung mit einem Nachbargrundstück wird abgelehnt. Nachbargrenzen werden rot angezeigt.
- [ ] **D3** Ein alter Garten mit Radius ist automatisch ein Achteck.
- [ ] **D4** Als Besitzer im Garten `/einrichten`: Die Grenze wird angezeigt, Gartenmöbel nur innerhalb.
- [ ] **D5** „Tor einrichten“ → auf das Tor zielen → **E**. Wird das Tor nicht hervorgehoben, mit dem **Mausrad** (oder **Bild↑/Bild↓**) durch die Objekte in der Nähe blättern, **Leertaste** zurück zum Zielen. Wird das Tor dabei nie hervorgehoben, ist es Teil der Map und nicht abschließbar. Erscheint „Kein bewegliches Tor?“, bitte die angezeigte Modell-Nummer melden.
- [ ] **D6** Tor per Target-Auge und per **Pos1** (Fernbedienung, auch im Auto) auf- und zuschließen. ⚠ Öffnet sich ein Schiebetor nach dem Aufschließen? Ist **abgeschlossen** wirklich physisch zu? Wenn vertauscht: Tore verwalten → Tor → **Richtung umkehren**, dann erneut prüfen.
- [ ] **D7** „Objekte entfernen“ → auf Busch oder Mülltonne zielen → **E**: Das Objekt ist weg, auch nach erneutem Einloggen. „Entfernte Objekte“ → wiederherstellen.

## E. Handy – neue Apps (`ds_handy`)

Alle Apps zuerst im **App Store** laden (über WLAN zu Hause kostenlos).

- [ ] **E1** **Garage:** Eigene Fahrzeuge mit Status, Zustand und Papieren werden angezeigt. „Orten“ setzt einen Wegpunkt. ⚠ Funktioniert das GPS bei einem draußen abgestellten Auto?
- [ ] **E2** **Arbeit:** Job, Laufbahn, Bewerbungen und Stellenangebote werden angezeigt. Eine Bewerbung vom Handy senden: Die Antwort kommt per Mail.
- [ ] **E3** **Dienste** (`/setjob [ID] police 0`, dann Dienst beginnen): Notrufe erscheinen. Übernehmen setzt Status 3 und einen Wegpunkt, der Status ist auch im MDT (F7) sichtbar.
- [ ] **E4** **Taxi** ohne Fahrer im Dienst: „Taxi rufen“, das NPC-Taxi kommt. ⚠
- [ ] **E5** **Taxi** mit Fahrer (👥): Bestellen, Fahrer nimmt in Dienste-App oder Dienst-Tablet an, Kunde sieht Name und Nummer.
- [ ] **E6** **Marktplatz:** Anzeige mit Foto aufgeben, ansehen, löschen.
- [ ] **E7** **Birdy:** Profil anlegen, Beitrag mit Foto schreiben, liken, antworten, löschen (Antworten verschwinden mit).
- [ ] **E8** **Weazel News:** `/setjob [ID] reporter 0` → Stift-Symbol → Artikel als Eilmeldung schreiben: Die Mitteilung erscheint.
- [ ] **E9** Ohne WLAN ist bei Bildern „Foto laden · 0,3 MB“ zu sehen, das Datenvolumen sinkt.

## F. Dienst-Tablet (`ds_diensttablet`, Taste F4)

- [ ] **F0** Zum Dienst melden über die Tablets (überall): Dienst-Tablet (F4 → Übersicht → „Zum Dienst melden“, auch für Taxi/Autohaus/Immobilien), Polizei-MDT (`/setjob [ID] police 0`, außer Dienst **F7** → „Zum Dienst melden“; im MDT „Dienst beenden“), Werkstatt-Tablet (`/setjob [ID] mechanic 0`, Klick auf das Dienst-Abzeichen). Gehalt und Status passen danach.
- [ ] **F1** `/setjob [ID] ambulance 0` + Dienst: **F4** öffnet das Tablet, die Tablet-Animation ist zu sehen. F4 öffnet nicht zusätzlich das Werkstatt-Tablet.
- [ ] **F2** Status 1–6 setzen, Schwarzes Brett: Aushang schreiben und löschen.
- [ ] **F3** Einsätze: Sich selbst bewusstlos machen (`/bewusstlos` bzw. Testhilfe) und den Notruf absetzen, dann zweiter Charakter oder 👥: Einsatz erscheint, übernehmen.
- [ ] **F4** Patientenakten: Suchen, Eintrag schreiben, Eintrag erscheint.
- [ ] **F5** Untersuchung (👥): Vitalwerte und Verletzungen werden angezeigt, „In Akte übernehmen“ funktioniert.
- [ ] **F6** Rechnungen: „Personen in der Nähe“ (👥), Vorlage wählen, Rechnung stellen, stornieren.
- [ ] **F7** `/setjob [ID] taxi 0` + Dienst, im Fahrzeug: Taxameter starten, fahren, der Betrag steigt (auch bei geschlossenem Tablet rechts sichtbar). Beenden → „Bar kassiert“ → Eintrag im Fahrtenbuch.
- [ ] **F8** `/setjob [ID] cardealer 0` + Dienst: Katalog mit Suche und Kategorie. Verkauf an Kunden (👥), danach Eintrag im Verkaufsbuch.
- [ ] **F9** `/setjob [ID] realestate 0` + Dienst: Objektliste mit Navi.

## G. Kriminalität (`ds_krimi`)

Vorher **0.4** erledigen, also `Config.Polizei` auf 0 setzen.

- [ ] **G1** `/krimi` → Geldwäscher an einem passenden Ort setzen. Der NPC steht da und raucht.
- [ ] **G2** `/giveitem [ID] black_money 5000` → am Geldwäscher „Geld waschen lassen“: 30 % Gebühr, Bargeld kommt. Das Tageslimit von $25.000 greift.
- [ ] **G3** Geldwäscher → „Ware kaufen“: Samen, Kokain-Ziegel und Laptop mit Schwarzgeld kaufen, das Tageslimit greift.
- [ ] **G4** Cannabis-Samen benutzen (draußen, auf Erde/Gras): Die Pflanze erscheint. ⚠ Prüfen, ob die Pflanzen-Modelle sichtbar sind.
- [ ] **G5** Pflanze gießen (Item `water`) und düngen. „Pflanze ansehen“ zeigt Wachstum und Wasser. Zum Testen evtl. `Config.Pflanzen.wachstumMin` auf 3 setzen.
- [ ] **G6** Ernten: Blüten und eventuell ein Samen. Nach Server-Neustart sind Pflanzen noch da.
- [ ] **G7** Feinwaage (YouTool) benutzen: Gras abpacken (Tütchen im 24/7). Kokain strecken (Backpulver im 24/7).
- [ ] **G8** Passanten mit dem Target-Auge → „Etwas anbieten“: Kauf, „Kein Interesse“ oder Polizeiruf. Jede Person nur einmal. ⚠ Erscheint die Option überhaupt an Passanten?
- [ ] **G9** Mit Schusswaffe in der Hand an der Kasse eines 24/7 → „Kasse ausrauben“. Beute in Schwarzgeld, Alarm im MDT bzw. in der Dienste-App, Kasse danach 30 Min. leer.
- [ ] **G10** Tresor im Laden mit Bohrmaschine aufbohren, mit Geschicklichkeitstest. ⚠ Bohr-Animation.
- [ ] **G11** `/krimi` → Hehler-Abgabe setzen. Mit dem Hehler sprechen: Auftrag mit Modell und Wegpunkt. Passendes NPC-Auto knacken (Dietrich) und kurzschließen, an der Abgabe **E** drücken. Bezahlung je nach Zustand. Ein eigenes zugelassenes Auto wird abgelehnt.
- [ ] **G12** `/krimi` → Bank am Hacking-Panel einer Fleeca setzen, dann Schließfächer. Mit Laptop hacken (mhacking-Minispiel). ⚠ Öffnet sich die **Tresortür** nach 60 s sichtbar? Schließfächer aufbohren.
- [ ] **G13** Beim Respawn im Krankenhaus gehen Drogen, Schwarzgeld und Laptop verloren.
- [ ] **G14** **`Config.Polizei` wieder auf die Originalwerte setzen** und `restart ds_krimi`.

---

## Bekannte offene Punkte aus früheren Runden

- [ ] Fury-Shells: Eingang mit `/immo_ausgang` setzen, doppelte Fury-Dateien klären
- [ ] Penthouse-Stile umschalten (Innenarchitekt)
- [ ] Würfelpark und Gebäude da (nach Entfernen der nteam-Mapdaten)
