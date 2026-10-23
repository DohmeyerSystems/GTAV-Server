# Kriminalität (`ds_krimi`)

Ziel laut `docs/WIRTSCHAFT.md`: Kriminalität lohnt sich mehr als ein legaler Job (Erwartungswert ca. $4.000–8.000 pro Stunde), aber mit echtem Risiko: Alarm an die Polizei, Beschlagnahme, Haft. Fast jede Straftat braucht eine **Mindestanzahl Polizisten im Dienst** (`Config.Polizei`).

## Grundlagen

- **Schwarzgeld** (Item `black_money`, 1 Stück = $1): Beute aus Straftaten. Nicht als Bargeld nutzbar, die Polizei kann es bei einer Durchsuchung beschlagnahmen. Beim Respawn im Krankenhaus geht es verloren (wie alle illegalen Items, `ds_medical`).
- **Geldwäsche:** beim Geldwäscher (NPC). Er nimmt **30 % Gebühr** und höchstens **$25.000 pro Tag und Charakter**. Das Zählen dauert etwa 4 Sekunden je $1.000. Ein Abbruch gibt das Schwarzgeld zurück.
- **Einstieg:** Der Geldwäscher verkauft auch den **USB-Stick (Tails)** für $1.500 bar. Mit ihm im Inventar erscheint im Handy die **Darknet-App**.
- **Alarm:** Straftaten melden sich als Einsatz bei der Polizei: Leitstelle, MDT und Handy-App „Dienste“, mit Adresse aus `ds_karte`.

## Orte setzen (Team)

`/krimi` (ACE `command.krimi`, Standard `group.admin`) öffnet das Menü:
- **Geldwäscher:** Hinstellen und in die Richtung blicken, in die der NPC schauen soll. Gute Orte sind z. B. Hinterhöfe, ein Waschsalon oder ein Hafenbüro.
- **Hehler-Abgabe:** Hier liefert man gestohlene Fahrzeuge ab.
- **Toter Briefkasten:** Hier holt man Darknet-Lieferungen ab. Mehrere Orte sind besser, dann wird zufällig einer gewählt.
- **Bank:** Am Hacking-Panel neben der Tresortür stehen, dann im Unterpunkt die **Schließfächer** setzen.

## Drogen

| Schritt | Ablauf |
|---|---|
| Anbau | **Cannabis-Samen** (Darknet) benutzen: Nur draußen auf Boden möglich, höchstens 6 Pflanzen je Spieler. Die Pflanze wächst nur mit Wasser (Item `water`, reicht 25 Min.) und ist in 60 Min. erntereif, mit **Dünger** (YouTool) 25 % schneller und mit mehr Ertrag. Nach 45 Min. ohne Wasser vertrocknet sie. Die Ernte bringt 8–14 g Blüten, mit Dünger 4 g mehr, und mit 50 % Chance einen neuen Samen. |
| Abpacken | **Feinwaage** (YouTool) benutzen: 5 g + 1 Tütchen ergeben 1 Tüte Gras. Aus 1 Kokain-Ziegel (Darknet), 2 Backpulver und 25 Tütchen werden 25 Tüten Kokain. Tütchen und Backpulver gibt es im 24/7. |
| Verkauf | **Target-Auge an einem Passanten** → „Etwas anbieten“. Etwa 65 % kaufen 1–3 Tüten (Gras $45–75, Kokain $95–160 je Tüte) und zahlen in Schwarzgeld. Etwa 12 % rufen stattdessen die Polizei; der Alarm kommt nach 8–20 s. Jede Person fragt man nur einmal, ab 1 Polizist im Dienst. |
| Polizei | Pflanzen lassen sich mit dem Target-Auge „ausreißen / sicherstellen“. Drogen und Schwarzgeld beschlagnahmt die Polizei über die Durchsuchung (Inventar). |

Pflanzen werden in `ds_krimi_pflanzen` gespeichert und überstehen einen Neustart.
