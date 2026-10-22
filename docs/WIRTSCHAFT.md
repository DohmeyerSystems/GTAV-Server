# Wirtschaft – Vorschlag (Entwurf, noch nicht umgesetzt)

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
| Declasse Granger | $60.692 | $34.600 | ~14 |
| Pegassi Bati 801 | $25.838 | $22.100 | ~9 |
| Karin Sultan | $74.392 | $84.700 | ~34 |
| Bravado Banshee | $79.495 | $130.900 | ~52 |
| Pfister Comet | $83.289 | $204.400 | ~82 |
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

## 8. Was technisch geändert würde (nach Freigabe)

1. `qbx_core/shared/jobs.lua` (Override): Gehälter wie oben.
2. `qbx_core/config/server.lua` (Override, existiert schon): Startgeld $500 / $2.500.
3. `ds_vehicleshop`: Preisstaffel je Kategorie + Einzelpreise für Ausreißer. Achtung: Die automatische Abschleppgebühr von `qbx_garages` (2 % des Preises) rechnet mit dem **Qbox-Listenpreis**, nicht mit dem Autohauspreis → per Override auf den neuen Preis umstellen oder eine feste Gebühr nehmen.
4. Optional: `ds_steuern` für Kfz-Steuer, Staatskasse für Bußgelder.
5. Zivile Jobs mit Tourlohn (nächster Roadmap-Punkt) auf $2.000–3.000/h auslegen.

## Offene Entscheidungen

- [ ] Einkommen pro Stunde wie in Abschnitt 2 – passt das zu eurer Vorstellung von „realistisch“?
- [ ] Startgeld $3.000 gesamt?
- [ ] Fahrzeugpreise nach Abschnitt 4?
- [ ] Kfz-Steuer ja/nein?
- [ ] Bußgelder: Staatskasse, Polizeikonto oder verschwinden?
