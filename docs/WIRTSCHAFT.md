# Wirtschaft (umgesetzt)

Ziel: Geld soll **knapp, aber verdienbar** sein. Ein neuer Spieler soll sich nach einigen Stunden ein erstes Auto leisten können, ein Sportwagen soll ein echtes Ziel sein, und jede Geldquelle braucht eine Senke, damit nach zwei Wochen nicht jeder Millionär ist.

Bezugsgröße für alles: **Einkommen pro aktiver Spielstunde.**

---

## 1. Ist-Zustand (Qbox-Standard)

| Punkt | Aktuell | Problem |
|---|---|---|
| Gehalt | alle 10 Min., $50–150 → **$300–900/h** | Fraktionen verdienen sehr wenig; Gehalt ist die einzige legale Quelle |
| Arbeitslos | $10 alle 10 Min. → $60/h | praktisch nichts |
| Startgeld | $500 bar + $5.000 Bank | ok, aber Autos sind unerreichbar teuer |
| Fahrzeugpreise | fast alles **$40.000–87.000** | Kleinwagen (Dilettante $40k) kostet fast so viel wie ein Supersportwagen (Adder $86k) |
| Erstes Auto | ~45–130 Std. Rekrutengehalt | viel zu lang |

---

## 2. Einkommen pro Stunde (Ziel)

| Gruppe | Ziel pro Stunde | Umsetzung |
|---|---|---|
| Arbeitslos („Bürgergeld“) | **$300** | Gehalt $50 / 10 Min. |
| Einstiegsjobs (Müll, Bus, Trucker, Lieferung) | **$2.000–3.000** | Grundlohn $100 / 10 Min. im Dienst + **Lohn pro Tour** (kommt mit den Jobs) |
| Polizei / Rettungsdienst | **$1.800–3.600** (nach Rang) | Gehalt nur im Dienst, siehe unten |
| Firmen (Mechaniker, Autohändler, Makler, Taxi, Anwalt) | **$3.000–5.000** bei aktiver Arbeit | kleiner Grundlohn + Rechnungen/Provision (gibt es schon über `ds_billing`/`ds_vehicleshop`) |
| Kriminalität (später) | **$4.000–8.000** Erwartungswert | lohnt mehr, aber mit Risiko: Beschlagnahme, Bußgeld, Haft, Mindestanzahl Polizei |

**Fraktionsgehälter (pro 10 Minuten im Dienst):**

| Rang | Polizei / Rettungsdienst | pro Stunde |
|---|---|---|
| 0 | $300 | $1.800 |
| 1 | $375 | $2.250 |
| 2 | $450 | $2.700 |
| 3 | $525 | $3.150 |
| 4 (Chef) | $600 | $3.600 |

Firmenjobs (Mechaniker, Autohändler, Makler, Taxi): Grundlohn **$150–250 / 10 Min.** im Dienst ($900–1.500/h), der Rest kommt aus Rechnungen und Provision.

---

## 3. Startkapital

**$500 bar + $2.500 Bank** (statt $5.000). Damit reicht es für Fahrschule ($2.000) oder ein Fahrrad/Roller, das erste Auto braucht ein paar Stunden Arbeit. Das gibt neuen Spielern ein erstes Ziel und einen Grund, einen Job anzutreten.

---

## 4. Fahrzeugpreise

Neue Preisspannen je Kategorie. Innerhalb der Kategorie bleibt die **Reihenfolge** von Qbox erhalten (billigstes Qbox-Auto = untere Grenze, teuerstes = obere Grenze, dazwischen gestaffelt). Ausreißer werden einzeln korrigiert.

| Kategorie | von | bis |
|---|---|---|
| Fahrräder | $300 | $1.200 |
| Motorräder / Roller | $2.500 | $45.000 |
| Kompaktwagen | $8.000 | $22.000 |
| Limousinen | $12.000 | $45.000 |
| Transporter | $18.000 | $40.000 |
| Geländewagen | $15.000 | $80.000 |
| SUVs | $30.000 | $90.000 |
| Coupés | $30.000 | $70.000 |
| Muscle Cars | $25.000 | $120.000 |
| Sportwagen | $70.000 | $250.000 |
| Sportklassiker | $60.000 | $400.000 |
| Supersportwagen | $300.000 | $1.500.000 |

**Beispiele (berechnet):**

| Fahrzeug | Qbox heute | Vorschlag | Arbeitsstunden bei $2.500/h |
|---|---|---|---|
| BMX | $2.735 | $400 | < 1 |
| Pegassi Faggio (Roller) | $14.728 | $2.800 | ~1 |
| Karin Dilettante | $40.298 | $8.000 | ~3 |
| Dinka Blista | $69.371 | $16.300 | ~7 |
| Obey Tailgater | $64.174 | $21.300 | ~9 |
| Declasse Granger | $60.692 | $35.300 | ~14 |
| Pegassi Bati 801 | $25.838 | $22.400 | ~9 |
| Karin Sultan | $74.392 | $84.600 | ~34 |
| Bravado Banshee | $79.495 | $130.200 | ~52 |
| Pfister Comet | $83.289 | $202.600 | ~81 |
| Pegassi Zentorno | $82.795 | $433.000 | ~170 |
| Truffade Adder | $86.065 | $783.500 | ~310 |

Bekannte Ausreißer zum Korrigieren: **Pizza Boy** (Qbox $82k → würde teuerstes Motorrad) → $3.000. Weitere fallen beim Durchsehen des Katalogs auf.

---

## 5. Ausgaben und Geldsenken

Geld entsteht heute „aus dem Nichts“ (Gehälter). Damit es nicht unbegrenzt wächst, muss es auch wieder verschwinden:

| Senke | Status | Größenordnung |
|---|---|---|
| Fahrzeugkauf beim Autohaus-NPC | ✅ vorhanden (Geld verschwindet) | größte Senke |
| Gebühren: Fahrschule, Waffenschein, Zulassung, Nachschlüssel, Ersatzdokumente | ✅ vorhanden | $100–5.000 einmalig |
| Abschlepphof | ✅ vorhanden | $500 |
| Essen, Trinken, Tanken, Reparaturen | ✅ vorhanden (ox_inventory-Shops, ox_fuel) | ~$200–400/h |
| Bußgelder | ⚠️ gehen aufs Polizeikonto (keine echte Senke) | – |
| **Kfz-Steuer** (neu) | Vorschlag | 0,5 % des Fahrzeugwerts pro Woche, automatisch vom Bankkonto |
| **Miete/Nebenkosten** (neu) | mit Wohnungen (Roadmap) | ~$500–3.000 pro Woche |

**Bußgelder:** Wenn sie aufs Polizeikonto gehen, sammelt sich dort Geld, das niemand ausgibt. Vorschlag: Bußgelder fließen in eine **Staatskasse** (eigenes Konto), aus der z. B. Fahrzeuge oder Ausrüstung der Fraktionen bezahlt werden können, oder sie verschwinden ganz.

---

## 6. Gebühren und Strafen im Verhältnis

| Posten | Betrag | entspricht (Einstiegsjob) |
|---|---|---|
| Führerschein komplett | $2.000 | ~50 Min. |
| Waffenschein | $5.000 | ~2 Std. |
| Wunschkennzeichen | $2.500 | ~1 Std. |
| Geschwindigkeitsverstoß | $250–2.000 | 6–50 Min. |
| Körperverletzung (MDT) | $5.000 + 15 Min. Haft | ~2 Std. |
| Bankraub (MDT) | $30.000 + 60 Min. Haft | ~12 Std. |
| Mord (MDT) | $50.000 + 120 Min. Haft | ~20 Std. |
| Wiederbelebung (Rettungsdienst-Vorlage) | $1.500 | ~35 Min. |

Passt zur Zielgröße: Kleine Verstöße tun weh, schwere Straftaten kosten mehrere Spielabende.

---

## 7. Laufende Kontrolle

Einmal pro Woche prüfen (Server-Konsole oder Datenbank):

```sql
-- Gesamte Geldmenge und Median-Bankvermögen aller Charaktere
SELECT COUNT(*) AS charaktere,
       SUM(JSON_VALUE(money, '$.bank') + JSON_VALUE(money, '$.cash')) AS geldmenge,
       AVG(JSON_VALUE(money, '$.bank')) AS durchschnitt_bank
FROM players;

-- Die 10 reichsten Charaktere (Auffälligkeiten = Exploits?)
SELECT citizenid, JSON_VALUE(charinfo, '$.lastname') AS name,
       JSON_VALUE(money, '$.bank') + JSON_VALUE(money, '$.cash') AS geld
FROM players ORDER BY geld DESC LIMIT 10;
```

Faustregel: Wächst die Geldmenge pro Spieler deutlich schneller als ~$15.000 pro Woche, sind die Einnahmen zu hoch oder die Senken zu schwach.

---

## 8. Umsetzung

| Was | Wo |
|---|---|
| Gehälter (alle 10 Min.), Polizei/Rettungsdienst nur nach Dienstbeginn (`defaultDuty = false`) | `overrides/[qbx]/qbx_core/shared/jobs.lua` |
| Startgeld $500 bar + $2.500 Bank | `overrides/[qbx]/qbx_core/config/server.lua` |
| Fahrzeugpreise: Spanne je Kategorie, Einzelpreise (`Config.PriceTiers`, `Config.PriceOverrides`) | `ds_vehicleshop/config/shared.lua` |
| Abschleppgebühr der Garagen: 2 % des Autohauspreises, max. $5.000 | `overrides/[qbx]/qbx_garages/config/server.lua` |
| Bußgelder (LSPD, BCSO, SASP) → Konto `staat` (Staatskasse) | `ds_billing/config/shared.lua` (`Config.TargetAccounts`) |
| Kfz-Steuer 0,5 % des Fahrzeugwerts alle 7 Tage → Staatskasse; Inaktive (30 Tage) zahlen nichts | `ds_steuern/config.lua` |
| Haushalt: Startkapital Staatskasse $300.000 (einmalig), Startkapital für Firmen mit Ausgaben (Werkstatt $15.000) aus der Staatskasse, Wochenbudget der Behörden | `ds_haushalt/config.lua` |
| Materialschrank (Rettungsdienst/Krankenhaus) und Waffenkammer (Polizei) bezahlt das Konto der Behörde, nicht der Mitarbeiter | `overrides/[ox]/ox_inventory/data/shops.lua` (`firmenkonto = true`) |

### Haushalt (`ds_haushalt`)

- **Gehälter** zahlt weiter der Staat direkt (`paycheckSociety = false`). Ein Firmenkonto braucht also kein Geld für Löhne.
- **Startkapital** gibt es nur für Firmen mit echten Ausgaben vom Firmenkonto (aktuell nur die Werkstatt). Ein pauschales Startkapital für alle Firmen wäre geschenktes Geld für Chefs mit Kontozugriff.
- **Wochenbudget der Behörden** (Rettungsdienst $15.000, Krankenhaus $10.000, LSPD $25.000, BCSO $15.000, SASP $15.000): Das Konto wird alle 7 Tage **bis zu diesem Betrag aufgefüllt**, nicht addiert. So sammelt sich auf Behördenkonten kein Geld an.
- **Geldkreislauf:** Steuern, Bußgelder und Gebühren → Staatskasse → Budgets → Material und Ausrüstung (verschwindet aus dem Umlauf). Reicht die Staatskasse nicht, wird nur teilweise aufgefüllt (Log in Discord, Kategorie „Wirtschaft“).
- **Team:** `/haushalt` zeigt Staatskasse und Budgets; `/haushalt auszahlen` zahlt sofort.
- **Risiko:** Chefs mit `bankAuth` können vom Behördenkonto abheben. Wenn das ausgenutzt wird, für Polizei, Rettungsdienst und Krankenhaus `bankAuth` in `jobs.lua` entfernen (sie sehen das Konto dann nicht mehr in der Bank).

### Firmen in Spielerhand (`ds_firmen`)

Geldflüsse:
- **Kauf:** Kaufpreis + Gewerbeanmeldung → Staatskasse.
- **Verkauf:** Kunde → Firmenkonto, davon 10 % Umsatzsteuer → Staatskasse.
- **Großhandel:** Firmenkonto → verschwindet (Geldsenke).
- **Pacht:** Firmenkonto → Staatskasse.
- **Löhne:** Firmenkonto → Mitarbeiter.

- **Kundenaufträge (NPC, Phase 7, kalibriert in Phase 10):** Die Stadt bezahlt erledigte Aufträge – **das ist neues Geld**, begrenzt auf $300.000 je Kalenderwoche (alle Firmen) und $8.000 bzw. 8 Aufträge je Firma und Tag (`ds_firmen/config/wachstum.lua`). 10 % davon gehen als Umsatzsteuer an die Staatskasse. Bei realistischen Ladenpreisen sind sie die Haupteinnahme der Waren- und Gastrofirmen (Spielerkunden bringen ~1 $ Deckungsbeitrag je Artikel).
- **Löhne in Spielerfirmen (Phase 10):** Vorlage Mitarbeiter/in $180 je 10 Min. ($1.080/h) – unter dem Einstiegsjob, dafür Rollenspiel und Aufstieg. Firmenmitarbeiter arbeiten in dieser Zeit nicht im staatlichen Job, das Geld ersetzt also Gehalt statt es zu verdoppeln.
- **Prüfen:** `python3 server-data/resources/[ds]/ds_firmen/tests/wirtschaft.py` rechnet die Woche je Branche aus der aktuellen Config; mit `--setze "Config.… = …"` lassen sich Änderungen vorher ausprobieren.
- **Kredite (Phase 7):** Staatskasse → Firma/Person, Raten mit Zins zurück an die Staatskasse (kein neues Geld; Zinsen sind eine Geldsenke für Spieler).
- **Gründungskredit:** im Gründungsassistenten, auch für Arbeitslose: bis $150.000 aufs Firmenkonto, Eigenanteil 20 % (eigenes Startkapital am Gesamtkapital), 1 % Zins je Woche, 4–24 Wochen, 2 Wochen tilgungsfrei; eine Gewerbefläche wird davon bezahlt. Bis zur Tilgung keine Auszahlung an den Inhaber, keine Überweisung an ihn oder seine Firmen, keine Ausschüttung. Ohne Team-Prüfung (Gründung in einem Schritt).
- **Gründungszuschuss (Arbeitsamt):** einmalig je Charakter $3.000, nicht rückzahlbar, nur arbeitslos – aus der Staatskasse aufs Firmenkonto.
- **Geschäftsführergehalt:** Der Inhaber legt sein Gehalt selbst fest (Büro-PC → Rollen, höchstens $650 je 10 Min.), gezahlt nur im Firmendienst vom Firmenkonto – auch während des Gründungskredits.
- **Kein Arbeitslosengeld mit Firma:** Inhaber und Mitglieder einer aktiven Firma bekommen als „unemployed“ kein Staatsgehalt (qbx_core `sendPaycheck`, Export `ds_firmen:HatFirma`).
- **Ausschüttungen:** Firmenkonto → Anteilseigner.
- **Lieferkette (Phase 8):** Hof kauft Saatgut/Tierfutter (Geldsenke, ca. 0,25–0,30 $ je erzeugtem Stück) und verkauft Rohstoffe an Mühlen, Brauereien, Weingüter, Gastronomie. Die Mühle kann Getreide notfalls teuer im Großhandel kaufen (1,50 $ je Stück) – vom Hof ist es günstiger. Vertragsstrafen fließen von Firma zu Firma (kein neues Geld).

Bis auf die Kundenaufträge erzeugen die Firmen kein Geld aus dem Nichts, sondern verteilen das vorhandene Geld zwischen Spielern um. Den Wochentopf der Kundenaufträge im Blick behalten: Steigen Preise und Kontostände zu schnell, `Config.NPC.wochenTopf` senken. Die Großhandelspreise liegen bei etwa 50–60 % der Ladenpreise. Produktionsbetriebe sind günstiger als der Großhandel und sollten deshalb Abnehmer unter den anderen Firmen finden.

Noch offen: Lohn pro Tour für zivile Jobs (kommt mit dem Arbeitsamt), Miete (mit Wohnungen).
