# Roadmap

Ziel: seriöser, realistischer RP-Server. Reihenfolge = Priorität. Abhaken mit `[x]`.
Eigenentwicklungen liegen in `server-data/resources/[ds]/` (Prefix `ds_`).

## Grundlage

> Inbetriebnahme: Stufe 1 und 2 lassen sich ingame mit **`/startklar`** abarbeiten (`docs/STARTKLAR.md`), der Bericht kommt mit `/startbericht` und `sync.sh` ins Repo.
- [x] Server-Setup (Qbox, ox, Linux-Scripts, Overrides)
- [x] Whitelist (`ds_whitelist`)
- [x] Charakterauswahl und -erstellung (`ds_multichar`), neues Design, Löschen mit Archiv/Wiederherstellung
- [x] Eigener Ladebildschirm mit Mini-Spiel (`ds_loadscreen`)
- [x] Einreise mit Regelwerk-Befragung (`ds_einreise`)
- [x] Regelwerk (`docs/REGELWERK.md`, für aurelia-life.de und Discord) und Einreise-Fragen dazu (20 Fragen, 6 je Versuch)
- [ ] Spawn-/Krankenhaus-Koordinaten ingame geprüft

## Stufe 1 – ohne das läuft kein RP
- [x] Tod: Bewusstlosigkeit, 10 Min. bis Krankenhaus, nur illegale Items weg (`ds_medical`)
- [x] Rettungsdienst: Notruf, Dienst an/aus (`ds_medical`)
- [x] Character Kill durch das Team mit Archiv (`ds_multichar`)
- [x] Rettungsdienst ausbauen: Behandeln von Verletzungen (`ds_koerper`), Trage/Tragen, Fahrzeuge, Kleiderschrank, Lager (`ds_medical`)
- [ ] Rettungsdienst: Wachen-Koordinaten und Trage-Offsets ingame prüfen; danach ggf. Krankenhausbetten, Einsatzannahme per Tablet
- [x] Notfallversorgung Teil 1: Kreislauf-Modell, Puls/Atmung/Blutung/Herzdruckmassage (alle), Untersuchung, Defibrillator, Adrenalin, Infusion, Leichensack, Notfallrucksack, Rollstuhl (`ds_medical`)
- [ ] Notfallversorgung ingame testen (`docs/TESTCHECKLISTE.md` EMS1–13), Prop-Modelle und Rollstuhl-Offsets justieren
- [x] Notfallversorgung Teil 2 (Klinik): Behandlungsplätze per Befehl, Blutgruppen und Konserven, Ultraschall (eFAST) mit Behandlungsplan, Röntgen, OP- und Gips-Minispiel, Trage überarbeitet (`ds_medical`)
- [ ] Klinik ingame einrichten (`/klinikpunkt`) und testen (`docs/TESTCHECKLISTE.md` KLI1–13)
- [x] Fleeca Bank: Kontonummern, Bankkarten mit PIN (Pflicht an Automat/Schalter), Online-Banking im Fleeca-Design, Geldautomat, Handy-App, Überweisung nur per Kontonummer, Kredite/Bonität, Einfrieren über MDT/Organisation (`ds_bank`)
- [ ] Bank ingame testen (`docs/TESTCHECKLISTE.md` BANK1–14)
- [x] Rechnungen und Bußgelder (`ds_billing`)
- [ ] Rettungsdienst-/Krankenhaus-Preise an das eigene Regelwerk anpassen (`ds_billing/config/shared.lua`); Bußgelder kommen jetzt aus dem Strafkatalog
- [x] Logs auf Discord, ein gemeinsamer Kanal (`ds_logs`)
- [ ] Discord-Webhook in `secrets.cfg` eintragen
- [x] Admin-Tablet (F10) mit Spieler-/Fahrzeug-/Welt-/Wirtschafts-/Sanktionsverwaltung, Logs und Einstellungen (`ds_admin`)
- [x] Admin-Tablet: Tickets komplett im Tablet, Spielerakte (Rechnungen, Strafregister, Charaktere, Spielzeit), Team-Notizen, Schnellaktionen
- [ ] Teamränge in `permissions.cfg` vergeben und Stufen in `ds_admin/config.lua` (`Config.Actions`) feinjustieren
- [ ] Logs erweitern: Items/Geld außerhalb der ds-Resources (ox_inventory, Bank)
- [x] Spieler-Tablet (F6) mit Charakter, Rechnungen, Server-Status, Einstellungen (`ds_tablet`)
- [x] Support-Anfragen aus dem Tablet + `/reports` fürs Team (`ds_tablet`)
- [x] Tablet 2.0 (Teil 1): ein iPad für alle mit Sperrbildschirm, Home wie am Handy (Seiten, Ordner, Widgets), Kontrollzentrum, Job-Apps je nach Job statt F4/F7-Tablets (`ds_tablet`)
- [x] Handy: Home-Bildschirm bearbeiten (verschieben, Seiten, Ordner, Widgets) (`ds_handy`)
- [x] Tablet 2.0 (Teil 2): Dienst-Apps (Rettungsdienst/Klinik, Taxi mit Taxameter, Autohaus, Immobilien) nativ im Tablet; alte Dienst-Tablet-Oberfläche entfernt
- [x] Tablet 2.0 (Teil 3): Werkstatt-App nativ, Firmen-App eingebettet im Tablet (eine Codebasis mit dem Büro-PC)
- [x] Tablet 2.0 (Teil 4): Crew-App nativ, MDT- und Admin-App eingebettet (gemeinsamer Baustein `einbettung.js`)
- [x] Support ausbauen: Gesprächsverlauf Spieler/Team, interne Notizen, Spieler holen, Statistik pro Teammitglied
- [x] Fahrzeugschlüssel als Item, Aufbrechen, Kurzschließen, NPC-Autos (`ds_vehiclekeys`)
- [x] Autohaus mit NPC- und Händlerverkauf (`ds_vehicleshop`)
- [x] Zulassungsstelle: Wunschkennzeichen, Halterwechsel, Nachschlüssel (`ds_zulassung`)
- [ ] Koordinaten Autohaus/Zulassungsstelle ingame prüfen, Fahrzeugpreise an die Wirtschaft anpassen
- [x] Polizei: Festnahme, Kontrolle, Haft, Abschleppen, Revier, Fuhrpark, Notruf (`ds_police`)
- [x] Polizei-Computer: Leitstelle, Akten, Fahndungen, Berichte, Strafkatalog (`ds_mdt`)
- [x] Strafkatalog San Andreas (amerikanisch, 66 Delikte, Ordnungswidrigkeit/Vergehen/Verbrechen), gemeinsam für MDT und Strafzettel (`docs/STRAFKATALOG.md`)
- [x] Zellen im Revier für Vergehen und Gewahrsam (`ds_zellen`), Aufzüge für FM-Gebäude (`ds_aufzug`)
- [x] Streifenwagen: Fahrzeugcomputer (MDT nur im Wagen/Revier), Kennzeichen-Scanner, Verkehrskontrolle per Knopf (`ds_streife`)
- [x] Streifenwagen Teil 2: Ausrüstung im Kofferraum (Kegel, Absperrung, Fackeln, Nagelband), Waffenhalterung (`ds_streife`)
- [x] Streifenwagen Teil 3: Sondersignal (Blaulicht, Sirenentöne, Horn), Flut-/Seiten-/Suchscheinwerfer, Radar (`ds_streife`)
- [x] Eigenes Funkgerät (`ds_funk`, ersetzt qbx_radio): geschützte Behördenkanäle digital über Funkmasten, Jedermannfunk analog mit Rauschen, Akku, Status, Notruftaste
- [x] Sprache in der Nähe (`ds_sprache`): gedämpft in Autos/Räumen, Megafon/Lautsprecher, Zustände (bewusstlos, geknebelt, unter Wasser)
- [ ] Rangstruktur der Polizei festlegen, Revier-Koordinaten und Zellen ingame setzen und prüfen

## Stufe 2 – damit eine Stadt entsteht
- [x] Ausweis zeigen, Führerschein (Fahrschule, Klassen AM/A/B/C/CE/D), Waffenschein (`ds_dokumente`)
- [ ] Startplätze für Lkw/Bus/Sattelzug an der Fahrschule ingame prüfen (`Config.Klassen[].spawn`)
- [ ] Fahrschul-Strecke ingame abfahren und anpassen, Prüfungsfragen ans Regelwerk anpassen
- [x] Fahrzeug-Interaktion: Motor, Gurt, Blinker, Fenster, Türen, Motorhaube, Kofferraum, Sitzplatz (`ds_fahrzeug`)
- [x] Mietwagen am Flughafen + Stadt, Kaution mit Schadensabrechnung (`ds_mietwagen`)
- [x] NPC-Taxi und Bus, Fahrt überspringbar (`ds_nahverkehr`)
- [ ] Koordinaten Mietstationen, Taxistände und Haltestellen ingame prüfen
- [x] Arbeitsamt und zivile Jobs: Müllabfuhr, Paketdienst, Busfahrer, LKW-Fahrer (`ds_arbeitsamt`)
- [ ] Koordinaten Arbeitsamt und Depots ingame prüfen, Löhne nach ersten Tests feinjustieren
- [x] Mechaniker: Verschleiß, Diagnose, Ersatzteile, Abschleppen, Pannenhilfe, Tuning nur durch Mechaniker (`ds_mechaniker`)
- [x] Werkstatt-Tablet (F4), Teilebestellung mit Lieferung/Abholung, Reparatur als Arbeitsschritte-Minigame (`ds_mechaniker`)
- [x] Job-Tablets: Polizei-MDT (`ds_mdt`), Dienst-Tablet für Rettungsdienst/Krankenhaus, Taxi, Autohaus, Immobilien (`ds_diensttablet`)
- [ ] Koordinaten Werkstatt (Stempeluhr, Lager, Fahrzeugpunkt) und Großhandel ingame prüfen
- [x] Bewerbung, Ausbildung, Prüfungen und Beförderungen für Firmen-Jobs (`ds_karriere`)
- [x] Realistische Läden, Tanken, Kleidung/Friseur/Tattoo, Fahrzeugpapiere (Zulassung, Versicherung, HU)
- [ ] Empfangs-Koordinaten (Polizei, Krankenhaus) und Großhandel ingame prüfen
- [x] Firmen/Läden in Spielerhand: Gewerbeamt, Läden übernehmen, Gastronomie, Produktion, Dienstleister, Personal, Lager, Kasse, Großhandel (`ds_firmen`)
- [x] Firmen 2.0 Phase 1–3: Bestandsaufnahme, Architektur (`docs/FIRMEN_ARCHITEKTUR.md`), Module, Migrationen, Rollen/Rechte, mehrere Firmen, Gründungsassistent, Büro-PC/Tablet, Business-Center
- [x] Firmen 2.0 Phase 4: Finanzen (Journal, GuV, Tageslimit), Kunden, Angebote, Aufträge, Rechnungen über ds_billing – Ingame-Test: Testcheckliste O1–O12
- [x] Firmen 2.0 Phase 5: Artikelstamm, Lagerjournal, Mindestbestand, Inventur, Einkauf bei anderen Firmen, Filialen, Fuhrpark (Autohaus „Auf Firma kaufen“) – Ingame-Test: Testcheckliste P1–P12
- [x] Firmen 2.0 Phase 6a: Restaurant (Speisekarte, Kellner, Küchenmonitor, Abrechnen am Tisch mit Trinkgeld), Logistik (Frachtaufträge mit physischer Frachtkiste, Branche Spedition) – Ingame-Test: Testcheckliste Q1–Q12
- [x] Firmen 2.0 Phase 6b: Werkstatt-Übernahme (LS Customs Burton/Sandy als Spielerfirma, Branche Kfz-Werkstatt, Betreiber-Adapter in ds_mechaniker, Job auf Zeit beim Dienst, qbx:max_jobs_per_player 2) – Ingame-Test: Testcheckliste R1–R12
- [x] Firmen 2.0 Phase 7: Kundenaufträge aus der Stadt (NPC, Wochentopf, Ruf mit Sternen), Kredite der Staatsbank (Firmen am Büro-PC, Personen am Bankschalter, Mahnung/Pfändung/Insolvenz, Team-Freigabe `/kredite`), Anteile (Anteilsgesellschaft, Handel, Ausschüttung, Mehrheit = Inhaber, `/anteile`) – Ingame-Test: Testcheckliste S1–S14
- [x] Firmen 2.0 Phase 8: Lieferverträge zwischen Firmen (automatische Bestellungen, Vertragsstrafe), Lieferkette (neue Branchen Landwirtschaft/Hof und Mühle/Mälzerei, Übersicht Zutaten/Bezugsquellen/Abnehmer), Bewertungen durch Spieler (`/bewerten`) – Ingame-Test: Testcheckliste T1–T12
- [x] Firmen 2.0 Phase 9: Stabilisierung (geschützte Hintergrundtakte, Wartung, `/firmenstatus`), Lasttest (`tests/last.py`), Sicherheitsaudit mit 11 behobenen Befunden – Ingame-Test: Testcheckliste U1–U10
- [x] Firmen 2.0 Phase 10: Inbetriebnahme – Standorte als Entwurf mit Prüfung und Freigabe, 31 Vorlagen (Gastro-Interiors [fmfranco], Vanilla-Orte, Hof, Mühle, Weingut …), `/firmentakt`, Wirtschafts-Simulation (`tests/wirtschaft.py`) und Kalibrierung (Kundenaufträge, Wochentopf 300k, Lohnvorlagen) – Ingame-Test: Testcheckliste V1–V10
- [x] Firmen 2.0 Phase 11: Handy-App „Firmen“ (Branchenbuch mit Bewertungen und Navi, Jobbörse mit Bewerbung, Mein Betrieb: Kundenaufträge, Bons, Bewerbungen), Stellenanzeigen im Büro-PC, Website-Views für Firmenprofile, Stellen und Bewertungen – Ingame-Test: Testcheckliste W1–W11
- [x] Firmen 2.0 Phase 12: Testvorbereitung – Testmodus `/firmentest` (Testfirmen, Szenarien, Aufräumen), Ingame-Testprotokoll `/testprotokoll` mit Bericht (`/testbericht`)
- [ ] **Ingame-Testrunde Firmen O–W** auf einem Testserver (`setr ds_firmen_testmodus 1`), Ergebnisse mit `/testprotokoll`, `testbericht.md` an die Entwicklung
- [ ] Website: Firmenprofile, Jobbörse und Bewertungen aus `v_web_firmen`/`v_web_stellen`/`v_web_bewertungen` einbauen (`docs/WEBSITE.md`, Abschnitt für den Design-Prompt)
- [ ] Firmen: Vorlagen importieren, Punkte ingame setzen und freigeben (MLO-Lagen beim Hersteller nachsehen), Gewerbeamt per `/firmenadmin` an einen erreichbaren Ort stellen; nach 2–4 Wochen Echtbetrieb `tests/wirtschaft.py` mit echten Werten gegenprüfen
- [x] Wohnungen/Immobilien mit Möbeln, Bildern, Garten, Garage, Makler und Einbruch (`ds_immobilien`)
- [ ] Immobilien: Türen, Innenraum-Ausgänge (`/immo_ausgang`) und Möbelhaus-Koordinaten ingame prüfen, erste Objekte anlegen
- [x] Wirtschaft: Gehälter, Startgeld, Fahrzeugpreise, Staatskasse, Kfz-Steuer (`docs/WIRTSCHAFT.md`)
- [x] Handy Phase 1 „iFruit 18“: Gerät + SIM, Tarife, Datenvolumen, Netz, Akku, Anrufe, Nachrichten, Kontakte, Notruf 110/112/911, Mobilfunkladen (`ds_handy`, Plan: `docs/HANDY.md`)
- [ ] Handy: Koordinaten Mobilfunkladen und Funkmasten ingame prüfen, Anruf/Klingeln mit zwei Spielern testen
- [x] Eigene Karte mit Straßennamen und 5-stelligen PLZ: Handy-App, Tablet, HUD, Notruf-Adressen, `/plz`, `/adresse` (`ds_karte`, `docs/KARTE.md`)
- [x] Hausnummern (deutsche Zählweise, Autobahn-km), Adressen für Immobilien (`ds_karte`)
- [ ] Karte: `/kartescan` ingame ausführen, `data/karte.json` ins Repo übernehmen; optional Pausemenü-Textur kalibrieren und packen
- [x] Handy Phase 2: Kamera/Fotos, Banking, Rechnungen, Mail, Notizen, Uhr, Rechner, Navi mit Route
- [x] Handy Phase 3: Social, Marktplatz, News, Taxi, Garage, Arbeit, Dienste, App Store
- [x] Alltag: Hygiene und Blase, Toilette/Dusche/Bad, Kochen mit Minigame, Gastro-Küchen (`ds_alltag`, `ds_firmen`)
- [x] Immobilien: Grundstücksgrenze, abschließbare Tore, Welt-Objekte entfernen
- [ ] Große Testrunde nach `docs/TESTCHECKLISTE.md`

## Stufe 3 – erst wenn Polizei und Rettungsdienst stehen
- [x] Kriminalität: Schwarzgeld/Geldwäsche, Drogen, Ladenraub, Fahrzeug-Hehler, Fleeca-Bankraub, Juwelierraub (mit Mindestanzahl Polizei im Dienst, `ds_krimi`)
- [ ] Kriminalität: Orte mit `/krimi` setzen (Geldwäscher, Hehler, Banken), Preise/Beute nach Tests justieren
- [x] Gangs und Gebiete: Antrag + Team-Freigabe, Stadtteile mit Einfluss, Graffiti, Versteck mit Lager/Kasse, Crew-App (`ds_gangs`, `docs/GANGS.md`)
- [ ] Gangs: Graffiti-Darstellung ingame prüfen (`Config.Graffiti.drehung`), Einflusswerte nach den ersten Wochen justieren
- [x] MDT (Akten, Fahndungen, Strafregister) – siehe `ds_mdt`
- [x] Übungen mit NPCs: Testpersonen (Ausweis, Durchsuchen, Fesseln, Flucht, MDT-Akte) und Testnotrufe für Polizei und Rettung (`ds_uebung`)

## Infrastruktur
- [ ] Server von außen erreichbar (Port 30120 TCP/UDP, Firewall beim Hoster)
- [ ] Testserver (zweite Instanz + Test-DB) – vorerst nicht nötig, solange der Server nicht öffentlich ist
- [x] Tägliches DB-Backup per Cron (vom Betreiber eingerichtet)
