# Kriminalität (`ds_krimi`)

Ziel laut `docs/WIRTSCHAFT.md`: Kriminalität lohnt sich mehr als ein legaler Job (Erwartungswert ca. $4.000–8.000 pro Stunde), aber mit echtem Risiko: Alarm an die Polizei, Beschlagnahme, Haft. Fast jede Straftat braucht eine **Mindestanzahl Polizisten im Dienst** (`Config.Polizei`).

## Grundlagen

- **Schwarzgeld** (Item `black_money`, 1 Stück = $1): Beute aus Straftaten. Nicht als Bargeld nutzbar, die Polizei kann es bei einer Durchsuchung beschlagnahmen. Beim Respawn im Krankenhaus geht es verloren (wie alle illegalen Items, `ds_medical`).
- **Geldwäsche:** beim Geldwäscher (NPC). Er nimmt **30 % Gebühr** und höchstens **$25.000 pro Tag und Charakter**. Das Zählen dauert etwa 4 Sekunden je $1.000. Ein Abbruch gibt das Schwarzgeld zurück.
- **Ware unter der Hand:** Der Geldwäscher verkauft gegen **Schwarzgeld** Cannabis-Samen ($150, max. 10 pro Tag), Kokain-Ziegel ($6.500, max. 2) und den Laptop mit Hacking-Tool ($14.000, max. 1). Die Tageslimits gelten je Charakter (`Config.Waesche.ware`). Das Startkapital für Kriminelle kommt also aus Ladenraub oder dem Hehler.
- **Alarm:** Straftaten melden sich als Einsatz bei der Polizei: Leitstelle, MDT und Handy-App „Dienste“, mit Adresse aus `ds_karte`.

- **Gangs:** Im eigenen Gang-Gebiet bringen Drogen mehr und Passanten rufen seltener die Polizei – siehe `docs/GANGS.md`.

## Orte setzen (Team)

`/krimi` (ACE `command.krimi`, Standard `group.admin`) öffnet das Menü:
- **Geldwäscher:** Hinstellen und in die Richtung blicken, in die der NPC schauen soll. Gute Orte sind z. B. Hinterhöfe, ein Waschsalon oder ein Hafenbüro.
- **Hehler-Abgabe:** Hier liefert man gestohlene Fahrzeuge ab.
- **Bank:** Am Hacking-Panel neben der Tresortür stehen, dann im Unterpunkt die **Schließfächer** setzen.

## Drogen

| Schritt | Ablauf |
|---|---|
| Anbau | **Cannabis-Samen** (Geldwäscher) benutzen: Nur draußen auf Boden möglich, höchstens 6 Pflanzen je Spieler. Die Pflanze wächst nur mit Wasser (Item `water`, reicht 25 Min.) und ist in 60 Min. erntereif, mit **Dünger** (YouTool) 25 % schneller und mit mehr Ertrag. Nach 45 Min. ohne Wasser vertrocknet sie. Die Ernte bringt 8–14 g Blüten, mit Dünger 4 g mehr, und mit 50 % Chance einen neuen Samen. |
| Abpacken | **Feinwaage** (YouTool) benutzen: 5 g + 1 Tütchen ergeben 1 Tüte Gras. Aus 1 Kokain-Ziegel (Geldwäscher), 2 Backpulver und 25 Tütchen werden 25 Tüten Kokain. Tütchen und Backpulver gibt es im 24/7. |
| Verkauf | **Target-Auge an einem Passanten** → „Etwas anbieten“. Etwa 65 % kaufen 1–3 Tüten (Gras $45–75, Kokain $95–160 je Tüte) und zahlen in Schwarzgeld. Etwa 12 % rufen stattdessen die Polizei; der Alarm kommt nach 8–20 s. Jede Person fragt man nur einmal, ab 1 Polizist im Dienst. |
| Polizei | Pflanzen lassen sich mit dem Target-Auge „ausreißen / sicherstellen“. Drogen und Schwarzgeld beschlagnahmt die Polizei über die Durchsuchung (Inventar). |

Pflanzen werden in `ds_krimi_pflanzen` gespeichert und überstehen einen Neustart.

## Ladenraub

| Ziel | Ablauf |
|---|---|
| **Kasse** (24/7, Tankstellen usw., Modelle `prop_till_*`) | Mit einer **Schusswaffe in der Hand** → Target-Auge an der Kasse → „Kasse ausrauben“. Das Leeren dauert 20 s und bringt **$400–1.200** Schwarzgeld. Der stille Alarm erreicht die Polizei nach 5–20 s. Danach ist dieselbe Kasse 30 Min. leer. Ab 2 Polizisten im Dienst. |
| **Tresor** (`prop_ld_int_safe_01`, `p_v_43_safe_s`, z. B. im Hinterzimmer) | Mit **Bohrmaschine** (YouTool) → „Tresor aufbohren“. Zuerst kommt ein Geschicklichkeitstest (Bohrer nicht überhitzen), dann 25 s Bohren. Beute **$2.500–6.000**, Alarm wie oben, danach 60 Min. Sperre. Ab 3 Polizisten. Schlägt der Test fehl, ist der Versuch verbraucht und der Alarm trotzdem ausgelöst. |

Wird abgebrochen oder entfernt man sich, ist die Beute weg.

## Fahrzeug-Hehler

1. Am **Hehler** (NPC an der Hehler-Abgabe, Ort per `/krimi`) einen Auftrag holen. Er nennt ein gesuchtes Modell, setzt einen Wegpunkt zur Abgabe und gibt dir 40 Minuten Zeit. Ab 1 Polizist im Dienst.
2. Das Fahrzeug stehlen: **Knacken mit Dietrich** (Target-Auge) und **Kurzschließen** gibt es schon in `ds_vehiclekeys`.
3. An der Abgabe im Fahrzeug **[E]** drücken. Bezahlt werden **12 % des Autohauspreises × Zustand**, mindestens $1.500 und höchstens $15.000, in Schwarzgeld. Danach 20 Minuten Pause.
4. Angenommen werden nur Fahrzeuge von der Straße. **Zugelassene Fahrzeuge von Spielern nimmt der Hehler nicht** („viel zu heiß“). So verliert niemand sein Auto endgültig.

## Bankraub (Fleeca)

1. Team: `/krimi` → „Bank“ am Hacking-Panel neben der Tresortür setzen, danach im Unterpunkt die Schließfächer.
2. Mit **Laptop mit Hacking-Tool** (`hackgeraet`) am Panel → „Sicherheitssystem hacken“. Der Alarm geht sofort an die Polizei, ab 4 Polizisten im Dienst. Minispiel: `mhacking`, ohne die Ressource ein Geschicklichkeitstest.
3. Erfolg: Das Zeitschloss öffnet die Tresortür nach 60 s, für alle sichtbar. Sie bleibt 15 Min. offen, danach ist die Bank 2 Std. gesperrt. Fehlversuch: 2 Min. Sperre, mit 50 % Chance ist der Laptop kaputt.
4. Schließfächer mit **Bohrmaschine** aufbohren: 30 s, je **$3.000–6.000** Schwarzgeld. Jedes Fach gibt es einmal.

Den Laptop verkauft der Geldwäscher.

## Juwelierraub (Vangelico)

1. Team: `/krimi` → „Juwelier“ in der Mitte des Ladens setzen (Name, z. B. „Vangelico Rockford Hills“), danach im Unterpunkt **jede Vitrine**: direkt davorstellen, die Vitrine ansehen, „Vitrine hier hinzufügen“. Funktioniert mit jeder Juwelier-Map (auch FM).
2. Mit **Waffe in der Hand** (Schusswaffe oder Nahkampfwaffe – mit Fäusten geht Panzerglas nicht) per Target-Auge „Vitrine einschlagen“: Glassplitter, Ausräum-Animation, 5,5 s je Vitrine.
3. **Die erste Vitrine löst den Alarm aus:** Original-Alarmsirene im Laden (3 Min.), Einsatz bei der Polizei nach 4–12 s (Glasbruchmelder). Ab **3 Polizisten** im Dienst (`Config.Polizei.juwelier`). Solange die Sirene läuft, kann die Crew weitere Vitrinen leeren; danach ist der Laden für 2 Std. leer (Vitrinen werden ersetzt).
4. Beute je Vitrine (Chance): Diamantring 70 % (1–4), Goldkette 60 % (1–3), Luxusuhr 35 %, loser Diamant 12 %. Im Schnitt etwa $1.500 Hehler-Wert je Vitrine.
5. **Verkauf beim Hehler** (gleicher NPC wie bei den Fahrzeugen): „Schmuck anbieten“ – Diamantring $120–260, Goldkette $250–450, Luxusuhr $900–1.400, Diamant $2.500–4.000 je Stück, in **Schwarzgeld**, höchstens $40.000 pro Tag und Charakter.

Schmuck ist Diebesgut: geht beim Respawn im Krankenhaus verloren und kann von der Polizei beschlagnahmt werden. Bei Original-Vitrinen (GTA-Modelle `des_jewel_cab*`) erscheinen eingeschlagene Vitrinen zerbrochen; eigene Map-Modelle bleiben optisch heil.
