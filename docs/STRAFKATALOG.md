# Strafkatalog San Andreas

Gilt für die Polizei (MDT, Taste F7) und Strafzettel vor Ort. Angelehnt an das kalifornische Recht (San Andreas = Kalifornien): **VC** = Vehicle Code (Verkehr), **PC** = Penal Code (Strafrecht), **HS** = Health & Safety Code (Drogen).

> Erzeugt aus `scripts/strafkatalog/gen.py`. Beträge und Zeiten nur dort ändern, dann neu erzeugen – sonst passen Spiel und diese Seite nicht mehr zusammen.

## Klassen

| Klasse | Bedeutung | Folge |
|---|---|---|
| **Infraction** | Ordnungswidrigkeit | nur Bußgeld (Strafzettel vor Ort) |
| **Misdemeanor** | Vergehen | Bußgeld + Haft in der **Zelle im Revier** (zusammen höchstens 30 Min.) |
| **Felony** | Verbrechen | Bußgeld + Haft im **Staatsgefängnis** (Bolingbroke) |

## Wie gerechnet wird

1. Mehrere Delikte werden **addiert** (Bußgeld und Haft).
2. Ist **mindestens eine Felony** dabei, geht es ins Staatsgefängnis. Sonst wird die Haft in der Zelle im Revier abgesessen, höchstens 30 Minuten.
3. Haft insgesamt höchstens **120 Minuten** (Spielzeit, läuft nur online).
4. **FS** = Führerschein wird eingezogen, **WS** = Waffenschein wird eingezogen (Ziel-Auge „Lizenz einziehen“).
5. Gegenstände aus der Tat (Waffen, Drogen, Schwarzgeld, Diebesgut) werden zusätzlich beschlagnahmt; Schäden können per Rechnung ersetzt werden.
6. Strafmilderung (Geständnis, Kooperation) oder -verschärfung entscheidet der Beamte im Rahmen des Regelwerks – im MDT gilt der Katalogwert.


## Verkehr (Vehicle Code)

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| VC 22350a | Geschwindigkeit bis 20 km/h zu schnell | Infraction | $150 | – |  |
| VC 22350b | Geschwindigkeit 21–40 km/h zu schnell | Infraction | $400 | – |  |
| VC 22350c | Geschwindigkeit über 40 km/h zu schnell | Infraction | $1.000 | – |  |
| VC 21453 | Rotlichtverstoß | Infraction | $350 | – |  |
| VC 22500 | Falschparken / Halteverbot | Infraction | $100 | – |  |
| VC 23123 | Handy am Steuer | Infraction | $250 | – |  |
| VC 27315 | Nicht angeschnallt | Infraction | $100 | – |  |
| VC 4000 | Fahrzeug nicht zugelassen | Infraction | $500 | – |  |
| VC 16028 | Fahren ohne Versicherung | Infraction | $1.000 | – |  |
| VC 24252 | Fahrzeug nicht verkehrssicher / HU überzogen | Infraction | $200 | – |  |
| VC 12500 | Fahren ohne Führerschein (oder ohne nötige Klasse) | Misdemeanor | $1.500 | 5 Min. |  |
| VC 14601 | Fahren trotz Führerscheinentzug | Misdemeanor | $3.000 | 15 Min. |  |
| VC 2800 | Nicht anhalten trotz Aufforderung der Polizei | Misdemeanor | $2.500 | 10 Min. |  |
| VC 20002 | Unfallflucht (nur Sachschaden) | Misdemeanor | $2.000 | 10 Min. |  |
| VC 23103 | Rücksichtsloses Fahren | Misdemeanor | $2.000 | 10 Min. | FS |
| VC 23109 | Illegales Straßenrennen | Misdemeanor | $3.000 | 15 Min. | FS |
| VC 23152 | Fahren unter Alkohol oder Drogen (DUI) | Misdemeanor | $2.500 | 15 Min. | FS |
| VC 2800.2 | Flucht vor der Polizei mit Gefährdung anderer | Felony | $7.500 | 35 Min. | FS |
| VC 20001 | Unfallflucht mit Verletzten | Felony | $10.000 | 45 Min. | FS |

## Öffentliche Ordnung

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 415 | Ruhestörung / Störung der öffentlichen Ordnung | Infraction | $300 | – |  |
| PC 647f | Öffentliche Trunkenheit | Infraction | $250 | – |  |
| PC 602 | Hausfriedensbruch / unbefugtes Betreten | Misdemeanor | $1.000 | 5 Min. |  |
| PC 594 | Sachbeschädigung, Vandalismus, Graffiti | Misdemeanor | $1.000 | 5 Min. | zusätzlich Schadensersatz per Rechnung |
| PC 422 | Bedrohung | Misdemeanor | $2.000 | 10 Min. |  |
| PC 148 | Widerstand gegen / Behinderung von Beamten | Misdemeanor | $2.500 | 15 Min. |  |
| PC 148.9 | Falsche Angaben zur Identität gegenüber der Polizei | Misdemeanor | $1.500 | 10 Min. |  |
| PC 148.3 | Missbrauch des Notrufs | Misdemeanor | $2.000 | 10 Min. |  |
| PC 166 | Verstoß gegen eine gerichtliche Anordnung | Misdemeanor | $2.000 | 10 Min. |  |

## Gewalt

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 240 | Tätlicher Angriff ohne Verletzung (Assault) | Misdemeanor | $1.500 | 10 Min. |  |
| PC 242 | Körperverletzung (Battery) | Misdemeanor | $2.500 | 15 Min. |  |
| PC 236 | Freiheitsberaubung | Misdemeanor | $3.000 | 20 Min. |  |
| PC 243b | Körperverletzung an Polizei oder Rettungskräften | Felony | $7.500 | 40 Min. |  |
| PC 245 | Angriff mit tödlicher Waffe | Felony | $10.000 | 45 Min. |  |
| PC 207 | Entführung | Felony | $15.000 | 60 Min. |  |
| PC 210.5 | Geiselnahme | Felony | $20.000 | 75 Min. |  |
| PC 192 | Totschlag | Felony | $20.000 | 75 Min. |  |
| PC 664/187 | Versuchter Mord | Felony | $25.000 | 90 Min. |  |
| PC 187 | Mord | Felony | $50.000 | 120 Min. |  |

## Eigentum

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 488 | Diebstahl (Wert bis $950) | Misdemeanor | $1.000 | 5 Min. |  |
| PC 496 | Hehlerei (Ankauf gestohlener Ware) | Misdemeanor | $2.500 | 15 Min. |  |
| PC 487 | Schwerer Diebstahl (Wert über $950) | Felony | $5.000 | 30 Min. |  |
| VC 10851 | Fahrzeugdiebstahl | Felony | $6.000 | 30 Min. |  |
| PC 470 | Urkundenfälschung | Felony | $5.000 | 30 Min. |  |
| PC 503 | Unterschlagung / Veruntreuung | Felony | $5.000 | 30 Min. |  |
| PC 459 | Einbruch | Felony | $7.500 | 35 Min. |  |
| PC 211 | Raub / Ladenüberfall | Felony | $10.000 | 45 Min. |  |
| PC 211a | Bewaffneter Raub auf Bank oder Juwelier | Felony | $25.000 | 75 Min. |  |

## Waffen

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 417 | Ziehen oder Vorzeigen einer Waffe zur Einschüchterung | Misdemeanor | $2.500 | 15 Min. | WS |
| PC 25400 | Tragen einer Schusswaffe ohne Waffenschein | Misdemeanor | $3.000 | 15 Min. | Waffe beschlagnahmen |
| PC 29800 | Waffenbesitz trotz Verbot / illegale Waffe | Felony | $7.500 | 35 Min. | WS, Waffe beschlagnahmen |
| PC 246 | Schüsse auf bewohnte Gebäude oder Fahrzeuge | Felony | $10.000 | 45 Min. | WS |
| PC 30605 | Besitz einer Kriegswaffe (vollautomatisch) | Felony | $15.000 | 60 Min. | WS, Waffe beschlagnahmen |
| PC 26500 | Illegaler Waffenhandel | Felony | $15.000 | 60 Min. | WS |

## Drogen (Health & Safety Code)

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| HS 11357 | Cannabis über der erlaubten Menge (Eigenbedarf) | Infraction | $500 | – | Cannabis beschlagnahmen |
| HS 11350 | Besitz harter Drogen (Kokain u. a.) | Misdemeanor | $2.500 | 15 Min. | Drogen beschlagnahmen |
| HS 11358 | Illegaler Cannabis-Anbau | Misdemeanor | $4.000 | 20 Min. | Pflanzen vernichten |
| HS 11359 | Cannabis-Besitz zum Verkauf | Misdemeanor | $3.000 | 20 Min. | Drogen beschlagnahmen |
| HS 11351 | Besitz harter Drogen zum Verkauf | Felony | $10.000 | 45 Min. | Drogen beschlagnahmen |
| HS 11352 | Handel mit / Transport harter Drogen | Felony | $15.000 | 60 Min. | Drogen beschlagnahmen |
| HS 11379.6 | Herstellung von Drogen (Labor) | Felony | $20.000 | 75 Min. | Labor räumen, Ware beschlagnahmen |

## Staat, Justiz und Geld

| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |
|---|---|---|---:|---:|---|
| PC 32 | Begünstigung (Hilfe nach der Tat) | Misdemeanor | $2.500 | 15 Min. |  |
| PC 538d | Sich als Polizist ausgeben | Misdemeanor | $3.000 | 20 Min. |  |
| PC 67 | Bestechung eines Beamten | Felony | $10.000 | 40 Min. |  |
| PC 4532 | Flucht aus Haft oder Gewahrsam | Felony | $10.000 | 45 Min. |  |
| PC 186.10 | Geldwäsche | Felony | $15.000 | 45 Min. | Schwarzgeld beschlagnahmen |
| PC 186.22 | Bandenkriminalität (Tat für eine Gang, zusätzlich) | Felony | $10.000 | 30 Min. |  |
