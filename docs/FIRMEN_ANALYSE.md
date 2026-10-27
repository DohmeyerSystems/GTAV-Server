# Firmen- und Jobsystem – Bestandsaufnahme (Phase 1)

Stand: Branch `phild/dreamy-pascal-5mob2r`, Commit `71a01d2`. Nur gelesen, nichts geändert.
Grundlage: vollständige Lektüre von `ds_firmen` (Server, Config, Client-Struktur) sowie gezielte Prüfung der angebundenen Resources. Wo etwas nur angelesen wurde, steht es dabei.

---

## 1. Framework und Technologie-Stack (geprüft)

| Baustein | Version | Rolle im Firmensystem |
|---|---|---|
| **QBox** `qbx_core` | 1.24.0 | Spieler, Charaktere (`citizenid`), Jobs/Gangs, Geld (`AddMoney/RemoveMoney`, `p.Functions.*` als Kompatibilität) |
| `ox_lib` | 3.41.0 | Callbacks (`lib.callback`), Kontextmenüs, Dialoge, Keybinds |
| `oxmysql` | 2.14.3 | MySQL/MariaDB (`MySQL.query/insert/update.await`, `MySQL.transaction` vorhanden, in ds_firmen ungenutzt) |
| `ox_inventory` | 2.48.1 | Lager/Regal als Stashes, Selbstbedienung als dynamischer Shop, Hooks `openShop`/`buyItem`/`swapItems` |
| `ox_target` | 1.18.1 | Interaktionspunkte |
| `Renewed-Banking` | 2.1.4 (mit `[ds]`-Fix in `CreateJobAccount`) | Firmenkonten `firma_<id>`, Staatskasse `staat`, Job-Konten (`mechanic`, `police` …) |
| `qbx_garages` / `qbx_vehicles` | 1.1.4 / 1.4.2 | Firmenparkplatz (`RegisterGarage`), Fahrzeuge in `player_vehicles` (Besitzer = `citizenid`) |

**Ergebnis:** Auf dem Server läuft ausschließlich QBox, kein QBCore. Eine Kompatibilitätsschicht QBCore↔QBox wäre toter Code (siehe offene Frage 8).
**NUI:** `ds_firmen` hat **keine** NUI. Alles läuft über ox_lib-Kontextmenüs und Eingabedialoge. Die Vorgabe „vorhandene NUI erweitern“ greift hier nicht. Wiederverwendbar ist aber das Tablet-Gerüst der anderen Resources (Dienst-Tablet, Crew-Tablet, Werkstatt-Tablet) im Design System „GTAV Server UI“.

---

## 2. Resource- und Verzeichnisstruktur

```
ds_firmen/            1.929 Zeilen gesamt
├── fxmanifest.lua    ox_lib, oxmysql, qbx_core, ox_inventory, ox_target, Renewed-Banking
├── config.lua        227 Zeilen: Typen, Ränge, Rechte, NPC-Läden, Großhandel, Rezepte
├── client/main.lua   578 Zeilen: Menüs, Zielpunkte, Blips, Gewerbeamt-NPC, /firma, /firmenadmin
└── server/main.lua   1.124 Zeilen: gesamte Geschäftslogik in einer Datei
```

Benachbarte Systeme mit eigener „Firmen“-Logik:

| Resource | Zeilen | Was sie firmenähnlich macht |
|---|---|---|
| `ds_mechaniker` | 5.942 | Werkstatt als **Qbox-Job** `mechanic`: Aufträge (`ds_werkstatt_auftraege`), Teilebestellung (`ds_werkstatt_bestellungen`), Lager je Werkstatt, Tablet |
| `ds_diensttablet` | 1.522 | Job-Module Rettungsdienst, Taxi (Taxameter), Autohaus, Immobilien – Rechnungsvorlagen, Team, Brett |
| `ds_karriere` | 1.586 | Bewerbungen, Prüfungen, Beförderungen – nur für **Qbox-Jobs** |
| `ds_billing` | 525 | Rechnungen/Bußgelder – nur für **Qbox-Jobs** (`Config.Jobs`) |
| `ds_haushalt` | 185 | Staatskasse, Startkapital, Wochenbudget für Behörden |
| `ds_arbeitsamt` | 925 | Staatliche Tour-Jobs (Müll, Paket, Bus, LKW) mit Lohn pro Tour |
| `ds_vehicleshop`, `ds_immobilien` | 795 / 4.086 | Autohaus- und Makler-Prozesse als Qbox-Jobs (`cardealer`, `realestate`) |

---

## 3. Vorhandene Funktionen von `ds_firmen`

| Bereich | Umsetzung |
|---|---|
| **Gründung** | Nur am Gewerbeamt-NPC. Kauf eines **vom Team angelegten Standorts** (Kaufpreis + 250 $ Gewerbeanmeldung → Staatskasse). Name 3–60 Zeichen, keine Eindeutigkeitsprüfung. |
| **Branchen** | 9 feste Typen (Laden, Imbiss, Café, Bar, Bäckerei, Brauerei, Weingut, Elektronik, Dienstleister) über Flags `regal`/`station`/`garage`/`katalog`/`rezepte`. |
| **NPC-Läden übernehmen** | 17 24/7-, Getränke- und YouTool-Läden werden automatisch Standorte; nach Übernahme verkauft der Laden aus dem Firmenregal. |
| **Personal** | Einstellen (Person daneben, Zustimmung), Entlassen, Kündigen, Rang setzen (nur unterhalb des eigenen). |
| **Ränge/Rechte** | Bis 8 Ränge je Firma, 7 Rechte (`kasse`, `lager`, `produktion`, `einkauf`, `preise`, `personal`, `finanzen`), serverseitig geprüft. Gespeichert im JSON-Feld `daten`. |
| **Dienst und Lohn** | Dienst am Standort; alle 10 Min. Lohn je Rang vom Firmenkonto; Dienstende, wenn man sich mehr als 150 m entfernt. |
| **Firmenkonto** | Renewed-Banking-Konto `firma_<id>`; Zugriff in der Bank für Inhaber und Recht „finanzen“ (wird bei Login und Rangwechsel abgeglichen). |
| **Lager/Regal** | ox_inventory-Stashes (80 / 40 Plätze), nur per `forceOpenInventory` nach Rechteprüfung. |
| **Selbstbedienung** | Dynamischer ox-Shop aus dem Regalbestand mit eigenen Preisen; `buyItem`-Hook nimmt Ware aus dem Regal, Erlös minus 10 % Umsatzsteuer aufs Firmenkonto. |
| **Kasse** | Mitarbeiter im Dienst kassiert einen frei eingegebenen Betrag; Kunde muss zustimmen; erst Bargeld, dann Karte. |
| **Großhandel** | NPC-Katalog je Branche, Lieferung ins Lager, Firmenkonto zahlt + 5 % Liefergebühr. |
| **Herstellung** | Rezepte je Branche, Zutaten aus dem eigenen Inventar, serverseitige Mindestdauer; Gastronomie mit Koch-Minispiel aus `ds_alltag` (Qualität 1–3 Sterne). |
| **Pacht/Insolvenz** | Wochenpacht vom Firmenkonto an die Staatskasse; nach 4 offenen Wochen automatische Auflösung. |
| **Verkauf** | An die Stadt (50 % des Kaufpreises + Restguthaben) oder an eine Person (Preis frei, Zustimmung). |
| **Team** | `/firmenadmin`: Standorte anlegen, Punkte setzen (Theke, Lager, Büro, Station, Garage), Firma entziehen; `/gewerbeamtsetzen`. |
| **Firmenparkplatz** | `qbx_garages:RegisterGarage` (geteilt, 4 Plätze) für Typen mit Garage. |

---

## 4. Integrationen (tatsächlich im Code)

**ds_firmen nutzt:**
- `Renewed-Banking`: `getAccountMoney`, `addAccountMoney`, `removeAccountMoney`, `handleTransaction`, `CreateJobAccount`, `addAccountMember`, `removeAccountMember`
- `ox_inventory`: `RegisterStash`, `RegisterShop`, `forceOpenInventory`, `GetInventoryItems`, `Search`, `AddItem`, `RemoveItem`, `CanCarryItem`, `ClearInventory`, `Items`, `registerHook(openShop|buyItem|swapItems)`
- `qbx_core`: `GetPlayer`, `GetPlayerByCitizenId`, `AddMoney`, `p.Functions.GetMoney/RemoveMoney`
- `qbx_garages`: `RegisterGarage`
- `ds_alltag`: `Mindestdauer`, `Bewerten`, `Sterne`
- `ds_handy`: `Mail`
- `ds_logs`: `Log('wirtschaft', …)`

**Andere nutzen ds_firmen:**
- `ds_handy` (`server/stadt.lua`): `exports.ds_firmen:GetFirma(src)` → Felder `id, name, typ, inhaber, dienst` (Arbeit-App). **Muss kompatibel bleiben.**
- **Website** (`sql/web/web_views.sql`): View `v_web_firmen` liest `ds_firmen` (Name, Typ, Standort, offen) + `ds_firmen_standorte`, dazu eine Zählung. **Spalten dürfen nicht wegfallen**, sonst bricht die Website (DB-User `aurelia_web` liest nur Views).
- `ox_inventory/data/items.lua`: Zutaten und Rohstoffe für Großhandel und Herstellung.

**Events/Callbacks von ds_firmen:** 25 Server-Callbacks `ds_firmen:server:*`, Client-Callback `ds_firmen:client:zustimmung`, Client-Events `ds_firmen:client:standort|standortWeg|meine|laden`, GlobalState `ds_firmen_gewerbeamt`, KVP `gewerbeamt`. Keine Server-Events (nur Callbacks) – gut.

---

## 5. Datenbankstruktur (geprüft)

| Tabelle | Inhalt | Anmerkung |
|---|---|---|
| `ds_firmen_standorte` | id, name, typ, preis, pacht, punkte (JSON), shop (UNIQUE) | Gewerbeflächen; vom Team angelegt |
| `ds_firmen` | id, standort (**UNIQUE**), name, typ, inhaber, inhaber_name, offen, daten (JSON: preise, raenge, bank), faellig, rueckstand, erstellt | 1 Firma = genau 1 Standort |
| `ds_firmen_mitglieder` | (firma, citizenid) PK, name, rang | Rang = Index ins JSON-Array |
| `bank_accounts_new` (Renewed) | id, amount, **transactions (longtext JSON, wächst unbegrenzt)**, auth | Kontostand und Buchungen |
| `ds_rechnungen` (ds_billing) | typ, empfaenger, aussteller, **job**, betrag, grund, status … | nur Qbox-Jobs |
| `ds_werkstatt_auftraege` / `_bestellungen` (ds_mechaniker) | Aufträge/Bestellungen je `job` + `werkstatt` | nur Qbox-Job `mechanic` |
| `ds_karriere`, `ds_bewerbungen`, `ds_stellen` | Laufbahn, Bewerbungen je `job` | nur Qbox-Jobs |

Es gibt weder Migrationen noch eine Schema-Version. Tabellen entstehen per `CREATE TABLE IF NOT EXISTS` beim Start.

---

## 6. Wiederverwendbare Komponenten

- **Renewed-Banking-Konten** als einzige Quelle für Kontostände (kein Parallelgeld).
- **ox_inventory-Stashes/Shops/Hooks** als einzige Quelle für Warenbestände.
- **Rechte-Prüfung `rolle()/recht()`** – Prinzip gut, muss granularer und tabellenbasiert werden.
- **Zustimmungs-Dialog** (`ds_firmen:client:zustimmung`) für Verträge, Einstellungen, Kassieren.
- **ds_billing** – sauberes Zahlungsmuster: Status per `UPDATE … WHERE status='offen'` (betroffene Zeilen = 1) verhindert Doppelzahlung; Rückrollen bei Fehler. **Vorlage für alle Firmenzahlungen.**
- **ds_alltag-Kochspiel**, **ds_karte-Adressen**, **ds_handy-Mail/Mitteilungen**, **ds_vehiclekeys** (Temp-/Item-Schlüssel), **ds_zulassung** (Papiere), **qbx_garages**.
- **Tablet-Gerüste** (Dienst-Tablet, Crew-Tablet) im Design System – Basis für ein Firmen-Dashboard.
- **ds_logs** als Protokoll nach außen (Discord), aber kein Audit-Log in der DB.

---

## 7. Probleme und technische Risiken

**Architektur**
1. **Monolith:** Die gesamte Logik steht in einer 1.124-Zeilen-Datei, Branchen hängen an Flags in `Config.Typen`. Neue Branchen bedeuten Core-Änderungen.
2. **Zwei parallele Firmenwelten:** Werkstatt, Autohaus, Makler, Taxi, Abschlepp und Anwalt sind **Qbox-Jobs** mit eigenen Konten, Rechnungen (ds_billing), Karrieren (ds_karriere), Aufträgen (ds_mechaniker) und Tablets. Spielerfirmen (ds_firmen) haben davon nichts. Der Prompt verlangt „Autowerkstatt“ als Spielerfirma – das kollidiert direkt mit LS Customs als Job (→ **Frage 1**).
3. **Datenmodell:** `ds_firmen.standort` ist UNIQUE, eine Firma hat also genau einen Standort und keine Filialen. Ränge, Preise und Bankzugriff liegen als JSON in `daten`; jedes Speichern überschreibt das ganze Feld (Lost Update möglich, wenn zwei Leute gleichzeitig ändern), und nichts davon ist per SQL auswertbar.
4. **Ein Charakter, eine Firma:** `Config.MaxFirmenProInhaber` existiert, wird aber nicht genutzt. `firmaVonCid` lässt nur **eine** Zugehörigkeit zu (Inhaber oder Mitarbeiter) und läuft linear über alle Firmen.
5. **Gründung** ist nur über vom Team angelegte Standorte möglich. Es gibt keinen Assistenten und keine Prüfung, ob der Name schon vergeben ist.

**Finanzen**
6. **Renewed-Banking hält Kontostände im Speicher** und schreibt sie asynchron (`MySQL.prepare` ohne await). Prüfen und Abziehen in `removeAccountMoney` laufen ohne Unterbrechung ab, deshalb gibt es innerhalb eines Serverprozesses keine Doppelausgabe. Bei einem Absturz zwischen Speicher und DB können aber Buchungen verloren gehen. **Echte DB-Atomarität über Konten hinweg gibt es nicht.**
7. **Buchungshistorie** liegt als ein JSON-Array pro Konto, das unbegrenzt wächst. Für Buchhaltung, Pagination und Statistik ist das ungeeignet und wird mit der Zeit langsamer.
8. **Gründung ohne Rückrollen:** Erst wird das Geld abgezogen, dann die Firma angelegt. Schlägt das Anlegen fehl, ist das Geld weg.
9. `gutschreiben()` prüft den Rückgabewert von `addAccountMoney` nicht. Fehlt das Konto, wird die Einnahme still verworfen.
10. **Kasse:** Der Betrag ist frei wählbar (gewollt, der Kunde muss bestätigen). Es gibt kein Ratenlimit und keine Positionen.

**Lager/Verkauf**
11. `buyItem`-Hook: Die Ware wird schon im Hook aus dem Regal genommen. Scheitert der Kauf danach noch (Kunde kann nicht tragen, nicht bezahlen), fehlt die Ware im Regal. **Muss ich in ox_inventory 2.48.1 genau prüfen, in welcher Reihenfolge Hook und Zahlung laufen – Unsicherheit: mittel.**
12. Lagerbewegungen werden nicht protokolliert (außer über das Log). Eine Inventur oder Nachvollziehbarkeit ist nicht möglich.

**Betrieb**
13. **Insolvenz/Auflösung löscht hart** (`DELETE` + `ClearInventory`). Es bleiben keine Historie und kein Wiederherstellungsweg.
14. Es gibt kein Audit-Log in der Datenbank. Admin-Eingriffe stehen nur in Konsole und Discord.
15. Keine Rechnungen, Angebote, Kunden, Verträge oder Aufträge für Spielerfirmen, und kein Handel zwischen Firmen.
16. Keine NUI. Personal, Preise, Ränge und Großhandel laufen über verschachtelte Kontextmenüs – unübersichtlich ab 5+ Mitarbeitern oder 20+ Artikeln.
17. **Wirtschafts-Gleichgewicht:** Spielerfirmen leben heute davon, dass Spieler etwas kaufen. Jede Funktion, die NPC-Nachfrage erzeugt (Aufträge, Fracht), **erschafft Geld**. Das muss bewusst über die Staatskasse oder Senken ausgeglichen werden (→ **Frage 4**).

---

## 8. Konkreter Erweiterungsplan

**Grundsatz:** `ds_firmen` bleibt die Resource; die Daten bleiben erhalten. Die Datei wird in Module aufgeteilt, nicht neu geschrieben. Kontostände bleiben in Renewed-Banking, Warenbestände in ox_inventory. Dazu kommen ein **eigenes Buchungsjournal** (für Buchhaltung und Statistik) und ein **Lagerjournal** (für Nachvollziehbarkeit), beide nur als Begleitbuch, nie als zweite Wahrheit.

**Geldfluss (Vorschlag):** Jede Firmenzahlung läuft über eine einzige Funktion `Finanzen.buchen(firma, art, betrag, zweck, schluessel)`:
1. Journal-Eintrag mit eindeutigem `schluessel` anlegen (UNIQUE → doppelter Request = abgewiesen).
2. Geld in Renewed-Banking bewegen (synchron, prüft Guthaben).
3. Bei Fehler: Journal-Eintrag als `fehlgeschlagen` markieren.

Restrisiko: ein Absturz zwischen Schritt 1 und 2. Das wird dokumentiert, und ein Abgleichbefehl für das Team kommt dazu (Journal ↔ Kontostand).

**Rechnungen:** kein drittes Rechnungssystem. `ds_rechnungen` (ds_billing) bekommt eine optionale Spalte `firma`. Spielerfirmen stellen ihre Rechnungen dann im selben System aus, und Kunden bezahlen sie wie gewohnt im Handy oder Spieler-Tablet.

---

## 9. Vorgeschlagene Modulstruktur

```
ds_firmen/
├── fxmanifest.lua
├── config/
│   ├── shared.lua            allgemeine Werte (heute config.lua)
│   ├── rechte.lua            Rechte-Katalog (granular: firma.verwalten, personal.einstellen, finanzen.ueberweisen …)
│   └── branchen/             je Branche eine Datei: Voraussetzungen, Rollen-Vorlagen, Produkte, Auftragsarten, Prozesse
├── shared/validierung.lua    Beträge, Namen, Mengen, Status-Übergänge
├── server/
│   ├── main.lua              Laden, Start, Exports (GetFirma bleibt)
│   ├── db.lua                Migrationen + Schema-Version
│   ├── kern.lua              Firma, Gründung, Status, Profil
│   ├── rechte.lua            zentrale Prüfung: Rechte.pruefen(src, firma, recht) – jede Aktion
│   ├── personal.lua          Mitglieder, Rollen, Abteilungen, Lohn, Bewerbungen
│   ├── finanzen.lua          Finanzen.buchen, Journal, Abgleich
│   ├── belege.lua            Angebote/Rechnungen (über ds_billing)
│   ├── auftraege.lua         Aufträge + Statusmaschine
│   ├── kunden.lua            Kunden/Lieferanten (Personen und Firmen)
│   ├── lager.lua             Stashes, Lagerjournal, Mindestbestände, Reservierungen
│   ├── einkauf.lua           Großhandel + Firma-zu-Firma-Bestellungen
│   ├── produktion.lua        Rezepte, Arbeitsaufträge
│   ├── standorte.lua         Standorte/Filialen, Punkte, Pacht
│   ├── fuhrpark.lua          Firmenfahrzeuge (qbx_vehicles + ds_vehiclekeys)
│   ├── audit.lua             Audit-Log in der DB
│   ├── branchen.lua          Branchen.registrieren(key, def) – Registry
│   └── branchen/             werkstatt.lua, gastro.lua, logistik.lua … (nur Zusatzprozesse)
├── client/
│   ├── main.lua, punkte.lua, nui.lua
└── html/                     Firmen-Dashboard (Design System, Tablet-Rahmen wie Dienst-/Crew-Tablet)
```

---

## 10. Geplante Datenbankmigrationen (nur hinzufügend)

Versioniert über `ds_firmen_schema (version)`. Jede Migration ist ein nummerierter Schritt, der nur **hinzufügt** (CREATE TABLE / ADD COLUMN). Vorher wird mit `scripts/backup-db.sh` gesichert.

| Nr. | Änderung | Bestand |
|---|---|---|
| 001 | `ds_firmen_schema`, `ds_firmen_audit` | – |
| 002 | `ds_firmen_rollen` (firma, nr, name, lohn, rechte JSON) + Übernahme aus `daten.raenge` | `daten` bleibt unverändert als Sicherung |
| 003 | `ds_firmen_mitglieder` + Spalten `abteilung`, `lohn`, `status`, `seit` | bestehende Zeilen bleiben |
| 004 | `ds_firmen_standorte.firma` (Filialen); `ds_firmen.standort` bleibt Hauptsitz (für die Website-View) | UNIQUE bleibt vorerst |
| 005 | `ds_firmen_buchungen` (Journal, `schluessel` UNIQUE, Index firma+zeit) | – |
| 006 | `ds_firmen_kunden`, `ds_firmen_vertraege` | – |
| 007 | `ds_firmen_auftraege`, `ds_firmen_auftrag_verlauf`, `ds_firmen_angebote` (+ Positionen) | – |
| 008 | `ds_rechnungen.firma` (ds_billing, nullable) | alte Rechnungen unberührt |
| 009 | `ds_firmen_artikel` (Item, EK, VK, Mindestbestand), `ds_firmen_lagerjournal` | Preise aus `daten.preise` übernommen |
| 010 | `ds_firmen_fahrzeuge` (vehicle_id → firma) | – |
| später | Kredite, Beteiligungen, Bewertungen, Marketing | – |

Hart löschen wird nach der Umstellung durch `status = 'aufgeloest'` ersetzt. Destruktive Migrationen gibt es nur mit deiner ausdrücklichen Freigabe.

---

## 11. Priorisierte Roadmap (grob geschätzt)

| Phase | Inhalt | Aufwand | Ergebnis |
|---|---|---|---|
| 2 | Architektur fein: Rechtekatalog, Statusmaschinen, Datenmodell, Dashboard-Wireframe | 1 Sitzung | Plan zur Freigabe |
| 3 | Modul-Aufteilung ohne Funktionsänderung + Migrationen 001–004 + Rechte-Kern + Audit | 2 Sitzungen | gleiches Verhalten, saubere Basis |
| 3b | Firmen-Dashboard (NUI): Übersicht, Personal, Rollen, Profil; Gründungsassistent | 2–3 | Menüs ersetzt |
| 4 | Finanzen (Journal, Ein-/Auszahlung, Überweisung Firma↔Firma), Kunden, Angebote, Aufträge, Rechnungen über ds_billing | 3–4 | erster vollständiger Geschäftsprozess |
| 5 | Lager (Artikel, Journal, Mindestbestand, Inventur), Einkauf auch bei anderen Firmen, Standorte/Filialen, Fuhrpark | 3 | echte Abläufe |
| 6 | Referenzbranchen: Restaurant (Speisekarte, Bestellungen, Küche), Logistik (Frachtaufträge zwischen Firmen), Werkstatt (je nach Frage 1) | 4–6 | Modularität nachgewiesen |
| 7–8 | weitere Branchen, Produktion/Lieferketten, Kredite, Reputation, Beteiligungen | offen | – |
| 9 | Stabilisierung, Last- und Sicherheitstests | 1–2 | – |

Eine „Sitzung“ entspricht etwa einem großen Arbeitsblock wie Paket 1–3 vom Streifenwagen. Die Werte sind **grobe Schätzungen**. Realistisch gibt es nach Phase 6 ein tragfähiges System. „Alle 40+ Branchen voll ausgebaut“ ist ein langfristiges Ziel, kein einzelner Schritt.

**Tests:** Logik ohne Spiel (Statusmaschinen, Rechte, Buchung, Idempotenz) teste ich automatisiert mit lupa, wie bei früheren Aufgaben. Alles mit FiveM-Natives geht nur über manuelle Testschritte in der Testcheckliste. Ich behaupte keinen Spieltest, den ich nicht machen kann.

---

## 12. Offene Fragen (nicht aus dem Code beantwortbar)

1. **Jobs vs. Spielerfirmen:** Bleiben Werkstatt (LS Customs), Autohaus, Makler, Taxi, Abschlepp und Anwalt **staatliche/NPC-Jobs** (Qbox-Jobs, ds_karriere), während Spielerfirmen *zusätzlich* entstehen? Oder sollen einzelne davon zu Spielerfirmen werden (z. B. LS Customs übernehmbar wie die 24/7)? Davon hängt ab, ob ds_mechaniker auf Firmen umgebaut werden muss – das wäre der größte Einzelaufwand.
2. **Gründung ohne Gewerbefläche:** Darf man eine Firma ohne Standort gründen (Dienstleister, Logistik, Agentur mit Büro „virtuell“ oder in einer gemieteten Immobilie aus ds_immobilien)? Oder bleibt eine Gewerbefläche Pflicht?
3. **Mehrfach-Zugehörigkeit:** Mehrere Firmen pro Charakter (als Inhaber und/oder Mitarbeiter)? Heute: genau eine.
4. **Geldschöpfung:** Dürfen NPC-Aufträge (z. B. Fracht, Catering) Geld in die Wirtschaft bringen? Wenn ja: aus der Staatskasse finanziert (begrenzt) oder frei mit Obergrenzen?
5. **Namen:** Freigabe durch das Team wie bei Gangs, oder automatisch mit Sperrliste?
6. **Kredite/Beteiligungen:** Wer verleiht – eine Staatsbank aus der Staatskasse? Sollen Anteile zwischen Spielern handelbar sein?
7. **Zugang zum Dashboard:** Nur am Büro-PC am Standort (realistisch), per Tablet-Item überall (wie das Crew-Tablet) oder beides mit unterschiedlichem Umfang?
8. **QBCore-Kompatibilität:** Auf dem Server läuft nur QBox. Soll ich trotzdem eine Kompatibilitätsschicht bauen (nur nötig, wenn das System auch anderswo laufen soll)? Meine Empfehlung: nein.
9. **Wartungsfenster:** Darf ich für die Migrationen einen Neustart einplanen, und gibt es auf dem Server ein aktuelles DB-Backup (`scripts/backup-db.sh`)?
10. **Reihenfolge:** Passt die Roadmap, oder hat eine Referenzbranche (z. B. Restaurant, weil es Gastro schon gibt) Vorrang?
