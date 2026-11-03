# [ds] – Eigenentwicklungen

Alle selbst geschriebenen Resources. Prefix `ds_`. Basis: `qbx_core` + `ox_lib` + `ox_inventory`.

| Resource | Zweck | Config |
|---|---|---|
| `ds_whitelist` | Account-Whitelist (DB). Abgelehnte Spieler sehen ihre Discord-ID zum Bewerben. | `config.lua` |
| `ds_multichar` | Charakterauswahl, -erstellung und -löschung im „Glass & Motion“-Design (NUI). Löschen mit Namensbestätigung, alles wird archiviert (`/chararchiv`, `/charwiederherstellen`) | `config/shared.lua`, `config/notfall.lua`, `config/server.lua` |
| `ds_einreise` | Einreise neuer Charaktere: Aussehen → Regelwerk-Befragung → (Team-Freigabe) → Ausweis + Handy | `config/shared.lua`, `config/server.lua` |
| `ds_billing` | Rechnungen und Bußgelder: Ausstellen per ox_target (mit Vorlagen/Bußgeldkatalog), Bezahlen per `/rechnungen`, Geld aufs Firmenkonto + Provision, Stornieren; Firmenrechnungen von `ds_firmen` (Positionen, Auftrag, Rechnungen an Firmen) | `config/shared.lua` |
| `ds_tablet` | **Ein Tablet für alles** (iPad-Stil, Taste F6): Sperrbildschirm mit Widgets, Home-Bildschirm wie am Handy (Apps verschieben, Seiten, Ordner, Widgets; gemeinsame Engine `ds_handy/html/home.js`), Kontrollzentrum, Split-View-Apps. Spieler-Apps: Profil, Rechnungen, Support, Server, Karte, Einstellungen, Karriere, HUD. **Job-Apps je nach Job** aus `Config.JobApps` (Rettungsdienst, Klinik, Taxi, Autohaus, Immobilien, Werkstatt, MDT, Firma, Crew, Admin) (neue Apps landen automatisch auf dem Home-Bildschirm; zusammengezogen heißt der Ordner „Arbeit“); die alten Einzel-Tablets haben keine eigene Taste mehr. Team: `/reports`. Schnittstelle für andere Resources (z. B. Discord-Bot über `aurelia_bridge`): Events `ds_tablet:server:reportCreated (id)` / `ds_tablet:server:reportUpdated (id, was)`, Exports `GetReportsSince(afterId)`, `GetReportDetail(id)`, `ReportAction(src, …)` und `ReportActionAs({ name, license }, id, aktion, text)` für Bearbeitung ohne Spieler (ohne teleport/holen) | `config/shared.lua` |
| `ds_logs` | Zentrale Logs: Konsole + **ein** Discord-Kanal (Webhook in `secrets.cfg`), gebündelt und mit Rate-Limit-Schutz | `config.lua` |
| `ds_vehiclekeys` | Fahrzeugschlüssel als Item, [L] auf/ab, Motor nur mit Schlüssel, [J] kurzschließen, Aufbrechen mit Dietrich, NPC-Autos abgeschlossen, Carjacking nur bewaffnet | `config/shared.lua` |
| `ds_vehicleshop` | Autohaus (PDM): Katalog, Vorschau, Probefahrt, Kauf beim NPC oder über Autohändler (Rabatt + Provision), Kauf auf Firmenkosten für den Fuhrpark (`ds_firmen`) | `config/shared.lua` |
| `ds_zulassung` | Zulassungsstelle & Schlüsseldienst: **Zulassung** (Neuwagen kommen mit Kurzzeitkennzeichen, 3 Tage), **Kfz-Versicherung** Pflicht (Haftpflicht/Teilkasko/Vollkasko, Beitrag alle 7 Tage, sonst erlischt der Schutz; Kasko senkt die Abschleppgebühr), **HU** (14 Tage, Neuwagen 28; in der Werkstatt ab Rang 2 oder an der Prüfstelle in LS Customs), Abmelden (keine Kfz-Steuer), Wunschkennzeichen, Nachschlüssel, Halterwechsel, Halterabfrage. Polizei: „Fahrzeugpapiere prüfen“ am Fahrzeug, Papiere im MDT, neue Bußgelder. Fahrzeuge von vor dem System gelten als zugelassen + Haftpflicht | `config/shared.lua` |
| `ds_police` | Polizei im Spiel: Handschellen, Durchsuchen, Eskortieren, Fahrzeug rein/raus, Kontrolle, Lizenz einziehen, Haft (xt-prison), Abschleppen, Dienst, Umkleide, Fuhrpark, `/notruf`, Notfallknopf, Kollegen auf der Karte | `config/shared.lua` |
| `ds_funk` | Funkgerät auf pma-voice (ersetzt `qbx_radio`): Item „Funkgerät“ benutzen, `/funk` oder **Bild↑**. Kanäle 1–10 = geschützter Behördenfunk (digital über die Funkmasten aus `ds_handy/funkmasten.lua`: klar, abgehackt oder weg; Sprecher-Anzeige, Teilnehmerliste), ab 11 = Jedermannfunk (analog, ~2,5 km direkt, Rauschen nach Entfernung/Gebäuden). Akku im Item (Laden im Fahrzeug), Status 1–6 und Notruftaste (1 s halten) für Polizei/Rettungsdienst, kein Funk gefesselt/bewusstlos | `config.lua` |
| `ds_sprache` | Sprache in der Nähe auf pma-voice: Stimmen aus geschlossenen Autos (Dach, Scheiben, Türen zu), durch Hauswände oder unter Wasser klingen dumpf und leiser; im selben Auto/Raum normal. **Bild↓ halten** = Megafon im Einsatzfahrzeug (Fahrer/Beifahrer, 60 m) oder Bühnen-Mikrofon (Team legt sie mit **`/buehne`** an, Reichweite je Mikrofon). Beim Umschalten der Sprechlautstärke (**^**) zeigt ein Kreis am Boden die Reichweite. Bewusstlos/unter Wasser stumm, Knebel per Target am Gefesselten (nur noch Murmeln, 1,5 m; ab beim Entfesseln) | `config.lua` |
| `ds_zellen` | Zellen im Revier: Team legt sie mit **`/zellen`** an (Platz in der Zelle, Ausgang vor der Tür, optional ox_doorlock-Tür, Plätze). Polizei im Dienst führt Gefesselte hin → Target **„In Zelle sperren“** (bis 30 Min., Grund, Akteneintrag im MDT). Restzeit oben im Bild, Zeit läuft nur online, wer die Zelle verlässt, wird zurückgesetzt. Effekten werden verwahrt und bei Entlassung zurückgegeben, Waffen/Munition/Drogen/Schwarzgeld kommen ins Asservatenfach (5000 + Nr.). Längere Haft weiter mit „Inhaftieren“ (xt-prison) | `config.lua` |
| `ds_mdt` | Polizei-Computer (App „MDT“ im Tablet F6, im Streifenwagen über ds_streife, Laptop im Revier): Leitstelle, Personenakten, Fahrzeuge, Fahndungen, Berichte, Strafkatalog (amerikanisch, 66 Delikte: Ordnungswidrigkeit/Vergehen/Verbrechen; Quelle `config/strafkatalog.lua` aus `scripts/strafkatalog/gen.py`, Übersicht `docs/STRAFKATALOG.md`). Vergehen → Zelle im Revier (`ds_zellen` übernimmt den Eintrag), Verbrechen → Staatsgefängnis | `config/shared.lua` |
| `ds_streife` | Arbeiten aus dem Streifenwagen: **Kennzeichen-Scanner** (Num 5, Kameras vorn/hinten, Abgleich mit Fahndungen, Diebstahl, Zulassung/Versicherung/HU, Halter gesucht – Ton und Anzeige bei Treffern), **Kennzeichen im MDT abfragen** (Num 8), **Verkehrskontrolle** per Knopf (Num 9: Meldung an Leitstelle und Kollegen mit Kartensymbol, Status 4, beim Beenden Ergebnis + Notiz → Protokoll in der Fahrzeugabfrage des MDT). Alles auch im Radialmenü (Z → Streife). **Einsatzausrüstung** am Heck (Target „Einsatzausrüstung“): Leitkegel, Absperrgitter, Straßenfackeln (brennen 15 Min. mit Licht), Nagelband (zersticht Reifen beim Überfahren) in die Hand nehmen und mit [E] abstellen (Vorschau, Mausrad dreht), Einsammeln per Target; Verband/Pflaster/9-mm-Munition; Vorrat je Fahrzeug, Auffüllen an der Wache. **Waffenhalterung** (Z → Streife): Schrotflinte/Karabiner nach Rang, geladen, nur in dieses Fahrzeug zurück – der Fuhrpark nimmt das Fahrzeug erst mit voller Halterung zurück. **Sondersignal** (Fahrer, Klasse 18): Q Blaulicht, R Sirenenton (Wail/Yelp/Priority), E Presslufthorn – GTA-Sirene stumm, Töne für alle hörbar; **Licht**: Frontflutlicht, Seitenlicht, Suchscheinwerfer (folgt dem Blick). **Radar** (Num 4/6): vorn/hinten Ziel + schnellstes Fahrzeug, eigene Geschwindigkeit, festhalten → Messung im Kontrollprotokoll | `config.lua` |
| `ds_dokumente` | Ausweis/Führerschein/Waffenschein vorzeigen (Karte mit Foto), Fahrschule (Theorie + Praxis), Waffenbehörde (Sachkunde + Prüfung Strafregister), Bürgeramt (Ersatzdokumente) | `config/shared.lua`, `config/server.lua` |
| `ds_firmen` | Firmen in Spielerhand (Version 2): Gründungsassistent im Gewerbeamt (17 Branchen, Namensprüfung, Sitz Gewerbefläche/Immobilie/Business-Center), bis zu 3 Firmen je Charakter, **Büro-PC** (alles) und **Tablet** (App „Firma“ im Tablet F6 oder `/firma`, dieselbe Oberfläche eingebettet, unterwegs Teilfunktionen), Rollen mit feinen Rechten, Audit-Log; NPC-Läden übernehmen, Imbiss/Café/Bar, Bäckerei/Brauerei/Weingut, Dienstleister; Firmenkonto in der Bank, Lager und Regal, Selbstbedienung am Tresen, Kasse, Großhandel, Herstellung nach Rezepten, Wochenpacht, Insolvenz, Verkauf | `config.lua` |
| `ds_haushalt` | Stadthaushalt: einmaliges Startkapital (Staatskasse, Firmen mit Ausgaben), Wochenbudget für Rettungsdienst, Krankenhaus und Polizei aus der Staatskasse (auffüllen bis Zielbetrag), `/haushalt` fürs Team | `config.lua` |
| `ds_steuern` | Kfz-Steuer (0,5 % des Fahrzeugwerts alle 7 Tage, vom Bankkonto) in die Staatskasse | `config.lua` |
| `ds_admin` | Admin-Tablet (F10 / `/admintablet`): Übersicht, Spieler (online + offline), Reports, Fahrzeuge, Welt & Server, Wirtschaft, Sanktionen, Logs, eigene Werkzeuge, Einstellungen. Rechte nach Rang (Support/Mod/Admin) | `config.lua` |
| `ds_mietwagen` | Mietwagen am Flughafen + Legion Square: Mietdauer + Kaution, Rückgabe an jeder Station, Reparaturkosten/Verspätung werden mit der Kaution verrechnet. Autos nur mit Führerschein, Roller ohne | `config.lua` |
| `ds_nahverkehr` | NPC-Taxi (Taxistand oder `/taxi`) und Bus (Haltestellen) mit Fahrer – Wartezeit und Fahrt mit [E] überspringbar | `config.lua` |
| `ds_fahrzeug` | Fahrzeug-Interaktion: Motor (G), Gurt (B, ohne Gurt Herausschleudern bei Unfall), Blinker/Warnblinker (Pfeiltasten), Fenster, Türen, Motorhaube, Kofferraum, Sitzplatz, Innenlicht – per Taste, Radialmenü (Z) und ox_target | `config.lua` |
| `ds_arbeitsamt` | Arbeitsamt (Rathaus Rockford Hills): Job annehmen/kündigen. Jobs mit Schicht am Depot, Firmenfahrzeug gegen Kaution und Lohn pro Tour: Müllabfuhr, Paketdienst, Busfahrer, LKW-Fahrer | `config.lua` |
| `ds_loadscreen` | Ladebildschirm „Glass & Motion“: Begrüßung mit Spielername, Fortschritt mit Stufen und fahrendem Auto, Tipps, Mini-Spiel „Sterne fangen“. Der Standard-`loadscreen` wird in `server.cfg` gestoppt | `html/app.js` (Tipps oben) |
| `ds_interaktion` | Umgebung per **[E]** (und Linke Alt-Taste): Geldautomaten und Bankschalter (Renewed-Banking), Getränke-, Snack- und Kaffeeautomaten sowie Imbissbuden (ox_inventory-Shops), Hinsetzen auf Bänke, Bushaltestellen und Stühle | `config.lua` |
| `ds_bank` | **Fleeca Bank:** Kontonummern (12-stellig), Bankkarten mit eigener PIN (Item), Online-Banking am Schalter (Übersicht, Zahlungen, Überweisen per Kontonummer, offene Zahlungen, Kredite, Bonität, Konten/Karten), Geldautomat, Einfrieren über MDT/Organisation. Geld bleibt bei Qbox (Privatkonto) bzw. Renewed-Banking (Organisationen) | `config.lua` |
| `ds_mechaniker` | Mechaniker-Job (Werkstätten LS Customs Burton und Sandy Shores, jede mit eigenem Lager und Spind – weitere über `Config.Werkstaetten`): Bauteile mit Verschleiß (Öl, Kühlung, Bremsen, Reifen, Getriebe + Motor/Karosserie) mit Auswirkungen aufs Fahren, Kilometerstand, **Werkstatt-App im Tablet (F6 → „Werkstatt“)** mit OBD-Diagnose, Aufträgen, Teilebestellung (Lieferung ins Lager gegen Gebühr oder Abholung am Großhandel, Firmenkonto), Lagerbestand und Rechnung; **Reparatur in echten Arbeitsschritten** (Reifen, Öl, Bremsen, Motor, Kühlung, Karosserie, Getriebe: Markierungen am Auto, Teile tragen, Wagenheber/Hebebühne, Muttern über Kreuz, Einfüllen bis zur Markierung, Geschick-Prüfungen; Fehler senken die Qualität, Mindestzeit serverseitig), Scheiben, Tuning-Einbau als Arbeitsschritte (Motor bis dahin gesperrt), Probefahrt-Protokoll, Schrottplatz (Gebrauchtteile mit Zustand, Verschrotten), für alle: Reifen/Ölstand prüfen und Waschen, Werkstatt-Lager, Abschleppwagen, Pannenhilfe-Ruf, Rechnung; ohne Mechaniker im Dienst NPC-Notdienst/Pannendienst; Pannen-Notfallset; **Dellen bleiben beim Ein-/Ausparken erhalten** (Qbox speichert nur Motor-/Karosseriewerte, nicht die Verformung) | `config.lua` |
| `ds_tankstelle` | Tanken wie im echten Leben: Super E10 / Super Plus / Diesel / Schnellladen (E-Autos), Literpreis, Tankgröße je Fahrzeugklasse, Zapfsäulen-Anzeige, Bar oder Karte; Fehlbetankung schadet dem Motor (Mechaniker/Pannendienst pumpt ab). Preis wird serverseitig berechnet | `config.lua` |
| `ds_karriere` | Jobs & Karriere (eigene Tablet-App: F6 → „Jobs & Karriere“, `/karriere`, oder **[E] am Empfang** der Firma): Stellenmarkt mit Stellenanzeigen, Bewerbung mit Anschreiben, Antwort per Handy-Mail. Laufbahnen für Mechaniker, Polizei (LSPD/BCSO/SASP), Rettungsdienst, Taxi, Autohaus, Immobilien: Einstellung als Azubi/Anwärter → Dienststunden + erledigte Arbeiten (Reparaturen, Bußgelder, Festnahmen, Wiederbelebungen) → Theorieprüfung im Tablet + praktische Prüfung (abgenommen von Meister/Ausbilder) → automatische Beförderung; Ränge ohne Prüfung befördert die Firmenleitung, sobald die Anforderungen erfüllt sind. Personal-Ansicht: Bewerbungen (Gespräch/Einstellen/Absage), Mitarbeiter-Fortschritt, Praxis bewerten, Stellenanzeige | `config.lua` |
| `ds_koerper` | Körper **im Inventar (F2)** als Panel neben den Taschen (Drag & Drop: Kleidungsstück auf den Körper = anziehen, Medizin auf eine Zone = behandeln) und große Ansicht mit **F3** / `/koerper`: Silhouette mit 7 Zonen (Kopf, Brust, Bauch, Arme, Beine), Verletzungen nach Art (Prellung, Schnitt, Schuss, Bruch, Verbrennung) und Stufe, Blutung und Blutvolumen, Auswirkungen (Hinken, Zittern beim Zielen, Schwindel, Ohnmacht). Erste Hilfe für alle (Pflaster, Verband, Kühlpack, Schmerzmittel, Brandsalbe, Erste-Hilfe-Set), Fachbehandlung durch MFA/Sanitäter (Wundversorgung, Druckverband, Schiene, Infusion) und Ärzte (Naht; OP und Gips nur im Krankenhaus). Andere per Alt-Taste „Untersuchen“. Notaufnahme (NPC), wenn kein Personal im Dienst. **Kleidung als Items**: einzeln ausziehen (landet im Inventar), Kleidungsstück benutzen = anziehen; im Kleidungsladen ersetzte Teile kommen ins Inventar. Neuer Job `krankenhaus` (MFA in Ausbildung → MFA → Assistenzarzt → Facharzt → Chefarzt) | `config.lua` |
| `ds_immobilien` | Immobilien: Wohnungen, Penthäuser, Häuser (mit Garten), Villen und reine Garagen in eigener Instanz (GTA-Online-Interiors). Kauf, Miete, Verkauf an Spieler oder die Stadt, Makler-Job (`realestate`), Schlüssel/Mitbewohner, Klingel, Grundsteuer + Nebenkosten, Garage am Objekt, Einbruch mit Alarm. Möbelhaus + Katalog, Einrichten frei in X/Y/Z mit Drehung, eigene Bilder per Link, Lager und Kleiderschrank als Möbel, Grundstücksgrenze mit Gartenmöbeln, abschließbaren Toren und entfernbaren Welt-Objekten | `config.lua` |
| `ds_rucksack` | Rucksäcke in drei Größen (Daypack 20 L, Rucksack 35 L, Trekkingrucksack 65 L) mit eigenem Fach-Inventar; Inventar mit drei Fenstern (eigenes, geöffnetes und Rucksack) – Ziehen zwischen allen drei; Rechtsklick auf einen Rucksack im Kofferraum/Handschuhfach/Boden zeigt ihn direkt; Inhalt zählt zum Gewicht; ein Rucksack am Körper, sichtbar auf dem Rücken | `config.lua` |
| `ds_krimi` | Kriminalität: Schwarzgeld und Geldwäsche (NPC, Gebühr, Tageslimit), Cannabis-Anbau, Abpacken mit Feinwaage, Straßenverkauf an Passanten mit Polizeialarm; Ladenraub (Kasse, Tresor), Fahrzeug-Hehler, Juwelierraub (Vitrinen, Alarmsirene, Schmuck-Ankauf beim Hehler); Orte per `/krimi` – siehe `docs/KRIMINALITAET.md` | `config.lua` |
| `ds_orte` | Orte-Werkzeug **`/orte`** (Team): feste Punkte anderer Resources ingame verschieben – Krankenhaus (Aufwachen, Dienst, Umkleide, Lager, Materialschrank, Fuhrpark, Hubschrauber), Autohaus (Verkäufer, Vorschau, Auslieferung, Probefahrt), Bankschalter, Laden-Verkäufer (24/7, Getränkemarkt, YouTool, Ammu-Nation). Gespeichert in `ds_orte/data/orte.json` (kommt per `sync.sh` ins Repo), gilt nach Neustart der Resource (Knopf im Menü) | `config.lua` |
| `ds_startklar` | Inbetriebnahme **`/startklar`** (Team): Prüfliste in drei Blöcken (Pflicht, Stadt, Testrunde), automatische Prüfungen (Resources, Convars, Polizei, Karte, Firmen, ingame gesetzte Punkte, doppelte Orte), Rundgang mit Teleport zu allen Config-Koordinaten und „richtige Stelle ist hier“. **`/startbericht`** schreibt `data/bericht.md` für die Fehlerbehebung. Ablauf: `docs/STARTKLAR.md` | `config.lua` |
| `ds_aufzug` | Aufzüge für beliebige Gebäude mit **echter Kabine**: an der Etage **[E]** öffnet das Bedienfeld (Anzeige mit Etage und Richtung, Ruftaste). Die Kabine fährt Etage für Etage (2,2 s je Etage), hält in Fahrtrichtung wie ein echter Aufzug, Gong und Türgeräusch für Umstehende. **Einsteigen**, wenn die Türen offen sind; in der Kabine Etage wählen, Tür auf/zu, aussteigen. **Mehrere fahren gemeinsam** (bis 8, sie hören sich), jeder steigt an seiner Etage aus. Zugang je Etage: Job/Mindestrang/Dienst, **Schlüsselkarte** (Item `aufzugkarte`, Code in den Metadaten, sperrbar), **Firma oder Immobilie** als Inhaber (deren Mitglieder bzw. Schlüsselinhaber dürfen hin; Inhaber verwalten am Bedienfeld „Etage verwalten“: für alle öffnen, Karten ausstellen/sperren, Personen freigeben). Team legt mit **`/aufzug`** Etagen an. Gespeichert in `ds_aufzug/data/aufzuege.json` (per `sync.sh` ins Repo) | `config.lua` |
| `ds_gangs` | Gangs und Gebiete: Gründungsantrag in der Crew-App, Freigabe im Admin-Tablet, Ränge (Qbox-Gangs); Verwaltung in der **App „Crew“ im Tablet** (F6; mit `Config.Tablet.itemNoetig = true` nur mit Crew-Tablet-Item, YouTool: Mitglieder/Ränge, Einladen, Gebiete, Kasse, Ansagen); Stadtteile mit Einfluss (Präsenz, Drogenverkauf, Graffiti, Gegner ausschalten), Boni im eigenen Gebiet; Graffiti sprühen/übersprühen/entfernen; Versteck mit Lager und Kasse (`/gangs`) – siehe `docs/GANGS.md` | `config.lua` |
| `ds_uebung` | **Übungen für Polizei und Rettungsdienst** (Team, `group.admin`, live nutzbar und geloggt): `/uebung` (Menü), `/testperson <vorlage>` (NPC vor dir: Ausweis, Atemalkohol, Durchsuchen, Fesseln, Eskortieren, ins Auto setzen, Flucht/Widerstand, Fahrer halten bei Blaulicht an), `/testnotruf <art>` (Einsatzort 150–600 m entfernt, Alarm an Leitstelle/Rettung, Szene entsteht beim Annähern; Unfall, Schuss, Herzstillstand nutzen die Übungspuppe aus `ds_medical`). Fiktive Personalien und Kennzeichen mit „UEB“ sind im MDT abfragbar (Akte, Strafregister ohne Bescheid/Haft, Fahndung); „Testdaten im MDT löschen“ räumt sie weg | `config.lua` |
| `ds_diensttablet` | Server und Daten der **Dienst-Apps im Tablet** (F6 → App des Jobs, Oberfläche in `ds_tablet/html/apps/dienst.js`) für Rettungsdienst/Krankenhaus, Taxi, Autohaus und Immobilien: Status, Schwarzes Brett, Team, Rechnungen mit Vorlagen; Einsätze, Patientenakten, Untersuchung (Vitalwerte, Verletzungen aus `ds_koerper`); Taxi-Anfragen aus der Handy-App, **Taxameter**, Fahrtenbuch; Fahrzeugkatalog mit Verkauf an Kunden, Verkaufsbuch; Objektliste des Maklers | `config.lua` |
| `ds_handy` | Handy „iFruit 18“ im iPhone-Stil (Taste **M** oder Item): Gerät + SIM-Karte (Nummer hängt an der SIM), Tarife mit Guthaben/Datenvolumen, Netzabdeckung, Akku, Anrufe über pma-voice mit hörbarem Klingelton, iMessage/SMS, Kontakte, Einstellungen, Notruf 110/112/911, Mobilfunkladen, App Store (Karten/Navi, Banking, Rechnungen, Mail, Kamera, Fotos, Notizen, Kalender, Uhr, Wetter, Garage, Arbeit, Dienste, Taxi, Marktplatz, Birdy, Weazel News, Crew) – siehe `docs/HANDY.md` | `config.lua` |
| `ds_karte` | Eigene Karte: 5-stellige Postleitzahlen je Stadtteil, Adressen mit Hausnummern (`/adresse`, `/plz`, Immobilien), PLZ im HUD und in Notrufen, Straßenkarte aus Spieldaten (Handy-App „Karten“, Tablet „Karte“), Admin-Scan `/kartescan`. Doku: `docs/KARTE.md` | `config.lua`, `data/plz.json` |
| `ds_poller` | Versenkbare Poller (z. B. Revier-Einfahrt): **Ende**-Taste oder Radialmenü, auch aus dem Fahrzeug, nur Berechtigte im Dienst, kein Automatikbetrieb; blockiert, wenn ein Fahrzeug darauf steht. Einrichten mit `/poller`: Gruppen, Poller setzen oder feste Karten-Poller übernehmen (werden ausgeblendet und durch bewegliche ersetzt) | `config.lua` |
| `ds_medical` | Bewusstlosigkeit statt Tod, Notruf, Notfallversorgung (Kreislauf, Puls/Atmung, Blutung, Herzdruckmassage, Defibrillator, Adrenalin, Infusion, Leichensack, Notfallrucksack, Rollstuhl), Krankenhaus-Respawn nach 10 Min. (nur illegale Items weg), Dienst an/aus | `config/shared.lua`, `config/server.lua` |

## Charakterauswahl (`ds_multichar`)

![Charakterauswahl](../../../docs/images/charakterauswahl.png)

- Karten unten (Kippeffekt beim Drüberfahren), Details rechts, **Spielen** (oder Doppelklick auf die Karte / Enter). Figur in der Mitte mit gedrückter Maus drehen.
- **Neuer Charakter** auf einem freien Slot: Formular im Glas-Panel, Geschlecht wechselt die Vorschau-Figur, Fehler (z. B. ungültiger Name) erscheinen direkt im Formular.
- **Löschen** (`Config.AllowDelete`): vollen Namen eintippen. Vor dem Löschen werden alle Daten in `ds_archiv_<tabelle>` kopiert (Spielerdaten, Aussehen, Outfits, Fahrzeuge, Bankkonto, Handy-Kontakte/Notizen/Galerie/Profile) und in `ds_charakterarchiv` vermerkt. Das Team holt sie mit `/charwiederherstellen <Bürger-ID>` zurück – auch nach einem Character Kill. Handy-Daten, an denen andere Spieler hängen (Tweets samt Likes/Meldungen, Match-Views), werden vor dem Löschen entfernt und **nicht** archiviert. Ob das Löschen wirklich geklappt hat, wird geprüft – sonst bleibt der Charakter unverändert und der Spieler bekommt eine Fehlermeldung. Achtung: Hat der Account inzwischen alle Slots belegt, ist der zurückgeholte Charakter erst sichtbar, wenn ein Slot frei ist (oder `ServerConfig.SlotOverrides`).

## Ablauf für neue Spieler

1. Verbinden → `ds_whitelist` prüft Discord-/License-ID (Admins kommen immer rein).
2. `ds_multichar`: Charakter anlegen (Name, Geburtsdatum, Geschlecht, Nationalität, Hintergrund). Alles wird serverseitig geprüft.
3. `ds_einreise`: Spawn am Flughafen LSIA in einer eigenen Dimension (Bucket 7700). Bereich kann nicht verlassen werden, Schießen deaktiviert.
4. Aussehen im illenium-appearance-Editor festlegen.
5. Am Schalter `[E]` → Befragung (6 zufällige Fragen, 5 richtig nötig, sonst 2 Min. Sperre).
6. Optional (`ServerConfig.StaffApproval = true`): Team gibt frei mit `/einreise freigeben <id>`.
7. Ausweis (`id_card` mit Charakterdaten) + Handy ins Inventar, Spieler in der Stadt.

## Befehle

| Befehl | Wer | Wirkung |
|---|---|---|
| `/whitelist add discord:123… [Notiz]` | Admin, Konsole | Freischalten |
| `/whitelist remove discord:123…` | Admin, Konsole | Entfernen |
| `/whitelist check discord:123…` | Admin, Konsole | Prüfen |
| `/einreise liste` | Support+ | Wer steckt gerade in der Einreise? |
| `/einreise freigeben <id>` | Support+ | Einreise sofort abschließen |
| `/einreise zuruecksetzen <id>` | Support+ | Zurück in die Befragung |
| `/einreise bereich` | Support+ | Einreisebereich betreten/verlassen |
| `/reports` | Support+ | Offene Support-Anfragen: übernehmen, zum Spieler teleportieren, erledigen |
| `/reportstats` | Support+ | Statistik: erledigte Anfragen pro Teammitglied (7/30 Tage, gesamt, Ø Bearbeitungszeit) |
| `/halterabfrage <Kennzeichen>` | Support+ | Halter und Modell zu einem Kennzeichen |
| `/givekey <id> [Kennzeichen]` | Admin | Schlüssel-Item geben (ohne Kennzeichen: Fahrzeug, in dem der Spieler sitzt) |
| `/lizenz <id> <driver\|weapon> <geben\|nehmen>` | Admin, Polizei ab Rang 3 | Lizenz manuell erteilen (inkl. Dokument) oder entziehen |
| `/revive [id]` | Mod+ | Spieler (oder sich selbst) wiederbeleben |
| `/chararchiv [Suche]` | Admin | Gelöschte/getötete Charaktere im Archiv anzeigen |
| `/charwiederherstellen <Bürger-ID>` | Admin | Charakter samt Aussehen, Fahrzeugen, Bankkonto, Handydaten aus dem Archiv zurückholen |
| `/charakterkill <Bürger-ID>` | Admin | Character Kill vorbereiten, Bestätigung mit `/charakterkill <Bürger-ID> ja <Grund>` – Charakter wird in `ds_charakterkills` archiviert und gelöscht |

## Tod und Rettungsdienst (`ds_medical`)

- Bei 0 HP wird man **bewusstlos** statt tot (liegt am Boden, nur Kamera, Chat und Sprechen möglich). Andere können einen durchsuchen.
- **[G]**: Notruf an alle Sanitäter im Dienst (Benachrichtigung + Marker + Wegpunkt), max. alle 2 Min.
- Aufwecken nur noch über die **Notfallversorgung** (siehe unten): Kreislauf und Blutung versorgen, bis der Patient wieder ansprechbar ist, dann **Aufhelfen**. Ist er ansprechbar, kann er auch selbst aufstehen ([E] 2,5 s halten). Inventar bleibt komplett.
- Solange jemand den Patienten versorgt (letzte Maßnahme < 60 s), wartet der automatische Krankenhaus-Respawn.
- Nach **10 Minuten** automatisch im nächsten Krankenhaus (Pillbox, Sandy, Paleto). Dabei gehen **nur illegale Items** verloren (Liste in `config/server.lua`; Waffen/Munition zählen dazu, bis es einen Waffenschein gibt – außer für Polizei).
- Ausloggen während der Bewusstlosigkeit bringt nichts: Zustand und Restzeit werden im Charakter gespeichert.
- Rettungsdienst-Job zuweisen: `/setjob <id> ambulance <rang 0-4>` (qbx_core). Dienst an/aus: `[E]` am Empfang der Krankenhäuser.

### Wache und Ausrüstung (Rettungsdienst und Krankenhaus)
An jedem Krankenhaus (Pillbox, Sandy, Paleto; Koordinaten in `config/shared.lua` → `Config.Wachen`, bitte ingame prüfen):
- **Umkleide:** Dienstkleidung (auch für den Krankenhaus-Job), gespeicherte Outfits, Zivilkleidung.
- **Lager:** gemeinsames Lager je Wache (60 Fächer, 300 kg).
- **Materialschrank:** Verbandsmaterial, Infusionen, Gips usw. Das bezahlt das Konto der Wache bzw. Klinik (Wochenbudget aus der Staatskasse, `ds_haushalt`), nicht der Mitarbeiter.
- **Fuhrpark:**

  | Fahrzeug | Wer |
  |---|---|
  | Rettungswagen (RTW) mit Trage | Rettungsdienst ab Rang 0 |
  | Notarzteinsatzfahrzeug (NEF) | Notarzt ab Rang 3 |
  | Rettungshubschrauber (RTH) | Notarzt ab Rang 3, nur Pillbox-Dach |
  | Krankentransport (KTW) mit Trage | Krankenhaus ab Rang 1 |

  Bei der Rückgabe wird die Trage mit entsorgt.

### Personen tragen (alle)
- Linke Alt-Taste an einer Person → **Tragen** (Feuerwehrgriff).
- Bewusstlose oder gefesselte Personen werden ohne Nachfrage getragen. Wache Personen müssen zustimmen (15 Sekunden Zeit).
- **[G]** setzt ab. Wache Getragene können sich mit [G] losreißen.
- Beim Tragen geht kein Sprinten, kein Schießen und kein Einsteigen.

### Trage (Rettungsdienst/Krankenhaus im Dienst)
1. Am RTW/KTW (Linke Alt-Taste): **Trage herausnehmen** – oder das Item **Trage (zusammengeklappt)** benutzen (z. B. im Krankenhaus). Du schiebst sie sofort.
2. Beim Schieben: **[E] anhalten** (Trage bleibt stehen), **[G] zusammenklappen** (am Fahrzeug mit freiem Trageplatz: verstauen, sonst als Item ins Inventar). Unten im Bild steht, welche Taste was macht.
3. An der Trage: **Patient auflegen** (Person in max. 4 m; wache Personen müssen zustimmen; übernimmt auch von Tragen/Eskortieren).
4. An der Trage: **In den Rettungswagen laden**. Der Patient fährt liegend mit. Am Ziel: am Fahrzeug **Trage ausladen**.
5. An der Trage: **Auf Behandlungsplatz umlagern** (OP-Tisch, Schockraum, Röntgen, Bett in der Nähe), **Patient herunternehmen**, **Trage zusammenklappen**. Wache Patienten stehen mit [G] selbst auf.

Trage-Modell und Positionen (Schieben, Patient, im Fahrzeug) stehen in `Config.Trage`. Ich habe dafür ein Krankenhausbett-Modell aus GTA gewählt, weil es keine echte Rolltrage im Spiel gibt. Die Offsets sind Schätzungen und müssen ingame justiert werden.

### Notfallversorgung (Erste Hilfe für alle, Rettungsdienst mit mehr)
Neben einer bewusstlosen Person (oder Übungspuppe) erscheint **[E] Notfallversorgung**. Das Menü zeigt nur, was du darfst und dabei hast.

| Maßnahme | Wer | Ablauf |
|---|---|---|
| Puls fühlen | alle | Ort wählen (Tab: Halsschlagader/Handgelenk), Druck mit dem Mausrad einstellen, bis du den Puls spürst, dann 15 s jeden Schlag mit der Leertaste zählen. „N“ = kein Puls. Bei Schock ist der Puls am Handgelenk nicht tastbar. |
| Atmung prüfen | alle | 10 s Brustkorb beobachten, dann einschätzen: normal / flach / keine |
| Blutung stillen | alle, braucht `verband` | Zeiger viermal im grünen Bereich stoppen (Leertaste), zwei Fehlgriffe erlaubt |
| Herzdruckmassage | alle | 30 Kompressionen im Takt 100–120/min (Leertaste), dann 2× beatmen (B). Jeder Zyklus wird bewertet. |
| Patient untersuchen | Dienst | Draufsicht mit Körperzonen, Verletzungsliste mit passender Behandlung, Befunde, Hinweis zum nächsten Schritt |
| Defibrillator | Dienst, braucht `defibrillator` | A analysieren, Leertaste halten = laden, S = Schock, Pfeiltasten = Energie (120/150/200 J). Schock wirkt nur bei Kammerflimmern. |
| Adrenalin | Dienst, braucht `adrenalin` | nur bei Herz-Kreislauf-Stillstand, frühestens alle 3 Minuten |
| Infusion | Dienst, braucht `infusion` | ersetzt Blutvolumen |
| Tod feststellen | Dienst, braucht `leichensack` | erst nach 10 Minuten Stillstand in Asystolie; der Patient kommt danach sofort ins Krankenhaus |

**So funktioniert der Kreislauf** (Server, `server/kreislauf.lua`; Werte in `config/notfall.lua`): Jeder Bewusstlose hat einen Herzrhythmus, den man nur durch Messen erfährt.
- Großer Blutverlust (unter 15 %) oder Ertrinken → Stillstand ohne Puls (PEA). Strom, Kopf- oder Brustschuss können Kammerflimmern auslösen.
- Ohne Herzdruckmassage wird Kammerflimmern nach 4 Minuten, PEA nach 3 Minuten zur Asystolie.
- PEA: erst die Ursache beheben (Blutung stillen, Infusion bis mindestens 40 % Blut), dann Herzdruckmassage und Adrenalin. Ein Schock hilft hier nicht – wie in echt.
- Kammerflimmern: Schock. Die Chance steigt mit laufender Herzdruckmassage und Adrenalin und sinkt mit der Dauer des Stillstands.
- Nach dem Wiederkehren des Kreislaufs wird der Patient ansprechbar, wenn er 30 s stabil ist (keine Blutung, mindestens 50 % Blut). Blutet er weiter, kann der Kreislauf wieder versagen.

**Material im abgestellten Rucksack zählt mit:** Liegt ein Notfallrucksack in 4 m Nähe, nimmt die Versorgung Verband, Infusion, Adrenalin usw. auch direkt daraus.

### Klinik: Behandlungsplätze, Blut, Ultraschall, Röntgen, Operation
**Plätze einrichten (Team, `group.admin`):** Im Krankenhaus (auch in einem MLO) an die Liege/den Tisch stellen und `/klinikpunkt <typ> [Name]` eingeben. Eine liegende Vorschau zeigt, wie der Patient liegen wird: Mausrad dreht, Bild ↑/↓ ändert die Höhe, Linksklick speichert. `/klinikpunkte` listet alle Plätze (hingehen, löschen).

| Typ | Was dort geht |
|---|---|
| `op` (OP-Tisch) | Operation, Gips, Ultraschall, Transfusion (Infusionsständer) |
| `schockraum` | Gips, Ultraschall, Transfusion |
| `roentgen` | Röntgen |
| `bett` (Krankenbett) | Transfusion |

**Ablauf:** Am Platz (Linke Alt-Taste) **Patient hinlegen** – bewusstlos, wach (muss zustimmen), von der Trage oder eine Übungspuppe. Danach öffnet [E] am Patienten (oder **Patient versorgen** am Platz) das bekannte Menü mit den zusätzlichen Punkten:

| Maßnahme | Wer (im Dienst) | Ablauf |
|---|---|---|
| Blutgruppe bestimmen | Krankenhaus ab Rang 1, Rettungsdienst ab Rang 1 | `bedsidetest`: Blutgruppe (AB0 + Rhesus, aus dem Charakter) erscheint im Befund |
| Blutkonserve anhängen | Krankenhaus ab Rang 1, Notarzt (Rettungsdienst ab Rang 3) | Konserve aus dem Inventar wählen; läuft ca. 60 s (+12 % Blut). Unverträgliche Gruppe → Transfusionsreaktion (Schaden, bei Bewusstlosen Kammerflimmern möglich). 0 negativ passt immer. |
| Ultraschall (eFAST) | wie Konserve | Am Schockraum/OP-Tisch oder mit dem tragbaren `ultraschallgeraet`. Schallkopf auf die 6 Punkte setzen und ruhig halten. Befund: freie Flüssigkeit, Herzaktion, Perikarderguss, Lungengleiten. Danach steht ein **Behandlungsplan** in der richtigen Reihenfolge da. |
| Röntgen | wie Konserve | Nur auf dem Röntgen-Platz; Zone wählen. Brüche und Projektile werden sichtbar und gelten danach als geröntgt. |
| Operation | Krankenhaus ab Rang 2 | Nur auf dem OP-Tisch, braucht `nahtset` + `verband`. Wache Patienten bekommen eine Narkose (`narkosemittel`, Bildschirm schwarz bis zum Ende). Schritte als Minispiel: Projektil orten (Sonde, Ton wird höher; X zeigt das Röntgenbild), desinfizieren, einschneiden, absaugen, Projektil ziehen, Blutungen stillen, nähen, Verband. Während das Wundgebiet offen ist, blutet es – der Blutverlust wird dem Patienten abgezogen. |
| Gips | Krankenhaus ab Rang 2 | Schockraum oder OP, nach dem Röntgen, braucht `gips`: Bruchstück reponieren (ziehen, Mausrad dreht), polstern, Gips wickeln (Kreise), aushärten lassen. |

Etwa 65 % der Schusswunden sind Steckschüsse (Projektil steckt), der Rest Durchschüsse. Die bisherigen Fortschrittsbalken „Operation“ und „Röntgen und Gips“ aus der Körper-Ansicht (F3) gibt es nicht mehr – das läuft jetzt über die Plätze. Werte in `config/klinik.lua`.

### Notfallrucksack und Rollstuhl
- **Notfallrucksack** (`notfallrucksack`, 20 Fächer, 15 kg): im Inventar „Benutzen“ öffnet ihn, „Abstellen“ stellt ihn ab (Vorschau, Mausrad drehen, Linksklick setzen, Rechtsklick abbrechen). Am Boden: Linke Alt-Taste → **Öffnen** oder **Aufheben**. Abgestellte Rucksäcke bleiben über Neustarts liegen. Vor dem ersten Abstellen einmal öffnen (dabei wird er eingerichtet).
- **Rollstuhl** (`rollstuhl`): Item benutzen stellt ihn auf. Am Rollstuhl: **Hinsetzen**, **Person hineinsetzen** (wache Person muss zustimmen; Bewusstlose gehören auf die Trage), **Schieben** ([G] loslassen), **Person aufstehen lassen**, **Zusammenklappen**. Wer sitzt, fährt mit W/S und lenkt mit A/D, solange niemand schiebt; [X] steht auf.
- Modelle und Offsets in `Config.Notfall.rucksack` / `.rollstuhl` / `.leichensack` sind geschätzt und müssen ingame justiert werden. Fehlt ein Modell, nimmt der Rucksack bzw. Leichensack ein Ersatzmodell.

Alles kommt aus dem Materialschrank der Wachen (bezahlt das Konto der Wache).

### Allein testen (Team)
| Befehl | Wirkung |
|---|---|
| `/verletzen zone art [stufe] [id]` | Verletzung zufügen, z. B. `/verletzen bein_l bruch 3`. Zonen: kopf, brust, bauch, arm_l, arm_r, bein_l, bein_r. Arten: prellung, schnitt, schuss, bruch, verbrennung |
| `/bewusstlos [id]` | sofort bewusstlos werden |
| `/medtest` | Testmodus: Fachbehandlungen (Naht, Gips, Infusion …) auch an dir selbst in der Körper-Ansicht (F3); Job Rettungsdienst/Krankenhaus im Dienst nötig |
| `/klinikpunkt typ [Name]`, `/klinikpunkte` | Behandlungsplätze setzen bzw. verwalten (siehe Klinik) |
| `/notfallpuppe [szenario]` | Übungspatient vor dir: `stabil`, `blutung`, `kammerflimmern`, `pea`, `asystolie`; `weg` entfernt deine Puppen. Mit `/medtest` hast du die Rechte des Rettungsdienstes. |
| `/revive [id]`, `/heilen [id]` | wieder aufwecken bzw. alles heilen |

Rechte: `Config.TestRecht` (Standard `group.admin`).

**Zweiter Spieler auf demselben PC:** FiveM lässt sich meines Wissens mit `-cl2` ein zweites Mal starten (Verknüpfung auf `FiveM.exe -cl2`). Beide Clients haben dieselbe Rockstar-Lizenz. Damit qbx_core den zweiten nicht wegen doppelter Lizenz rauswirft, auf dem **Testserver** `set ds_testclient true` setzen (z. B. in `secrets.cfg`), danach neu starten. Jeder Client wählt einen anderen Charakter; derselbe Charakter kann nicht doppelt eingeloggt sein. Auf dem öffentlichen Server **nicht** setzen.

Rechte: `server-data/permissions.cfg` (`ds.whitelist.bypass`, `ds.einreise.admin`). Admins: `add_principal identifier.fivem:<id> group.admin` in `secrets.cfg`.

## Fleeca Bank (`ds_bank`)

Es gibt eine Bank: **Fleeca**. Jedes Konto hat eine **12-stellige Kontonummer** (z. B. `9466 0889 8348`), auch Firmen-, Behörden- und Gangkonten.

**Karte und PIN**
- Jeder Charakter bekommt beim ersten Login nach dem Update eine **Bankkarte** und einen **Brief mit Kontonummer und PIN** (Item, Benutzen zeigt den Zettel). Passt nichts mehr ins Inventar, gibt es die Karte als Ersatzkarte am Schalter.
- Jede Karte hat ihre **eigene PIN**. Ändern: am Schalter „PIN ändern“ (alte PIN, neue PIN, wiederholen). 3× falsch sperrt die Karte.
- **Ohne Karte kein Zugriff** an Automat und Schalter. Am Schalter bedient die Bank nur den Karteninhaber. Am **Automaten** geht jede Karte mit der richtigen PIN – auch eine gestohlene (Tageslimit $5.000 je Karte).
- **Ersatzkarte** am Schalter: Personalausweis (`id_card`) dabei, $25 Gebühr. Alle bisherigen Karten des Inhabers für dieses Konto werden gesperrt, es kommt eine neue Karte mit neuem PIN-Brief.
- **Karte sperren** in der App oder im Online-Banking (Konten).
- **Kartenzahlung in Läden** (ox_inventory): Reicht das Bargeld nicht, wird nur dann vom Konto bezahlt, wenn eine eigene, aktive Karte im Inventar ist.

**Schalter** (Bankschalter-NPC): Kontoübersicht (mit Karte), Ersatzkarte, PIN ändern, **Geschäftskunden: <Firma>** für jedes Firmen-/Behördenkonto mit Berechtigung (Firmenkarte ausstellen, Konto einfrieren/freigeben). Mit Karte + PIN öffnet sich das **Online-Banking**:

| Seite | Inhalt |
|---|---|
| Übersicht | Guthaben, Ein-/Ausgaben 30 Tage, nächste Auszahlung (Gehalt, Countdown), Kontostatus, Kontostand-Verlauf, Statistik, letzte Eingänge/Zahlungen, offene Zahlungen, Finanzierungen |
| Zahlungen | alle Buchungen mit Kategorien (Gehalt, Tanken, Einkauf, Überweisung, Wohnen, Finanzierung, Fahrdienst, Gebühren, Bargeld, Fahrzeug, Steuern, Rechnung) und Suche |
| Überweisen | **nur per Kontonummer**, Empfängername wird angezeigt, zuletzt genutzte Empfänger, Betrag, Verwendungszweck, Beleg mit „Kontostand danach“, Prüfen + Bestätigen. Geht auch an Empfänger, die nicht in der Stadt sind |
| Offene Zahlungen | Rechnungen und Bußgelder (`ds_billing`), direkt bezahlen; älter als 7 Tage = überfällig |
| Finanzen | Kredite der Staatsbank (`ds_firmen`): Liste, Restschuld, nächste Rate; am Schalter beantragen und tilgen |
| Bonität | 0–1000 Punkte mit Faktoren (Guthaben, regelmäßige Einnahmen, Ausgaben, offene Rechnungen, Kredite, Zahlungsausfall, Sperre) |
| Konten | alle eigenen Konten mit Karten (sperren), Firmenkonten einfrieren/freigeben |

**Geldautomat:** Karte wählen, PIN, dann Abheben (Schnellbeträge oder frei), Einzahlen, letzte Buchungen, Restlimit. Keine Überweisungen am Automaten.

**Handy-App „Fleeca“:** Anmeldung mit der PIN einer eigenen Karte (Karte muss nicht dabei sein). Übersicht, Zahlungen, Überweisen per Kontonummer, offene Zahlungen bezahlen, Konten & Karten (sperren, Firmenkonto öffnen/einfrieren), Finanzen und Bonität ansehen.

**Eingefroren:** Alle Ein- und Ausgänge sind gesperrt (Gehalt, Kartenzahlung, Rechnungen, Überweisungen, Abheben). Einfrieren kann die **Polizei im MDT** (Personenakte → „Konto einfrieren“, Rang ab 2, Grund Pflicht, Notiz in der Akte) oder die **Organisation** selbst für ihr Konto. Was das MDT eingefroren hat, kann nur das MDT freigeben.

Hinweise: Das Privatkonto ist weiter das Qbox-Bankguthaben, Firmenkonten liegen in Renewed-Banking. Das Buchungsjournal der Privatkonten steht in `ds_bank_buchungen` (alle Qbox-Bankbewegungen mit Buchungstext), Firmenkonten nutzen den Verlauf von Renewed-Banking. Die PIN wird nur als Prüfsumme gespeichert. Werte (Limits, Gebühren, Kategorien) in `ds_bank/config.lua`.

## Rechnungen und Bußgelder (`ds_billing`)

- **Ausstellen:** Wer einen Job aus `Config.Jobs` hat und **im Dienst** ist, sieht am Spieler (ox_target, max. 3 m) „Rechnung / Bußgeld ausstellen“. Polizei und Rettungsdienst wählen zuerst eine Vorlage aus dem Katalog oder „Freier Betrag“.
- **Bezahlen:** `/rechnungen` zeigt alle offenen Posten; bezahlt wird vom Bankkonto (nur mit Deckung).
- **Geld:** geht auf das Firmenkonto des Jobs (Renewed-Banking, sichtbar im Kontoauszug). Optional erhält der Aussteller eine Provision (`commission`, z. B. Rettungsdienst 10 %, Polizei 0 %), auch wenn er offline ist.
- **Stornieren:** unter `/rechnungen` → „Rechnungen von <Firma> verwalten“ – der Aussteller selbst oder der Chef.
- Alles steht in der Tabelle `ds_rechnungen` (inkl. bezahlt/storniert, von wem, wann).
- **Firmen (`ds_firmen`):** Firmen stellen Rechnungen im Büro-PC/Tablet (Spalten `firma`, `auftrag`, `positionen`). Zahlt eine Person, bucht `ds_firmen` die Zahlung ins Firmenjournal (Umsatzsteuer, Auftrag „bezahlt“); ist `ds_firmen` nicht gestartet, geht das Geld wie bisher direkt aufs Firmenkonto. Rechnungen an Firmen (`firma:<id>`) bezahlt die Firma im Büro-PC unter „Rechnungen → Eingang“.

## Spieler-Tablet (`ds_tablet`)

![Tablet](../../../docs/images/tablet-1-charakter.png)

Ein Tablet für alle (iPad-Stil). Es gibt **keine Job-Tablets mit eigener Taste** mehr: Wer einen passenden Job hat, bekommt die App auf das Tablet gelegt.

- **F6** (oder `/tablet`) holt das Tablet heraus (Prop + Animation). **ESC** geht schrittweise zurück: Dialog → Kontrollzentrum → App-Unterseite → Bearbeiten beenden → Tablet weglegen. Taste änderbar in den FiveM-Tastenbelegungen.
- **Sperrbildschirm:** Uhr, Datum, kleine Hinweise (offene Rechnungen, Dienst). Entsperren durch Klick oder Wischen nach oben.
- **Home-Bildschirm** (gleiche Engine wie am Handy, `ds_handy/html/home.js`): gedrückt halten → Bearbeiten (Apps wackeln), Apps ziehen, auf eine andere App ziehen und kurz halten → Ordner, an den Rand ziehen → Seite wechseln, „+“ → Widgets (Uhr, Wetter, Dienst, Rechnungen, Server, Support; klein/mittel/groß), „–“ entfernt eine App vom Home-Bildschirm (bleibt in der App-Mediathek, letzte Seite). Dock unten (bis 6 Apps).
- **Kontrollzentrum** (Klick oben rechts auf WLAN/Akku): Streamer-Modus, dunkel/hell, Helligkeit, Sperren, Weglegen, Einstellungen.
- **Spieler-Apps:** Profil, Rechnungen (direkt bezahlen), Support, Server (Status, Links, Tastenbelegung), Karte (`ds_karte`), Einstellungen (Anzeige, Hintergrund, Home zurücksetzen, Datenschutz), Jobs & Karriere, HUD.
- **Job-Apps** (`Config.JobApps` in `config/shared.lua`): Rettungsdienst (`ambulance`), Klinik, Taxi, Autohaus, Immobilien, Werkstatt (`mechanic`), MDT (Job-Typ `leo`), Firma (Mitglied einer Spielerfirma), Crew (Gang), Admin (ACE `ds.admin.support`). Sie erscheinen auf der ersten Seite; zieht man sie zusammen, heißt der Ordner automatisch „Arbeit“. **Dienst-Apps laufen im Tablet** (Rettungsdienst/Klinik, Taxi, Autohaus, Immobilien: Übersicht mit Dienst und Status, Einsätze, Patientenakten, Untersuchung, Fahrtanfragen, Taxameter, Fahrtenbuch, Katalog & Verkauf, Verkaufsbuch, Objekte, Rechnungen, Team & Brett; das Taxameter bleibt rechts am Bildschirm sichtbar, auch bei weggelegtem Tablet). **Werkstatt** läuft nativ im Tablet (Übersicht, Diagnose mit Bauteil-Ringen, Aufträge und Pannenrufe, Teile bestellen mit Warenkorb, Lager, Rechnung; Fahrzeuglogik bleibt in `ds_mechaniker`, Export `TabletApi`). **Firma** zeigt die Firmen-Oberfläche aus `ds_firmen` eingebettet im iPad-Stil (`index.html?eingebettet=1`, Aufrufe über das Tablet an den Export `NuiAufruf`); im eigenen Büro ist sie wie am Büro-PC voll nutzbar, sonst im Tablet-Umfang. **Crew** läuft nativ (Übersicht, Mitglieder mit Rängen und Einladen, Gebiete, Kasse, Ansagen; Daten aus `ds_gangs`, Export `TabletApi`). **MDT** und **Admin** sind wie die Firma eingebettet (`html/einbettung.js` leitet die NUI-Aufrufe der eingebetteten Seite über das Tablet an den Export `NuiAufruf` der Resource): MDT ohne Fahrzeug- oder Revier-Pflicht, außer Dienst mit „Zum Dienst melden“; Admin mit denselben Rechten wie F10. Eigene Oberflächen bleiben: MDT im Streifenwagen (`ds_streife`) und am Revier-Laptop, Admin-Tablet über F10, Firma am Büro-PC und im Gewerbeamt.
- **Speicherung:** Einstellungen und Home-Anordnung lokal pro PC und Charakter (KVP `ds_tablet:<citizenid>`).
- Weggefallene Tasten: F4 (Dienst- und Werkstatt-Tablet), F7 (MDT). F10 öffnet weiterhin das Admin-Tablet (zusätzlich zur App „Admin“).
- Eingebettete Apps: Ein neues Ziel braucht in der Resource nur `<script src="https://cfx-nui-ds_tablet/html/einbettung.js"></script>` vor dem eigenen Skript, CSS für `html.eingebettet`, einen Export `NuiAufruf(name, daten)` mit `__start` und einen Eintrag in `EINGEBETTET` (`html/app.js`) und `EINBETTBAR` (`client/dienst.lua`).
- **Support-Gespräch:** Spieler klicken im Tablet auf ihre Anfrage und sehen den Verlauf; solange sie offen ist, können sie antworten. Neue Team-Antworten sind markiert („Antwort vom Team“) und kommen zusätzlich als Benachrichtigung.
- **Team (`/reports`):** Anfrage öffnen → Verlauf inkl. interner Notizen (🔒, nur Team sichtbar) → Übernehmen, Antworten, Notiz, zum Spieler teleportieren, Spieler holen, erledigen. Antwortet der Spieler, wird der Bearbeiter benachrichtigt (sonst das ganze Team).
- **Statistik (`/reportstats`):** erledigte Anfragen pro Teammitglied, auch in der Server-Konsole nutzbar.
- Tabellen: `ds_reports`, `ds_report_nachrichten`.
- Texte von Spielern werden im Tablet nur als Text dargestellt (kein HTML), damit niemand über Rechnungsgründe o. Ä. Code einschleusen kann.

## Logs (`ds_logs`)

Alle `ds_*`-Resources loggen in **einen** Discord-Kanal (und immer in die Server-Konsole):

| Kategorie | Was |
|---|---|
| Charakter | erstellt, geladen, selbst gelöscht |
| Whitelist | abgelehnte Verbindungen (mit Kennungen), freigeschaltet, entfernt |
| Einreise | abgeschlossen bzw. vom Team freigegeben |
| Medizin | bewusstlos (inkl. Verursacher, falls Spieler), Wiederbelebung, Krankenhaus-Respawn |
| Rechnung | ausgestellt, bezahlt (Firma/Provision), storniert |
| Support | neue Anfrage, übernommen, Antwort, abgeschlossen |
| Team-Aktion | `/revive`, Character Kill, Teleport/Holen aus dem Support |
| Admin | jede Aktion aus dem Admin-Tablet (`ds_admin`): Teleport, Heilen, Geld, Items, Jobs, Kick/Bann, Wetter, Wartungsmodus … |

Jeder Eintrag zeigt Spielername, Server-ID, Charakter + Bürger-ID, Discord (als Erwähnung, ohne Ping) und License.
Einrichten: in Discord Kanal → Einstellungen → Integrationen → Webhooks → Neuer Webhook → URL kopieren, dann in `server-data/secrets.cfg`:
`set ds_logs:webhook "https://discord.com/api/webhooks/..."`. Ohne Webhook wird nur in die Konsole geloggt.

## Fahrzeuge (`ds_vehiclekeys`, `ds_vehicleshop`, `ds_zulassung`)

**Schlüssel**
- Schlüssel sind Items (`fahrzeugschluessel`, Kennzeichen in den Metadaten): weitergeben, verlieren, stehlen möglich.
- **[L]** auf-/abschließen (Fahrzeug in der Nähe oder in dem man sitzt). **Ohne Schlüssel springt der Motor nicht an.**
- **[J]** kurzschließen auf dem Fahrersitz (Skillcheck + 8 s, bei Fehlschlag 15 s Sperre).
- **Aufbrechen:** ox_target an der Fahrertür oder Dietrich im Inventar benutzen. Skillcheck, Alarm möglich, Dietrich kann abbrechen.
- **Geparkte NPC-Autos** sind zu 85 % abgeschlossen. **NPC-Fahrer** lassen sich nur mit Schusswaffe in der Hand herausziehen; danach läuft der Motor (Schlüssel steckt).
- Admin-Fahrzeuge (`/car`, Admin-Menü) und Probefahrten bekommen **temporäre** Schlüssel ohne Item.

**Autohaus (PDM)**
- Verkäufer-NPC → „Fahrzeugkatalog“: Kategorien → Fahrzeug → **Vorschau** (dreht sich im Showroom), **Probefahrt** (90 s, `/probefahrt` beendet), **Kaufen** (Bankkonto).
- Gekaufte Fahrzeuge stehen direkt draußen, der Schlüssel liegt im Inventar. Danach normal in jeder Garage einparken.
- **Autohändler** (Job `cardealer`, im Dienst) verkaufen per ox_target am Kunden: Fahrzeug wählen, bis 10 % Rabatt, Kunde bestätigt. Händler erhält 5 % Provision, Rest aufs Firmenkonto `cardealer`.
- **Auf Firma kaufen:** Wer in einer Firma den Fuhrpark verwalten darf, sieht am Fahrzeug „Auf Firma kaufen“ – das Firmenkonto zahlt (Tageslimit der Rolle), Halter wird der Firmeninhaber, das Fahrzeug steht im Fuhrpark (`ds_firmen`).
- Käufe direkt beim NPC: Geld verschwindet aus der Wirtschaft (`Config.NpcSaleToSociety = 0.0`).
- Preise = Listenpreise aus `qbx_core/shared/vehicles.lua` × `Config.PriceMultiplier`.

**Zulassungsstelle & Schlüsseldienst**
- Sachbearbeiter-NPC → eigene Fahrzeuge → **Wunschkennzeichen** ($2.500, Fahrzeug muss in der Garage stehen; alte Schlüssel werden ungültig, neuer Schlüssel kommt), **Nachschlüssel** ($250), **Halterwechsel** (Käufer muss dabei sein, bestätigt, zahlt Preis + $500 Ummeldung; Verkäufer gibt seine Schlüssel ab, Käufer bekommt einen).
- Halterwechsel stehen in `ds_halterwechsel`. Halterabfrage: Export `GetVehicleOwner(plate)` (für die Polizei) und `/halterabfrage` fürs Team.

## Polizei (`ds_police`, `ds_mdt`)

![MDT](../../../docs/images/mdt-3-akte.png)

**Im Revier (Mission Row)** – alles per ox_target oder [E]:
- **Dienst an/aus** · **Umkleide** (Dienstkleidung/Outfits/Zivil) · **Waffenkammer** (ox_inventory, nach Rang: Rang 0 Taser/Schlagstock/Handschellen/Funk, ab 1 Pistole, ab 2 Karabiner; bezahlt das Behördenkonto) · **Spinde** (persönlich) · **Asservatenkammer** (Fachnummer) · **Fuhrpark** (Fahrzeuge nach Rang, temporärer Schlüssel, Rückgabe) · **MDT-Computer**.
- **Punkte ingame setzen: `/pdpunkt`** (Team) – Menü mit allen Punkten: dort hinstellen → „Hier setzen“. Gilt sofort für alle und bleibt gespeichert. Auch der **Empfang** für Bewerbungen (`ds_karriere`) und die **Waffenbehörde** (`ds_dokumente`) werden hier gesetzt. Ausparkplatz: im Fahrzeug sitzen, Fahrzeug in Ausfahrtrichtung. „Zurücksetzen“ stellt einen oder alle Punkte auf den Standard aus der Config zurück (z. B. nach dem Entfernen eines Revier-MLO).
- Waffenkammer, Spinde und Asservatenkammer haben in ox_inventory keinen festen Ort mehr; `ds_police` öffnet sie und der Server prüft, dass man am jeweiligen Punkt steht.

**Am Spieler** (nur im Dienst):
- Handschellen anlegen/abnehmen (Item `handcuffs`, gemeinsame Animation) – Gefesselte können nicht rennen, springen, kämpfen oder ins Inventar.
- Eskortieren, in Fahrzeug setzen / herausholen, **durchsuchen** (Inventar des Gefesselten/Bewusstlosen, Beweise in die Asservatenkammer legen).
- **Ausweis kontrollieren** (Daten, Lizenzen, Fahndungshinweis), **Lizenz einziehen** (Führer-/Waffenschein), **Inhaftieren** (xt-prison, max. 120 Min.).

**Am Fahrzeug:** Halter abfragen (mit Fahndungshinweis), Person herausholen, **abschleppen lassen** (Spielerfahrzeug → Abschlepphof, $500 Gebühr beim Auslösen; NPC-Fahrzeug wird entfernt).

**Leitstelle:** Bürger rufen mit `/notruf <Text>` die Polizei (Standort, Telefonnummer). **F9** = Notfallknopf (Wegpunkt für alle). Kollegen im Dienst sind auf der Karte sichtbar.

**MDT (Tablet F6 → App „MDT“, im Streifenwagen oder Laptop im Revier, im Dienst):**
- **Leitstelle:** eigene Einheit mit Rufname und Funkstatus 1–6, alle Beamten im Dienst (Status, Funkkanal), Notrufe mit Wegpunkt/Übernehmen, aktive Fahndungen.
- **Personen:** Suche nach Name, Bürger-ID oder Telefonnummer → Akte mit Stammdaten, Lizenzen, Fahrzeugen, offenen Bußgeldern, Strafregister, Notizen.
- **Strafe verhängen:** Delikte aus dem Strafkatalog anhaken → Summe Bußgeld + Haft. Bußgeld wird über `ds_billing` ausgestellt (auch offline), Haft sofort vollstreckt, wenn die Person in der Nähe ist, sonst als „ausstehend“ vermerkt.
- **Fahrzeuge:** Halterabfrage mit Halterwechsel-Historie · **Fahndungen:** Personen/Fahrzeuge ausschreiben (geht sofort an alle Streifen) und erledigen · **Berichte:** Einsatzberichte mit Beteiligten.
- Beträge und Haftzeiten kommen ausschließlich aus dem serverseitigen Strafkatalog (`ds_mdt/config/shared.lua`).

## Admin-Tablet (`ds_admin`)

![Admin-Tablet](../../../docs/images/admin-spieler.png)

Öffnen mit **F10** oder `/admintablet` (nur Team). `/admin`, `/noclip`, `/names`, `/blips` gehören weiterhin zum mitgelieferten `qbx_adminmenu` und funktionieren parallel.

**Rangstufen** (`permissions.cfg`): `group.support` → `ds.admin.support`, `group.mod` → `ds.admin.mod`, `group.admin` → `ds.admin.admin` (höhere Gruppen erben). Welche Aktion welche Stufe braucht, steht in `ds_admin/config.lua` → `Config.Actions` und wird **auf dem Server** geprüft. Das Tablet blendet nur aus, was man nicht darf.

| Bereich | Inhalt | ab |
|---|---|---|
| Übersicht | Spieler online, Polizei/Rettung im Dienst, offene Reports, Staatskasse, Geldmenge, Fahrzeuge, Laufzeit, letzte Logs | Support |
| Spieler | Liste mit Filter und **Schnellaktionen** beim Drüberfahren (Hin, Holen, Heilen/Wiederbeleben, Nachricht). Profil mit **Schnellleiste** (Hin, Holen, Heilen, Nachricht, Geld, Job, Notiz, Endgültiger Tod) und Reitern: Übersicht (Charakter, Lizenzen, Account: Spielzeit, erstes/letztes Mal online, Identifiers – IP nur Admin) · Aktionen · Akte (offene Rechnungen, Strafregister aus dem MDT, Verwarnungen, Fahrzeuge, alle Charaktere des Accounts) · Notizen & Tickets · Logs zum Spieler | Support |
| – Bewegung | Zum Spieler, Holen, Zurückschicken (letzte 5 Positionen), Beobachten, Einfrieren | Support / Mod |
| – Hilfe | Wiederbeleben, Heilen (inkl. Hunger/Durst), Entfesseln, Nachricht, Einreise freigeben | Support |
| – Verwaltung | Inventar öffnen (Mod), Item geben, Geld ±, Job/Gang setzen, Dienst umschalten (Mod), Fahrzeug schenken, Inventar leeren, Lizenzen umschalten (Mod) | Admin |
| – Sanktionen | Verwarnen (gespeichert, Spieler sieht Dialog), Whitelist, Kick (Mod), Bann (Mod, permanent nur Admin), Character Kill (Admin, Bürger-ID zur Bestätigung) | Support–Admin |
| Charaktersuche | Offline-Charaktere nach Name/Account/Bürger-ID – gleiches Profil wie online (Geld buchen, Account bannen, Whitelist, Notizen, Endgültiger Tod) | Support |
| Tickets | Support-Anfragen **komplett im Tablet**: Filter (offen/in Bearbeitung/erledigt/alle), Suche, Verlauf als Chat, Übernehmen, Antworten, interne Notiz, Schließen, Zum Spieler/Holen, Team-Statistik. `/reports` funktioniert weiterhin | Support |
| Fahrzeuge | Spawnen (mit temp. Schlüssel), Reparieren, Aufstellen, Tanken, Löschen, Aufräumen im Umkreis. **Spielerfahrzeuge** werden beim Löschen in ihre letzte Garage zurückgestellt | Support / Mod |
| Welt & Server | Ankündigung an alle (Mod), Wetter, Uhrzeit, Zeit einfrieren, Stromausfall, Wartungsmodus, Whitelist an/aus, Einreise-Freigabe an/aus, Kfz-Steuer an/aus | Mod / Admin |
| Wirtschaft | Geldmenge, Konten (Staat + Firmen, live), reichste Charaktere, Kfz-Steuer + „jetzt einziehen“, Staatskasse anpassen, Gehälter | Mod / Admin |
| Sanktionen | Banns (aufheben ab Mod), Verwarnungen (löschen: Admin), Whitelist (hinzufügen/entfernen) | Support |
| Logs | Letzte 150 Einträge aus `ds_logs` mit Kategorie- und Textfilter | Support |
| Werkzeuge | Noclip, Unverwundbar, Unsichtbar, Namen/IDs, Spieler-Blips, Zum Wegpunkt, Koordinaten kopieren | Support / Mod |
| Einstellungen | Akzentfarbe, Größe, Starttab, Noclip-Tempo, Sicherheitsabfrage (pro PC gespeichert) | alle |

Hinweise:
- **Wartungsmodus** bleibt über Neustarts aktiv (Server-KVP), bis er im Tablet ausgeschaltet wird. Whitelist-, Einreise- und Steuer-Schalter gelten bis zum nächsten Neustart; dauerhaft in der jeweiligen `config.lua`.
- **Wetter** aus dem Tablet gilt bis zum nächsten geplanten Wetterwechsel von Renewed-Weathersync; für die Planung gibt es den Knopf „Wetter-Planung öffnen“ (`/weather`).
- **Banns** landen in der Qbox-Tabelle `bans` (License, Discord, IP) – gleiche Prüfung wie beim Verbinden. **Verwarnungen** in `ds_admin_verwarnungen` (wird automatisch angelegt).
- **Team-Notizen** hängen am Account (alle Charaktere), sind nur fürs Team sichtbar (`ds_admin_notizen`). Löschen: eigene Notizen, Admins alle.
- **Spielzeit** wird ab Installation gezählt (`ds_admin_spielzeit`), ältere Spielzeit ist nicht bekannt.
- **Endgültiger Tod** = Character Kill: Bürger-ID muss zur Bestätigung eingetippt werden, Charakter wird in `ds_charakterkills` archiviert.
- Jede Aktion wird über `ds_logs` (Kategorie „Admin“) protokolliert.

![Tickets](../../../docs/images/admin-tickets.png)

## Fahrzeug-Steuerung (`ds_fahrzeug`, `ds_vehiclekeys`, Qbox)

Alle Tasten kann jeder Spieler selbst ändern: **GTA-Einstellungen → Tastenbelegung → FiveM**. Gesamtliste aller Server-Tasten: [`docs/TASTENBELEGUNG.md`](../../../docs/TASTENBELEGUNG.md).

| Taste | Wo | Wirkung |
|---|---|---|
| **L** | in/an einem Fahrzeug | Auf-/Abschließen (Schlüssel nötig) |
| **G** | am Steuer | Motor an/aus (Schlüssel oder kurzgeschlossen). Motoren springen nie von selbst an (auch nicht beim Ausparken); ein laufender Motor läuft beim Einsteigen weiter |
| **J** | am Steuer ohne Schlüssel | Kurzschließen (Geschicklichkeitsspiel) |
| **B** | im Fahrzeug | Anschnallen/Abschnallen. Angeschnallt kein Aussteigen mit F; **ohne Gurt** fliegt man bei einem Aufprall ab ~58 km/h heraus |
| **← / →** | am Steuer | Blinker links/rechts (nochmal = aus) |
| **↓** | am Steuer | Warnblinker |
| **↑** | im Fahrzeug | Eigenes Fenster hoch/runter |
| **O** | im Fahrzeug | Sitz wechseln (Qbox) |
| **Y** | am Steuer | Tempomat (Qbox) |
| **Z** | im Fahrzeug | Radialmenü → **Fahrzeug**: Motor, Türen & Klappen (jede Tür, Motorhaube, Kofferraum), Fenster (einzeln/alle), Sitzplatz wählen, Blinker & Innenlicht, Anschnallen |
| **K** | im Fahrzeug / am Heck | Handschuhfach / Kofferraum-Inventar (ox_inventory; F2 = eigenes Inventar) |
| **L-ALT** | außen am Fahrzeug | ox_target an Tür, Motorhaube oder Kofferraum: öffnen/schließen (nur aufgeschlossen). Abgeschlossen + Dietrich: Aufbrechen |
| **F** | – | Ein-/Aussteigen; mit Waffe NPC-Fahrer herausziehen (Carjacking: Schlüssel steckt, Motor läuft weiter) |

Rechte: Der Fahrer darf alles im Fahrzeug, Mitfahrer nur ihre eigene Tür, ihr Fenster und den Kofferraum. Türen, Fenster und Blinker sind für alle Spieler sichtbar (über den Server synchronisiert).

## Arbeitsamt und zivile Jobs (`ds_arbeitsamt`)

1. **Arbeitsamt** (Blip, Rathaus Rockford Hills): [E] oder Linke Alt-Taste → Job wählen → „Anfangen“. Der Job wird dein Charakter-Job, das Depot wird als Wegpunkt gesetzt. Kündigen geht dort auch. Polizei/Rettungsdienst müssen erst bei ihrer Dienststelle kündigen. Alle vier Jobs brauchen einen Führerschein.
2. **Depot** (grüne Markierung): [E] → „Schicht starten“ → Firmenfahrzeug gegen $250 Kaution, Dienst beginnt (Grundlohn $100 / 10 Min.). „Schicht beenden“ am Depot gibt die Kaution zurück, wenn das Fahrzeug dort steht.
3. **Touren:** Auf der Karte erscheint ein Gebiet; in der Nähe wird ein echter Straßenpunkt gewählt und grün markiert.

| Job | Ablauf | Lohn (Standard) |
|---|---|---|
| Müllabfuhr | An der Tonne [E] Sack holen → zum Heck des Müllwagens → [E] einwerfen (1–3 Säcke pro Tonne) | $12 pro Sack |
| Paketdienst | Am Heck des Transporters [E] Paket nehmen → zur markierten Tür → [E] zustellen. 10 Pakete pro Ladung, dann am Depot „Pakete laden“ | $40 pro Paket |
| Busfahrer | Linie mit 10 Haltestellen: an der Markierung anhalten, Türen öffnen sich, Fahrgäste steigen ein/aus | $25 pro Halt + $150 pro Runde |
| LKW-Fahrer | Im Hafen rückwärts an den Auflieger → Überland-Ziel → [E] abstellen → zurück zum Depot → neuer Auflieger | $60 + $0,03 pro Meter + $50 Rückmeldung |

Zielwert laut `docs/WIRTSCHAFT.md`: zusammen mit dem Grundlohn **$2.000–3.000 pro Stunde**. Alle Werte in `ds_arbeitsamt/config.lua`. Ein Ziel dauert mindestens 15 s, neue Ziele liegen mind. 150 m auseinander (Schutz gegen Ausnutzen). Verbindungsabbruch: Schicht endet, Kaution kommt zurück.
**Koordinaten** von Arbeitsamt und Depots sind nach Kartenwissen gesetzt und müssen ingame geprüft werden.

## Mietwagen (`ds_mietwagen`) und Nahverkehr (`ds_nahverkehr`)

**Mietwagen** (Stationen: Flughafen LSIA, Legion Square – Mitarbeiter per ox_target ansprechen):
- Fahrzeug + Mietdauer (30/60/120/240 Min.) wählen → Miete + Kaution werden bezahlt (erst Bank, dann Bar). Schlüssel kommt als Item ins Inventar, Kennzeichen `MIET1234`.
- **Führerschein** nötig für Autos; der **Roller** (Faggio) geht ohne.
- **Rückgabe** an jeder Station: in den Rückgabepunkt fahren und [E], oder beim Mitarbeiter. Verlängern geht beim Mitarbeiter.
- **Abrechnung** bei Rückgabe oder Abholung: Kaution − Reparaturkosten (Karosserie + Motor, Kratzer < 2 % gratis) − Verspätung ($100 je angefangene 10 Min.) = Erstattung aufs Konto. Fahrzeug weg/zerstört → Kaution einbehalten.
- **Ablauf:** 5 Min. vorher Erinnerung. Danach wird der Wagen abgeholt, sobald er leer ist – spätestens nach 30 Min. Verspätung.
- **Serverneustart:** offene Mieten bekommen die Kaution voll zurück.

**Taxi:** An den Taxiständen (Flughafen, Legion Square) wartet ein echtes Taxi mit Fahrer am Bordstein – hingehen, **[E] Taxi nehmen**, Ziel im Taxi wählen. Überall sonst: **`/taxi`** oder Radialmenü (**Z**) → „Taxi heranwinken“: Steht man an einer Straße, winkt die Figur und ein Taxi hält kurz darauf; sonst kommt es zur nächsten Straße (erneut `/taxi` = stornieren). Preis: $40 + $35/km (Luftlinie), auch „Zum Wegpunkt“. **Bus:** Jedes echte Bushaltestellen-Wartehäuschen in GTA wird erkannt – davorstellen, **[E] Fahrplan**, Ziel wählen, der Bus fährt vor, [E] einsteigen. Einheitspreis $25. Keine Bodenmarkierungen mehr.
**[E]** überspringt die Wartezeit und die Fahrt (Abblenden, Ankunft am Ziel). Aussteigen mit [F] beendet die Fahrt. Steckt das Fahrzeug 25 s fest, wird automatisch übersprungen.

Koordinaten der Stationen/Taxistände bitte einmal ingame prüfen (`ds_mietwagen/config.lua`, `ds_nahverkehr/config.lua`).

## Dokumente & Lizenzen (`ds_dokumente`)

![Ausweis](../../../docs/images/dokument-ausweis.png)

- **Vorzeigen:** Ausweis, Führerschein oder Waffenschein im Inventar **benutzen** → alle Spieler im Umkreis von 3 m (und man selbst) sehen die Karte 8 Sekunden lang. Foto = aktuelles Gesicht des Vorzeigenden, wenn es sein eigenes Dokument ist; bei fremden Dokumenten bleibt das Foto leer (gestohlene Papiere fallen auf).
- **Gültigkeit:** Die Lizenz steht im Charakter. Wird sie eingezogen (Polizei), zeigt jedes alte Dokument den Stempel **UNGÜLTIG**.
- **Neue Charaktere** haben **keinen Führerschein** mehr (vorher automatisch). Bestehende Charaktere behalten ihren.
- **Fahrschule (Strawberry):** Fahrlehrer oben an der Treppe ansprechen – **[E]** oder Linke Alt-Taste. **Führerscheinklassen** wie im echten Leben (vereinfacht):

  | Klasse | Fahrzeuge | Voraussetzung | Prüfungsfahrzeug | Theorie / Praxis |
  |---|---|---|---|---|
  | AM | Roller, Mopeds bis 45 km/h | – | Faggio | $250 / $800 |
  | A | Motorräder | – | PCJ 600 | $400 / $1.500 |
  | B | Pkw bis 3,5 t, Transporter | – | Blista | $500 / $1.500 |
  | C | Lkw über 3,5 t | B | Mule | $600 / $3.000 |
  | CE | Sattelzug / Lkw mit Anhänger | C | Hauler + Auflieger | $800 / $4.000 |
  | D | Busse | B | Bus | $800 / $4.000 |

  Je Klasse erst **Theorie**, dann **Praxis**. Beim ersten Führerschein enthält die Theorie zusätzlich den Grundstoff (Verkehrsregeln), danach nur die Fragen der Klasse. Praxis wie im echten Leben: Prüfer auf dem Beifahrersitz (Motorrad/Roller: per Funk), **3 Fahraufträge** mit GPS-Linie und Abbiege-Ansagen, am Ziel am Straßenrand halten, am Ende einparken und Motor aus ([G]). **Fehlerpunkte** (3 = durchgefallen): nicht angeschnallt (nicht bei Zweirädern), zu schnell (50 km/h, +5 Toleranz), Abbiegen ohne Blinker, Kollision. **Sofort durchgefallen:** >25 km/h zu schnell, schwerer Schaden, Fahrzeug verlassen, Auflieger verloren (CE), 15 Min. überschritten. Nach bestandener Prüfung gibt es einen **neuen Führerschein mit allen Klassen** (der alte wird eingezogen). Ältere Führerscheine von vor den Klassen zählen als **Klasse B**. `/fahrpruefungabbrechen` bricht ab, die Theorie bleibt gültig.
- **Wo die Klassen gebraucht werden:** Mietwagen (Roller = AM, Autos = B), Arbeitsamt (Paketdienst B, Müllabfuhr C, Bus D, LKW-Fahrer CE). Fahren ohne passende Klasse ist technisch möglich – die Polizei sieht die Klassen bei der Kontrolle und im MDT. Autohaus: Kauf ohne Führerschein möglich (wie im echten Leben).
- **Team/Polizei:** `/lizenz [id] driver geben [Klasse]` (ohne Klasse = B), `/lizenz [id] driver nehmen [Klasse]` (ohne Klasse = ganze Fahrerlaubnis).
- **Waffenschein (Empfang Mission Row):** $5.000 + Sachkundeprüfung (5/5 richtig). Nur ohne aktive Fahndung und ohne Strafregister-Einträge für Gewalt/Waffen/Drogen in den letzten 14 Tagen. Danach registrierte Waffen bei Ammu-Nation kaufbar; der direkte Lizenzkauf bei Ammu-Nation ist abgeschaltet.
- **Bürgeramt** (neben der Zulassungsstelle): Ersatzdokumente gegen Gebühr – nur für gültige Lizenzen.
- **Krankenhaus-Respawn:** Wer einen Waffenschein hat, behält registrierte Waffen und Munition.

## Immobilien (`ds_immobilien`)

**Objekte anlegen (Makler im Dienst oder Admin):** vor der Haustür stehen → Radialmenü (**Z**) → „Immobilien“ oder `/immo` → „Neues Objekt hier“: Typ (Wohnung, Penthouse, Haus, Villa, Garage), Innenraum, Name, Kaufpreis und/oder Wochenmiete. Danach über „Makler: verwalten“ an der Tür: Preise, Name, Türposition, **Garage** (Zugang + Ausparkpunkt), **Grundstück** (Grenze ziehen), Objekt löschen. Mehrere Wohnungen im selben Hochhaus können dieselbe Haustür haben (beim Anlegen an derselben Stelle stehen): Dort erscheint ein **Klingelschild** zur Auswahl, jede Wohnung hat ihre eigene Instanz.

**Spieler:** **[E]** an der Tür → Exposé, Besichtigen (freie Objekte), Kaufen/Mieten/Kaufen mit Finanzierung, Betreten, Ab-/Aufschließen, Klingeln, Schlüssel verwalten, Verwaltung, Verkaufen/Kündigen.
- **Kosten wie im echten Leben:** Kauf + 5 % Grunderwerbsteuer (Staatskasse), über einen Makler + 3 % Courtage (Firmenkonto). Miete: 2 Wochenmieten Kaution, zurück bei Kündigung ohne Rückstand. Wöchentlich: Grundsteuer (0,05 % vom Kaufpreis, Eigentümer) bzw. Miete + Nebenkosten je Typ. Rückstand: Mieter nach 2 offenen Wochen gekündigt, Eigentümer nach 4 Wochen Zwangsversteigerung (60 % minus Schulden).
- **Max. 3 Objekte** je Charakter (Kauf + Miete). Verkauf an Spieler (Angebot mit oder ohne Möbel) oder an die Stadt (70 % vom Listenpreis).
- **Schlüssel:** Eigentümer/Mieter geben Mitbewohnern Schlüssel (Einrichten, Lager, Garage) und nehmen sie zurück. **Klingeln:** Bewohner drinnen bekommen eine Anfrage und können für 2 Minuten öffnen.
- **Garage:** eigene qbx_garages-Garage `immo_<id>` für alle Schlüsselinhaber, mit **Stellplatz-Limit** (Standard: Wohnung 1, Haus/Penthouse/Garage 2, Villa 6; je Objekt über „Makler: verwalten → Stellplätze“ änderbar, 1–20). Ist die Garage voll, lässt sich nichts mehr einparken. Garage-Objekte (nur Stellplatz) haben keinen Innenraum.
- **Ausloggen drinnen:** Beim nächsten Login steht man vor der Tür.

**Verwaltung** (Tür-Menü, Innenmenü oder aus der Ferne über **`/zuhause`** bzw. Radialmenü → „Zuhause“):
- **Kosten & Vertrag:** wöchentliche Aufstellung (Grundsteuer bzw. Miete, Grundgebühren = Nebenkosten des Typs, Stadtwerke), nächste Abbuchung, Rückstand, Zählerstand. Rückstände werden jetzt mit der nächsten Abbuchung nachgefordert; „Rückstand bezahlen“ gleicht sofort aus.
- **Versorgung (`Config.Versorgung`):** Strom und Wasser nach Verbrauch an die Staatskasse (Stadtwerke): Grundlast je Typ und Tag, 1,2 kWh je Stunde und anwesender Person, eingeschaltetes Licht auch ohne Anwesenheit, Dusche/Wanne/Toilette/Waschbecken/Herd je Benutzung. Ab 2 offenen Wochen des Bewohners sperren die Stadtwerke Strom und Wasser (Licht aus, Dusche/Herd gehen nicht) bis zur Nachzahlung.
- **Licht:** im Innenmenü an/aus (wirkt für alle im Objekt; ausgeschaltet sind die künstlichen Lichter aus). Neue Bewohner starten mit Licht aus.
- **Internet** (35 $/Woche, anteilig): nötig für den **Fernzugriff** – Schloss und Licht aus der Ferne über `/zuhause`.
- **Vermieten (Eigentümer):** Mietvertrag mit einer Person neben dir, Kaltmiete und Kaution (0–3 Wochenmieten) frei wählbar. Der Mieter zahlt erste Miete + Kaution (Kaution liegt treuhänderisch bei der Hausverwaltung), danach wöchentlich Miete an den Eigentümer + Grundgebühren und Verbrauch; der Eigentümer zahlt weiter die Grundsteuer. Während der Miete hat der Mieter das Hausrecht: neues Schloss, eigene Schlüsselvergabe, eigene Einbau-Lager; der Eigentümer kommt nicht mehr hinein. Kündigung: Mieter sofort, Eigentümer mit 7 Tagen Frist, bei 2 offenen Mieten fristlos; bei 4 offenen Mieten wird geräumt. Beim Auszug kommen die Möbel des Mieters in sein Möbellager, die Kaution wird mit offenen Beträgen verrechnet. Verkauft der Eigentümer, läuft der Mietvertrag mit dem neuen Eigentümer weiter („Kauf bricht nicht Miete“); Verkauf an die Stadt oder Zwangsversteigerung beendet ihn. Tipp: vor dem Vermieten eigene Schränke ausräumen – der Mieter kann sie öffnen.
- **Ausbauten (`Config.Upgrades`, Verwaltung → Ausbauten, Eigentümer; bleiben beim Objekt, Geld an die Immobilienfirma):** **Überwachungskameras** (Türkamera + aufgestellte Kameras der Kategorie Sicherheit im Garten; vor Ort oder von unterwegs mit Internet, Q/E wechseln, Pfeiltasten schwenken), **Bewegungsmelder** (Person ohne Schlüssel an der Haustür → Mitteilung an Bewohner und Schlüsselinhaber, höchstens alle 90 s), **Wandtresor mit Code** (drinnen an die gewünschte Stelle stellen; 30 Fächer, 100 kg; Code 4–6 Ziffern), **Codeschlösser** (jedes Lager-Möbel bekommt über das Target-Auge eine eigene PIN), **Mehr Stellfläche** (2 Stufen: +50/+100 Möbel drinnen, +10/+25 im Garten), **Klingelton** (auch der Mieter; danach frei wechselbar). Falsche PIN: nach 3 Versuchen 2 Minuten gesperrt. PINs werden nur als Hash gespeichert und nie an Clients geschickt.
- **Betten:** Target-Auge → „Hinlegen und ausruhen“: alle 10 s −4 Stress und etwas Gesundheit; Rücktaste steht auf.
- **Möbel gehören dem, der sie aufgestellt hat:** Einlagern legt sie immer in dessen Möbellager zurück.
- **Kaufen mit Finanzierung (Hypothek, `Config.Hypothek`):** an der Tür eines freien Objekts. Mindestens 20 % Eigenkapital + Grunderwerbsteuer vom Konto, den Rest leiht die Staatsbank aus der Staatskasse (8–52 Wochen, 0,4 % Zins je Woche). Voraussetzungen: Job, kein früherer Zahlungsausfall, höchstens 2 laufende Hypotheken. Die Raten zieht `ds_firmen` wöchentlich ein (Mahnstufen, ab Stufe 3 Pfändung) und das Online-Banking (`ds_bank`) zeigt sie unter Krediten; ab Mahnstufe 4 wird die Immobilie zwangsversteigert (60 % vom Kaufpreis an die Staatsbank, Überschuss an den Eigentümer). Beim Verkauf wird die Restschuld aus dem Erlös abgelöst; ist sie höher als der Preis, geht der Verkauf nicht. Sondertilgung über die Verwaltung. Eine Hypothek sperrt keinen zusätzlichen Privatkredit.

**Immobilienportal (Tablet-App „Immobilien“):** alle freien Objekte mit Filter (Kauf/Miete, Objektart, Höchstpreis, Sortierung nach Preis/Entfernung/neu), Exposé mit Kosten und Finanzierungsbedingungen, Navi zur Besichtigung. Reiter „Meine Immobilien“: Schloss und Licht aus der Ferne (Internet nötig), Verbrauch, Internet, Rückstand bezahlen, Hypothek tilgen; „Mehr …“ öffnet die volle Verwaltung.

**Verkaufsschild:** Makler: verwalten → „Verkaufsschild aufstellen“ (an die Straße stellen, Blick zur Straße, [E]). Das Schild (`qs_salesign_01` aus `[mlo]/[props]/housing-sign`, sonst ein GTA-Schild) steht nur, solange das Objekt frei ist; Target-Auge: Exposé, Route zur Haustür.

**Quasar-Möbel und -Shells (`[mlo]`):** Der Möbelkatalog aus qs-housing ist übernommen (`shared/quasar_katalog.lua`, deutsche Namen in `shared/quasar_texte.lua`, Bilder in `html/moebel/`; 693 Möbel inkl. Farbvarianten, mit Dusche/Wanne/Toilette/Waschbecken/Herd/Lager/Kleiderschrank; Drogenlabor-, Geld- und ähnliche Deko unter „Hinterzimmer“). Die Möbelpakete in `[mlo]/[dlc]` melden sich wie bei qs-housing über `exports['qs-housing']:AddFurniture` an – ds_immobilien beantwortet diesen Export, deshalb müssen sie **nach** `[ds]` starten (server.cfg). qs-housing selbst wird nicht gestartet. 17 Shells aus `[mlo]/[shells]` sind Innenräume (`sp_*`, `np_*`, `mr_*` in `Config.Vorlagen`), 9 davon bringen Dusche, Waschbecken, Herd und Toilette mit (aus den Quasar-Werten; mit `/ausstattung` überschreibbar). Bezeichnungen und Typ der Shells nach dem ersten Ansehen anpassen. Katalog neu erzeugen statt von Hand ändern.

**Einrichten:** drinnen über das Menü an der Innentür oder `/einrichten`, im Garten auf dem Grundstück `/einrichten`.

**Grundstück** (Tür-Menü → „Grundstück“; Makler über „Makler: verwalten“ → „Grundstück“):
- **Grenze ziehen (nur Makler im Dienst/Admin):** die Ecken der Reihe nach ablaufen, **E** setzt eine Ecke, **Rücktaste** nimmt die letzte zurück, **Enter** speichert, **X** bricht ab. 3–24 Ecken, max. 8.000 m², jede Ecke höchstens 150 m von der Haustür; Grenzen dürfen sich nicht überschneiden (Nachbargrundstücke werden rot angezeigt). Höhenbereich: 6 m unter bis 20 m über der Grenze. Alte Garten-Radien werden automatisch zu einem Achteck.
- **Gartenmöbel** überall innerhalb der Grenze; beim Einrichten im Garten wird die Grenze angezeigt.
- **Tore (Eigentümer/Mieter):** „Tor einrichten“ → auf das Tor zielen → **E** (schwer zu treffen? Mit dem **Mausrad** oder **Bild↑/Bild↓** durch die Objekte in der Nähe blättern; Modell-Nummer steht in der Einblendung und in F8). Danach ist es abgeschlossen; alle mit Schlüssel schließen es über das Target-Auge am Tor auf/zu oder per **Fernbedienung (Pos1)** bis 25 m, auch aus dem Fahrzeug. Bis zu 8 Tore. Aufschließen öffnet das Tor und hält es offen, Abschließen schließt und verriegelt es. Tore, die das Spiel selbst steuert (z. B. Einfahrten von NPC-Häusern mit Nachtverriegelung), werden übernommen und der Zustand alle 2 s neu gesetzt. Funktioniert nur mit Toren, die im Spiel Türen sind. Steht ein Tor offen, obwohl es „abgeschlossen“ meldet (manche Schiebetore reagieren spiegelverkehrt): Grundstück → Tore verwalten → Tor → **Richtung umkehren**.
- **Objekte entfernen (Eigentümer/Mieter):** auf Büsche, Mülltonnen, Zaunteile, Stühle usw. zielen → **E** (mehrere nacheinander, Rücktaste beendet). Für alle Spieler unsichtbar, inklusive Kollision. Bis zu 40 je Grundstück, über „Entfernte Objekte“ wiederherstellbar. Gebäude, Mauern und Gelände sind Teil der Map und lassen sich so nicht entfernen.
- **Möbelhaus** (NPC, Blip „Möbelhaus Los Santos“): Kauf ohne Liefergebühr. Im Einrichtungsmodus kann man im Katalog bestellen (+10 %, mind. $50 Lieferung). Gekaufte Möbel liegen unter **„Meine Möbel“** und lassen sich in jeder eigenen Immobilie aufstellen.
- **Platzieren:** Das Möbelstück folgt der Maus. Mausrad oder Q/E drehen (Shift = fein), Bild↑/Bild↓ Höhe, Pfeiltasten verschieben (relativ zur Kamera), Leertaste Maus folgen an/aus, G auf den Boden, **Tab = Zahlen-Editor** (X/Y/Z, Drehung RX/RY/RZ, Schritt 1/5/25 cm), Enter speichern, Rücktaste abbrechen. Begrenzung: 150 Möbel innen, 40 im Garten, nur innerhalb von Wohnung bzw. Grundstück.
- **Bilder:** Bilderrahmen kaufen und aufhängen (rastet an der Wand ein), dann **[E] am Bild** → Link einfügen. Nur direkte **https**-Links zu .png/.jpg/.webp/.gif, z. B. von **i.imgur.com**. Discord-Links laufen nach einiger Zeit ab.
- **Möbel mit Funktion:** Schränke/Truhen sind **Lager** (eigenes Inventar je Möbelstück), Kleiderschränke zusätzlich **Umziehen** (gespeicherte Outfits). **Alarmanlage**: Bei einem Einbruch geht sofort ein Notruf an die Polizei.
- Möbel anschauen (Linke Alt-Taste): Lager öffnen, Umziehen, Verschieben, Einlagern. Einlagern geht nur bei leerem Lager.

**Einbruch:** An einer abgeschlossenen Tür → „Schloss knacken“ mit Dietrich (schwerer) oder Spezialdietrich. Bei Fehlversuch kann er brechen. Danach ist die Tür 10 Minuten für den Einbrecher offen. Mit Alarmanlage gibt es immer einen Polizei-Notruf, ohne Alarmanlage ruft ein Nachbar mit 40 % Wahrscheinlichkeit an.

**Alltag im Haus (`Config.Alltag`):**
- **Raumtemperatur** im Innenmenü: ergibt sich aus Wetter und Uhrzeit (gedämmt). Mit Klimaanlage (Möbel, braucht Strom: 1,5 kWh/h) wird die Wunschtemperatur gehalten, ein Kamin heizt nur (bis 26 °C). Außerhalb von 18–26 °C gibt es drinnen jede Minute etwas Stress. Einstellen über das Innenmenü oder das Target-Auge am Gerät.
- **Sauberkeit:** Anwesenheit, Kochen und das Bad machen Dreck. Ab 60 % Dreck liegen Müllsäcke am Eingang, ab 75 % gibt es Stress. Putzen über das Innenmenü (20 s, −35). Ein **Saugroboter** (Möbel) räumt von selbst auf (8 Punkte je Stunde, braucht Strom).
- **Teleskop** (Möbel): Target-Auge → Durchschauen (Maus schwenken, Mausrad Zoom). In Shells unter der Erde gibt es keinen Ausblick.
- **Lieferungen:** Möbel, die im Einrichtungsmodus bestellt werden, kommen nach 2–4 Minuten mit einem Lieferwagen an den **Lieferpunkt** (Verwaltung → „Lieferpunkt hier setzen“, max. 80 m von der Haustür; sonst die Haustür). Am Paket „Lieferung annehmen“ → Möbellager; der Wagen fährt danach weg. Nur der Besteller sieht Wagen und Paket.
- **Gäste einladen** (Verwaltung): per Server-ID für 1–24 Stunden; Gäste kommen ohne Klingeln hinein, dürfen aber nicht einrichten oder abschließen. Sie bekommen eine Mail mit Adresse und einen Wegpunkt.

**Haustiere (`Config.Haustiere`, Verwaltung → Haustiere):** bis zu 2 Tiere je Objekt (Husky, Retriever, Schäferhund, Rottweiler, Pudel, Mops, Westie, Katze; Kaninchen und Schwein nur im Garten). Der Korb kommt an die eigene Position (drinnen oder auf dem Grundstück). Die Tiere laufen um ihren Korb, schlafen darin, bellen und sitzen. Target-Auge: Streicheln (−5 Stress, alle 2 Min.), Füttern (Item `haustierfutter` aus dem 24/7, +50 %), Gassi gehen/Mitnehmen (folgt, steigt ins Auto mit; „nach Hause bringen“ am Tier oder `/tierheim`). Sattheit sinkt um 35 % am Tag; wer sein Tier 2 Tage hungern lässt, bekommt Post vom Tierheim – das Tier ist weg.

**Nach dem Einbruch:** Der Einbrecher kann drinnen Möbel **abbauen und mitnehmen** (Target-Auge, 8 s; Lager vorher leeren; Bilder nicht) – sie werden zu `diebesgut_klein/_mittel/_gross` je nach Katalogpreis (<$500, <$2.500, darüber) und lassen sich beim Hehler (ds_krimi, „Schmuck und Diebesgut anbieten“) gegen Schwarzgeld verkaufen ($40–120, $150–400, $500–1.200; Tageslimit des Hehlers). Der Bewohner bekommt eine Mail mit dem fehlenden Stück. **Wandtresor aufbohren** braucht einen Bohrer (`drill`), dauert 45 s + Geschicklichkeitstest und löst sofort Alarm aus.

**Polizei:** An der Tür „Tür aufbrechen (Rammbock)“ – Polizei im Dienst mit Item `rammbock`. Mit aktiver MDT-Fahndung gegen Eigentümer/Mieter (oder Fahndung mit der Objekt-ID als Ziel) als Durchsuchungsbefehl; sonst nur „Gefahr im Verzug“ mit Begründung (protokolliert, Bewohner bekommt eine Mail). Die Tür bleibt danach offen und lässt sich nicht abschließen, bis der Bewohner sie über die Verwaltung reparieren lässt ($750, neues Schloss). Möbel der Kategorie „Hinterzimmer“ (Drogenlabor, Geld …) kann die Polizei drinnen **beschlagnahmen**.

**Schlüssel und Zugriff** (Verwaltung, Bewohner): **Hausschlüssel nachmachen** ($50) gibt ein Item `hausschluessel` – wer es trägt, hat Zugang wie mit Schlüssel (weitergeben, verlieren, gestohlen werden möglich). **Schloss tauschen** ($300) macht alle Hausschlüssel ungültig; automatisch auch bei Eigentümerwechsel, Mietbeginn/-ende und nach einer Türreparatur. **Zugriff für Job/Gang:** alle Mitglieder eines Jobs oder einer Gang ab einem Rang kommen hinein (z. B. Firmensitz, Versteck), bis zu 6 Gruppen.

**Möbliert oder leer:** Alle GTA-Innenräume sind **möbliert** – die Einrichtung gehört zur Wohnung, dazukaufen kann man nur Deko und Kleinkram (`Config.Moebliert`: Bilder, Pflanzen, Lampen, Technik, Sicherheit, Tresor). **Leere** Innenräume (Shells, `shell = '<modell>'` in `Config.Vorlagen`) richtet man komplett selbst ein. Die Shell-Modelle kommen aus einem kostenlosen Shell-Paket in `[custom]`; Vorlagen ohne vorhandenes Modell blendet das Makler-Menü aus. Ein-/Ausgang je Shell einmal mit `/immo_ausgang` setzen.

**Innenarchitekt (Penthäuser Eclipse Towers):** 8 Stile wie GTA Online (`bob74_ipl`), je Objekt gespeichert. Innen an der Tür → „Innenarchitekt“: erste Gestaltung nach dem Kauf kostenlos, danach `Config.Innenarchitekt.preis` ans Firmenkonto der Immobilienfirma.

**Eingebaute Ausstattung:** Die Innenräume sind möbliert, aber die Möbel haben keine Funktion. Mit `/ausstattung` (Makler im Dienst oder Admin) stellt man sich einmal je Innenraum vor den vorhandenen Kleiderschrank, Schrank oder Kühlschrank und setzt den Punkt. Danach gibt es dort für jedes Objekt mit diesem Innenraum ein Lager (je Besitzer eigener Inhalt) bzw. „Umziehen“ (Target-Auge). Typen und Größen in `Config.Ausstattung`.

**Makler-Agentur (`Config.Agentur`, `/agentur` oder Makler-Menü):** Die Agentur ist ein übernehmbarer Betrieb in ds_firmen (`realestate:agentur`, Branche „Immobilienmakler“, $150.000, Pacht $1.500/Woche). Ohne Betreiber ist sie Staatsbetrieb (Job-Konto `realestate`, Qbox-Boss-Menü für Personal/Ränge). Übernimmt eine Firma sie, stempeln die Makler im Büro (Stempeluhr bei `Config.Agentur.stempeluhr`) und arbeiten mit Qbox-Job `realestate` im Rang ihrer Firmenrolle (Auszubildende/r … Teamleitung); Chef-Menü, Mitglieder, Ränge und Finanzen laufen über die Firmen-App. **Courtage** (Kauf 3 %) und **Vermittlungsgebühr** bei Miete (1 Wochenmiete, zahlt der Mieter) gehen an die Agentur – bei Betreiber aufs Firmenkonto, sonst Job-Konto; der Makler bekommt davon **25 % Provision** direkt aufs Konto. **Inserate:** Makler schreiben an der Tür einen Text (mit Name und Telefonnummer), der im Immobilienportal erscheint. **Verkaufsauftrag:** Eigentümer beauftragt neben dem Makler den Verkauf zu einem Preis; das Objekt erscheint im Portal als „Privatverkauf“, der Makler macht Kunden ein Angebot, der Käufer zahlt Preis + Steuer + 3 % Courtage, der Eigentümer bekommt den Preis (abzgl. Hypothek) und seine Möbel ins Lager; ein Mietvertrag läuft weiter. Zurückziehen über die Verwaltung. **Übersicht:** Abschlüsse der letzten 30 Tage, Summen je Makler (Chefs sehen alle), offene Verkaufsaufträge, Agenturkonto.

**Geld:** Kaufpreis und Wochenmiete gehen aufs Firmenkonto `realestate` (Immobilienfirma als Verkäufer/Vermieter), Grunderwerb- und Grundsteuer an die Staatskasse. Der Rückkauf („an die Immobilienfirma verkaufen“, 70 %) wird vom Firmenkonto bezahlt und ist nur möglich, wenn genug darauf ist.

**Möbelhaus:** Standort mit `/moebelhaus` (Admin) setzen, sonst `Config.Moebelhaus.npc`.

**Admin:** `/immo_ausgang` im Objekt an der Innentür setzt Ein- und Ausgang des Innenraums für alle Objekte mit dieser Vorlage. Die Ausgangswerte sind aus bob74_ipl geschätzt, deshalb einmal je Innenraum prüfen. Die **Villen** brauchen den DLC „A Safehouse in the Hills“: Bei `sv_enforceGameBuild 3258` sind sie ausgeblendet.

## Rucksäcke (`ds_rucksack`)

| Rucksack | Fächer | Max. Inhalt | Leergewicht | Preis | Erhältlich |
|---|---|---|---|---|---|
| Daypack (20 L) | 10 | 10 kg | 0,4 kg | $45 | 24/7, YouTool |
| Rucksack (35 L) | 20 | 20 kg | 0,9 kg | $95 | 24/7, YouTool, Ammu-Nation |
| Trekkingrucksack (65 L) | 30 | 35 kg | 1,8 kg | $180 | YouTool, Ammu-Nation |

- **Drei Fenster gleichzeitig:** Links dein Inventar, rechts oben das geöffnete Inventar (Boden, Kofferraum, Handschuhfach, Lager, durchsuchte Person), rechts unten der **getragene Rucksack**. Er erscheint automatisch, sobald ein Inventar offen ist. Du kannst zwischen allen drei Fenstern hin- und herziehen, z. B. direkt vom Kofferraum in den Rucksack.
- **Rucksack aus dem Kofferraum, Handschuhfach, vom Boden oder aus einem Lager:** **Rechtsklick auf den Rucksack** zeigt ihn unten rechts, ohne ihn herauszunehmen. Der Kofferraum bleibt dabei offen.
- Rucksack **benutzen** (Rechtsklick → Benutzen oder Hotbar) öffnet das Inventar mit Rucksack.
- Auf den Boden ablegen geht nur aus dem eigenen Inventar (wie im echten Leben erst herausnehmen).
- **Gewicht:** Der Inhalt zählt zum Gewicht des Rucksacks, also beim Tragen zu deinem Gewicht bzw. im Kofferraum zu dessen Gewicht. Ist das zu schwer, lässt sich nichts mehr hineinlegen.
- **Ein Rucksack am Körper** (`Config.MaxAmKoerper`). Ein zweiter lässt sich weder kaufen noch aufnehmen, solange man schon einen trägt. Rucksäcke passen nicht in Rucksäcke. Einen Rucksack, den gerade jemand anderes offen hat, kann man nicht verschieben.
- **Wer ihn hat, hat den Inhalt:** Rucksack weitergeben, ablegen oder abgenommen bekommen (Durchsuchen) → der Inhalt geht mit.
- Der Rucksack ist auf dem Rücken sichtbar (`Config.Prop`, Position bei Bedarf anpassen).

## Firmen in Spielerhand (`ds_firmen`)

**Gründen:** Im **Gewerbeamt** (Rathaus) → „Firma gründen“. Der Assistent führt durch 6 Schritte:
1. **Branche** (17: Gastronomie & Handel, Produktion, Dienstleistungen – `config/branchen.lua`)
2. **Name** (Live-Prüfung: eindeutig auch in anderer Schreibweise, Sperrliste `config/namen.lua`, Behördennamen gesperrt)
3. **Auftritt** (Farbe, Symbol, Öffnungszeiten)
4. **Sitz:** freie Gewerbefläche (Kaufpreis + Wochenpacht), eigene/gemietete Immobilie (ds_immobilien) oder **ohne** (nur Dienstleister – Verwaltung im Business-Center)
5. **Startkapital** aufs Firmenkonto
6. **Prüfen** und kostenpflichtig gründen

Bezahlt wird komplett von der Bank oder komplett bar. Schlägt das Anlegen fehl (z. B. Bank nicht erreichbar), wird alles erstattet. Ein Charakter kann bis zu **3 Firmen** angehören, davon bis zu **2 eigene** (`Config.MaxMitgliedschaften`, `Config.MaxFirmenProInhaber`).

**Büro-PC und Tablet:**
- **Büro-PC** (volle Verwaltung): Punkt „Büro-PC“ am Standort, **in der Sitz-Immobilie** (`/firma` drinnen) oder im **Business-Center** im Gewerbeamt (Tagespass $50 vom Firmenkonto, 24 Std.).
- **Tablet** (überall): Tablet **F6** → App „Firma“ oder `/firma` – Übersicht, Kasse, Dienst, Öffnen/Schließen, Kündigen.
- Bereiche (in Gruppen): Übersicht · **Tagesgeschäft** Service, Küche (Gastronomie), Logistik (Speditionen), Kasse, Aufträge, Kunden · **Waren** Lager, Einkauf · **Geld** Angebote, Rechnungen, Finanzen · **Organisation** Personal, Rollen, Standorte, Fuhrpark, Profil, Firma · Gewerbeamt.
- Am **Tablet** gibt es zusätzlich: eigene Aufträge (Status setzen, Notiz), Kunden ansehen/vor Ort anlegen, Rechnung vor Ort stellen, Lagerbestand ansehen.
- Mehrere Firmen: oben links umschalten. Dienst ist immer nur in einer Firma.

**Rollen und Rechte:** Jede Firma startet mit Rollen aus einer Vorlage (z. B. Aushilfe, Mitarbeiter/in, Schichtleitung, Geschäftsführung) und kann sie frei ändern: Name, Rang, Lohn, Tageslimit, **feine Rechte** (Profil, Öffnen, Personal, Finanzen ansehen/einzahlen/auszahlen/überweisen, Firmenkonto in der Bank, Kunden, Angebote, Aufträge, Rechnungen, Kassieren, Preise, Lager, Einkauf, Herstellen). Regeln: Niemand bearbeitet Rollen auf oder über dem eigenen Rang und vergibt nur Rechte, die er selbst hat; „alle Rechte“ vergibt nur der Inhaber. Alles prüft der Server.

**Protokoll:** Jede Änderung (Einstellen, Rollen, Preise, Kasse, Verkauf …) steht mit Person und Zeit in `ds_firmen_audit`; Inhaber und Geschäftsführung sehen es im Büro-PC. Arbeitsamt entsprechend mit `/arbeitsamtsetzen` (Team). Den Ort des Gewerbeamts setzt das Team ingame: **`/gewerbeamtsetzen`** oder `/firmenadmin` → „Gewerbeamt hier hinstellen“ (NPC steht dann an der eigenen Position und blickt in die eigene Richtung).

**Firmenarten:**

| Art | Was sie macht |
|---|---|
| Laden | Übernimmt einen bestehenden 24/7, Getränkemarkt oder YouTool. Der NPC-Verkäufer verkauft dann **nur noch die Ware der Firma** zu ihren Preisen. |
| Imbiss, Café, Bar | Zutaten im Großhandel bestellen, am Arbeitsplatz zubereiten (Burger, Pommes, Hotdog, Döner, Kaffee, Donuts, Bier zapfen …), verkaufen |
| Bäckerei, Brauerei, Weingut | Rohstoffe → Ware (Brötchen, Brezeln, Bierfässer, Bier, Wein, Traubensaft); verkaufen an Kunden und an andere Firmen, günstiger als der Großhandel |
| Elektronik / Handyladen | Geräte (iFruit 18), Ladekabel und Powerbanks im Großhandel bestellen und verkaufen. SIM-Karten und Tarife gibt es nur beim Netzbetreiber. |
| Dienstleister | Taxi, Abschleppdienst, Security, Kanzlei …: Kasse, Lager, Firmenparkplatz; Dienst auch unterwegs |

**Firmenkonto und Finanzen** (Büro-PC → Finanzen):
- Eigenes Konto in der Bank (Renewed-Banking). Jede Bewegung, die über die Firma läuft (Verkauf, Rechnung, Lohn, Pacht, Großhandel, Gebühren, Ein-/Auszahlung, Überweisung), steht im **Journal** (`ds_firmen_buchungen`) mit Kategorie, Gegenseite, Zweck und Person.
- **Einzahlen** (von Bank oder bar), **Auszahlen** aufs eigene Konto, **Überweisen** an Kunden/Lieferanten (Personen oder Firmen). Jede Zahlung braucht eine Bestätigung und wird nie doppelt ausgeführt (Schlüssel je Formular).
- **Tageslimit je Rolle** für Auszahlung, Überweisung und Eingangsrechnungen (Standard $5.000, im Rollen-Editor; Inhaber unbegrenzt).
- **Gewinn und Verlust** je Woche (8 Wochen) und je Kategorie, **Liquidität** (offene Forderungen, Verbindlichkeiten, Lohnkosten) – nur aus echten Buchungen. Ein-/Auszahlungen und Startkapital zählen nicht zum Ergebnis.
- **Abgleich:** Wer direkt in der Bank-App am Firmenkonto bucht, umgeht das Journal; der Büro-PC zeigt den Unterschied an. Team: `/firmenabgleich` prüft alle Firmen.
- Firmen aus der Zeit vor dem Journal bekommen beim ersten Start eine **Eröffnungsbuchung** über den damaligen Kontostand.

**Lager** (Büro-PC → Lager; im Tablet nur Bestand):
- **Artikel:** je Ware Ladenpreis (Selbstbedienung am Tresen, gilt für alle Flächen), **Firmenpreis** (Angebot für andere Firmen), **Mindestbestand** und EK (letzter Einkaufspreis je Stück, automatisch). Unter Mindestbestand: Hinweis in Lager und Übersicht. Die alten Regalpreise wurden übernommen; „Preise im Regal“ am Tresen funktioniert weiter.
- **Lagerbewegungen** (`ds_firmen_lagerjournal`): Großhandel, Verkauf, Einlagern/Entnehmen durch Personal (mit Name), Lieferungen zwischen Firmen, Inventur. Der Bestand selbst liegt nur in ox_inventory.
- **Entnehmen** aus Lager und Regal nur mit dem Recht „Ware entnehmen“; Einräumen mit „Lager öffnen/einräumen“.
- **Inventur** je Fläche: zählt Lager und Regal, vergleicht mit den Lagerbewegungen und bucht Differenzen (z. B. fehlende Ware); zeigt den Lagerwert zu EK. Die erste Inventur einer Fläche erfasst den Anfangsbestand.

**Einkauf** (Büro-PC → Einkauf):
- **Großhandel:** wie bisher, jetzt mit Wahl der Lieferfläche; nie doppelt ausgeführt.
- **Bei Firmen bestellen:** Suche nach Ware anderer Firmen (Firmenpreis, Lagerbestand), Warenkorb je Lieferant, Bestellung mit Lieferfläche und Notiz. Der Lieferant bekommt Mail und Hinweis, nimmt an und klickt **„Liefern“**: Die Ware wechselt aus seinem Lager in das Lager des Käufers (alles oder nichts), die **Rechnung** geht automatisch an den Käufer (bezahlen unter Rechnungen → Eingang). Offene Bestellungen kann der Käufer stornieren, der Lieferant ablehnen.

**Standorte und Filialen** (Büro-PC → Standorte, Recht „Filialen kaufen“):
- Bis zu **3 Gewerbeflächen** je Firma (`limits.standorte` je Branche): freie passende Flächen kaufen (vom Firmenkonto, zählt ins Tageslimit) oder zurückgeben (nur mit leerem Lager/Regal, Stadt zahlt 50 % zurück).
- Jede Fläche hat eigenes Lager, Regal, Arbeitsplatz, Büro-PC und Firmenparkplatz; Pacht wird für alle Flächen zusammen fällig. Auch übernommene 24/7-Läden können Filialen sein.
- Firmen ohne Fläche (Business-Center) können eine Fläche kaufen – die erste wird ihr Hauptsitz.

**Fuhrpark** (Büro-PC → Fuhrpark):
- **Kaufen** im Autohaus: am Fahrzeug „Auf Firma kaufen“ (Recht „Fuhrpark verwalten“, Firmenkonto, Tageslimit der Rolle). **Einbringen:** eigenes Fahrzeug an die Firma übergeben. Halter (Qbox) ist immer der Inhaber der Firma.
- **Schlüssel:** Beim Ausparken am Firmenparkplatz bekommen alle Berechtigten in der Nähe einen temporären Schlüssel; am Büro-PC „Schlüssel nehmen“. Ein Fahrzeug kann einer Person **zugewiesen** werden – dann bekommt nur sie (und wer den Fuhrpark verwaltet) den Schlüssel.
- Bei Verkauf der Firma wechselt der Halter aller Firmenfahrzeuge zum neuen Inhaber; bei Auflösung bleiben sie beim bisherigen Inhaber.

**Gastronomie** (Imbiss/Restaurant, Café, Bar – Tablet oder Büro-PC, im Dienst im Lokal):
- **Speisekarte:** Lager → Artikel bearbeiten → „Auf der Speisekarte“ mit Kategorie (Speisen, Getränke, Desserts); Preis = Ladenpreis.
- **Service (Kellner):** Gerichte antippen, Tischnummer, optional den Gast am Tisch auswählen, Hinweise je Gericht („ohne Zwiebeln“) → **An die Küche**.
- **Küche:** Bon-Monitor mit Spalten Neu → In Zubereitung → An der Ausgabe, Wartezeit je Bon (rot ab 15 Min.), aktualisiert sich bei neuen Bons von selbst. **Fertig melden** nimmt die Gerichte aus dem Inventar des Kochs (frisch gekocht am Arbeitsplatz), fehlende aus Lager oder Regal des Lokals (z. B. Getränke).
- **Servieren:** Der Kellner serviert – die Gerichte landen beim Gast am Tisch (sonst beim Kellner zum Hinbringen). Storno vor dem Servieren; fertige Gerichte gehen dann zurück ins Lager.
- **Abrechnen am Tisch:** alle servierten Bons eines Tisches zusammen – sofort (bar oder Karte, Gast bestätigt, Trinkgeld bis 50 % geht an den Kellner) oder als Rechnung an den Gast.

**Logistik** (Kurierdienst und neue Branche „Spedition / Logistik“):
- Lieferant wählt bei einer Bestellung **„Per Spedition“** (statt „Direkt liefern“): Spedition, Frachtpreis, Lager. Die Spedition nimmt an, teilt einen Fahrer ein.
- **Abholen** am Lager-Punkt des Lieferanten (im Dienst, Tablet → Logistik): Die Ware wird zur versiegelten **Frachtkiste** im Inventar des Fahrers (Gewicht = Inhalt). **Zustellen** am Lager-Punkt des Käufers: Ware ins Lager, Warenrechnung an den Käufer, Frachtrechnung an den Lieferanten.
- Die Kiste kann jeder **aufbrechen** (Item benutzen): Der Inhalt gehört dann ihm, die Lieferung gilt als verloren (alle drei Firmen werden informiert).

**Kunden, Angebote, Aufträge, Rechnungen:**
- **Kunden/Lieferanten:** Person neben dir (stimmt der Speicherung von Name und Handynummer zu) oder andere Firma (Suche). Notiz, Telefon, Kunde/Lieferant.
- **Angebote:** Positionen (Text, Menge, Einzelpreis), Summe rechnet der Server. Senden → Mail an den Kunden, gültig 7 Tage. Zu- oder Absage trägt das Personal ein; bei Annahme optional gleich ein Auftrag.
- **Aufträge:** Offen → In Arbeit (⇄ wartet auf Material/Freigabe) → Zur Abnahme → Abgeschlossen → Abgerechnet → Bezahlt; Stornieren vor der Abrechnung. Zuweisen an Mitarbeiter, Verlauf mit Notizen. Ohne „alle Aufträge sehen“ sieht man nur die eigenen.
- **Rechnungen** (über `ds_billing`): frei oder zum abgeschlossenen Auftrag. Personen zahlen wie gewohnt (`/rechnungen`, Tablet, Handy), danach steht der Auftrag automatisch auf „Bezahlt“. Rechnungen an Firmen bezahlt die Firma im Büro-PC (Eingang). Stornieren setzt den Auftrag zurück auf „Abgeschlossen“. Bei Auflösung einer Firma werden ihre offenen Rechnungen storniert.

**Am Standort** (Punkte setzt das Team):
- **Tresen:** Kunden kaufen selbst ein, solange der Laden geöffnet ist und Ware im Regal liegt. Für Personal: Kassieren (Kunde bestätigt, zahlt bar oder mit Karte), Regal einräumen.
- **Lager:** Lieferungen aus dem Großhandel landen hier.
- **Arbeitsplatz:** Rezepte. Die Zutaten müssen im eigenen Inventar sein. Bis zu 10 Durchgänge am Stück, nur im Dienst.
- **Gastro-Küche** (Imbiss/Restaurant, Café, Bäckerei – Gerichte mit `schritte`): statt Fortschrittsbalken das **Koch-Minigame** aus `ds_alltag`, ein Durchgang für die ganze Menge, danach kurz anrichten. Ergebnis 1–3 Sterne (Beschreibung „★★☆ Zubereitet bei <Firma>“), angebrannt = verkohltes Essen, die Zutaten sind dann weg. Abbruch kostet nichts. Der Imbiss/Restaurant kann zusätzlich Spaghetti Bolognese, Bratkartoffeln, Hähnchen mit Reis, Steak, Rührei und Pfannkuchen kochen (Zutaten im Großhandel). Getränke, Bier/Wein und Grundzutaten (Brötchen) bleiben beim Fortschrittsbalken.
- **Hinweis Qualität:** Die Sterne bleiben erhalten, wenn das Essen von Hand übergeben wird (Inventar → Geben). Das **Selbstbedienungsregal** verkauft Standardware ohne Sterne.
- **Büro-PC:** siehe oben. Preise im Regal und Großhandel öffnen dort vorerst noch das bekannte Menü.

**Geld:**
- **Umsatzsteuer:** 10 % jedes Verkaufs gehen an die Staatskasse.
- **Lohn:** je Rolle alle 10 Min. im Dienst, vom Firmenkonto. Wer sich mehr als 150 m vom Standort entfernt, wird automatisch ausgestempelt (außer bei Dienstleistern).
- **Wochenpacht:** vom Firmenkonto. Nach 4 offenen Wochen folgt die **Insolvenz**: Die Firma geht an die Stadt zurück, Lager und Regal werden geräumt, das Restguthaben geht an die Staatskasse. Aufgelöste Firmen bleiben als Historie in der Datenbank (Status „aufgeloest“), der Name wird wieder frei.
- **Rückgabe an die Stadt:** 50 % des Kaufpreises plus Restguthaben des Firmenkontos.

**Team:** `/firmenadmin`
- Neuer Standort an der eigenen Position (Art, Name, Preis, Pacht).
- Danach die Punkte einzeln setzen: Tresen, Lager, Büro, Arbeitsplatz, Firmenparkplatz und Ausparkplatz (im Fahrzeug sitzend).
- Außerdem: Name, Preis und Pacht ändern, Standort löschen, Firma entziehen (Restguthaben an den Inhaber).
- Die 17 übernehmbaren Läden werden beim ersten Start automatisch angelegt. Dort liegen alle Punkte am Verkäufer: Lager und Büro sind dort nur per Linke Alt-Taste erreichbar, weil der Verkäufer schon [E] belegt.

Konfiguration:
- `config.lua`: Gewerbeflächen-Typen, Preise, Großhandel-Gebinde, Rezepte, Umsatzsteuer, Lohnintervall, Insolvenz
- `config/branchen.lua`: Branchen, Sitzarten, Gründungskosten, Business-Center, Limits, Profil-Farben/Symbole
- `config/rechte.lua`: Rechtekatalog, Rollen-Vorlagen, Tageslimit · `config/namen.lua`: Sperrliste
- `config/finanzen.lua`: Buchungskategorien, Tageslimit-Kategorien, Journal/GuV, Angebote (Gültigkeit), Obergrenzen für Aufträge, Rechnungen, Bestellungen, Fuhrpark
- Datenbank: Migrationen laufen beim Start automatisch (`ds_firmen_schema`), vorher `scripts/backup-db.sh`. Tests ohne Spiel: `python3 ds_firmen/tests/run.py`.
- Architektur und Ausbauplan: `docs/FIRMEN_ARCHITEKTUR.md`

## Handy (`ds_handy`)

Ausführlich: `docs/HANDY.md` (Plan, Umsetzung Phase 1).

**Erste Schritte:**
1. Neue Charaktere bekommen bei der Einreise ein Handy ohne SIM. Es kann nur Notrufe.
2. Am **iFruit Store** (Blip, Verkaufsstand mit Verkäufer; Team setzt den Ort mit `/handyladen`) mit Personalausweis eine SIM-Karte kaufen: Tarif wählen, optional Wunschnummer.
3. SIM-Karte im Inventar **benutzen** → steckt im Handy. **M** öffnet das Handy, beim ersten Mal den Einrichtungsassistenten (Code festlegen).

**Wichtig zu wissen:**
- Die Nummer gehört zur SIM. Geklautes Handy: im Laden eine Ersatz-SIM holen, die alte Karte ist dann gesperrt.
- Fremde Handys sind mit Code gesperrt. Die SIM entnimmt man in Phase 1 nur am entsperrten Handy (Einstellungen → Allgemein). Zurücksetzen im Laden geht nur, wenn das Gerät auf einen selbst registriert ist (Aktivierungssperre).
- Ohne Netz (Funkloch, Tunnel), im Flugmodus oder mit leerem Akku ist man nicht erreichbar.
- Prepaid: Guthaben im Laden (bar) oder im Handy (Einstellungen → Mobilfunk, vom Bankkonto) aufladen.
- Die Nummer wird auch im Charakter hinterlegt (`charinfo.phone`), damit MDT, Aufträge und Karriere sie kennen.

**Für andere Resources (Server-Exports):**
- `exports.ds_handy:GetNummern(citizenid)`: alle aktiven Nummern eines Charakters.
- `exports.ds_handy:NummerVon(source)`: Nummer des Handys, das ein Spieler dabei hat.
- `exports.ds_handy:Nachricht(absender, nummer, text)`: kostenlose Systemnachricht (Behörden, Firmen).

## Testcheckliste nach dem Deploy

- [ ] Server-Konsole: keine Fehler beim Start von `ds_whitelist`, `ds_multichar`, `ds_einreise`
- [ ] Nicht-whitelisteter Account wird abgelehnt und sieht seine Discord-ID
- [ ] `/whitelist add …` → Account kommt rein
- [ ] Charakterauswahl erscheint, ungültige Namen werden abgelehnt (z. B. `Max1`)
- [ ] Neuer Charakter landet am Flughafen, Aussehen-Editor öffnet sich
- [ ] Nach dem Speichern: Hinweis zum Schalter, `[E]` startet die Befragung
- [ ] Durchfallen → Sperre; Bestehen → Ausweis + Handy, Bereich ist verlassen
- [ ] Handy: im iFruit Store SIM kaufen (ohne Ausweis abgelehnt), SIM benutzen, **M** → Einrichten mit Code, Face ID beim nächsten Öffnen
- [ ] Karte: `/kartescan` als Admin, danach `restart ds_karte`; Handy → Karten und Tablet → Karte zeigen Straßen, Suche „10115“ setzt Wegpunkt; HUD im Auto zeigt PLZ; `/adresse` zeigt eine Hausnummer, die sich beim Entlanglaufen hochzählt (links ungerade, rechts gerade)
- [ ] Handy: zwei Spieler – Anruf, Klingeln in der Nähe hörbar, Annehmen → Sprache über pma-voice, Auflegen; Nachricht (iMessage/SMS); Notruf 110/112
- [ ] Ausloggen/Neuverbinden mitten in der Einreise → man landet wieder im passenden Schritt
- [ ] Bestehender Charakter spawnt an der letzten Position
- [ ] Sterben (z. B. vom Dach springen) → bewusstlos, Countdown 10:00, [G] sendet Notruf
- [ ] Sanitäter im Dienst mit `firstaid` kann über ox_target wiederbeleben
- [ ] Nach Ablauf: Respawn im nächsten Krankenhaus, nur illegale Items weg
- [ ] Bewusstlos ausloggen und wieder einloggen → wieder bewusstlos, Restzeit läuft weiter
- [ ] `/charakterkill` fragt erst nach Bestätigung, danach Eintrag in `ds_charakterkills`
- [ ] Polizist im Dienst stellt Bußgeld aus Katalog aus → Empfänger bekommt Hinweis
- [ ] `/rechnungen` zeigt den Posten, Bezahlen zieht Bankgeld ab, Firmenkonto `police` steigt
- [ ] Ohne Deckung: Bezahlen wird abgelehnt
- [ ] Aussteller storniert eine offene Rechnung → verschwindet beim Empfänger
- [ ] F6 öffnet das Tablet (Sperrbildschirm), ESC schließt es, Maus ist danach wieder frei (ausführlich: `docs/TESTCHECKLISTE.md` Abschnitt Tablet)
- [ ] Rechnung im Tablet bezahlen → Liste und Kontostand aktualisieren sich
- [ ] Support-Anfrage senden → Teammitglied bekommt Benachrichtigung, `/reports` zeigt sie
- [ ] Streamer-Modus blendet Geld/Nummern aus und bleibt nach Neustart erhalten
- [ ] Team antwortet über `/reports` → Spieler bekommt Benachrichtigung, sieht die Antwort im Tablet-Verlauf und kann antworten
- [ ] Interne Notiz ist für den Spieler **nicht** sichtbar
- [ ] `/reportstats` zeigt erledigte Anfragen pro Teammitglied
- [ ] Webhook gesetzt → Einträge erscheinen im Discord-Kanal (z. B. Charakter laden, Rechnung ausstellen)
- [ ] Autohaus: Vorschau dreht sich, Probefahrt endet nach 90 s mit Rückteleport, Kauf zieht Geld ab und liefert Fahrzeug + Schlüssel
- [ ] Mit Schlüssel: [L] schließt auf/ab, Motor läuft. Schlüssel ablegen → Motor geht nicht an
- [ ] Ohne Schlüssel: [J] kurzschließen funktioniert, Aufbrechen mit Dietrich funktioniert
- [ ] Geparkte NPC-Autos meist abgeschlossen; NPC-Fahrer ohne Waffe nicht rausziehbar, mit Waffe schon
- [ ] Gekauftes Auto in Garage einparken und wieder ausparken
- [ ] Zulassungsstelle: Wunschkennzeichen (alter Schlüssel geht nicht mehr, neuer schon), Nachschlüssel, Halterwechsel zwischen zwei Spielern
- [ ] `/car <modell>` als Admin: man kann sofort losfahren
- [ ] Polizei: `/setjob <id> police 2`, Dienst an, Waffenkammer gibt Ausrüstung kostenlos, Fuhrpark gibt Fahrzeug nach Rang
- [ ] Handschellen anlegen (beide Animationen), Gefesselter kann nicht rennen/kämpfen, Durchsuchen öffnet sein Inventar
- [ ] Eskortieren, in Fahrzeug setzen, herausholen
- [ ] Ausweis kontrollieren, Lizenz einziehen, Inhaftieren (landet im Gefängnis)
- [ ] `/notruf Test` als Bürger → Polizei bekommt Meldung + Blip, MDT zeigt sie; F9 löst Notfallknopf aus
- [ ] MDT: Person suchen, Notiz, Fahndung, Bericht, Strafe verhängen (Bußgeld erscheint bei der Person unter /rechnungen)
- [ ] Abschleppen eines Spielerfahrzeugs → steht im Abschlepphof
- [ ] Ausweis benutzen → Karte mit eigenem Foto, zweiter Spieler sieht sie auch
- [ ] Neuer Charakter hat keinen Führerschein; Fahrschule Theorie + Praxis → Führerschein im Inventar
- [ ] Polizei zieht Führerschein ein → altes Dokument zeigt UNGÜLTIG; Bürgeramt verweigert Ersatz
- [ ] Waffenschein beantragen (Prüfung) → danach Pistole bei Ammu-Nation kaufbar, bleibt beim Krankenhaus-Respawn
- [ ] F10 als Support/Mod/Admin: jeweils nur die erlaubten Bereiche/Knöpfe sichtbar; als normaler Spieler „Keine Berechtigung“
- [ ] Spieler holen → Zurückschicken bringt ihn an die alte Position; Beobachten + Rücktaste beendet und setzt einen zurück
- [ ] Verwarnung → Spieler sieht Dialog, Eintrag unter Sanktionen; Bann (1 Stunde) → Spieler fliegt, Neuverbinden wird abgelehnt, Aufheben wirkt
- [ ] Wartungsmodus an → Nicht-Team kann nicht verbinden; nach Server-Neustart noch aktiv; aus → wieder offen
- [ ] Fahrzeug spawnen (Schlüssel vorhanden), Aufräumen 50 m → eigenes geparktes Spielerauto steht danach in der Garage
- [ ] Tickets im Admin-Tablet: Antwort kommt im Spieler-Tablet an, interne Notiz nicht; Schließen benachrichtigt den Spieler
- [ ] Team-Notiz bei einem Spieler anlegen → in der Charaktersuche (offline) beim selben Account sichtbar
- [ ] Mietwagen ohne Führerschein: Autos gesperrt, Roller mietbar. Mit Führerschein: Auto steht bereit, Schlüssel im Inventar, Wagen ist nicht abgeschlossen
- [ ] Mietwagen beschädigt zurückgeben → Abzug passt; unbeschädigt → volle Kaution zurück; Mietzeit ablaufen lassen → Wagen wird abgeholt
- [ ] `/taxi` → Taxi kommt, [E] überspringt Wartezeit, Einsteigen, Ziel wählen, Bezahlung, [E] überspringt Fahrt; Bus an einer Haltestelle
- [ ] NPC-Auto mit Waffe übernehmen (auch in voller Fahrt): kein [J]-Hinweis, Motor läuft weiter. Geparktes NPC-Auto: [J] erscheint weiterhin
- [ ] G Motor aus/an, B Gurt (HUD zeigt es, F blockiert), ohne Gurt gegen eine Wand → herausgeschleudert
- [ ] Blinker/Warnblinker und Fenster sieht ein zweiter Spieler; Z → Fahrzeug → Türen/Fenster/Sitzplatz funktionieren; von außen per L-ALT Kofferraum öffnen
- [ ] Arbeitsamt: Job annehmen (ohne Führerschein gesperrt), Depot-Wegpunkt, Schicht starten (Kaution), je Job eine Tour abschließen, Schicht beenden → Kaution zurück
- [ ] Charakterauswahl: Karten, Drehen per Maus, Spielen; neuer Charakter (Fehler bei ungültigem Namen); Löschen nur mit korrektem Namen, danach `/chararchiv` zeigt ihn, `/charwiederherstellen` holt ihn zurück
- [ ] Am Flughafen: [E] am Mietwagen-Mitarbeiter und am wartenden Taxi; irgendwo an der Straße `/taxi` → Winken → Taxi hält; an einem Bushaltestellen-Häuschen [E] Fahrplan → Bus kommt
- [ ] [E] am Geldautomaten öffnet das Konto; Bankschalter; Getränkeautomat; auf eine Parkbank setzen und mit [E] aufstehen

## ds_alltag – Körperpflege und Kochen

- **Hygiene** (100 = frisch) sinkt ~0,35/Min., schneller beim Sprinten/Schwimmen. Unter 40 ein Hinweis, unter 20 **Fliegen** um die Figur (für alle sichtbar) und alle 5 Min. Stress +2.
- **Blase** (0 = leer) steigt ~0,5/Min. und je Getränk +12. Ab 70 Hinweis, ab 90 kein Sprinten, bei 100 ein Malheur (Blase leer, Hygiene auf 10).
- HUD: zwei neue Ringe (Hygiene hellblau, Blase gelb), sichtbar ab Hygiene < 60 bzw. Blase > 40.
- **Aktionen** (Target-Auge): Toilette, Waschbecken (+15, max. 70), Dusche (100, Stress −10, Blut/Schmutz weg), Badewanne (100, Stress −25).
- **Wohnungen:** gekaufte Toilette/Waschbecken/Spüle/Dusche/Badewanne; in möblierten Innenräumen mit `/ausstattung` die vorhandenen Bad-Möbel setzen (vor Toilette/Waschbecken stellen und es ansehen; in Dusche/Wanne hineinstellen, Blick nach draußen).
- **Öffentlich:** `/alltag` (Team) setzt Toiletten ($1) und Duschen ($5) an der eigenen Position, z. B. in Läden, Tankstellen, Krankenhaus, Fitnessstudio, Strand.
- Exporte: `Benutzen(art, ort)`, `Kochen(geraet, ort)` (Client), `Werte(src)`, `Setzen(src, hygiene, blase)`.

**Kochen**
- **Wo:** gekaufter Herd (Möbel), Herd per `/ausstattung` in möblierten Innenräumen, Grill/Gasgrill im Garten, **öffentliche Grills** in der Welt (`prop_bbq_*`, z. B. Strand/Parks).
- **Rezepte** (`Config.Rezepte`): Rührei mit Speck, Pfannkuchen (2 Portionen), Spaghetti Bolognese (2), Bratkartoffeln (2), Hähnchen mit Reis, Steak mit Ofenkartoffel, Burger, Hotdog, Käsetoast. Die Zutaten verkauft der 24/7. Pro Durchgang 1–4× (Zutaten entsprechend mehr).
- **Minigame** in Schritten: *Schneiden* (Leertaste, wenn das Messer im Feld ist), *Rühren* (A/D abwechselnd, Balken im grünen Bereich), *Braten* (Leertaste halten = Hitze, im grünen Bereich halten, bei „Wenden!“ **E**), *Abschmecken* (Leertaste im richtigen Moment). Esc bricht ab (innerhalb von 8 s gibt es die Zutaten zurück).
- **Ergebnis:** 1–3 Sterne in den Item-Metadaten (Beschreibung „★★☆ Selbst gekocht von …“). Wirkung beim Essen: 1★ 85 % Sättigung, 2★ 100 %, 3★ 120 % und zusätzlich Stressabbau. Zu lange zu heiß, verpasstes Wenden oder ein sehr schlechter Schnitt → **verkohltes Essen** (kaum sättigend, Stress +).
- Der Server prüft Zutaten, Abstand zum Gerät (4 m) und Mindestdauer; die Punkte je Schritt kommen vom Client (beeinflussen nur die Qualität).

## Dienst-Tablet (`ds_diensttablet`)

Tablet **F6** → Job-App (z. B. „Rettungsdienst“, „Taxi“) oder `/diensttablet` (öffnet die App des eigenen Jobs im Tablet). Ansehen geht immer, Aktionen nur im Dienst. Polizei: App „MDT“.

**Zum Dienst melden – überall, über jedes Job-Tablet:** Dienst-Tablet (Übersicht → „Zum Dienst melden“ / „Dienst beenden“ oder Klick auf das Dienst-Abzeichen links unten), Polizei-MDT (App „MDT“, Streifenwagen oder Laptop im Revier fragt außer Dienst „Zum Dienst melden?“, im MDT oben „Dienst beenden“), Werkstatt-Tablet (Klick auf das Dienst-Abzeichen). Die Dienstpunkte in Wache, Krankenhaus und an der Stempeluhr funktionieren weiterhin.

| Bereich | Inhalt |
|---|---|
| Alle | Übersicht mit Kennzahlen (Leitung: Kontostand der Firma), Status 1–6 (gleicher Status wie in der Handy-App „Dienste“), Schwarzes Brett (`ds_dt_brett`), Mitarbeiter online, Rechnungen an Personen in der Nähe mit Vorlagen (`Config.Vorlagen`), offene Rechnungen der Firma stornieren |
| Rettungsdienst / Krankenhaus | Einsätze aus `ds_medical` übernehmen (Status 3 + Wegpunkt) und erledigen; **Patientenakten** (Suche nach Name/Bürger-ID, Einträge Behandlung/Diagnose/Medikation/Transport/Notiz, Tabelle `ds_dt_akten`; Einträge **bearbeiten** kann der Verfasser oder die Leitung im Dienst, jede frühere Fassung bleibt in `ds_dt_akten_verlauf` erhalten und ist über „frühere Fassung“ einsehbar); **Untersuchung** des Patienten neben dir: Bewusstsein, Puls, Blutvolumen, Allgemeinzustand und alle Verletzungen je Körperzone, mit einem Klick in die Akte |
| Taxi | Fahrtanfragen aus der Handy-App annehmen; **Taxameter** (Grundpreis $40 + $30/km + $1/Min. Wartezeit, `Config.Taxameter`), Anzeige auch bei geschlossenem Tablet; am Ende bar oder Rechnung an den Fahrgast im Taxi; Fahrtenbuch (`ds_dt_fahrten`). Die Strecke zählt der Client, der Server begrenzt sie auf das physikalisch Mögliche (250 km/h) |
| Autohaus | Katalog mit Suche/Kategorie, **Verkauf an einen Kunden in der Nähe** mit Rabatt (Angebot wie bisher über `ds_vehicleshop`), Verkaufsbuch mit Provision (`ds_autohaus_verkaeufe`) |
| Immobilien | Objektliste (frei, verkauft, vermietet, Preise, Besitzer) mit Navi zur Haustür |

