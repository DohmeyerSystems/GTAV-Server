# Tastenbelegung

Standardtasten des Servers. **Jeder Spieler kann sie ändern:** Pause → Einstellungen → Tastenbelegung → FiveM.
**Deutsche Tastatur (QWERTZ):** FiveM speichert Tasten nach ihrer Position auf einer US-Tastatur, dort sind **Y und Z vertauscht**. Im Code heißt das Radialmenü deshalb „Z“, auf deutschen Tastaturen ist es die Taste **Y** – beim Tempomat umgekehrt (Code „Y“ = Taste **Z**). Diese Liste nennt die Tasten so, wie sie auf einer deutschen Tastatur beschriftet sind. Alle anderen Buchstaben sind gleich.

Hinweis: Hat ein Spieler eine Taste schon einmal selbst belegt, behält FiveM seine Belegung – Änderungen am Server-Standard greifen dann nicht automatisch.

## Allgemein

| Taste | Funktion | Quelle |
|---|---|---|
| **F2** | Inventar mit Körper-Panel: Kleidung anklicken = ausziehen, Kleidungsstück auf den Körper ziehen = anziehen, Medizin auf eine Körperzone ziehen = behandeln | ox_inventory + ds_koerper |
| **F3** | Große Körper-Ansicht (Werte, Verletzungen im Detail) (`/koerper`) | ds_koerper |
| **K** | Zweites Inventar: Kofferraum (am Heck), Handschuhfach (im Auto), Kisten, Spieler … | ox_inventory |
| **TAB** | Hotbar einblenden | ox_inventory |
| **1 – 5** | Hotbar-Platz benutzen | ox_inventory |
| **R** | Nachladen | ox_inventory |
| **Linke Alt-Taste** (halten) | Interagieren (ox_target): Personen, Fahrzeuge, NPCs, Schalter | ox_target |
| **E** | Interaktion an Markierungen, NPCs und Objekten: Autohaus, Zulassungsstelle, Fahrschule, Bürgeramt, Waffenschein, Arbeitsamt, Mietwagen, Polizeirevier (Dienst, Umkleide, Fuhrpark, MDT), Werkstatt, Taxistand, Bushaltestelle, Geldautomat, Bank, Getränkeautomat, Hinsetzen/Aufstehen, Taxi überspringen, Aufzug (Etage wählen) … | verschiedene |
| **Y** | Radialmenü (Kleidung, Emotes; im Auto zusätzlich „Fahrzeug“) | ox_lib |
| **M** | Handy „iFruit 18“ öffnen/schließen (auch per Item im Inventar). Im Handy: Ziffern tippen, **Enter** wählt, **Esc** schließt | ds_handy |
| **Ende** | Versenkbare Poller in der Nähe hoch/runter (auch im Fahrzeug, nur Berechtigte im Dienst); alternativ Radialmenü (Y) → „Poller“ | ds_poller |
| `/poller` (Team) | Poller einrichten: Gruppen, Poller setzen oder vorhandene Karten-Poller übernehmen, Berechtigungen | ds_poller |
| `/pdpunkt` (Team) | Revier-Punkte setzen: Dienst, Umkleide, Waffenkammer, Spinde, Asservaten, MDT, Empfang, Waffenbehörde, Fuhrpark | ds_police |
| `/werkstattpunkt` (Team) | Werkstatt-Punkte setzen: Hallenmitte, Stempeluhr, Lager, Spind, Firmenfahrzeuge, Ausparkplatz, Radius, optional Tuning-Platz (Tuning-Zone 10 × 10 m). Tuner-Werkstatt und Rusty Garage gehen erst in Betrieb (Blip, Stempeluhr, übernehmbar für Firmen), wenn alle Punkte gesetzt sind. Leistungen (Tuning/Abschleppen an/aus) und Tore: an der Stempeluhr „Leistungen“ bzw. „Tore einrichten“ (Werkstattleitung bzw. Betreiber-Firma mit „Betriebe übernehmen“) oder hier im Menü | ds_mechaniker |
| `/aufzug` (Team) | Aufzüge anlegen: Haltepunkt je Etage vor der Aufzugstür, Zugang je Etage (Job, Rang, Dienst) | ds_aufzug |
| `/buehne` (Team) | Bühnen-Mikrofone aufstellen (Name, Reichweite, Stehbereich), hinteleportieren, löschen | ds_sprache |
| `/zellen` (Team) | Zellen im Revier anlegen (Platz, Ausgang, Tür, Plätze), Belegung ansehen, freilassen. Einsperren: Polizei im Dienst per Target am Gefesselten „In Zelle sperren“ | ds_zellen |
| `/gewerbeamtsetzen` · `/arbeitsamtsetzen` (Team) | Gewerbeamt bzw. Arbeitsamt (NPC) an die eigene Position stellen, Blick in die eigene Richtung | ds_firmen · ds_arbeitsamt |
| `/plz <PLZ>` · `/adresse` | Wegpunkt zu einer Postleitzahl (ohne Nummer: eigene PLZ) · aktuelle Adresse mit PLZ | ds_karte |
| **F6** | Tablet (iPad): Spieler-Apps und Job-Apps je nach Job – Rettungsdienst/Klinik, Taxi, Autohaus, Immobilien, Werkstatt, MDT, Firma, Crew, Admin | ds_tablet |
| `/karriere` | Stellenmarkt, Bewerbungen, eigene Laufbahn/Prüfungen, Team & Personal (auch **[E] am Empfang** einer Firma) | ds_karriere |
| **I** | HUD-Einstellungen | qbx_hud |
| **N** (halten) | Sprechen (GTA-Einstellung „Push-to-Talk“) | pma-voice |
| **Feststelltaste** (halten) | Über Funk sprechen | pma-voice |
| **Bild↑** / `/funk` | Funkgerät öffnen (Kanal, Dienstkanäle, Lautstärke, Status, Notruftaste) – auch durch Benutzen des Items „Funkgerät“ | ds_funk |
| **Bild↓** halten | Megafon (Einsatzfahrzeug, Fahrer/Beifahrer) bzw. Bühnen-Mikrofon (wenn man an einem steht) | ds_sprache |
| **^** (links neben 1) | Sprechlautstärke umschalten: Flüstern 1,5 / Leise 2,5 / Normal 4 / Laut 7 / Rufen 12 m – ein Kreis am Boden zeigt kurz die Reichweite (ds_sprache). Wer schon früher gespielt hat, hat evtl. noch F11 (FiveM merkt sich die erste Belegung) | pma-voice + ds_sprache |
| **G** | Notruf an den Rettungsdienst (nur wenn bewusstlos) | ds_medical |
| `/taxi` oder **Y** → Taxi heranwinken | An der Straße winken, sonst rufen (nochmal = stornieren) | ds_nahverkehr |
| `/rechnungen` | Offene Rechnungen | ds_billing |
| `/bewerten` | Firma nach Einkauf, Restaurantbesuch oder bezahlter Rechnung mit 1–5 Sternen bewerten | ds_firmen |
| `/anteile` | Depot: Anteile an Firmen ansehen und an Personen neben dir verkaufen | ds_firmen |
| `/kredite` (Team) | Kreditanträge über $50.000 bewilligen oder ablehnen | ds_firmen |
| **E** / Alt-Taste am Verkäufer (24/7, Getränkemarkt, YouTool, Ammu-Nation) | Laden öffnen (Essen, Getränke, Erste Hilfe, Pannen-Notfallset …) | ox_inventory |
| **Linke Alt-Taste** an einem Rad → Reifen prüfen | Profiltiefe und Luftdruck ablesen | ds_mechaniker |
| **Linke Alt-Taste** vorne bei offener Motorhaube → Ölstand prüfen | Messstab (Öl) und Kühlmittel ablesen | ds_mechaniker |
| **Linke Alt-Taste** vorne bei offener Haube → Batterie prüfen / **Starthilfe geben** | Starthilfe: Starthilfekabel (24/7, YouTool) + zweites Auto mit laufendem Motor daneben | ds_mechaniker |
| **Linke Alt-Taste** am Fahrzeug → Fahrzeug waschen | Mit Autoshampoo (24/7) rund ums Auto waschen | ds_mechaniker |
| **Linke Alt-Taste** am Platzwart (Schrottplatz) | Eigenes Fahrzeug verschrotten (Schrottprämie, wird abgemeldet) | ds_mechaniker |
| **Linke Alt-Taste** am Fahrzeug → Tankklappe ansehen | Zeigt, welcher Kraftstoff rein darf (Benzin/Diesel/Strom) und die Tankgröße | ds_tankstelle |
| `/pannenhilfe` oder **Y** → Pannenhilfe rufen | Mechaniker rufen (Panne/Abschleppen); ist keiner im Dienst, kommt der NPC-Pannendienst | ds_mechaniker |
| Item **Pannen-Notfallset** benutzen | Notreparatur am Fahrzeug (fahrbereit bis zur Werkstatt), gibt es im 24/7 | ds_mechaniker |
| **E** in einer LS-Customs-Halle (am Steuer) | Werkstatt-Notdienst (NPC), nur wenn kein Mechaniker im Dienst | ds_mechaniker |

## Bewegung & Emotes

| Taste | Funktion | Quelle |
|---|---|---|
| **F5** | Emote-Menü (auch `/e name`, `/em`) | scully_emotemenu |
| **X** | Emote abbrechen | scully_emotemenu |
| **Strg** | Ducken / Schleichen | scully_emotemenu |
| **H** | Hände hoch | scully_emotemenu |
| **B** | Zeigen (zu Fuß) | scully_emotemenu |
| **U** | Hinfallen (Ragdoll) | scully_emotemenu |
| **E** beim Sprinten | Person umrennen (Tackle) | qbx_tackle |

## Fahrzeug

| Taste | Funktion | Quelle |
|---|---|---|
| **F** | Ein-/Aussteigen; mit Waffe NPC-Fahrer herausziehen (Schlüssel steckt, Motor läuft) | GTA / ds_vehiclekeys |
| **L** | Auf-/Abschließen (Schlüssel nötig) | ds_vehiclekeys |
| **G** | Motor an/aus (am Steuer). Der Motor springt **nie von selbst** an – auch nicht beim Einsteigen oder Gasgeben. Beim Aussteigen **läuft er weiter** und verbraucht im Leerlauf Sprit; ist der Tank leer, geht er aus | ds_fahrzeug |
| **H** | Licht: aus → Abblendlicht → Fernlicht. Brennt auch bei Motor aus und **leert dann die Batterie** (auch das Innenlicht); leere Batterie = Motor startet nicht | ds_fahrzeug |
| **J** | Kurzschließen (am Steuer, ohne Schlüssel) | ds_vehiclekeys |
| **B** | Anschnallen/Abschnallen (ohne Gurt: Herausschleudern bei Unfall) | ds_fahrzeug |
| **← / →** | Blinker links/rechts (nochmal = aus) | ds_fahrzeug |
| **↓** | Warnblinker | ds_fahrzeug |
| **↑** | Eigenes Fenster hoch/runter | ds_fahrzeug |
| **O** | Sitz wechseln | qbx_noshuff |
| **Z** | Tempomat | qbx_cruise |
| **Y** → Fahrzeug | Motor, jede Tür, Motorhaube, Kofferraum, Fenster, Sitzplatz, Blinker, Innenlicht, Gurt | ds_fahrzeug |
| **K** | Im Auto: Handschuhfach. Am Heck: Kofferraum-Inventar | ox_inventory |
| **Linke Alt-Taste** außen | Tür/Motorhaube/Kofferraum öffnen (aufgeschlossen) · Aufbrechen (abgeschlossen, mit Dietrich) | ds_fahrzeug / ds_vehiclekeys |

## Polizei & Rettungsdienst (im Dienst)

| Taste | Funktion | Quelle |
|---|---|---|
| F6 → **MDT** | Polizei-Computer als Tablet-App; zusätzlich im Streifenwagen (Num 8 / Kennzeichen-Abfrage) und am Laptop im Revier; außer Dienst: zum Dienst melden | ds_mdt |
| **Num 5** | Streife: Kennzeichen-Scanner an/aus (Streifenwagen, Fahrer/Beifahrer, im Dienst) | ds_streife |
| **Num 8** | Streife: Kennzeichen im MDT abfragen (letzter Treffer, sonst Fahrzeug vorn) | ds_streife |
| **Num 9** | Streife: Verkehrskontrolle starten (Fahrzeug vor dir) / beenden (Ergebnis + Notiz) | ds_streife |
| **Y** im Streifenwagen | Radialmenü → „Streife“: Scanner, Kennzeichen abfragen, Verkehrskontrolle (für Laptops ohne Nummernblock), Waffenhalterung, Radar, Licht | ds_streife |
| **Q** (Fahrer, Einsatzfahrzeug) | Blaulicht an/aus (ersetzt dort das Radiorad) | ds_streife |
| **R** (Fahrer, Einsatzfahrzeug) | Sirenenton: aus → Wail → Yelp → Priority → aus (nur mit Blaulicht) | ds_streife |
| **E** halten (Fahrer, Einsatzfahrzeug) | Presslufthorn (ersetzt dort die normale Hupe, die sonst die GTA-Sirene schaltet) | ds_streife |
| **Num 1 / 2 / 3** (Fahrer, Einsatzfahrzeug) | Frontflutlicht / Suchscheinwerfer (folgt dem Blick, auch Beifahrer) / Seitenlicht | ds_streife |
| **Num 4 / Num 6** (Streife, im Dienst) | Radar an/aus / Messung festhalten–lösen (festgehaltene Messung kommt ins Kontrollprotokoll) | ds_streife |
| **E** / **Mausrad** (Ausrüstung in der Hand) | Kegel, Absperrung, Fackel oder Nagelband abstellen / drehen; zurück am Heck per Target „Zurücklegen“ | ds_streife |
| `/streifecheck` | Streife: zeigt, warum Blaulicht, Numpad-Tasten oder Ausrüstung gerade nicht gehen (Dienst, Fahrzeugklasse, Sitz, Fuhrpark-Fahrzeug, aktuelle Tasten). Numpad-Tasten nur mit **NumLock an** – sonst kommen Pfeil-/Bildtasten an | ds_streife |
| **F9** | Notfallknopf | ds_police |
| **Linke Alt-Taste** an Person | Untersuchen / Erste Hilfe (alle), Tragen (alle), Fesseln, Durchsuchen, Eskortieren, Ausweis prüfen, Rechnung/Bußgeld, Wiederbeleben … | ds_police / ds_medical / ds_billing |
| **G** | Beim Tragen: absetzen · getragen/auf der Trage (wach): losreißen/aufstehen · Trage schieben: abstellen | ds_medical |
| **Linke Alt-Taste** am RTW/KTW | Trage herausnehmen / ausladen | ds_medical |
| **Linke Alt-Taste** an der Trage | Schieben, Patient auflegen/herunternehmen, in den RTW laden, verstauen | ds_medical |
| **E** in der Wache | Umkleide, Lager, Materialschrank, Fuhrpark, Hubschrauber (Pillbox-Dach) | ds_medical |

## Mechaniker (im Dienst)

| Taste | Funktion | Quelle |
|---|---|---|
| F6 → **Werkstatt** | Werkstatt-App: Übersicht, Diagnose, Aufträge, Teile bestellen (Lieferung/Abholung), Lagerbestand, Rechnung (alle Mitarbeiter, Funktionen im Dienst) | ds_mechaniker |
| F6 → **Rettungsdienst / Klinik / Taxi / Autohaus / Immobilien** | Dienst-Apps (`/diensttablet` öffnet die eigene); zum Dienst melden/beenden in der Seitenleiste | ds_diensttablet |
| **E** an der Stempeluhr | Dienst beginnen/beenden, Werkstatt-Tablet, Verwaltung (Chef) | ds_mechaniker |
| **E** am Spind | Eigener Spind, Umziehen, Werkzeugausgabe (Werkzeugkasten + OBD-Diagnosegerät) | ds_mechaniker |
| **E** am Lager / Fahrzeugpunkt | Werkstatt-Lager (Teile entnehmen) · Abschleppwagen/Servicewagen | ds_mechaniker |
| **Linke Alt-Taste** am Fahrzeug | Diagnosegerät anschließen (öffnet das Tablet) · Auf Abschleppwagen laden | ds_mechaniker |
| **Linke Alt-Taste** am Abschleppwagen | Fahrzeug abladen | ds_mechaniker |
| **Linke Alt-Taste** am Großhändler (Hafen) | Teile sofort kaufen · Bestellung abholen | ds_mechaniker |
| **E** an der Markierung (Arbeitsschritte) | Nächsten Arbeitsschritt ausführen; **X** bricht die Arbeit ab | ds_mechaniker |
| **1–5** / Klick · **Leertaste** halten · **Enter** | Minispiele: Radmuttern über Kreuz · Öl/Kühlmittel einfüllen · Messstab prüfen | ds_mechaniker |
| **Y** → Werkstatt-Aufträge | Öffnet das Tablet bei den Aufträgen | ds_mechaniker |
| Tablet → Diagnose → **Probefahrt** | 1 km fahren + Bremstest aus über 50 km/h, danach Protokoll mit Bremsweg und Befunden | ds_mechaniker |
| **Linke Alt-Taste** am Fahrzeug auf dem Schrottplatz → Gebrauchtteile ausbauen | Teile aus Wracks ausbauen (Gebrauchtteil mit Zustand) | ds_mechaniker |
| Tablet → Aufträge → **+ Auftrag anlegen** | Werkstatt-Auftrag für Kunden in der Halle, am Telefon oder das eigene Auto (Kunde, Kennzeichen, Arbeiten, Termin); Status Offen → In Arbeit → Fertig (Kunde wird benachrichtigt) → Abgeschlossen | ds_mechaniker |
| **E** am Fahrzeug in LS Customs | Tuning (Teile zahlt das Firmenkonto, Kunde bekommt eine Rechnung) | qbx_customs |

## Firma

| Taste | Funktion | Quelle |
|---|---|---|
| **E** am Gewerbeamt (Rathaus) | Firma gründen (Assistent) · Business-Center (Büro-PC für die eigenen Firmen) | ds_firmen |
| **E** am Tresen | Einkaufen (Kunden) · Kassieren, Regal einräumen (Personal) | ds_firmen |
| **E** am Büro-PC / `/firma` | Firmen-Oberfläche: am Büro-PC alles (Lager, Einkauf, Finanzen, Angebote, Rechnungen, Personal, Rollen, Standorte, Betriebe, Fuhrpark, Profil, Verkauf …), sonst Tablet (Übersicht, Service/Küche, Logistik, Kasse, eigene Aufträge, Kunden, Lagerbestand, Rechnung vor Ort, Dienst) | ds_firmen |
| F6 → **Firma** | Firmen-Oberfläche im Tablet (unterwegs Teilfunktionen, im eigenen Büro alles) | ds_firmen |
| **E** am Lager / Arbeitsplatz | Lager öffnen · Rezepte herstellen (im Dienst) | ds_firmen |
| **E** am Ziel eines Kundenauftrags (orange Markierung, Route auf der Karte) | Ware abholen, übergeben oder Arbeit vor Ort beginnen | ds_firmen |
| Bankschalter → Reiter **Kredit** | Privatkredit der Staatsbank beantragen, Rate und Rest sehen, komplett tilgen | ds_bank · ds_firmen |
| **E** an der Stempeluhr einer übernommenen LS Customs | Dienst für die eigene Firma beginnen/beenden (Werkstatt-Job auf Zeit, Rang aus der Rolle) | ds_mechaniker · ds_firmen |
| `/firmenadmin` | Team: Standorte anlegen, Punkte setzen, Firmen entziehen | ds_firmen |
| `/firmenabgleich` | Team: Firmenkonten mit dem Journal abgleichen (Bewegungen außerhalb des Büro-PCs) | ds_firmen |

## Rucksack

| Taste | Funktion | Quelle |
|---|---|---|
| **TAB** | Inventar – der getragene Rucksack erscheint als drittes Fenster (rechts unten) | ds_rucksack |
| **Rechtsklick** auf einen Rucksack im Kofferraum/Handschuhfach/Boden/Lager | Rucksack im dritten Fenster zeigen (Kofferraum bleibt offen) | ds_rucksack |

## Grundstück

| Taste | Funktion | Quelle |
|---|---|---|
| **Pos1** | Grundstückstor öffnen/schließen (Fernbedienung, 25 m, auch im Fahrzeug) | ds_immobilien |
| **Pos1** (Mechaniker im Dienst) | Werkstatttor öffnen/schließen (Fernbedienung, 25 m, auch im Fahrzeug) – nur Tore der eigenen Werkstatt; am Tor selbst [E] (ox_doorlock) | ds_mechaniker |
| **Pos1** (Firmenmitglied) | Tor der eigenen Gewerbefläche öffnen/schließen (Fernbedienung, 25 m, auch im Fahrzeug); am Tor selbst [E] (ox_doorlock) | ds_firmen |
| `/firmentore` | Tore der nächsten eigenen Gewerbefläche eintragen, umkehren, austragen (Recht „Filialen kaufen und zurückgeben“; Team auch über `/firmenadmin` → Standort → Tore) | ds_firmen |
| `/firmenflaeche` | In einer übernommenen Werkstatt: Werkstatt-Menü (Stempeluhr, Lager, Spind, Fahrzeuge, Tuning-Platz, Büro-PC der Firma setzen/verschieben; Stempeluhr zeigen; Leistungen; Tore). Sonst: eigene Gewerbefläche einrichten: Theke, Lager, Büro-PC, Arbeitsplatz, Parkplatz verschieben (höchstens 30 m, alle Punkte max. 80 m auseinander) und Tore – Recht „Filialen kaufen und zurückgeben“ | ds_firmen |
| **E** / **Rücktaste** / **Enter** / **X** | Grenze ziehen (Makler): Ecke setzen / letzte weg / speichern / abbrechen | ds_immobilien |

## Kochen (Minigame)

| Taste | Funktion | Quelle |
|---|---|---|
| Leertaste | Schneiden / Hitze (halten) / Abschmecken | ds_alltag |
| A / D | Rühren (abwechselnd) | ds_alltag |
| E | Wenden beim Braten | ds_alltag |
| Esc | Abbrechen | ds_alltag |

## Immobilien

| Taste | Funktion | Quelle |
|---|---|---|
| **E** an der Haustür | Immobilien-Menü: Exposé, Besichtigen, Kaufen/Mieten, Betreten, Ab-/Aufschließen, Klingeln, Schloss knacken, Schlüssel, Vertrag, Verkaufen/Kündigen | ds_immobilien |
| **E** an der Innentür | Verlassen, Abschließen, Einrichten | ds_immobilien |
| `/einrichten` | Einrichtungsmodus (drinnen bzw. im eigenen Garten): Katalog, Meine Möbel, Aufgestellte Möbel | ds_immobilien |
| Maus · Mausrad / **Q** **E** · **Bild↑** **Bild↓** · Pfeiltasten | Möbel platzieren: zielen · drehen (Shift = fein) · Höhe · fein verschieben | ds_immobilien |
| **Leertaste** · **G** · **Tab** · **Enter** · **Rücktaste** | Maus folgen an/aus · auf den Boden · Zahlen-Editor X/Y/Z · speichern · abbrechen | ds_immobilien |
| **E** am Bild | Bild-Link ändern, verschieben, abnehmen | ds_immobilien |
| **Linke Alt-Taste** an einem Möbelstück | Lager öffnen, Umziehen (Kleiderschrank), Verschieben, Einlagern | ds_immobilien |
| **Y** → „Immobilien“ / `/immo` | Makler im Dienst: Objekt anlegen, Objekte verwalten | ds_immobilien |
| `/immo_ausgang` | Admin: Ein-/Ausgang eines Innenraums setzen | ds_immobilien |
| `/ausstattung` | Makler/Admin: im Innenraum Kleiderschrank, Schrank oder Kühlschrank auf vorhandene Möbel setzen (gilt für alle Objekte dieses Innenraums) | ds_immobilien |
| `/moebelhaus` | Admin: Möbelhaus-Verkäufer an die eigene Position stellen | ds_immobilien |
| `/alltag` | Team: öffentliche Toiletten und Duschen setzen/entfernen | ds_alltag |
| `/immo_shells` | Prüfen, welche Shell-Modelle das Spiel findet (F8) | ds_immobilien |

## Team

| Taste | Funktion | Quelle |
|---|---|---|
| **F10** | Admin-Tablet (`/admintablet`); auch als App „Admin“ im Tablet (F6) | ds_admin |
| `/admin` | Qbox-Adminmenü | qbx_adminmenu |
| `/reports` | Support-Anfragen (auch im Admin-Tablet) | ds_tablet |

## Bekannte Doppelbelegungen (bewusst, je nach Situation)

- **G**: Motor (am Steuer) · Notruf (nur bewusstlos) · Partikel-Effekt (nur während bestimmter Emotes)
- **B**: Gurt (im Auto) · Zeigen (zu Fuß). Nach dem Aussteigen kann der erste B-Druck einmal ins Leere gehen.
- **E**: allgemeine Interaktion · Tackle (nur beim Sprinten auf eine Person)
