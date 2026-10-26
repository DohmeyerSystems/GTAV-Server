Config = {}

-- Einsatzfahrzeuge (Fahrzeugklasse). Scanner und Kontrolle nur hier, nur Polizei im Dienst, Fahrer oder Beifahrer.
Config.Fahrzeugklassen = { [18] = true }

-- Tasten (änderbar in den FiveM-Tastenbelegungen). Zusätzlich im Radialmenü (Z) unter „Streife“.
Config.Tasten = {
    scanner = 'NUMPAD5',     -- Kennzeichen-Scanner an/aus
    abfrage = 'NUMPAD8',     -- Kennzeichen (letzter Treffer, sonst vorn) im MDT abfragen
    kontrolle = 'NUMPAD9',   -- Verkehrskontrolle starten/beenden
}

-- Kennzeichen-Scanner (ALPR): je eine Kamera vorn und hinten
Config.Scanner = {
    reichweite = 35.0,       -- Meter
    kegel = 0.94,            -- Öffnungswinkel als Kosinus (0.94 ≈ ±20°)
    intervall = 300,         -- ms zwischen zwei Messungen
    merken = 90,             -- Sekunden: dasselbe Kennzeichen wird so lange nicht erneut abgefragt
    maxProSekunde = 6,       -- Abfragen je Beamter und Sekunde (Server-Schutz)
    -- Diebstahl wird erst nach einer Weile gemeldet: Carjacking ruft das Opfer schnell an, ein geparktes Auto fällt später auf
    gestohlenNach = { carjacking = 60, kurzgeschlossen = 600 },
    ton = 0.4,               -- Lautstärke des Treffer-Tons (0 = aus)
}

-- Verkehrskontrolle
Config.Kontrolle = {
    abstand = 30.0,          -- Fahrzeug vor dir bis zu dieser Entfernung (sonst das nächste im Umkreis von 12 m)
    ergebnisse = { 'Ohne Beanstandung', 'Mündliche Verwarnung', 'Bußgeld', 'Festnahme', 'Fahrzeug sichergestellt', 'Abgebrochen' },
}
