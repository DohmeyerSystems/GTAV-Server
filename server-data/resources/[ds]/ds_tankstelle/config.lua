Config = {}

-- Kraftstoffe und Preise (pro Liter bzw. kWh)
Config.Sorten = {
    e10 = { label = 'Super E10', einheit = 'L', preis = 1.79, art = 'benzin' },
    superplus = { label = 'Super Plus', einheit = 'L', preis = 1.95, art = 'benzin' },
    diesel = { label = 'Diesel', einheit = 'L', preis = 1.69, art = 'diesel' },
    strom = { label = 'Schnellladen', einheit = 'kWh', preis = 0.59, art = 'strom' },
}

-- Zapfgeschwindigkeit pro Sekunde (echte Zapfsäule ca. 35 L/min; Schnelllader ca. 150 kW, hier etwas schneller)
Config.Rate = { L = 0.6, kWh = 1.2 }

-- Tankgröße (Liter) bzw. Akku (kWh) je Fahrzeugklasse
Config.Tank = {
    [0] = 45, [1] = 55, [2] = 70, [3] = 55, [4] = 65, [5] = 60, [6] = 60, [7] = 70, [8] = 15, [9] = 75,
    [10] = 300, [11] = 90, [12] = 80, [13] = 0, [14] = 200, [15] = 0, [16] = 0, [17] = 250, [18] = 70,
    [19] = 200, [20] = 400, [21] = 0, [22] = 100,
}
Config.Akku = 75 -- kWh für Elektroautos

-- Diesel-Fahrzeuge: diese Klassen (Industrie, Nutzfahrzeuge, Transporter, Busse, Lkw) und einzelne Modelle
Config.DieselKlassen = { [10] = true, [11] = true, [12] = true, [17] = true, [20] = true }
Config.DieselModelle = { 'rebel', 'rebel2', 'bodhi2', 'sandking', 'sandking2', 'mesa', 'mesa3', 'granger', 'dubsta', 'dubsta2' }

-- Fehlbetankung: Motorschaden pro Sekunde bei laufendem Motor, bis der Tank abgepumpt ist (Mechaniker)
Config.Fehlbetankung = { schaden = 3.0 }
