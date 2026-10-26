# Strafkatalog San Andreas

Gilt für die Polizei (MDT, Taste F7) und Strafzettel vor Ort. Angelehnt an das kalifornische Recht (San Andreas = Kalifornien). Die Codes bleiben amerikanisch: **VC** = Vehicle Code (Verkehr), **PC** = Penal Code (Strafrecht), **HS** = Health & Safety Code (Drogen).

> Erzeugt aus `scripts/strafkatalog/gen.py`. Beträge und Zeiten nur dort ändern, dann neu erzeugen – sonst passen Spiel und diese Seite nicht mehr zusammen.

## Klassen

| Klasse | US-Recht | Folge |
|---|---|---|
| **Ordnungswidrigkeit** | Infraction | nur Bußgeld (Strafzettel vor Ort) |
| **Vergehen** | Misdemeanor | Bußgeld + Haft in der **Zelle im Revier** (zusammen höchstens 30 Min.) |
| **Verbrechen** | Felony | Bußgeld + Haft im **Staatsgefängnis** (Bolingbroke) |

## Wie gerechnet wird

1. Mehrere Delikte werden **addiert** (Bußgeld und Haft).
2. Ist **mindestens ein Verbrechen** dabei, geht es ins Staatsgefängnis. Sonst wird die Haft in der Zelle im Revier abgesessen, höchstens 30 Minuten.
3. Haft insgesamt höchstens **120 Minuten** (Spielzeit, läuft nur online).
4. „Führerschein einziehen“ / „Waffenschein einziehen“: Lizenz per Ziel-Auge „Lizenz einziehen“ entziehen.
5. Gegenstände aus der Tat (Waffen, Drogen, Schwarzgeld, Diebesgut) werden zusätzlich beschlagnahmt; Schäden können per Rechnung ersetzt werden.
6. Strafmilderung (Geständnis, Kooperation) oder -verschärfung entscheidet der Beamte im Rahmen des Regelwerks – im MDT gilt der Katalogwert.


## Verkehr

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| VC 22350a | Geschwindigkeit bis 20 km/h zu schnell | Ordnungswidrigkeit | $150 | – |  |
| VC 22350b | Geschwindigkeit 21–40 km/h zu schnell | Ordnungswidrigkeit | $400 | – |  |
| VC 22350c | Geschwindigkeit über 40 km/h zu schnell | Ordnungswidrigkeit | $1.000 | – |  |
| VC 21453 | Rotlichtverstoß | Ordnungswidrigkeit | $350 | – |  |
| VC 22500 | Falschparken / Halteverbot | Ordnungswidrigkeit | $100 | – |  |
| VC 23123 | Handy am Steuer | Ordnungswidrigkeit | $250 | – |  |
| VC 27315 | Nicht angeschnallt | Ordnungswidrigkeit | $100 | – |  |
| VC 4000 | Fahrzeug nicht zugelassen | Ordnungswidrigkeit | $500 | – |  |
| VC 16028 | Fahren ohne Versicherung | Ordnungswidrigkeit | $1.000 | – |  |
| VC 24252 | Fahrzeug nicht verkehrssicher / HU überzogen | Ordnungswidrigkeit | $200 | – |  |
| VC 12500 | Fahren ohne Führerschein (oder ohne nötige Klasse) | Vergehen | $1.500 | 5 Min. |  |
| VC 14601 | Fahren trotz Führerscheinentzug | Vergehen | $3.000 | 15 Min. |  |
| VC 2800 | Nicht anhalten trotz Aufforderung der Polizei | Vergehen | $2.500 | 10 Min. |  |
| VC 20002 | Unfallflucht (nur Sachschaden) | Vergehen | $2.000 | 10 Min. |  |
| VC 23103 | Rücksichtsloses Fahren | Vergehen | $2.000 | 10 Min. | Führerschein einziehen |
| VC 23109 | Illegales Straßenrennen | Vergehen | $3.000 | 15 Min. | Führerschein einziehen |
| VC 23152 | Fahren unter Alkohol oder Drogen (DUI) | Vergehen | $2.500 | 15 Min. | Führerschein einziehen |
| VC 2800.2 | Flucht vor der Polizei mit Gefährdung anderer | Verbrechen | $7.500 | 35 Min. | Führerschein einziehen |
| VC 20001 | Unfallflucht mit Verletzten | Verbrechen | $10.000 | 45 Min. | Führerschein einziehen |

## Öffentliche Ordnung

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 415 | Ruhestörung / Störung der öffentlichen Ordnung | Ordnungswidrigkeit | $300 | – |  |
| PC 647f | Öffentliche Trunkenheit | Ordnungswidrigkeit | $250 | – |  |
| PC 602 | Hausfriedensbruch / unbefugtes Betreten | Vergehen | $1.000 | 5 Min. |  |
| PC 594 | Sachbeschädigung, Vandalismus, Graffiti | Vergehen | $1.000 | 5 Min. | zusätzlich Schadensersatz per Rechnung |
| PC 422 | Bedrohung | Vergehen | $2.000 | 10 Min. |  |
| PC 148 | Widerstand gegen / Behinderung von Beamten | Vergehen | $2.500 | 15 Min. |  |
| PC 148.9 | Falsche Angaben zur Identität gegenüber der Polizei | Vergehen | $1.500 | 10 Min. |  |
| PC 148.3 | Missbrauch des Notrufs | Vergehen | $2.000 | 10 Min. |  |
| PC 166 | Verstoß gegen eine gerichtliche Anordnung | Vergehen | $2.000 | 10 Min. |  |

## Gewalt

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 240 | Tätlicher Angriff ohne Verletzung (Assault) | Vergehen | $1.500 | 10 Min. |  |
| PC 242 | Körperverletzung (Battery) | Vergehen | $2.500 | 15 Min. |  |
| PC 236 | Freiheitsberaubung | Vergehen | $3.000 | 20 Min. |  |
| PC 243b | Körperverletzung an Polizei oder Rettungskräften | Verbrechen | $7.500 | 40 Min. |  |
| PC 245 | Angriff mit tödlicher Waffe | Verbrechen | $10.000 | 45 Min. |  |
| PC 207 | Entführung | Verbrechen | $15.000 | 60 Min. |  |
| PC 210.5 | Geiselnahme | Verbrechen | $20.000 | 75 Min. |  |
| PC 192 | Totschlag | Verbrechen | $20.000 | 75 Min. |  |
| PC 664/187 | Versuchter Mord | Verbrechen | $25.000 | 90 Min. |  |
| PC 187 | Mord | Verbrechen | $50.000 | 120 Min. |  |

## Eigentum

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 488 | Diebstahl (Wert bis $950) | Vergehen | $1.000 | 5 Min. |  |
| PC 496 | Hehlerei (Ankauf gestohlener Ware) | Vergehen | $2.500 | 15 Min. |  |
| PC 487 | Schwerer Diebstahl (Wert über $950) | Verbrechen | $5.000 | 30 Min. |  |
| VC 10851 | Fahrzeugdiebstahl | Verbrechen | $6.000 | 30 Min. |  |
| PC 470 | Urkundenfälschung | Verbrechen | $5.000 | 30 Min. |  |
| PC 503 | Unterschlagung / Veruntreuung | Verbrechen | $5.000 | 30 Min. |  |
| PC 459 | Einbruch | Verbrechen | $7.500 | 35 Min. |  |
| PC 211 | Raub / Ladenüberfall | Verbrechen | $10.000 | 45 Min. |  |
| PC 211a | Bewaffneter Raub auf Bank oder Juwelier | Verbrechen | $25.000 | 75 Min. |  |

## Waffen

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 417 | Ziehen oder Vorzeigen einer Waffe zur Einschüchterung | Vergehen | $2.500 | 15 Min. | Waffenschein einziehen |
| PC 25400 | Tragen einer Schusswaffe ohne Waffenschein | Vergehen | $3.000 | 15 Min. | Waffe beschlagnahmen |
| PC 29800 | Waffenbesitz trotz Verbot / illegale Waffe | Verbrechen | $7.500 | 35 Min. | Waffenschein einziehen, Waffe beschlagnahmen |
| PC 246 | Schüsse auf bewohnte Gebäude oder Fahrzeuge | Verbrechen | $10.000 | 45 Min. | Waffenschein einziehen |
| PC 30605 | Besitz einer Kriegswaffe (vollautomatisch) | Verbrechen | $15.000 | 60 Min. | Waffenschein einziehen, Waffe beschlagnahmen |
| PC 26500 | Illegaler Waffenhandel | Verbrechen | $15.000 | 60 Min. | Waffenschein einziehen |

## Drogen

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| HS 11357 | Cannabis über der erlaubten Menge (Eigenbedarf) | Ordnungswidrigkeit | $500 | – | Cannabis beschlagnahmen |
| HS 11350 | Besitz harter Drogen (Kokain u. a.) | Vergehen | $2.500 | 15 Min. | Drogen beschlagnahmen |
| HS 11358 | Illegaler Cannabis-Anbau | Vergehen | $4.000 | 20 Min. | Pflanzen vernichten |
| HS 11359 | Cannabis-Besitz zum Verkauf | Vergehen | $3.000 | 20 Min. | Drogen beschlagnahmen |
| HS 11351 | Besitz harter Drogen zum Verkauf | Verbrechen | $10.000 | 45 Min. | Drogen beschlagnahmen |
| HS 11352 | Handel mit / Transport harter Drogen | Verbrechen | $15.000 | 60 Min. | Drogen beschlagnahmen |
| HS 11379.6 | Herstellung von Drogen (Labor) | Verbrechen | $20.000 | 75 Min. | Labor räumen, Ware beschlagnahmen |

## Staat, Justiz und Geld

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 32 | Begünstigung (Hilfe nach der Tat) | Vergehen | $2.500 | 15 Min. |  |
| PC 538d | Sich als Polizist ausgeben | Vergehen | $3.000 | 20 Min. |  |
| PC 67 | Bestechung eines Beamten | Verbrechen | $10.000 | 40 Min. |  |
| PC 4532 | Flucht aus Haft oder Gewahrsam | Verbrechen | $10.000 | 45 Min. |  |
| PC 186.10 | Geldwäsche | Verbrechen | $15.000 | 45 Min. | Schwarzgeld beschlagnahmen |
| PC 186.22 | Bandenkriminalität (Tat für eine Gang, zusätzlich) | Verbrechen | $10.000 | 30 Min. |  |
