# Firmen 2.0 – Zielarchitektur (Phase 2)

Grundlage: Bestandsaufnahme Phase 1 und die Entscheidungen vom 26.10.2026. Dieses Dokument ist der verbindliche Bauplan. Abweichungen werden hier nachgetragen.

## 0. Entscheidungen

| # | Frage | Entscheidung | Folge |
|---|---|---|---|
| 1 | Jobs vs. Spielerfirmen | **Einzelne Job-Betriebe sind übernehmbar** | Betreiber-Adapter (Abschnitt 9) |
| 2 | Gründung ohne Gewerbefläche | **Erlaubt** | Firmensitz kann Standort, Immobilie oder „ohne“ sein (Abschnitt 3) |
| 3 | Mehrere Firmen pro Charakter | **Ja** | n:m-Mitgliedschaft, Firmenwechsler in der UI, Dienst immer nur in einer Firma |
| 4 | NPC-Aufträge | **Ja, mit Obergrenze** | Nachfrage-Topf mit Wochenlimit (Abschnitt 8) |
| 5 | Firmennamen | **Automatische Sperrliste** | Normalisierung + Sperrwörter + Eindeutigkeit |
| 6 | Kredite / Anteile | **Kredite bei der Bank für Spieler und Firmen, Anteile handelbar** | Kreditmodul, Anteilsregister (Abschnitt 10) |
| 7 | Zugang | **Büro-PC = alles, Tablet = Teilfunktionen** | Eine Oberfläche mit zwei Modi (Abschnitt 6) |
| 8 | QBCore-Kompatibilität | **Weglassen** | Nur QBox-Aufrufe, gekapselt in `server/framework.lua` |
| 9 | Neustart/Backup | **Erlaubt** | Migrationen beim Start, vorher `scripts/backup-db.sh` |
| 10 | Roadmap | **Wie vorgeschlagen** | Phase 3 → 9 |

## 1. Grundprinzipien

1. **Eine Wahrheit je Wert.** Kontostand: Renewed-Banking. Warenbestand: ox_inventory. Mitgliedschaft und Rollen: `ds_firmen`-Tabellen. Journale (Buchungen, Lager) sind Begleitbücher für Nachvollziehbarkeit und Statistik, niemals eine zweite Bilanz.
2. **Der Server entscheidet.** Jeder NUI-Callback geht an *einen* Server-Endpunkt `ds_firmen:server:api` mit `{ aktion, firma, daten, schluessel }`. Dort laufen Rechteprüfung, Validierung, Ausführung und Audit. Der Client bekommt nur den bestätigten Zustand zurück.
3. **Kein Hart-Löschen.** Firmen, Mitglieder und Belege bekommen einen Status. „Aufgelöst“ bleibt als Historie erhalten.
4. **Branchen sind Daten plus optionale Module.** Der Core kennt keine Branche beim Namen.
5. **Rückwärtskompatibel.** `exports.ds_firmen:GetFirma(src)` liefert weiter `{ id, name, typ, inhaber, dienst }` (Hauptfirma). Die Website-View `v_web_firmen` bleibt lauffähig (Spalten `name`, `typ`, `standort`, `offen` bleiben).

## 2. Modulstruktur

```
ds_firmen/
├── fxmanifest.lua
├── config/
│   ├── shared.lua        Allgemeines (heute config.lua: Steuer, Lohnintervall, Lager-Größen …)
│   ├── rechte.lua        Rechtekatalog + Rollen-Vorlagen
│   ├── finanzen.lua      Kredite, Zinsen, Limits, NPC-Topf
│   ├── namen.lua         Sperrliste
│   └── branchen/*.lua    eine Datei je Branche (Abschnitt 7)
├── shared/
│   ├── validierung.lua   Betrag, Menge, Name, Text, Status-Übergang (auch für Tests)
│   └── status.lua        Statusmaschinen (Auftrag, Angebot, Rechnung, Kredit)
├── server/
│   ├── framework.lua     QBox-Kapsel: Spieler, citizenid, Name, Geld, Jobs
│   ├── db.lua            Migrationen, Schema-Version
│   ├── audit.lua         Audit.log(firma, akteur, aktion, details)
│   ├── rechte.lua        Rechte.darf(src, firma, recht) / Rechte.pruefen(...) → Fehlercode
│   ├── kern.lua          Firma laden/anlegen/Status, Gründung, Profil, Sitz
│   ├── personal.lua      Mitglieder, Rollen, Abteilungen, Lohn, Bewerbungen, Dienst
│   ├── finanzen.lua      Finanzen.buchen (einziger Geldweg), Journal, Abgleich, Ausgabenlimits
│   ├── belege.lua        Angebote, Rechnungen (über ds_billing), Zahlungseingang
│   ├── auftraege.lua     Aufträge + Statusmaschine + Zuweisung
│   ├── kontakte.lua      Kunden und Lieferanten (Person oder Firma)
│   ├── lager.lua         Stashes, Artikelstamm, Lagerjournal, Mindestbestand, Reservierung
│   ├── einkauf.lua       Großhandel (NPC) + Bestellungen bei anderen Firmen
│   ├── produktion.lua    Rezepte, Arbeitsaufträge (heutige Herstellung)
│   ├── standorte.lua     Standorte/Filialen, Punkte, Pacht, Business-Center
│   ├── fuhrpark.lua      Firmenfahrzeuge (qbx_vehicles, ds_vehiclekeys)
│   ├── kredite.lua       Kredite (Spieler + Firma), Raten, Verzug
│   ├── anteile.lua       Anteilsregister, Handel, Ausschüttung
│   ├── npc.lua           NPC-Nachfrage mit Obergrenze
│   ├── betreiber.lua     Übernahme von Job-Betrieben (Abschnitt 9)
│   ├── branchen.lua      Registry
│   ├── branchen/*.lua    Zusatzprozesse je Branche
│   ├── api.lua           NUI-Endpunkt, Rate-Limit, Idempotenz, Fehlercodes
│   └── main.lua          Start, Exports, Kompatibilität
├── client/  main.lua (Punkte, Blips), nui.lua (Büro-PC/Tablet), interaktion.lua
├── html/    index.html, css/, js/ (Vanilla, Design System „GTAV Server UI“)
└── tests/   lupa-Tests für shared/* und reine Server-Logik
```

**Abhängigkeitsrichtung** (keine Zyklen): `framework → db → audit → rechte → kern → (personal, finanzen, lager, kontakte, standorte) → (belege, auftraege, einkauf, produktion, fuhrpark, kredite, anteile, npc, betreiber) → branchen → api`. Die Module teilen sich eine globale Tabelle `Firmen` je Modul (`Firmen.Finanzen`, `Firmen.Lager` …). Fremdzugriff nur über diese Funktionen, nie direkt auf Tabellen anderer Module.

## 3. Firma, Sitz, Mitgliedschaft

- **Firma** (`ds_firmen`): Name, Branche, Rechtsform (Einzelunternehmen / GmbH-ähnlich mit Anteilen), Status (`aktiv`, `gesperrt`, `insolvent`, `aufgeloest`), Sitzart (`standort`, `immobilie`, `keiner`), Profil (Beschreibung, Farbe, Logo-Icon, Öffnungszeiten).
- **Sitz:**
  - `standort`: eine Gewerbefläche aus `ds_firmen_standorte` (wie heute; Läden, Gastro, Werkstätten).
  - `immobilie`: eine eigene oder gemietete Immobilie aus `ds_immobilien`. Der Büro-PC wird dort vom Inhaber aufgestellt (Punkt in der Immobilie).
  - `keiner`: Die Firma nutzt das **Business-Center** im Gewerbeamt: einen öffentlichen Büro-PC mit vollem Zugriff, Gebühr je Nutzung. Lager gibt es dann nur als gemietete Lagerbox (Standort-Typ `lagerhalle`).
- **Filialen:** weitere Standorte pro Firma (`ds_firmen_standorte.firma`). Die Anzahl ist je Branche begrenzt.
- **Mitgliedschaft:** n:m. Ein Charakter kann in mehreren Firmen sein (`Config.MaxMitgliedschaften`, z. B. 3). **Dienst immer nur in einer Firma gleichzeitig.**
- **Eigentum:** Bei Einzelunternehmen ist der Inhaber Eigentümer. Bei Anteilsgesellschaften gibt es ein Anteilsregister; die **Geschäftsführung** ist eine Rolle (vom Mehrheitseigner ernannt). „Inhaber“ ist dann der Mehrheitseigner.

### Gründung (Assistent, nur Büro-PC im Business-Center oder Gewerbeamt)

1. Branche → 2. Geschäftsmodell (Variante der Branche) → 3. Name (Live-Prüfung) → 4. Beschreibung → 5. Farbe/Icon → 6. Rechtsform (Einzel / Anteile mit Startverteilung) → 7. Sitz (Standort kaufen/mieten, Immobilie wählen, oder ohne) → 8. Voraussetzungen (Lizenzen aus `ds_dokumente`, Mindestkapital) → 9. Kostenübersicht → 10. Bestätigen.

**Ablauf serverseitig (Rückrollen-sicher):**
1. Alles prüfen (Name frei und nicht gesperrt, Limits, Lizenzen, Standort frei).
2. Standort/Name reservieren (Zeile mit Status `gruendung` anlegen; UNIQUE auf Normalname).
3. Geld abziehen (Spieler).
4. Firma aktivieren, Konto anlegen, Stashes registrieren, Startkapital aufs Firmenkonto.
5. Schlägt 4 fehl, wird das Geld erstattet und die Reservierung gelöscht. Beides landet im Audit-Log.

### Namensprüfung

Normalisieren: Kleinbuchstaben, Umlaute → ae/oe/ue, Leetspeak (0→o, 1→i, 3→e, 4→a, 5→s, 7→t, @→a, $→s), alles außer a–z0–9 entfernen. Danach:
- Sperrwörter (`config/namen.lua`, auch als Teilwort) → abgelehnt.
- Geschützte Namen (Behörden, `LSPD`, `Staat`, bestehende Job-Betriebe) → abgelehnt.
- `ds_firmen.name_norm` UNIQUE → keine Doppelten, auch nicht „Burger Shot“ vs. „burgershot“.

## 4. Rechte und Rollen

**Rechtekatalog** (serverseitig, granular; `config/rechte.lua`):

| Gruppe | Rechte |
|---|---|
| Firma | `firma.ansehen`, `firma.profil`, `firma.einstellungen`, `firma.oeffnen` |
| Personal | `personal.ansehen`, `personal.einstellen`, `personal.entlassen`, `personal.rollen`, `personal.lohn`, `personal.bewerbungen`, `personal.dienstplan` |
| Finanzen | `finanzen.ansehen`, `finanzen.einzahlen`, `finanzen.auszahlen`, `finanzen.ueberweisen`, `finanzen.freigeben`, `finanzen.kredite` |
| Verkauf | `kasse.kassieren`, `preise.setzen`, `kunden.verwalten`, `angebote.erstellen`, `angebote.freigeben`, `rechnungen.erstellen`, `rechnungen.stornieren` |
| Aufträge | `auftraege.ansehen`, `auftraege.erstellen`, `auftraege.zuweisen`, `auftraege.bearbeiten`, `auftraege.abschliessen` |
| Lager | `lager.ansehen`, `lager.entnehmen`, `lager.verwalten`, `lager.inventur`, `einkauf.bestellen`, `produktion.herstellen` |
| Betrieb | `standorte.verwalten`, `fuhrpark.nutzen`, `fuhrpark.verwalten`, `vertraege.verwalten`, `marketing.verwalten` |
| Eigentum | `anteile.verwalten` (nur Eigentümer) |

- **Rollen** gehören zur Firma (Tabelle `ds_firmen_rollen`): Name, Rang (Reihenfolge), Lohn, Rechte-Set, optional Ausgabenlimit pro Tag.
- **Vorlagen** je Branche (Geschäftsführung, Personal, Buchhaltung, Einkauf, Lager, Verkauf, Mitarbeiter, Azubi) werden bei der Gründung kopiert und sind danach frei änderbar.
- **Regeln:** Niemand vergibt Rechte, die er selbst nicht hat. Niemand bearbeitet Rollen mit gleichem oder höherem Rang als der eigenen. Inhaber und Geschäftsführung haben immer alles.
- **Migration:** Die 7 heutigen Rechte werden abgebildet: `kasse` → `kasse.kassieren`, `lager` → `lager.*`, `produktion` → `produktion.herstellen`, `einkauf` → `einkauf.bestellen`, `preise` → `preise.setzen` + `firma.oeffnen`, `personal` → `personal.einstellen/entlassen/ansehen`, `finanzen` → `finanzen.*`.
- **Prüfung:** Jede API-Aktion deklariert ihr Recht in einer Tabelle (`api.lua`). Fehlt die Deklaration, wird die Aktion abgelehnt (Default-Deny).

## 5. Finanzen

### Einziger Geldweg: `Finanzen.buchen`

```lua
Finanzen.buchen({
    firma = 12, art = 'ausgabe' | 'einnahme' | 'umbuchung',
    betrag = 1500,                         -- nur serverseitig berechnet
    gegen = { typ = 'spieler'|'firma'|'staat'|'npc', id = ... },
    kategorie = 'lohn'|'einkauf'|'verkauf'|'pacht'|'steuer'|'kredit'|'ueberweisung'|...,
    zweck = 'Lohn Max Muster', beleg = 'RE-12-0042', schluessel = 'lohn:12:abc:2026-10-26T14:10'
})
```

1. `INSERT` ins Journal mit `schluessel` (UNIQUE). Doppelt → sofort „schon gebucht“ zurück, ohne Geldbewegung.
2. Geld in Renewed-Banking bewegen. `removeAccountMoney` prüft das Guthaben und zieht in einem Schritt ab; Lua läuft hier ohne Unterbrechung.
3. Bei Firma↔Firma: erst abbuchen, dann gutschreiben; scheitert das Gutschreiben, wird zurückgebucht (Journal `storno`).
4. Bei Fehler: Journal-Status `fehlgeschlagen`.
5. Zusätzlich `handleTransaction`, damit die Bank-App den Vorgang zeigt.

**Restrisiko** (dokumentiert): Renewed schreibt Kontostände verzögert in die DB. Ein Serverabsturz genau in diesem Fenster kann Journal und Konto auseinanderlaufen lassen. Gegenmittel: der Team-Befehl `/firmenabgleich <id>` (Journal-Summe vs. Kontostand) plus Audit.

- **Ausgabenlimits:** pro Rolle und Tag; darüber muss jemand mit `finanzen.freigeben` freigeben (Freigabe-Queue).
- **Kennzahlen** kommen ausschließlich aus dem Journal: Einnahmen/Ausgaben je Kategorie und Woche, GuV, Liquidität (Kontostand + offene Forderungen − offene Verbindlichkeiten). Prognosen werden als solche gekennzeichnet.
- **Bestehende Geldflüsse** (Lohn, Pacht, Großhandel, Verkauf, Umsatzsteuer) werden auf `Finanzen.buchen` umgestellt. Die Beträge bleiben gleich.

## 6. Oberfläche: Büro-PC und Tablet

**Eine NUI, zwei Modi** (Design System, Rahmen wie Dienst- und Crew-Tablet; Büro-PC als Monitor-Rahmen):

| Bereich | Büro-PC | Tablet |
|---|---|---|
| Dashboard (Kennzahlen, Aufgaben, Warnungen) | ✓ | ✓ (gekürzt) |
| Aufträge | ✓ alles | ✓ eigene ansehen/bearbeiten, Status setzen |
| Kasse / Rechnung an Kunden vor Ort | ✓ | ✓ |
| Dienst an/aus, Dienstplan ansehen | ✓ | ✓ |
| Lager ansehen | ✓ | ✓ (nur Bestand) |
| Personal, Rollen, Abteilungen | ✓ | – |
| Finanzen, Buchhaltung, Kredite | ✓ | – (nur Kontostand, mit Recht) |
| Angebote, Kunden, Lieferanten, Verträge | ✓ | – |
| Einkauf, Produktion, Standorte, Fuhrpark | ✓ | – |
| Profil, Marketing, Anteile, Einstellungen | ✓ | – |

- **Büro-PC:** Punkt `buero` am Standort, PC in der eigenen Immobilie oder Business-Center im Gewerbeamt.
- **Tablet:** kein neues Item, sondern ein **Modul „Firma“ im vorhandenen Dienst-Tablet (F4)**. Es erscheint für alle mit Firmenmitgliedschaft. Wer mehrere Firmen hat, wählt im Kopf um.
- **Server erzwingt den Modus:** Bereiche nur für den Büro-PC werden serverseitig abgelehnt, wenn der Spieler nicht an einem Büro-PC steht (der Modus ist an die Sitzung und die Position gebunden, nicht an ein Client-Flag).
- **Navigation** (nach Recht und Branche gefiltert): Dashboard · Aufträge · Kunden · Angebote & Rechnungen · Lager · Einkauf · Produktion · Personal · Rollen · Finanzen · Kredite · Fuhrpark · Standorte · Verträge · Marketing · Anteile · Profil · Einstellungen.
- **API:** Eine Anfrage hat die Form `{ aktion, firma, daten, schluessel }`, die Antwort `{ ok, daten }` oder `{ ok = false, fehler = 'KEIN_RECHT' | 'UNGUELTIG' | 'NICHT_GEFUNDEN' | 'ZU_SCHNELL' | 'KONTO_LEER' | 'KONFLIKT' | 'NUR_BUERO' }`. Listen werden immer seitenweise geladen (max. 50).
- **Ratenlimit:** pro Spieler; Geld- und Lageraktionen strenger.

## 7. Branchen-Registry

```lua
-- config/branchen/restaurant.lua
return {
    key = 'restaurant', label = 'Restaurant', gruppe = 'Gastronomie & Handel',
    sitz = { 'standort' },                    -- erlaubte Sitzarten
    standortTypen = { 'gastro' },
    gruendung = { kosten = 2500, mindestkapital = 10000, lizenzen = { 'gaststaette' } },
    limits = { mitarbeiter = 20, filialen = 2 },
    rollen = 'gastro',                         -- Rollen-Vorlage
    module = { 'verkauf', 'produktion', 'auftraege', 'lager', 'einkauf' },
    katalog = 'gastro', rezepte = 'gastro',
    auftragsarten = { 'bestellung', 'catering' },
    npc = { 'catering' },                       -- erlaubte NPC-Auftragsarten
    navigation = { 'speisekarte' },             -- Zusatzbereiche aus server/branchen/gastro.lua
}
```

- `Branchen.registrieren(def)` prüft die Definition. Eine neue Branche = neue Datei, optional mit einem Modul `server/branchen/<key>.lua`, das Hooks registriert: `beiAuftrag(status)`, `aktionen = { ... }` mit eigenem Rechtebedarf, `npcAuftrag()`.
- **Core-Module schalten sich über `module` ein** (z. B. Lieferung, Fuhrpark). Der Core prüft nur Flags, nie Branchen-Namen.
- **Die heutigen 9 Typen** werden zu Branchen-Definitionen. Bestehende Firmen behalten ihren `typ` als Branche.

## 8. Aufträge, Angebote, Rechnungen, NPC-Nachfrage

**Auftrags-Statusmaschine** (`shared/status.lua`, serverseitig erzwungen):

```
entwurf → angebot → angenommen → offen → in_arbeit ⇄ wartet_material
                                          ↘ wartet_freigabe
in_arbeit → abnahme → abgeschlossen → abgerechnet → bezahlt
jeder Zustand vor „abgerechnet“ → storniert
```

Jeder Übergang hat Bedingungen. Beispiele:
- `abgeschlossen` setzt voraus, dass alle reservierten Materialien verbucht sind.
- `abgerechnet` setzt eine erzeugte Rechnung voraus.
- `bezahlt` setzt **nur der Zahlungseingang aus ds_billing**, nie ein Client.

- **Angebote** haben Positionen (Artikel/Leistung, Menge, Einzelpreis, Rabatt). Die Summe rechnet der Server. Der Kunde nimmt per Zustimmungsdialog oder per Handy an.
- **Rechnungen** laufen über **ds_billing**, erweitert um `firma`, `positionen` und `auftrag`. Bezahlen wie bisher (Handy/Tablet); das Geld geht auf `firma_<id>`. Das idempotente Zahlungsmuster von ds_billing bleibt.
- **NPC-Nachfrage** (`npc.lua`): Branchen definieren NPC-Auftragsarten (Catering, Fracht, Reinigung, Reparatur-Abholung …). Obergrenzen:
  - global pro Woche (`Config.NPC.wochenTopf`, z. B. 250.000 $),
  - je Firma pro Tag (Anzahl und Betrag).

  Die Bezahlung erfolgt erst nach nachweisbarer Erledigung im Spiel (Lieferpunkt erreicht, Ware übergeben). Der Topf wird wöchentlich zurückgesetzt, alles steht im Journal mit Kategorie `npc`.

## 9. Übernehmbare Job-Betriebe (Betreiber-Adapter)

Ziel: Einzelne bestehende Betriebe (zuerst **LS Customs Burton** und **LS Customs Sandy**, später Taxi und Abschleppdienst) können von einer Spielerfirma gekauft und betrieben werden. Die Fachlogik (ds_mechaniker) bleibt erhalten.

- **Betrieb** = Paar aus Job und Standort-Kennung, z. B. `mechanic/burton`. Ohne Betreiber läuft er wie heute als Staatsbetrieb (Job-Konto `mechanic`).
- **Mit Betreiber:**
  1. **Geld:** ds_mechaniker fragt `exports.ds_firmen:BetriebsKonto('mechanic', werkstattId)` und bekommt `firma_<id>` statt `mechanic`. Das betrifft Teilebestellung, Großhandel und Rechnungen. Nötig ist dafür ein kleiner Umbau: Konto-Aufrufe in ds_mechaniker laufen über **eine** Hilfsfunktion statt `Config.Job`.
  2. **Personal:** Firmenmitglieder mit Rollen-Flag `job = 'mechanic'` bekommen beim Dienstbeginn in dieser Firma den Qbox-Job `mechanic` (Grad aus der Rolle) als **Primärjob**, beim Dienstende den vorherigen zurück. Dafür wird `qbx:max_jobs_per_player` von 1 auf 3 erhöht, damit der eigene Hauptjob nicht verloren geht.
  3. **Aufträge/Lager:** ds_mechaniker trennt bereits nach Werkstatt (`werkstatt`-Spalte, Lager je Werkstatt) – das bleibt.
  4. **Karriere:** ds_karriere-Laufbahnen gelten weiter für den Staatsbetrieb. In übernommenen Betrieben bestimmt die Firma die Ränge.
- **Kauf** am Gewerbeamt wie ein Standort (Preis je Betrieb in der Config). Rückgabe an die Stadt ist möglich, danach läuft der Betrieb wieder staatlich.
- **Autohaus und Makler bleiben vorerst staatlich.** Sie sind Infrastruktur, und ihre Verkaufsprovisionen hängen an vielen Systemen. Später ist das als eigener Schritt möglich.

## 10. Kredite und Anteile

**Kredite** (Bank = Staatskasse als Kreditgeber, die Menge an Geld bleibt gleich):
- Antrag am Bankschalter (ds_bank) für Spieler, für Firmen im Büro-PC. Betrag, Laufzeit (Wochen), Zweck.
- Automatische Prüfung (Bonität aus Einkommen der letzten 4 Wochen laut Journal bzw. Bank, bestehende Kredite, Verzugshistorie). Über einem Grenzwert entscheidet ein Bankmitarbeiter bzw. das Team (Admin-Tablet).
- Auszahlung aus der Staatskasse; Zins und Laufzeit aus `config/finanzen.lua`. Wöchentliche Rate automatisch vom Konto.
- Bei Verzug: Mahnstufen (Mail), Verzugszins. Nach X Wochen Inkasso: Lohnpfändung bzw. Pfändung vom Firmenkonto; bei Firmen ist danach Insolvenz möglich.

**Anteile:**
- Firmen mit Rechtsform „Anteile“ haben 100 Anteile (Config). Das Register liegt in `ds_firmen_anteile`.
- Handel per Angebot zwischen zwei Spielern (Zustimmung, Zahlung Käufer → Verkäufer, Umschreibung in **einem** Schritt, idempotent). Später ist ein Marktplatz möglich.
- Ausschüttung (Dividende) beschließt die Geschäftsführung, verteilt anteilig, Journal-Kategorie `ausschuettung`.
- Kontrolle: Der Mehrheitseigner ernennt die Geschäftsführung. Ein Eigentümerwechsel über 50 % wird im Audit-Log festgehalten.

## 11. Datenmodell (Migrationen, nur hinzufügend)

Runner: `server/db.lua` liest `ds_firmen_schema.version` und führt die fehlenden Schritte aus `server/migrationen.lua` der Reihe nach aus. Jeder Schritt ist eine Lua-Funktion mit `MySQL`-Aufrufen. DDL committet in MariaDB sofort; deshalb ist jeder Schritt einzeln wiederholbar geschrieben (`IF NOT EXISTS`, Spalte nur anlegen, wenn sie fehlt). Vor Schritt 1 erscheint in der Konsole ein Hinweis auf das Backup.

| Nr. | Inhalt |
|---|---|
| 1 | `ds_firmen_schema`, `ds_firmen_audit` (id, firma, akteur, akteur_name, aktion, details JSON, zeit; Index firma+zeit) |
| 2 | `ds_firmen` + `name_norm` (UNIQUE), `branche`, `rechtsform`, `status`, `sitz_art`, `sitz_ref`, `profil` JSON, `geaendert`; `typ` bleibt; `standort` wird nullable (Firma ohne Sitz), UNIQUE bleibt (mehrere NULL erlaubt) |
| 3 | `ds_firmen_rollen` (id, firma, rang, name, lohn, rechte JSON, limit_tag, job, job_grad) + Übernahme aus `daten.raenge`; `ds_firmen_mitglieder` + `rolle_id`, `abteilung`, `lohn_individuell`, `status`, `seit` (alte Spalte `rang` bleibt) |
| 4 | `ds_firmen_abteilungen`, `ds_firmen_bewerbungen` |
| 5 | `ds_firmen_standorte` + `firma`, `art` (kauf/miete), `miete_bis`; Business-Center als Standort-Typ |
| 6 | `ds_firmen_buchungen` (id, firma, art, betrag, kategorie, gegen_typ, gegen_id, zweck, beleg, schluessel UNIQUE, status, akteur, zeit; Index firma+zeit, firma+kategorie) |
| 7 | `ds_firmen_kontakte` (Kunden/Lieferanten: typ person/firma, ref, name, notiz) |
| 8 | `ds_firmen_angebote` + `_positionen`; `ds_firmen_auftraege` + `_verlauf` (Status, Zuweisung, Material-Reservierung JSON) |
| 9 | `ds_rechnungen` (ds_billing) + `firma`, `positionen` JSON, `auftrag` – alles nullable |
| 10 | `ds_firmen_artikel` (firma, item, ek, vk, mindestbestand, aktiv) + Übernahme aus `daten.preise`; `ds_firmen_lagerjournal` |
| 11 | `ds_firmen_fahrzeuge` (vehicle_id, firma, zugewiesen_an) |
| 12 | `ds_firmen_vertraege` (Firma↔Firma: Liefervertrag, Rahmenpreise, Laufzeit, Status) |
| 13 | `ds_kredite` + `ds_kredit_raten` (Spieler und Firmen: schuldner_typ/-id) |
| 14 | `ds_firmen_anteile` (firma, citizenid, anteile), `ds_firmen_anteil_handel` |
| 15 | `ds_firmen_npc` (Topf/Woche, Vergaben) |
| 16 | `ds_firmen_betriebe` (job, kennung, firma, preis) |

`daten`-JSON und die alte Spalte `rang` bleiben bis nach Phase 9 als Sicherung erhalten. **Wiederherstellung:** DB-Backup einspielen und die alte `ds_firmen`-Version auschecken. Da nur hinzugefügt wird, läuft der alte Code auch auf dem neuen Schema.

## 12. Sicherheit

- Default-Deny-Rechtetabelle je API-Aktion. Firma-ID und Mitgliedschaft prüft jeder Aufruf neu, ohne Cache aus dem Client.
- Alle Beträge, Preise und Summen berechnet der Server; vom Client kommen nur IDs und Mengen (geklemmt).
- Idempotenz: `schluessel` bei allen Geld-, Lager- und Statusaktionen. Statuswechsel per `UPDATE … WHERE status = <erwartet>` (betroffene Zeilen = 1).
- Lager: Entnahme nur über `ox_inventory:RemoveItem` mit Rückgabeprüfung, danach Journal. Der Bestand bleibt bei ox_inventory, es entstehen keine Schattenbestände.
- Rate-Limits pro Spieler und Aktion, Audit für alle schreibenden Aktionen, für Team-Eingriffe zusätzlich `ds_logs`.
- Positionsbindung: Büro-PC-Aktionen nur in der Nähe eines gültigen Büro-PCs der Firma (bzw. Business-Center).

## 13. Performance

- Firmen, Rollen und Mitglieder liegen im Speicher (wie heute) und werden bei Änderung gezielt aktualisiert.
- Für die Mitgliedschaft gibt es einen Index `citizenid → {firmen}` statt einer Schleife über alle Firmen.
- Journale und Listen werden nur seitenweise und indiziert gelesen. Dashboard-Kennzahlen werden pro Firma 60 s gecacht.
- Hintergrundprozesse: ein Takt pro Minute für Lohn, Pacht, Kreditraten, NPC-Topf und abgelaufene Mieten (statt mehrerer Threads).

## 14. Tests

- **Automatisch (lupa, ohne Spiel):** Namensnormalisierung/Sperrliste, Statusmaschine (alle erlaubten und verbotenen Übergänge), Rechteprüfung (Rang, Rechtevergabe), `Finanzen.buchen` mit Bank-Attrappe (doppelter Schlüssel, leeres Konto, Firma↔Firma mit fehlschlagender Gutschrift), Kreditraten-Rechnung, Anteilsübertrag. Diese Tests liegen in `ds_firmen/tests/` und laufen mit `python3 tests/run.py`.
- **Manuell (Testcheckliste, Abschnitt N):** Gründung (mit und ohne Sitz), Einstellen, Rechte, Angebot → Auftrag → Rechnung → Zahlung, Lagerentnahme gleichzeitig, Migration mit bestehenden Firmen, Resource-Neustart, Übernahme LS Customs.

## 15. Umsetzungsreihenfolge (Phase 3 im Detail) – umgesetzt am 27.10.2026

Stand: Schritte 1–5 umgesetzt (Migrationen 1–3, Module, n:m, Gründung mit Rückerstattung, NUI Büro-PC/Tablet, Assistent, Business-Center, Sitz Immobilie). Tests: `ds_firmen/tests/run.py` (67 Prüfungen). Abweichung: Preise/Großhandel öffnen vorerst noch die Kontextmenüs (Ablösung in Phase 4/5 mit Artikelstamm).

1. `framework.lua`, `db.lua` + Migrationen 1–3, `audit.lua`, `rechte.lua` (neuer Katalog, Abbildung der alten Rechte)
2. Aufteilen von `server/main.lua` in `kern`/`personal`/`lager`/`standorte`/`produktion`/`einkauf` **ohne Verhaltensänderung**, danach Vergleichstest der bisherigen Funktionen
3. n:m-Mitgliedschaft + Firmenwechsler, Namensprüfung, Gründung mit Rückrollen
4. NUI-Grundgerüst (Büro-PC + Tablet-Modul im Dienst-Tablet), Bereiche Dashboard/Personal/Rollen/Profil
5. Gründungsassistent, Business-Center, Sitz „Immobilie“

Erst danach folgt Phase 4 (Finanzen/Aufträge).

## 16. Phase 4 – umgesetzt am 27.10.2026

Migrationen 4–7: `ds_firmen_buchungen` (Journal, `schluessel` UNIQUE), `ds_firmen_rollen.limit_tag`, `ds_firmen_kontakte`, `ds_firmen_angebote`, `ds_firmen_auftraege` + `_verlauf`. ds_billing ergänzt `firma`, `auftrag`, `positionen` in `ds_rechnungen` (nur hinzufügend). Neue Server-Module: `buchhaltung.lua`, `kunden.lua`, `auftraege.lua`; Statusmaschine in `shared/status.lua`; Oberfläche in `html/kontor.js`.

Umgesetzt wie in §5/§8, mit diesen **Abweichungen** (bewusst, für später vorgemerkt):
- **Kein Freigabe-Workflow** über dem Tageslimit (`finanzen.freigeben`): Zahlungen über dem Limit werden abgelehnt. Inhaber ist unbegrenzt.
- **Angebote haben eine eigene Statusmaschine** (Entwurf → Gesendet → Angenommen/Abgelehnt/Abgelaufen); der Auftrag startet bei „Offen“. Die Annahme trägt das Personal ein (kein Zustimmungsdialog/Handy-Annahme durch den Kunden). Keine Rabatt-Spalte in den Positionen.
- **Keine Materialbindung** beim Abschluss eines Auftrags (kommt mit Lager/Artikelstamm in Phase 5).
- **Rückbuchung** setzt die ursprüngliche Buchung auf `rueckgebucht` (statt eines separaten Storno-Eintrags); Saldo-Rechnung zählt nur `ok`.
- **Umsatzsteuer:** wie bisher 10 % vom Bruttobetrag (`Config.Umsatzsteuer`), steht in der Spalte `steuer` der Einnahme; keine Vorsteuer bei Eingangsrechnungen.
- **`/firmenabgleich`** prüft alle aktiven Firmen auf einmal (ohne ID-Parameter).
- **Zahlung durch Personen:** ds_billing ruft `exports.ds_firmen:RechnungBezahlt(bill, zahler)`; nur wenn das `false` liefert (z. B. ds_firmen gestoppt), schreibt ds_billing wie bisher selbst aufs Konto `firma_<id>` gut (fehlt dann im Journal → Abgleich zeigt es).
- **Direktzugriff in der Bank-App** (Recht „Firmenkonto“) bleibt erhalten; solche Bewegungen erscheinen nur als Abgleich-Differenz.

Tests: `ds_firmen/tests/run.py` – 155 Prüfungen (Statusmaschine, Positionen, Rechte-Ergänzung, Journal-Idempotenz, leeres Konto, Firma↔Firma mit fehlschlagender Gutschrift, Ein-/Auszahlung, Tageslimit, Überweisung, Auftrag → Rechnung → Zahlung, Storno, Eingangsrechnung, Abgleich). Nicht automatisch getestet: Angebote (SQL-lastig, nur Playwright-Klicktest der Oberfläche), echte oxmysql-/Renewed-Banking-Antworten, Migrationen gegen eine echte MariaDB.

## 17. Phase 5 – umgesetzt am 27.10.2026

Entscheidungen (27.10.2026): Fuhrpark über Autohaus „Auf Firma kaufen“ und Einbringen; Lieferung zwischen Firmen durch Freigabe des Lieferanten (physische Fahrten erst mit Logistik in Phase 6); Filialen jetzt.

Migrationen 8–11: `ds_firmen_standorte.besitzer` (Hauptsitz bleibt zusätzlich in `ds_firmen.standort`), `ds_firmen_artikel` (Übernahme aus `daten.preise`) und `ds_firmen_lagerjournal`, neue Rechte für bestehende Rollen (`Config.RechteErgaenzung[9]`), `ds_firmen_bestellungen`, `ds_firmen_fahrzeuge`. Neue Module: `server/betrieb.lua` (Lager/Inventur/Standorte/Einkauf-API), `server/fuhrpark.lua`; `server/lager.lua` und `server/einkauf.lua` neu geschrieben; Oberfläche `html/betrieb.js`. ds_vehicleshop: `ds_vehicleshop:server:buyFirma` + Menüpunkt.

Umsetzung und **Abweichungen** vom Plan:
- **Stash-IDs:** Hauptsitz behält `firma_<id>_lager/_regal` (keine Umbenennung bestehender Lager), Filialen `firma_<id>_lager_<standort>`. Shop/Garage: `firma_<id>` bzw. `firma_<id>_<standort>`.
- **Lagerjournal** ist ein Begleitbuch: Spielerbewegungen kommen aus dem ox_inventory-Hook `swapItems` und werden erst im Nachher-Ereignis (nur bei Erfolg) gebucht. Server-seitige Änderungen anderer Resources (Admin-Befehle, Verderb) erscheinen erst als Inventur-Differenz.
- **Selbstbedienung:** Scheitert ein Kauf nach unserem Hook (z. B. anderer Hook lehnt ab), legt ds_firmen die Ware zurück ins Regal (vorher ging sie verloren). Nur Käufe, bei denen tatsächlich entnommen wurde, werden zurückgelegt.
- **Keine Reservierung** von Material für Aufträge und **kein Lieferschein mit Fahrt** (Phase 6). Bestellungen liefern nur aus dem Lager (nicht aus dem Regal).
- **Filialen:** alle Flächen teilen Preise und Pacht-Fälligkeit; Limit `limits.standorte` (Standard 3). Kauf/Rückgabe laufen über das Journal (Kategorie „Gewerbeflächen“, nicht in der GuV) und das Tageslimit.
- **Fuhrpark:** Halter in Qbox (`player_vehicles.citizenid`) ist der Inhaber; die Firmenzuordnung steht in `ds_firmen_fahrzeuge`. Schlüssel nur temporär (bis Relog). `qbx_garages:server:vehicleSpawned` liefert keinen Spieler – deshalb bekommen alle berechtigten Mitglieder im Umkreis von 12 m den Schlüssel. Kosten (Versicherung/Steuer über ds_zulassung) zahlt weiterhin der Halter privat.

Tests: `ds_firmen/tests/run.py` – 237 Prüfungen, davon 65 neu (Filialen, Lager-IDs, Großhandel an Filiale mit Idempotenz und Platzmangel, Artikel/Mindestbestand, Entnahmerecht, Journal bei Tausch, Inventur mit Differenz, Rückgabe, Bestellung → Lieferung → Rechnung → Zahlung, Fuhrpark mit Zuweisung/Schlüssel/Tageslimit, Auflösung). Nicht automatisch getestet: echtes ox_inventory-Hook-Verhalten, qbx_garages-Ausparken, Autohaus-Menü (nur Lint).

## 18. Phase 6a – umgesetzt am 27.10.2026

Entscheidungen (27.10.2026): Phase 6 geteilt – 6a Restaurant + Logistik jetzt, 6b Werkstatt-Übernahme danach; Restaurant mit Kellner + Tisch; Logistik mit physischen Frachtkisten.

Migration 12: `ds_firmen_artikel.karte/kategorie` (Speisekarte im Artikelstamm), `ds_firmen_bons`, `ds_firmen_fracht`, neue Rechte (`gastro.bedienen`, `gastro.kueche`, `logistik.disponieren`, `logistik.fahren`) für bestehende Rollen nach `Config.RechteErgaenzung[12]`. Branchen tragen jetzt `module` (`gastro`: Imbiss, Café, Bar; `logistik`: Kurierdienst, neue Branche Spedition); der Core prüft nur `F.hatModul`. Neue Module: `server/gastro.lua`, `server/logistik.lua`, Oberfläche `html/gastro.js`. Item `frachtkiste` (ox_inventory, Server-Export `ds_firmen.frachtkiste`).

Umsetzung und **Abweichungen** vom Plan (§7/§8):
- Branchen bleiben in `config/branchen.lua` (keine Datei je Branche, keine Branchen-Hooks) – die zwei Module reichen dafür noch nicht als Muster für Hooks.
- **Keine Tischpunkte in der Welt:** Tischnummer frei (1–40). Gäste müssen beim Servieren/Abrechnen in 5 m Nähe sein.
- **Gerichte aus dem Inventar des Kochs** (Koch-Minispiel bleibt am Arbeitsplatz), fehlende aus Lager/Regal; Qualitätssterne bleiben erhalten, weil die Items direkt weitergegeben werden. Keine Material-Reservierung beim Aufnehmen.
- **Trinkgeld** geht direkt an den Kellner (privat), nicht übers Firmenkonto; nur bei Sofortzahlung.
- **Fracht:** Kiste ist ein Item mit Metadaten (Auftrags-ID, Gewicht). Keine Versicherung/Haftung: Aufgebrochene Lieferungen sind verloren, Ausgleich per RP/Rechnung. Frachtpreis zahlt der Lieferant per Rechnung bei Zustellung. „Direkt liefern“ (Phase 5) bleibt als Alternative.
- **Nicht gebaut:** NPC-Aufträge (Catering/Fracht) und Lieferfristen – Phase 7+.

Tests: `ds_firmen/tests/run.py` – 289 Prüfungen, davon 44 neu (Speisekarte, Bon-Ablauf mit Rechten, Gerichte vom Koch/aus dem Lager, Storno mit Rückbuchung, Abrechnen mit Trinkgeld/Ablehnung/Rechnung, Fracht annehmen–abholen–zustellen mit Ortsprüfung und zwei Rechnungen, Aufbrechen). Ein dabei gefundener Fehler (nil-Lücke in einer SQL-Parameterliste beim Abrechnen) ist behoben. Nicht automatisch getestet: echtes ox_inventory-Verhalten der Kiste (Gewicht, Benutzen), Push an den Küchenmonitor im Spiel.

## 19. Phase 6b – umgesetzt am 27.10.2026

Umsetzung von §9 (Betreiber-Adapter) für LS Customs Burton und Sandy Shores.

Migration 13: `ds_firmen_rollen.job_grad` (Rang im Betrieb je Rolle, leer = automatisch), `ds_firmen_betriebe` (Betrieb → Firma, Kaufpreis), `ds_firmen_betriebsdienst` (Merkzettel: Job auf Zeit und vorheriger Primärjob), neue Rechte `werkstatt.arbeiten` und `betriebe.verwalten` (`Config.RechteErgaenzung[13]`). Neue Branche „Kfz-Werkstatt“ (Modul `werkstatt`, Rollen-Vorlage `werkstatt`), Betriebe in `config/betriebe.lua`, Modul `server/betriebe.lua`, Tab „Betriebe“ im Büro-PC.

**Ablauf**
- **Übernahme/Rückgabe** im Büro-PC (Recht `betriebe.verwalten`, Tageslimit, Kategorie „Betriebe“). Rückgabe zu `Config.RueckkaufStadt`; Auflösung gibt Betriebe ohne Erstattung zurück. Die Wochenpacht läuft mit der Pacht der Gewerbeflächen. Lagerbestand, Werkzeug und Spinde gehören zum Betrieb.
- **Dienst:** An der Stempeluhr bekommt ein Firmenmitglied mit `werkstatt.arbeiten` den Qbox-Job `mechanic` als Primärjob (Grad aus der Rolle, höchstens 3 = Meister/in, nie der Chef-Grad 4 mit Zugriff aufs Staatskonto). Beim Dienstende kommt der vorherige Primärjob zurück. Ein Watchdog (20 s) beendet den Dienst bei Rechteentzug, Kündigung, Rückgabe, `/duty` aus oder Jobwechsel von außen und gleicht den Rang an. Absturz, Logout und Neustart setzen den Job über `ds_firmen_betriebsdienst` zurück (beim Login bzw. Start).
- **Adapter in ds_mechaniker:** `Betreiber.*` fragt `exports.ds_firmen:BetriebsDienst/BetriebsBetreiber`. Konto-Schlüssel ist das Konto (`mechanic` oder `firma_<id>`) – in der bestehenden Spalte `job` von `ds_werkstatt_bestellungen/_auftraege`, ohne Migration. Lager per ox_inventory-Hook `openInventory` auf den Arbeitgeber beschränkt; Werkstatt-Halle (100 %-Reparatur, HU), Fahrzeuge, Werkzeugausgabe nur in eigenen Werkstätten. Großhandel, Teilebestellung, Tuningteile (qbx_customs) und Wrack-Prämie über `BetriebBuchen` ins Journal; Rechnungen (Tablet und /rechnung) mit `firma` → Zahlung über `RechnungBezahlt` mit Umsatzsteuer, keine Provision.
- **Lohn:** zahlt die Firma (Rolle). `qbx_core/config/server.lua` (`sendPaycheck`) zahlt im Betriebsdienst kein Staatsgehalt; ds_karriere zählt dort keine Dienstzeit/Aufgaben.

**Abweichungen vom Plan (§9)**
- `qbx:max_jobs_per_player` = **2** statt 3 (eigener Job + Job auf Zeit genügt; jeder weitere Platz erlaubt auch Mehrfachanstellung über das Boss-Menü).
- Kein Rollen-Flag `job`: Das Recht `werkstatt.arbeiten` entscheidet, der Grad steht optional in der Rolle.
- Wer bei der Stadt als Mechaniker angestellt ist, kann nicht zusätzlich für eine Firma stempeln (zwei Arbeitgeber im selben Beruf).
- Pannenhilfe-Rufe (`/pannenhilfe`, Dienste-App) gehen weiter an alle Mechaniker im Dienst (Stadt und Firmen) – wer zuerst annimmt.
- Unterwegs bestellte Lieferungen landen im Lager der Zielwerkstatt, auch wenn sie inzwischen den Betreiber gewechselt hat.

Tests: `ds_firmen/tests/run.py` – 334 Prüfungen, davon 37 neu (Branche/Modul, Kauf ohne Doppelbuchung, Pacht, Dienst mit Job auf Zeit und Rückkehr zum alten Job, Exporte für Konto und Buchungen, Rang aus der Rolle mit Obergrenze, Rechteentzug, `/duty`, Büro-PC, `max_jobs` zu klein, Staatsmechaniker, Fremde, Absturz offline, Login mit Merkzettel, Rückgabe, Auflösung). Playwright: Tab „Betriebe“ und Rang in der Rolle. Nicht automatisch getestet: ds_mechaniker-Adapter (nur Lint), ox_inventory-Hook, qbx_customs, Qbox-Jobwechsel und Paycheck im echten Spiel.

## 20. Phase 7 – umgesetzt am 27.10.2026

Entscheidungen (27.10.2026): NPC-Aufträge, Ruf, Kredite und Anteile in einem Schritt; NPC-Aufträge bringen **neues Geld mit Obergrenze** (statt aus der Staatskasse).

Migration 14: `ds_firmen.ruf`, `ds_firmen_npc` (Angebote/Aufträge mit Schritten als JSON), `ds_firmen_npc_topf` (Wochensumme), `ds_kredite` (Firmen und Personen), `ds_firmen_anteile`, `ds_firmen_anteil_handel`, neue Rechte `npc.annehmen` und `finanzen.kredit` (`Config.RechteErgaenzung[14]`). Neue Module `server/npc.lua`, `server/kredite.lua`, `server/anteile.lua`, `client/npc.lua`, Oberfläche `html/wachstum.js`, Konfiguration `config/wachstum.lua`. ds_bank: Reiter „Kredit“ am Schalter.

**Kundenaufträge (§8 NPC-Nachfrage):** Alle 12 Minuten bekommt jede Firma mit Personal im Dienst bis zu 2–4 Anfragen (mehr mit gutem Ruf). Arten je Modul/Branche: Catering (Speisekarte), Warenlieferung (Artikel mit Preis), Fracht (Kiste von A nach B), Pannenhilfe (Werkstatt: Werkzeug + Teil), Dienstleistung (Arbeit vor Ort mit Mindestdauer). Ablauf in Schritten an 17 Treffpunkten; der Server prüft Ort, Dienst, Waren und Dauer. Bezahlt wird nach dem letzten Schritt (Journal `npc`, mit Umsatzsteuer), nach der Frist 60 %, nach doppelter Frist gescheitert. Obergrenzen: Wochentopf, je Firma und Tag Anzahl und Betrag.

**Ruf:** 0–100 (Start 50, Anzeige in Sternen). Pünktlich +2, abgebrochen −3, gescheitert −5, Kiste aufgebrochen −8. Wirkt auf Zahl (ab 60/85 je +1) und Preis der Angebote (Faktor 0,85–1,2).

**Kredite (§10):** Staatskasse als Kreditgeber. Rahmen Firma: 3 × durchschnittliche Wocheneinnahmen der letzten 4 Wochen (GuV-Kategorien, netto), Firma mindestens 3 Tage alt; Person: 5.000 + 2 × Bankguthaben, nur mit Job oder Firma, nur am Bankschalter. Ein Kredit gleichzeitig, kein neuer nach einem Ausfall. Zins 1,5 % je Woche Laufzeit (einfach), 2–12 Wochen. Über $50.000 entscheidet das Team (`/kredite`). Wöchentliche Rate (Firmen: Tilgung `kredit` und Zins `zinsen` getrennt im Journal); bei Ausfall Mahnstufe + 2 % Verzugszins, ab Stufe 3 Pfändung (Firmenkonto bzw. Bankkonto, auch offline), Firmen ab Stufe 5 Insolvenz (Auflösung, Rest abgeschrieben). Sondertilgung jederzeit.

**Anteile (§10):** Umwandlung durch den Inhaber ($2.500, nicht umkehrbar) → 100 Anteile. Verkauf an eine Person neben dir (Zustimmung, Bank → Bank, Umschreibung, Handelsbuch); auch ohne Mitgliedschaft über `/anteile`. Wer mehr als 50 hält, wird Inhaber; der bisherige bleibt mit der höchsten Rolle. Ausschüttung durch den Inhaber (anteilig, auf $100 abgerundet, auch offline). Auflösung mit Restguthaben verteilt es nach Anteilen. Verkauf der ganzen Firma ist bei Anteilsgesellschaften gesperrt.

**Abweichungen vom Plan**
- Kredite: keine Bonitätsprüfung aus der Verzugshistorie über den einen Ausfall hinaus, keine Lohnpfändung beim Gehalt (die Pfändung greift aufs Bankkonto).
- Anteile: kein Marktplatz (nur Angebot von Person zu Person), keine Abstimmungen – die Mehrheit entscheidet über den Inhaber.
- NPC-Treffpunkte sind feste Orte aus der Konfiguration (ingame prüfen), keine NPC-Figuren an den Zielen.

Tests: `ds_firmen/tests/run.py` – 393 Prüfungen, davon 55 neu (Fracht mit Kiste Schritt für Schritt, Ort/Dienst/Zuteilung, Bezahlung mit Steuer, Ruf, Verspätung, Abbruch, Ablauf, Tageslimit, Wochentopf, Arbeit mit Mindestdauer, Catering-Waren; Kreditrahmen, Auszahlung aus der Staatskasse, Rate mit Zins-Aufteilung, Mahnung, Inkasso, Insolvenz, Privatkredit am Schalter mit Team-Freigabe und Sondertilgung; Umwandlung, Verkauf, Depot, Mehrheitswechsel, Ausschüttung, Auflösung). Playwright: Reiter Kundenaufträge, Kredite, Anteile, Übersicht mit Ruf, Bankschalter „Kredit“. Nicht automatisch getestet: Markierungen/Fortschrittsbalken im Spiel, Kistengewicht, echte Renewed-Banking-Antworten, Qbox-Geld offline.

## 21. Phase 8 – umgesetzt am 27.10.2026

Entscheidungen (27.10.2026): Lieferverträge, Produktion als Lieferkette, neue Branchen und Bewertungen durch Spieler in einem Schritt.

Migration 15: `ds_firmen_vertraege`, `ds_firmen_bestellungen.vertrag`, `ds_firmen_bewertungen`, `ds_firmen_bewertung_anlass`, Recht `vertraege.verwalten` (`Config.RechteErgaenzung[15]`). Neue Module `server/vertraege.lua`, `server/kette.lua`, `server/bewertungen.lua`, Oberfläche `html/kette.js` (Reiter Verträge, Lieferkette, Bewertungen), `/bewerten`. Neue Items `getreide`, `saatgut`, `tierfutter` mit Icons.

**Neue Branchen (Anfang der Lieferkette):** „Landwirtschaft / Hof“ (Typ `farm`: aus Saatgut Getreide, Hopfen, Trauben, Kartoffeln, Tomaten, Salat, Zwiebeln; aus Tierfutter Milch und Eier) und „Mühle / Mälzerei“ (Typ `muehle`: Getreide → Mehl bzw. Malz). Beide bekommen auch Kundenaufträge (Warenlieferung). Kette: Hof → Mühle → Bäckerei/Brauerei; Hof → Weingut, Gastronomie.

**Lieferkette (Übersicht):** je Rezept Bestand und mögliche Durchgänge; je Zutat Großhandelspreis, günstigste Firmenangebote und Firmen, die sie herstellen; umgekehrt mögliche Abnehmer der eigenen Waren (Firmen, deren Rezepte sie brauchen). Nur Anzeige – bestellt wird über Einkauf oder einen Vertrag.

**Lieferverträge:** Käufer bietet an (Ware, Menge, Stückpreis, alle 1–7 Tage, 1–8 Wochen, Strafe 0–50 %), Lieferant nimmt an. Zu jedem Termin entsteht eine angenommene Bestellung (Notiz „Liefervertrag #…“), geliefert wird wie bisher direkt oder per Spedition, bezahlt per Rechnung. Ist die Bestellung nach 24 Stunden (höchstens bis zum nächsten Termin) noch offen: Status „ausgefallen“, Vertragsstrafe Lieferant → Käufer (Journal `vertragsstrafe`), Ruf des Lieferanten −3. Kündigung beendet ohne neue Bestellungen; nach der Laufzeit „beendet“.

**Bewertungen:** Anlass nach Kasse, Selbstbedienung, Restaurant (Kasse) und bezahlter Rechnung, 3 Tage gültig; eine Bewertung je Person und Firma pro Woche; Mitglieder bewerten die eigene Firma nicht. 1–5 Sterne + Kommentar, Ruf (Sterne − 3). Export `Bewertungen(firmaId)` für Handy/Website.

**Abweichungen / offen:** Die Lieferkette zeigt nur Rezepte der eigenen Branche (keine firmenübergreifende Planung); Verträge haben einen festen Preis (keine Indexierung); Bewertungen sind öffentlich mit Charaktername, eine Moderation gibt es noch nicht (Team kann Einträge in `ds_firmen_bewertungen` löschen). Hof- und Mühlen-Standorte müssen mit `/firmenadmin` angelegt werden.

Tests: `ds_firmen/tests/run.py` – 424 Prüfungen, davon 31 neu (Rezepte und Großhandel der neuen Branchen, Lieferkette mit Quellen/Abnehmern/Durchgängen, Vertrag anbieten–annehmen–liefern, Ausfall mit Strafe und Ruf, Kündigung, Laufzeitende, Bewertung mit Anlass, Wochensperre, eigene Firma, Schnitt/Verteilung, Export). Playwright: Reiter Lieferkette, Verträge (mit Formular), Bewertungen.

## 22. Phase 9 – Stabilisierung, Last- und Sicherheitstests (27.10.2026)

Keine Migration. Neue Module `server/takt.lua`, `server/wartung.lua`, Lasttest `tests/last.py`.

**Hintergrundtakte (`Takt.neu`, `Takt.jeweils`):** Lohn, Pacht, Kreditraten, Lieferverträge, Kundenaufträge (Angebote/Ablauf), Betriebsdienst und Wartung laufen geschützt. Bisher beendete ein einziger Lua-Fehler (z. B. eine kaputte Firma) die Schleife bis zum nächsten Neustart – jetzt wird der Fehler gezählt, geloggt und nur das betroffene Element übersprungen. Laufzeit, Anzahl Läufe und letzter Fehler je Takt zeigt `/firmenstatus`.

**Wartung (alle 6 Stunden und beim Start, `Config.Wartung`):** Bei jeder Auflösung (Verkauf an die Stadt, Insolvenz, Team) werden offene Kundenaufträge abgebrochen (Kiste weg), Lieferverträge ohne Strafe beendet und offene/angenommene Bestellungen storniert (unterwegs befindliche Ware „versand“ regelt weiter die Spedition). Die Wartung räumt Altfälle aufgelöster Firmen nach und löscht erledigte Kundenaufträge nach 30 Tagen, abgelaufene Bewertungsanlässe und Wochen-Töpfe älter als 8 Wochen. Audit und Journal bleiben vollständig.

**`/firmenstatus` (Team, auch Serverkonsole):** Schema-Version, geladene Firmen, Personen im Dienst, je Takt Läufe/Dauer/Fehler/„überfällig“, aufgelöste Firmen mit offenen Vorgängen, Ergebnis der letzten Wartung.

**Sicherheitsaudit – behoben:**

| # | Befund | Lösung |
|---|---|---|
| 1 | Verkauf an die Stadt mehrfach gleichzeitig → Rückkaufpreis mehrfach | `F.exklusiv('firma:ID')`, `f.aufloesend` (Auflösung nur einmal, API sperrt die Firma), `schwer` |
| 2 | Anteile doppelt verkaufen (Cache erst nach dem DB-Await) → Ausschüttung aus dem Nichts | Handel je Firma exklusiv, Cache vor der DB, Verteilung teilt durch max(100, gehaltene Anteile) |
| 3a | Firmenkredit aufnehmen, Firma auflösen → Kreditgeld beim Inhaber | Verkauf an die Stadt nur ohne offenen Kredit; jede Auflösung löst Kredite zuerst aus dem Firmenkonto ab, Rest „abgeschrieben“ |
| 3b | Neue Firma nach Ausfall bekommt wieder Kredit | Ausfall gilt für die Person und alle ihre (früheren) Firmen |
| 3c | Kreditrahmen durch Kreisüberweisungen eigener Firmen aufblähen | Rahmen nur aus Verkauf, Rechnungen, Kundenaufträgen – ohne Geld vom Inhaber und seinen Firmen |
| 3d | Privatkredit: Geld abheben entzieht der Pfändung | Pfändung nimmt auch Bargeld |
| 3e | Mehrere Anträge gleichzeitig | Antrag je Schuldner exklusiv |
| 4 | Selbstbedienung bucht Umsatz, auch wenn ein späterer Hook den Kauf ablehnt | Einnahme erst im Nachher-Ereignis bei Erfolg |
| 5 | Betrieb zurückgeben doppelt → Rückkauf doppelt | Betreiber vor dem ersten Await freigeben |
| 6 | Kundenauftrag-Wert aus frei gesetzten Firmenpreisen → Wochentopf leeren | Stückpreis höchstens Großhandel × 3 (sonst 40 $, Gerichte 80 $) |
| 7 | Kellner „serviert“ Bon ohne Gast an sich selbst → Ware ohne Recht | ohne erfassten Gast nur mit Recht `lager.entnehmen`, Audit-Eintrag |
| 8 | Mehrere Bewertungen aus einem Anlass | Anlass wird atomar zuerst verbraucht |
| 9 | Firma gleichzeitig an zwei Käufer | wie 1 (`firma:ID` exklusiv) |
| 10 | Callbacks ohne Ratenlimit | `F.drossel` für Preis, Großhandel, Katalog, Bewerten, Kundenaufträge, Depot, Anteilsverkauf, Bankschalter |
| 11 | Firmenrechnung > 10 Mio. ohne Journal/Umsatzsteuer | ds_billing lehnt Firmenrechnungen über 10 Mio. ab |

Geprüft und in Ordnung (Audit): API-Dispatcher (Mitgliedschaft, Rechte, Büro-Modus), Rollen nur unter dem eigenen Rang, Zahlenprüfung (NaN/inf/Brüche), Zahlungen mit Sperre und Idempotenz-Schlüssel, bedingte Statuswechsel bei Bestellungen/Fracht/Bons/Verträgen, Inventar-Hooks, keine SQL-Injektion, Team-Callbacks prüfen `FW.istAdmin`.

**Lasttest (`python3 tests/last.py 300`, Attrappen-DB):** 300 Firmen mit je einer Person im Dienst, 100 Lieferverträgen, 150 fälligen Krediten. DB-Aufrufe je Lauf: Lohn 0, Pacht 3/Firma (nur wenn fällig, wöchentlich), Kundenaufträge-Angebote 3,7/Firma im Dienst (alle 12 Min.), Kreditraten 2,5/Kredit (wöchentlich), Verträge 16, Wartung 4, Lieferkette/Lieferanten 0 (alles aus dem Speicher). Lua-Zeit je Takt < 25 ms mit linear suchenden Attrappen (echte Last geringer). Die Awaits blockieren den Server-Thread nicht. Kein N+1 in Oberflächen-Pfaden.

**Abweichungen / offen:** Wer eine Firma auflösen lässt, während ein Kredit nur teilweise gedeckt ist, bekommt einen Ausfallvermerk – auch bei einer Auflösung durch das Team. Bleibt eine Auflösung durch einen Fehler hängen, bleibt `f.aufloesend` bis zum Neustart gesetzt (Firma gesperrt statt doppelter Auszahlung). Geld, das vor der Auflösung per Auszahlung ans Privatkonto ging, bleibt dort (wie bei einer echten GmbH ein Fall fürs Rollenspiel/Team). Mehrere Charaktere derselben Person („Alts“) erkennt der Kreditrahmen nicht.

Tests: `ds_firmen/tests/run.py` – 461 Prüfungen, davon 33 neu in `test_server_wartung.lua` (Takt-Fehlerschutz, Lohn trotz Fehler, Verkauf mit Kredit gesperrt, Kreditablösung bei Auflösung, offene Vorgänge, Wartung, `/firmenstatus`, Sperre, Drossel, Preisdeckel, Ausschüttung, Bewertung).

## 23. Phase 10 – Inbetriebnahme (27.10.2026)

Entscheidungen (27.10.2026): Phase 10 = Inbetriebnahme (Startstandorte, Kalibrierung, Werkzeuge für den Ingame-Test); Kalibrierung „Ausgleich + mehr Topf“.

Migration 16: `ds_firmen_standorte.status` (`bereit`/`entwurf`, bestehende Flächen bleiben `bereit`), `vorlage` (eindeutig), `notiz`. Neue Dateien `config/vorlagen.lua`, `server/inbetriebnahme.lua`, `tests/wirtschaft.py`.

**Standorte als Entwurf:** Neu angelegte Flächen und importierte Vorlagen sind Entwürfe – im Gewerbeamt unsichtbar, Gründung/Filialkauf abgelehnt (`Standorte.kaufbar`). `/firmenadmin` zeigt Entwürfe oben mit Prüfung; „Freigeben“ klappt nur, wenn alle Pflichtpunkte gesetzt sind (Theke, Lager, Büro; Arbeitsplatz bei Produktion/Gastro; Parkplatz + Ausparkplatz bei Dienstleistern) und höchstens 80 m auseinanderliegen. Hinweise (keine Sperre): alle Punkte an derselben Stelle, > 300 m von der Vorlage. Freie Flächen lassen sich zurück auf Entwurf stellen; NPC-Läden bleiben freigegeben.

**Vorlagen (31):** Gastro-Interiors aus `[fmfranco]` (Lucky Plucker, Al Dente's, Bean Machine, Beach Club, Malibu Club, Taco Farmer, Moore Club), Vanilla-Orte (Burger Shot Del Perro, Yellow Jack, Tequi-la-la, Bahama Mamas, Marlowe-Weingut), Lieferkette (2 Höfe, Mühle, Brauerei, Bäckerei), zwei Dienstleister-Büros; Erweiterung um Vanilla-Orte (Digital Den Mirror Park und Little Seoul, LifeInvader-Gebäude, Up-n-Atom Vinewood, Hen House, Lagerhallen Cypress Flats und La Mesa, Büros Pillbox Hill und Downtown, Bäckerei und Laden Paleto Bay, Café Sandy Shores – alle Anker `grob`). Bewusst nicht: Weazel News, Downtown Cab Co., Maze Bank Arena, GoPostal (andere Systeme). `[forge]` wird nicht gestartet – dafür gibt es keine Vorlagen mehr; schon importierte Entwürfe daraus entfernt `/firmenadmin` → „Veraltete Entwürfe entfernen“ (nur unverkaufte Entwürfe). **Koordinaten:** Nur Vanilla-Orte haben einen Anker (`genau = 'mittel'` ± 30 m bzw. `'grob'` = Gegend). Für MLOs gibt es keine Koordinate – die Escrow-Dateien werden nicht gelesen; die Lage steht beim Hersteller. Anker sind nur zum Hinfahren („Zur Vorlage teleportieren“), nie fertige Punkte.

**Werkzeuge:** `/firmentakt <Name>` führt einen Hintergrundtakt sofort aus (Lohn, Pacht, Kreditraten, Lieferverträge, Kundenaufträge, Wartung, Betriebsdienst) – für Testschritte, die sonst Stunden/Tage dauern; ein laufender Takt wird nicht doppelt gestartet. `/firmenstatus` zeigt freigegebene Standorte, Entwürfe, nicht importierte Vorlagen und Mängel (freigegebene Flächen mit fehlenden Pflichtpunkten).

**Wirtschafts-Simulation (`python3 tests/wirtschaft.py`):** Woche einer Firma je Branche aus den echten Config-Werten (Großhandel, Rezepte, Richtpreise der NPC-Läden und des Handyladens, Löhne, Pacht, Kundenaufträge mit Tagesgrenzen). Annahmen per Parameter (`--stunden`, `--kunden`, `--mitarbeiter`, `--auftrag-min`), Config-Änderungen zum Ausprobieren mit `--setze "Lua"`.

Befund vorher (10 h/Woche, 1 bezahlte Kraft): Spielerkunden bringen bei realistischen Ladenpreisen ~1 $ Deckungsbeitrag je Artikel; Waren- und Gastrofirmen −100 bis +50 $/h (Kaufpreis nach 200+ Wochen oder nie drin), Dienstleister +700 bis +1.800 $/h (kein Wareneinsatz); Mitarbeiterlohn 540 $/h gegenüber 2.000–3.000 $/h im Einstiegsjob.

Kalibrierung:

| Wert | vorher | jetzt |
|---|---|---|
| Kundenauftrag „Warenlieferung“ Grundbetrag | 200 $ | 550 $ |
| Kundenauftrag „Catering“ Grundbetrag | 150 $ | 500 $ |
| Dienstleistungen (Reinigung, Sicherheit, Event …) | 500–900 $ | 380–680 $ (× 0,75) |
| Aufträge je Firma und Tag | 6 (8.000 $) | 8 (8.000 $) |
| Wochentopf neues Geld (alle Firmen) | 150.000 $ | 300.000 $ |
| Rollenvorlagen Lohn je 10 Min. (Standard, Dienstleister) | 60–150 $ | 120–300 $ (Mitarbeiter/in 180 $ = 1.080 $/h) |

Ergebnis (gleiche Annahmen): alle Branchen +280 bis +1.560 $/h Gewinn für Inhaber/in bei bezahlter Kraft, Kaufpreis nach knapp 3 bis 15 Wochen drin; ohne Angestellte (Inhaber/in allein) 1.400–2.600 $/h – auf dem Niveau eines Einstiegsjobs. Werkstatt-Rollen unverändert (Einnahmen vor allem aus echten Reparaturen über ds_mechaniker, nicht simuliert).

**Abweichungen / offen:** Neue Lohnvorlagen gelten nur für neue Firmen – bestehende Rollen bleiben (Inhaber passen an). Die Simulation kennt keine Spielerdichte; der Wochentopf (300.000 $) reicht für etwa 15 Firmen mit 10 Stunden je Woche – sind es mehr, gibt es für alle weniger Kundenaufträge (gewollt: Wettbewerb). Mühle mit Großhandels-Getreide verkauft Mehl unter Einstand – rentabel nur mit Getreide vom Hof (Lieferkette, gewollt). Elektronik-Kundenwert hängt stark davon ab, wie viele Handys verkauft werden.

Tests: `ds_firmen/tests/run.py` – 508 Prüfungen, davon 47 neu in `test_server_inbetrieb.lua` (Vorlagen gültig und vollständig, Import ohne Doppelte, Entwurf nicht kaufbar, Prüfung fehlender und zu weit entfernter Punkte, Parkplatz bei Dienstleistern, Freigabe, Zurückstellen, Admin-Liste, `/firmenstatus`, `/firmentakt`).

## 24. Phase 11 – Handy und Website (27.10.2026)

Entscheidung (27.10.2026): Phase 11 = Handy & Website (Firmenverzeichnis, Stellen + Bewerbung, Firmen-App fürs Personal, Website-Views).

Migration 17: `ds_firmen_stellen` (Anzeigen), `ds_firmen_bewerbungen` (mit Titel-Kopie, Name, Handynummer, Text, Status, Antwort). Neues Modul `server/stellen.lua`, Reiter „Stellen“ (`html/stellen.js`, Recht `personal.einstellen`, auch am Tablet), `Config.Stellen` in `config/wachstum.lua`.

**Stellen und Bewerbungen:** Höchstens 5 offene Anzeigen je Firma (Titel 5–60, Text 20–1.000 Zeichen, optional Rolle → Lohn je Stunde). Bewerben nur im Spiel über die Handy-App (40–1.500 Zeichen, höchstens 3 laufende je Person, keine doppelte Bewerbung, Mitglieder bewerben sich nicht; je Person exklusiv, Drossel 3 s). Eingang: Mitteilung aufs Handy an alle online mit `personal.einstellen` und Mail an den Inhaber. Entscheidungen: Gespräch → Zusage/Absage, je Übergang genau einmal (bedingtes UPDATE), Antwort per Mail mit Ort des Hauptsitzes. **Eine Zusage stellt nicht ein** – eingestellt wird wie bisher persönlich im Büro (Nähe + Zustimmung). Stelle schließen oder Firma auflösen → offene Bewerbungen bekommen automatisch eine Absage. Wartung löscht erledigte Bewerbungen nach 60 Tagen (Text enthält persönliche Angaben).

**Firmenverzeichnis:** `Stellen.verzeichnis()` – alle aktiven Firmen mit Branche, geöffnet, Ruf, Bewertungsschnitt, offenen Stellen, Profil und Ort des Hauptsitzes; zwei gruppierte Abfragen für alle Firmen (kein N+1), 60 s zwischengespeichert.

**Handy (ds_handy, App „Firmen“):** Branchenbuch, Jobs, eigene Bewerbungen, „Mein Betrieb“ (siehe `docs/HANDY.md` §10). Firmenaktionen nur über `exports.ds_firmen:HandyApi` mit fester Liste (`handy.betrieb`, `npc.liste`, `npc.annehmen`, `gastro.daten`, `bewertungen.liste`, `stellen.*`, `bewerbung.entscheiden`) – dieselbe Prüfung wie die NUI (`F.apiAufruf`: Ratenlimit, Mitgliedschaft, Recht, Büro-Modus). Neuer Export `ds_handy:Mitteilung`.

**Website:** `v_web_firmen` erweitert (Beschreibung, Öffnungszeiten, Farbe, Ruf, Bewertung, Anzahl, offene Stellen – hinten angehängt, bestehende Spalten unverändert), neu `v_web_stellen`, `v_web_bewertungen`, `v_web_branchen` (Branchen-Klartext an einer Stelle statt CASE je View; behebt fehlende Klartexte für Hof, Mühle, Spedition, Werkstatt). Nach dem Update `sudo ./scripts/setup-web-db.sh` erneut ausführen (Views + Rechte). Geprüft gegen MariaDB 10.11: fremde Rollen und aufgelöste Firmen erscheinen nicht, der Web-Nutzer liest nur die Views.

**Abweichungen / offen:** Bewerben über die Website gibt es bewusst nicht (Bewerbung gehört zum Charakter). Die Arbeit-App (ds_karriere) zeigt weiterhin nur Fraktions-/Jobbewerbungen; Firmenbewerbungen stehen in der Firmen-App. Mitteilungen bei neuen Kundenaufträgen bleiben Hinweise am Bildschirm für Personal im Dienst.

Tests: `ds_firmen/tests/run.py` – 541 Prüfungen, davon 33 neu in `test_server_stellen.lua` (Anzeigen und Grenzen, Verzeichnis/Profil/Jobbörse, Bewerben mit Nummer, Mitteilung und Mail, doppelt/Mitglied/Höchstzahl, Einladen/Zusage/Absage mit Mail, keine Einstellung durch Zusage, Zurückziehen, Schließen mit Absagen, Handy-Freigabeliste, Auflösung, Wartung). Playwright: Reiter „Stellen“ (Büro/Tablet) und alle Ansichten der Handy-App.

## 25. Phase 12 – Testvorbereitung (27.10.2026)

Entscheidung (27.10.2026): Phase 12 = Testvorbereitung statt neuer Funktionen (Phasen 4–11 sind nur automatisch getestet).

Migration 18: `ds_firmen_testprotokoll` (Punkt, Status, Notiz, Tester, Zeit). Neue Dateien `server/testmodus.lua`, `client/test.lua`, `config/testpunkte.lua` (erzeugt von `scripts/testpunkte.py` aus `docs/TESTCHECKLISTE.md`, Abschnitte O–W, 105 Punkte).

**Testmodus (`setr ds_firmen_testmodus 1`, Standard 0 in `server.cfg`):** `/firmentest` (Team) mit Szenarien `firma`, `npc`, `bewerbung`, `anlass`, `faellig`, `ruf`, `aufraeumen` (Tabelle in der Testcheckliste). Testfirmen laufen durch die echte Gründung (`Gruendung.gruenden(src, d, { test = true })`): ohne Gewerbeamt und Zahlung, Startkapital 50.000 $ als „Testgeld“, keine Gebühr an die Staatskasse, `daten.test = true`. Aufräumen löst mit `F.aufloesen(…, { verwerfen = true })` auf – das Restguthaben verschwindet, statt als Insolvenzmasse in die Staatskasse zu fließen; offene Kredite werden wie bei jeder Auflösung zuerst aus dem Konto zurückgezahlt, ein ungedeckter Rest bekommt Status `storniert` (kein Ausfallvermerk für den Tester).

**Testprotokoll:** `/testprotokoll` (ox_lib-Menü: Abschnitte mit Fortschritt, Punkt → Bestanden/Fehler mit Notiz/Übersprungen/Zurücksetzen), gemeinsam für das Team. `/testbericht` schreibt `ds_firmen/testbericht.md` (Zusammenfassung, Fehler zuerst, Tabelle je Abschnitt; per `.gitignore` nicht im Repo).

**Abweichungen / offen:** Testgeld und Testware entstehen aus dem Nichts – deshalb nur per Convar und nur fürs Team. Die Testpunkte werden aus der Checkliste erzeugt; neue Abschnitte müssen in `scripts/testpunkte.py` (`ABSCHNITTE`) ergänzt werden.

Tests: `ds_firmen/tests/run.py` – 571 Prüfungen, davon 30 neu in `test_server_testmodus.lua` (Convar-Sperre, nur Team, Testfirma mit Fläche/Ware/Preisen ohne Kosten für Tester und Staat, Dienstleister ohne Fläche, Szenarien, Aufräumen ohne Insolvenzmasse und ohne Ausfallvermerk, Protokoll, Bericht).

## 26. Gründungskredit und Gründungszuschuss (27.10.2026)

- **Gründungskredit** (`server/kredite.lua`: `Kredite.gruendungPruefen`, `gruendungBuchen`, `gruendungOffen`): im Assistenten (Schritt Kapital), Config `Config.Kredite.gruendung` (max 150.000, Eigenanteil 20 %, 4–24 Wochen, 1 % Zins je Woche, 2 Wochen tilgungsfrei). Läuft in der Rückroll-Klammer der Gründung: Kredit `art = 'gruendung'` direkt `aktiv`, Auszahlung aus der Staatskasse aufs Firmenkonto, eine gewählte Gewerbefläche wird davon an die Stadt bezahlt (privat zahlt der Gründer nur Gebühr + eigenes Startkapital). Scheitert danach etwas, wird der Kredit storniert und das Geld vom Firmenkonto an die Staatskasse zurückgebucht.
- **Sperren** solange ein Gründungskredit offen ist: `finanzen.auszahlen`, `finanzen.ueberweisen` an den Inhaber oder seine eigenen Firmen, `Anteile.ausschuetten`. Ausfall → Inhaber privat gesperrt (vorhandene Ausfallprüfung).
- **Gründungszuschuss** (`Config.Gruendungszuschuss`, 3.000): nur Job `unemployed`, einmalig je Charakter (Tabelle `ds_firmen_zuschuss`, Migration 21), Kategorie `zuschuss`.
- **Bewusst offen:** keine Team-Prüfung vor der Gründung (synchroner Ablauf); Rechnungen/Bestellungen an eigene andere Firmen sind nicht gesperrt.
- Tests: `tests/test_server_foerderung.lua` (18 Prüfungen).

