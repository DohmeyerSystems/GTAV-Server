# Handy – Plan (Entwurf)

Ziel: ein Handy, das sich wie ein echtes Smartphone verhält. Ein Gerät ist ein Gegenstand, eine **SIM-Karte** bringt Nummer, Tarif und Datenvolumen. Es gibt Netzabdeckung, einen Akku und Apps. Das Design ist ein modernes iPhone (Dynamic Island, iOS-Optik).

Status: **Phase 1, 2 und 3 gebaut** (`ds_handy`, siehe Abschnitte 7–9). Ein Darknet im Handy gibt es nicht; illegale Ware verkauft der Geldwäscher (`ds_krimi`). Entscheidungen stehen am Ende.

---

## 1. Grundidee: Gerät + SIM statt „Handy = Nummer“

| | Heute (npwd) | Neu |
|---|---|---|
| Nummer | hängt fest am Charakter | hängt an der **SIM-Karte** |
| Handy verloren/geklaut | Nummer und Daten sind weg | Gerät weg, Nummer bleibt: neue SIM mit derselben Nummer beim Anbieter (Ersatzkarte) |
| Zweithandy | nicht möglich | zweites Gerät + zweite SIM = zweite Nummer (z. B. für Kriminelle) |
| Ohne SIM | – | Handy startet, WLAN-Apps zu Hause, **nur Notruf** |

### Gegenstände
- **Smartphone** („iFruit 18“, siehe Entscheidung 5), Metadaten:
  - Geräte-ID (IMEI), Farbe
  - Akkustand
  - Code/Face-ID-Sperre, Besitzer
  - eingelegte SIM
- **SIM-Karte**, Metadaten:
  - Rufnummer, Anbieter, Tarif
  - Guthaben bzw. Vertragsende
  - Datenvolumen (Rest, Ablaufdatum)
  - PIN
- **Ladekabel / Powerbank / Aufladekarte** (Prepaid-Guthaben im 24/7)

### Handy und SIM kaufen
- **Mobilfunkladen** (NPC-Laden oder Firma in Spielerhand über `ds_firmen`): Geräte, SIM-Karten, Zubehör.
- **SIM nur mit Personalausweis**, wie in Deutschland (Ausweispflicht). Die SIM wird auf den Charakter registriert, die Polizei sieht im MDT, auf wen eine Nummer läuft.
- **Nummer:** zufällig (Format z. B. `0151 2345678`) oder Wunschnummer gegen Aufpreis.
- **Prepaid:** Guthaben aufladen per Aufladekarte (24/7) oder Banking-App. **Vertrag:** monatliche Abbuchung vom Bankkonto, Kündigung im Laden.
- **SIM sperren/ersetzen:** im Laden mit Ausweis. Die alte SIM wird ungültig, die Nummer bleibt.

### Tarife (Beispiel, alles einstellbar)

| Tarif | Preis | Daten | Telefonie/SMS |
|---|---|---|---|
| Prepaid Basic | $10 + Guthaben | 1 GB / 30 Tage | 9 ¢/Min, 9 ¢/SMS |
| Prepaid Smart | $25 / 30 Tage | 8 GB | Flat |
| Vertrag Unlimited | $60 / Monat | unbegrenzt | Flat |
| Datenpaket | $5 / $12 | +2 GB / +10 GB | – |

**Datenverbrauch** (Richtwerte):
- Nachrichten ≈ 0,1 MB je Nachricht
- Foto senden/hochladen ≈ 1–2 MB
- Karte/Navi ≈ 1 MB pro Minute
- Social-Feed ≈ 0,5 MB je Aktualisierung
- Banking ≈ 0,2 MB

Ohne Volumen gibt es Drosselung (Apps laden langsam, Fotos gehen nicht) oder ein Nachkauf-Hinweis. Telefonate und SMS brauchen kein Datenvolumen. **WLAN** zu Hause (`ds_immobilien`) und in Firmen verbraucht kein Volumen.

---

## 2. Realismus-Funktionen

- **Netzabdeckung:**
  - Signalbalken in der Statusleiste
  - Stadt voll, Land schwächer, Berge/Wüste stellenweise kein Netz
  - Tunnel, Tiefgaragen und Innenräume schwach bis kein Netz
  - Ohne Netz: keine Anrufe, keine Daten. Ein laufendes Gespräch bricht ab, wenn man ins Funkloch fährt.
- **Akku:**
  - Verbrauch durch Bildschirmzeit, Anrufe, Navi, Kamera, Taschenlampe
  - Laden zu Hause (Steckdose = Möbel/Immobilie), im Auto (Ladekabel im Fahrzeug) oder per Powerbank
  - Akku leer: Handy aus, Anrufe gehen auf die Mailbox
- **Sperre:**
  - 4- oder 6-stelliger Code oder Face ID (nur der Besitzer)
  - Gestohlenes Handy: gesperrt, aber SIM entnehmbar
  - Polizei kann ein Handy beschlagnahmen und mit Beschluss entsperren (RP)
- **Flugmodus, Nicht stören, Lautlos:** wirken wirklich. Lautlos = kein hörbarer Klingelton für Umstehende.
- **Klingelton für Umstehende hörbar** (3D-Sound). Das Handy-Modell ist in der Hand sichtbar, mit Animationen: tippen, telefonieren, Foto machen.
- **Notruf 112/110 (oder 911)**
  - geht immer, auch ohne SIM, Guthaben oder Netz des eigenen Anbieters
  - landet in der Leitstelle (`ds_police` / `ds_medical`) mit Standort
- **iCloud-Ersatz („iFruit-Konto“):** Kontakte, Fotos und Notizen werden gesichert. Neues Gerät + Anmeldung = Daten wieder da. Ohne Konto sind die Daten mit dem Gerät weg.

---

## 3. Design (iOS-Stil)

- **Gehäuse:** Rahmen mit abgerundeten Ecken, **Dynamic Island** oben. Sie zeigt laufende Anrufe, Timer, Navi und Musik live.
- **Sperrbildschirm:** große Uhr, Datum, Mitteilungen gestapelt, Taschenlampe/Kamera unten.
- **Home-Bildschirm:** App-Raster, Dock (Telefon, Nachrichten, Safari-Ersatz, Kamera), Seiten zum Wischen, Widgets (Wetter aus `Renewed-Weathersync`, Kalender, Kontostand).
  - **Bearbeiten (umgesetzt):** App gedrückt halten → Apps wackeln. Ziehen verschiebt (auch ins Dock, max. 4), auf eine andere App ziehen und kurz halten bildet einen Ordner, an den Rand ziehen wechselt die Seite. „–“ nimmt eine App vom Home-Bildschirm (bleibt in der App-Mediathek, letzte Seite). „+“ öffnet die Widget-Galerie: Mobilfunk, Uhr, Akku, Wetter, Kalender, Notizen in klein/mittel/groß. Gespeichert pro Gerät (Einstellung `home`, Server prüft max. 12 Seiten und 8000 Zeichen). Die Engine `html/home.js` + `home.css` nutzt auch das Tablet (`ds_tablet`).
- **Kontrollzentrum** (von oben rechts wischen): Flugmodus, WLAN, Lautstärke, Helligkeit, Taschenlampe, Nicht stören.
- **Mitteilungen** als Banner von oben, auch bei geschlossenem Handy als kleine Vorschau (statt ox_lib-Notify).
- **Einstellungen:**
  - Hintergrundbild (auch eigenes Foto), Klingelton, Hell/Dunkel
  - Textgröße, Code
  - Mobilfunk mit Datenverbrauch je App, wie beim echten iPhone
  - Akku-Statistik
- Bedienung mit Maus und Tastatur. Öffnen mit **M** oder per Item im Inventar. Handy halb hochziehen = „Blick aufs Handy“, ohne die Spielsteuerung zu sperren.

---

## 4. Apps

**Phase 1 – Grundgerät**

| App | Inhalt |
|---|---|
| Telefon | Anrufen über pma-voice, Anrufliste, Favoriten, Mailbox (Sprachnachricht als Text), Nummer unterdrücken, Konferenz (bis 5 Personen), Halten, Anklopfen, Lautsprecher, Videoanruf, Sperrliste |
| Nachrichten | SMS (kein Datenvolumen) und „iMessage“ (Daten, mit Fotos und Standort), Gruppen, Lesebestätigung |
| Kontakte | Name, Nummer, Foto, Notiz; Kontakt per AirDrop-Ersatz an Person neben dir senden |
| Einstellungen | siehe oben, inkl. SIM-Infos und Datenverbrauch |
| Notruf | im Sperrbildschirm und in der Telefon-App |

**Phase 2 – Alltag**

| App | Inhalt |
|---|---|
| Kamera + Fotos | Foto/Selfie über `screencapture`, verkleinert in der eigenen Datenbank gespeichert (kein externer Hoster); Alben; teilen kostet Daten |
| Banking | Fleeca (ds_bank): Kontostand, Zahlungen, Überweisung per Kontonummer, offene Rechnungen, Karten sperren, Kredite, Bonität (ersetzt den Weg zum Automaten nicht: kein Bargeld) |
| Rechnungen | `ds_billing`: offene Rechnungen bezahlen |
| Karten | Navi mit Route (Daten), Standort teilen, gespeicherte Orte (Zuhause, Firma) |
| Mail | bestehende npwd-Mail-Idee: Mails von Behörden, Firmen, Jobs |
| Notizen, Uhr/Wecker/Timer, Rechner, Wetter, Kalender | |

**Phase 3 – Stadtleben**

| App | Inhalt |
|---|---|
| Social („Birdy“) | Kurzbeiträge, Bilder, Profile |
| Marktplatz | Anzeigen (Fahrzeuge, Immobilien, Dienstleistungen) |
| News | Artikel des Reporter-Jobs |
| Taxi / Fahrdienst | NPC-Taxi rufen (`ds_nahverkehr`) und Taxi-Unternehmen in Spielerhand |
| Garage | Fahrzeuge, Standort, Versicherung/HU (`ds_zulassung`) |
| Arbeit | Karriere (`ds_karriere`), Firma (`ds_firmen`: Dienst, Bestellungen), Immobilien (`ds_immobilien`) |
| Dienste | Polizei/Rettungsdienst/Mechaniker: Leitstelle mobil, Statusmeldungen |
| App Store | Apps installieren und löschen (Speicherplatz, Datenvolumen) |
| ~~Darknet~~ | entfällt – illegale Ware gibt es beim Geldwäscher (`ds_krimi`) |

---

## 5. Technik

- **Neue Resource `ds_handy`** (eigene Oberfläche, Vanilla-JS oder React wie das Inventar), ersetzt npwd.
- **Datenbank:** Geräte, SIM-Karten, Kontakte, Nachrichten, Anrufliste, Fotos (WebP, 720 px), Konten/Backups, App-Daten.
- **Anrufe:** pma-voice `setCallChannel`, Klingeln/Annehmen/Auflegen serverseitig. Abbruch bei Funkloch, Akku leer oder Entfernung zum Mast.
- **Netz:**
  - Funkmasten als Punkte in der Config, Signal = Abstand zum nächsten Mast
  - Abzug in Innenräumen, Tunneln und unter einer Höhe X
- **Sicherheit:** Alles serverseitig prüfen (Guthaben, Volumen, Netz, Besitz des Geräts). Der Client zeigt nur an.
- **Übernahme:** Der Server ist noch nicht öffentlich, also keine Datenübernahme aus npwd nötig. npwd und qbx_npwd werden entfernt.
- **Aufwand (grob):** Phase 1 ist das größte Paket (Oberfläche, Gerät/SIM, Anrufe, Nachrichten). Phase 2 und 3 lassen sich App für App anhängen.

---

## 6. Entscheidungen

1. **Basis:** eigenes Handy `ds_handy`; npwd wird entfernt.
2. **Notruf:** 911 **und** 110/112 funktionieren (110 → Polizei, 112 → Rettungsdienst, 911 → Leitstelle fragt nach).
3. **Spieler-Tablet (F6)** bleibt zusätzlich. Handy für Kommunikation und Alltag, Tablet für Ausführliches. Rechnungen gibt es in beiden.
4. **Verkauf:** NPC-Mobilfunkladen immer vorhanden; zusätzlich kann eine Spielerfirma (`ds_firmen`) Geräte und Zubehör verkaufen. Tarife bleiben beim (NPC-)Netzbetreiber.
5. **Name im Spiel:** „iFruit 18“ (GTA-Marke), Design im iPhone-Stil. Einwände bitte melden.

---

## 7. Umsetzung Phase 1 (`ds_handy`)

**Gebaut:**
- Items: `phone` (= iFruit 18, IMEI/Farbe/Akku in den Metadaten), `simkarte` (Nummer, ICCID), `ladekabel`, `powerbank`.
- **Mobilfunkladen** „iFruit Store & Mobilfunk“ (NPC, Blip): Gerät in 5 Farben ($899), Zubehör, SIM-Karte nur mit Personalausweis, Wunschnummer (+$250), Aufladen, Ersatz-SIM ($10, alte Karte gesperrt, Nummer bleibt), Kündigung, Gerät zurücksetzen (mit Aktivierungssperre).
- **Tarife:** Prepaid Basic (9 ¢/Min., 9 ¢/SMS, 1 GB), Prepaid Smart ($25/30 Tage vom Guthaben, Flat + 8 GB), Vertrag ($60/30 Tage vom Bankkonto, unbegrenzt). Datenpakete 2 GB/$5 und 10 GB/$12. Bei fehlender Zahlung: Abo ruht (Prepaid) bzw. SIM gesperrt (Vertrag).
- **Netz:** 23 Funkmasten (`Config.Funkmasten`), Signal 0–4 Balken, Innenräume/Tunnel −1, ohne Netz keine Anrufe/Daten, laufendes Gespräch bricht nach 5 s Funkloch ab. In Immobilien WLAN (keine Datenkosten).
- **Akku:** Standby, Bildschirm, Gespräche, Taschenlampe. Laden mit Ladekabel im Auto (Motor an) oder zu Hause, unterwegs mit Powerbank. Leer = aus und nicht erreichbar.
- **Sperre:** Einrichtungsassistent (Code 4/6-stellig), Face ID nur für den Besitzer, Code für alle anderen, 5 Fehlversuche = 60 s Sperre.
- **Telefon:** Ziffernblock, Anrufliste, Favoriten, Kontakte. Gesprächskanal über pma-voice (serverseitig gesetzt), Freizeichen und Besetztton (425 Hz), Anrufer-ID unterdrücken, verpasste Anrufe.
- **Klingelton** für Umstehende im Umkreis von 20 m hörbar (lauter, je näher), 4 Klingeltöne, Lautlos = nur Vibration.
- **Nachrichten:** iMessage (blau, kostet 0,1 MB) oder automatisch SMS (grün, kostet beim Basic-Tarif 9 ¢), Mitteilungen als Banner, auch bei geschlossenem Handy.
- **Kontakte** im iFruit-Konto (gehören dem Charakter, nicht dem Gerät: neues Handy = Kontakte wieder da).
- **Einstellungen:** Flugmodus, Mobilfunk (Guthaben, Datenvolumen, Pakete, Aufladen, Verbrauch je App), Töne, Nicht stören, Hell/Dunkel, Helligkeit, 6 Hintergründe, Code ändern, Batterie, Info (IMEI), SIM entnehmen. Kontrollzentrum über die Statusleiste oben rechts.
- **Notruf** vom Sperrbildschirm und aus der Telefon-App, auch ohne SIM: 110 → Leitstelle Polizei (`ds_police`), 112 → Rettungsdienst (`ds_medical`, Blip + Text für alle im Dienst), 911 → Leitstelle fragt nach.
- **Firmen:** neuer Typ „Elektronik / Handyladen“ in `ds_firmen` mit Großhandel für Geräte und Zubehör. SIM-Karten bleiben beim Netzbetreiber.
- **Karriere-Nachrichten** (`ds_karriere`) kommen jetzt als SMS auf alle Nummern des Charakters.
- npwd, qbx_npwd und `[npwd-apps]` werden nicht mehr gestartet.
- **Karten-App** (aus `ds_karte`, vorgezogen aus Phase 2): eigene Straßenkarte mit PLZ, Suche, Wegpunkt; ca. 1 MB/Minute, über WLAN kostenlos. Siehe `docs/KARTE.md`.

**Bewusste Vereinfachungen (Phase 1):**
- Uhrzeit in der Statusleiste = Spielzeit. Zeitstempel von Nachrichten und Anrufen = echte Zeit.
- Taschenlampe ist nur für den eigenen Spieler sichtbar.
- Mailbox, Konferenz, Sperrliste, Gruppen-Chats, Fotos/Standort in Nachrichten und AirDrop folgen später.
- SIM entnehmen nur am entsperrten Handy (ein gestohlenes Handy kann man also noch nicht „ausschlachten“).
- Verbrauch/Laden gilt für das zuletzt geöffnete Handy. Weitere Handys in der Tasche verlieren keinen Akku.

**Ingame prüfen:**
- Standort des Ladens: Verkaufsstand mit Tresen (die Elektronikläden in GTA sind nicht begehbar). Ingame mit `/handyladen` (Team) an die eigene Position setzen – dort stehen, wo der Verkäufer stehen soll, Blick zu den Kunden. Gilt sofort, wird gespeichert.
- Funkmasten-Abdeckung (geschätzt, Berge/Wüste sollen Löcher haben).
- Klingeln und Gespräch mit zwei Spielern (pma-voice-Kanal 2000 + Anruf-ID).

## 8. Phase 2: App Store und Apps

Alle Apps außer den System-Apps (Telefon, Nachrichten, Kontakte, Einstellungen, App Store) werden im **App Store** geladen und können wieder gelöscht werden (im Store unter der App oder Rechtsklick auf das Symbol im Home-Bildschirm). Installiert wird **je Gerät**; beim Zurücksetzen im iFruit Store sind die Apps weg.

| Etappe | Apps | Stand |
|---|---|---|
| 1 | App Store, Karten (jetzt im Store), Rechner, Uhr, Notizen, Kalender, Wetter | fertig |
| 2 | Banking, Rechnungen | fertig |
| 3 | Mail | fertig |
| 4 | Kamera, Fotos | fertig |

Apps aus `Config.Apps`, die es in der Oberfläche noch nicht gibt, blendet der Store aus.

**Laden:** Die Größe (`Config.Apps[].groesse`, MB) wird vom Datenvolumen abgezogen. Über WLAN (zu Hause) ist das Laden kostenlos. Die Dauer hängt vom Netz ab: WLAN 20 MB/s, 5G 15 bzw. 8 MB/s, LTE 3 bzw. 1 MB/s. Karten mit 85 MB dauert über LTE also etwa 30 s. Der Server prüft beim Start und am Ende Netz und Volumen und ob die Mindestdauer abgelaufen ist (`server/apps.lua`).

| App | Was | Daten |
|---|---|---|
| Karten | Navi mit Route über das gescannte Straßennetz (bevorzugt Haupt- und Schnellstraßen), Fahrzeit, Abbiegehinweise, Neuberechnung beim Verlassen der Route, läuft bei App-Wechsel und weggestecktem Handy weiter (Hinweis oben am Bildschirm). Gemerkte Orte (Zuhause, Arbeit, Favoriten; Tabelle `ds_handy_orte`), Standort per Nachricht senden (Karte im Chat, antippen öffnet Karten) | 1 MB/Min. |
| Rechner | wie iOS, Tastatur geht auch | – |
| Uhr | **Wecker** nach Handy-Uhrzeit (Spielzeit), klingelt auch bei geschlossenem Handy für alle im Umkreis von 25 m hörbar, einmalig oder täglich, max. 10. **Stoppuhr** mit Runden und **Timer** in echten Sekunden | – |
| Notizen | erste Zeile = Titel, wird beim Verlassen gespeichert; im iFruit-Konto (Tabelle `ds_handy_notizen`), max. 200 | – |
| Kalender | Monatsansicht, Termine mit Ort und Erinnerung als Mitteilung; **echte Uhrzeit**, damit Termine über Spieltage hinweg planbar sind (Tabelle `ds_handy_termine`) | – |
| Banking | „Fleeca“: Anmeldung mit der PIN einer eigenen Bankkarte; Privatkonto und Firmenkonten mit Berechtigung, Zahlungen mit Kategorien, Überweisen nur per Kontonummer (auch an Empfänger außerhalb der Stadt), offene Rechnungen, Karten sperren, Kredite und Bonität ansehen (`ds_bank`) | 0,2 MB je Abruf |
| Rechnungen | offene Rechnungen und Bußgelder (`ds_billing`), bezahlen vom Girokonto (`exports.ds_billing:Bezahlen`) | 0,1 MB je Abruf |
| Mail | Postfach je iFruit-Konto mit Adresse `vorname.nachname@eyefind.ls` (bei Doppelung mit Zahl). Lesen, Antworten, Schreiben an andere Spieler, Gesendet-Ordner, unzustellbare Mails kommen als Rückläufer zurück. Abzeichen mit ungelesenen Mails. Mails kommen auch an, wenn man offline ist oder die App (noch) nicht installiert hat | 0,05 MB je Abruf/Mail |
| Kamera | wie im Story-Modus: Vollbild-Sucher mit iFruit-Oberfläche (Raster, Auslöser, letztes Foto, Blitz-Effekt), HUD ausgeblendet. [Enter]/Linksklick Foto, [↑] Selfie (Figur hält das Handy, [1–4] Mimik), [Rücktaste] zurück. Andere Spieler sehen die Figur mit dem Handy fotografieren. Oberfläche wird beim Auslösen ausgeblendet; Aufnahme über `screencapture` (WebP, max. 1280 × 720) | – |
| Fotos | Mediathek im iFruit-Konto (Tabelle `ds_handy_fotos`, max. 200 Fotos), Vorschaubilder werden einmal im Handy erzeugt. Senden per iMessage (kein SMS/MMS), als Hintergrundbild, löschen; empfangene Fotos im Chat ansehen und in die eigene Mediathek sichern | 1 MB je gesendetem Foto |
| Wetter | aktuelles Wetter, Wind und Vorhersage aus Renewed-Weathersync; Temperatur aus Monat, Uhrzeit und Wetterlage (Klima von Los Angeles) | 0,1 MB je Abruf |

Für die Vorhersage veröffentlicht ein Override von `Renewed-Weathersync/server/weather.lua` die Wetterliste als `GlobalState.ds_wettervorhersage`.

Notizen und Termine bleiben beim Löschen der App erhalten (iFruit-Konto). Wecker gehören zum Gerät und werden beim Löschen der Uhr entfernt.

### Mail für andere Resources

```lua
exports.ds_handy:Mail(citizenid, 'Los Santos Police Department', 'Betreff', 'Text')
exports.ds_handy:Mail(citizenid, { name = 'Benny\'s', adresse = 'werkstatt@bennys.ls' }, 'Betreff', 'Text')
```

`ds_karriere` schickt Einladungen, Zusagen, Absagen und Beförderungen jetzt als Mail (vorher SMS). Alte qb-phone-Mails (`qb-phone:server:sendNewMail`, `…sendNewMailToOffline`, z. B. aus `qbx_truckrobbery`) landen ebenfalls im Postfach.

### Speicherbedarf Fotos

Ein Foto hat ca. 100–250 KB (WebP). Bei 200 Fotos je Konto sind das bis zu ~50 MB je Spieler in der Datenbank. Bei Bedarf `MAX_FOTOS` in `server/apps.lua` senken. Die Datenbank-Sicherung (`scripts/backup-db.sh`) wird entsprechend größer.

### Telefon und Nachrichten (Ergänzungen)

| Funktion | Was |
|---|---|
| Mailbox | Wird ein Anruf nicht angenommen oder ist der Teilnehmer nicht erreichbar, kann man nach dem Signalton eine Nachricht hinterlassen (als Text/Transkript, max. 500 Zeichen, kostet im Prepaid eine Gesprächsminute). Empfänger: Telefon → Mailbox, rotes Abzeichen, Mitteilung. Tabelle `ds_handy_mailbox` |
| Sperrliste | Kontakt → „Anrufer blockieren“ oder Einstellungen → Telefon → Blockierte Kontakte. Wie beim iPhone: Anrufe ergeben „nicht erreichbar“, Nachrichten erscheinen beim Absender als gesendet, kommen aber nicht an, Mailbox-Nachrichten verschwinden. Je iFruit-Konto (`ds_handy_sperrliste`) |
| Gruppen | Nachrichten → Stift → „Gruppe“: Name und mindestens zwei weitere Nummern (max. 12). Nur iMessage (mobile Daten oder WLAN). Umbenennen, Mitglied hinzufügen, verlassen; Systemmeldungen im Verlauf. Tabelle `ds_handy_gruppen`, Nachrichten mit `an = 'g:<id>'` |

### Im Gespräch

Gesprächsmodell (`server/main.lua`, Abschnitt Telefonate): Ein **Anruf** klingelt; angenommen wird er zu einer **Leitung** in einem **Gespräch** (eigener pma-voice-Kanal 2000 + Gesprächs-ID). Je Person höchstens ein aktives und ein gehaltenes Gespräch. Wer im Gespräch keine Leitung mehr hat, ist getrennt; legt der Gastgeber einer Konferenz auf, ist sie für alle vorbei.

| Knopf | Was |
|---|---|
| Stumm | Die anderen hören dich nicht mehr (lokal über pma-voice `toggleMutePlayer`). |
| Tasten | Tastentöne (DTMF), die alle anderen im Gespräch hören. |
| Lautsprecher | Wer im Umkreis von 3 m steht und nicht selbst telefoniert, hört mit und wird gehört (`Config.Telefon.lautsprecherRadius`). Die Figur hält das Handy vor sich statt ans Ohr. |
| Hinzufügen | Das laufende Gespräch wird gehalten, du rufst jemanden an. Nimmt er nicht an, geht es automatisch weiter. |
| Zusammenführen | Gehaltenes und aktives Gespräch werden eine Konferenz (bis 5 Personen, `Config.Telefon.konferenzMax`). |
| Halten / Wechseln | Halten: Die anderen hören Wartemusik. Mit zwei Gesprächen wechselt der Knopf zwischen beiden; oben steht das gehaltene mit „Beenden“. |
| Video | Nur zu zweit, der Partner muss annehmen. **Live-Übertragung**: Das Handy greift dein fertiges Spielbild ab (wie `screenshot-basic`), schneidet die Bildmitte im Hochformat aus und schickt es per WebRTC direkt an den Partner (ca. 24 Bilder/s, `Config.Telefon.videoFps`). GTA berechnet nur ein Bild je Spieler, darum zwei Kameras: **Frontkamera** = GTA-Selfie-Ansicht, dein Gesicht geht raus (solange ist das dein Bildschirm); **Rückkamera** = dein normales Spielbild geht raus, du spielst normal weiter. Umschalten im Anruf, Start mit `Config.Telefon.videoStart`. Oben rechts siehst du, was du sendest. Verbindung: STUN, dazu TURN vom eigenen Server (`sudo ./scripts/setup-turn.sh`, Zugang zeitlich begrenzt, Geheimnis nur in `secrets.cfg`). Kommt nach 15 s keine Verbindung zustande: Notbetrieb mit ca. 3 Bildern/s über den Gameserver („Langsame Verbindung“). Ca. 8 MB je Minute (WLAN frei). Handy wegstecken pausiert das Bild. |
| Speichern / Kontakt | Nummer als Kontakt anlegen oder Kontakt öffnen. |
| Notiz | Neue Notiz mit „Telefonat mit … · Uhrzeit“ (App Notizen nötig). |
| Minimieren | Handy weg, Gespräch läuft. Unten rechts zeigt ein Balken Name, Dauer und Zustand. Die Handy-Taste holt den Anrufbildschirm zurück (mit Face ID gleich entsperrt). |

**Anklopfen:** Ruft jemand während eines Gesprächs an, klopft es (leiser Doppelton statt Klingelton): „Halten & annehmen“, „Beenden & annehmen“ oder „Ablehnen“. Mit zwei Gesprächen ist man besetzt.

**Verpasster Anruf:** Mitteilung mit „Zurückrufen“ (antippen ruft zurück).

**Kosten:** Jede Leitung zahlt der Anrufer im Prepaid je angefangene Minute, auch in Konferenzen.

## 9. Phase 3: Stadtleben

Alle Apps aus dem App Store. Server-Logik in `server/stadt.lua`, Oberflächen in `html/apps/*.js`. Jeder Abruf kostet Datenvolumen, über WLAN ist er kostenlos.

| App | Was | Daten |
|---|---|---|
| Garage | Eigene Fahrzeuge (`qbx_vehicles`) mit Status: unterwegs, in Garage X oder Verwahrstelle mit Gebühr. Dazu Tank, Motor, Karosserie, Zulassung, Versicherung und HU (`ds_zulassung`). „Orten“ setzt einen Wegpunkt: unterwegs per GPS am Fahrzeug, sonst an der Garage bzw. Verwahrstelle | 0,1 MB, Orten 0,05 MB |
| Arbeit | Job, Rang und Dienststatus. Laufbahn mit den Anforderungen für den nächsten Rang, Theorie und Praxis (`ds_karriere`). Eigene Bewerbungen mit Status, zurückziehen. Stellenangebote mit **Bewerben direkt vom Handy**. Firma (`ds_firmen`) und eigene Immobilien mit Navi zur Haustür | 0,1 MB |
| Dienste | Mobile Leitstelle für **Polizei** (Notrufe aus `ds_police`, wie im MDT), **Rettungsdienst** (Alarmierungen aus `ds_medical`), **Werkstatt** (Pannenhilfe-Rufe aus `ds_mechaniker`) und **Taxi** (Bestellungen aus der Taxi-App), jeweils nur im Dienst. Einsatz übernehmen (setzt Status 3 und Wegpunkt), Navi, Anrufer anrufen, erledigt. Statusmeldung 1–6 (Polizei auch im MDT). Kollegen im Dienst mit Status. Aktualisiert sich alle 20 s | 0,05 MB je Abruf |
| Taxi | Abholung am aktuellen Standort mit Hinweis (Ziel, Personen). Sind Fahrer (Job `taxi`) im Dienst, bekommen sie eine Mitteilung und übernehmen in der Dienste-App. Der Kunde sieht dann Namen und Nummer des Fahrers. Ohne Fahrer im Dienst kommt ein NPC-Taxi von Downtown Cab Co. (`ds_nahverkehr`, `/taxi`) | 0,02 MB |
| Marktplatz | Kleinanzeigen in 7 Kategorien (Fahrzeuge, Immobilien, Dienstleistungen, Jobs, Zu verkaufen, Gesuche, Sonstiges), mit Preis oder „VB“ und Foto aus der Mediathek. Laufzeit 7 Tage, max. 5 aktive je iFruit-Konto. Kontakt per Anruf oder Nachricht. Tabelle `ds_handy_anzeigen` | 0,3 MB, Bild 0,3 MB |
| Birdy | Kurzbeiträge (280 Zeichen) mit Foto, Antworten, Likes, @Erwähnungen (antippbar), Profil mit eindeutigem @Namen, Anzeigename und Bio. Eigene Beiträge löschen (Antworten verschwinden mit). Max. ein Beitrag je 15 s. Tabellen `ds_handy_birdy*` | 0,5 MB je Aktualisierung |
| Weazel News | Artikel lesen. **Reporter im Dienst** (Job `reporter`) schreiben Artikel mit Foto. „Eilmeldung“ schickt eine Mitteilung an alle, die die App installiert haben. Löschen: Autor oder Leitung. Tabelle `ds_handy_news` | 0,3 MB |

**Fotos in Beiträgen:** Beim Veröffentlichen wird das Foto aus der Mediathek kopiert (`ds_handy_medien`). Löscht man es später in der Mediathek, bleibt der Beitrag vollständig. Bilder lädt das Handy über WLAN automatisch, sonst erst beim Antippen („Foto laden · 0,3 MB“).

**Schnittstellen, die dafür ergänzt wurden:**
- `ds_medical`: `GetEinsaetze()`, `Uebernehmen(src, id)`, `Erledigt(src, id)`. Die letzten 20 Alarmierungen bleiben 1 Stunde in der Liste.
- `ds_mechaniker`: `GetAuftraege()`, `Annehmen(src, id)`, `Erledigt(src, id)`.

**Einstellungen** (`config.lua`): `Config.TaxiJob`, `Config.WerkstattJob`, `Config.ReporterJob`, `Config.FMS` (Statustexte), `Config.Markt` (Laufzeit, Maximum, Kategorien), Datenverbrauch in `Config.AppDaten`.

**Bewusste Grenzen:**
- Die Taxi-Bezahlung regelt der Fahrer selbst (Rechnung über `ds_billing` oder bar). Es gibt kein automatisches Taxameter.
- Birdy-Erwähnungen lösen keine Mitteilung aus.
- Die Dienste-App ersetzt das MDT nicht. Personen- und Fahrzeugabfragen bleiben im MDT bzw. im Tablet.

## 10. Firmen-App (Phase 11 der Firmen, `server/firmen.lua`, `html/apps/firmen.js`)

App Store, Kategorie Business, 28 MB. Logik und Rechte liegen in `ds_firmen`; das Handy ruft nur Exporte auf. 0,3 MB je Aktualisierung, Profil 0,1 MB.

| Bereich | Was |
|---|---|
| Branchenbuch | Alle aktiven Firmen mit Suche (Name oder Branche), geöffnet/geschlossen, Kundenbewertung (Schnitt, Anzahl), Zahl offener Stellen. Profil: Beschreibung, Öffnungszeiten, Ruf, „Navi hierher“ (Hauptsitz), offene Stellen, neueste Bewertungen |
| Jobs | Alle offenen Stellen der Stadt mit Lohn je Stunde (wenn die Firma eine Rolle angegeben hat). Bewerben mit Text (40–1.500 Zeichen); Name und Handynummer gehen an die Firma. Höchstens 3 laufende Bewerbungen je Person |
| Bewerbungen | Eigene Bewerbungen mit Status (eingegangen, Gespräch, Zusage, Absage), Antwort der Firma, zurückziehen. Antworten kommen zusätzlich per Mail |
| Mein Betrieb | Für Mitglieder: Dienst, geöffnet, Firmenkonto (mit Recht „Finanzen ansehen“). **Kundenaufträge** ansehen und im Dienst annehmen (Recht „npc.annehmen“), laufende mit Navi. **Bons** (Gastro) nur ansehen. **Bewerbungen** beantworten (Recht „personal.einstellen“): einladen, Zusage, Absage mit Nachricht, Bewerber anrufen oder anschreiben |

Sicherheit: Das Handy darf nur freigegebene Aktionen auslösen (`exports.ds_firmen:HandyApi`: Übersicht, Kundenaufträge ansehen/annehmen, Bons ansehen, Bewertungen, Stellen und Bewerbungen). Geld, Personal, Lager und Einkauf bleiben am Büro-PC/Tablet. Rechte, Mitgliedschaft und Ratenlimit prüft dieselbe Funktion wie bei der Firmen-Oberfläche.

Mitteilungen: Neuer Export `exports.ds_handy:Mitteilung(src, app, titel, text)` – zeigt ein Banner, wenn das Handy an ist und die App installiert hat (sonst `false`, ds_firmen zeigt dann einen Hinweis am Bildschirm). ds_firmen nutzt das für eingehende Bewerbungen.

