Config = {}

-- Tasten (Standard). Jeder Spieler kann sie selbst ändern:
-- GTA-Einstellungen → Tastenbelegung → FiveM
Config.Keys = {
    engine = 'G',          -- Motor an/aus (Fahrer, mit Schlüssel)
    seatbelt = 'B',        -- Anschnallen / Abschnallen
    indicatorLeft = 'LEFT',   -- Blinker links (Pfeiltaste)
    indicatorRight = 'RIGHT', -- Blinker rechts (Pfeiltaste)
    hazard = 'DOWN',       -- Warnblinker (Pfeiltaste runter)
    window = 'UP',         -- eigenes Fenster hoch/runter (Pfeiltaste hoch)
    licht = 'H',           -- Licht: aus → Abblendlicht → Fernlicht (geht auch bei Motor aus – verbraucht dann Batterie)
}

-- Sicherheitsgurt: ohne Gurt fliegt man bei einem harten Aufprall aus dem Fahrzeug
Config.Seatbelt = {
    ejectMinSpeed = 16.0,   -- m/s vor dem Aufprall (~58 km/h)
    ejectDelta = 10.0,      -- Geschwindigkeitsverlust in einem Moment (m/s), ab dem es ein Aufprall ist
    blockExit = true,       -- angeschnallt kann man nicht einfach aussteigen ([F] → Hinweis)
    -- Fahrzeugklassen ohne Gurt: 8 Motorräder, 13 Fahrräder, 14 Boote, 15 Helis, 16 Flugzeuge, 21 Züge
    noBeltClasses = { [8] = true, [13] = true, [14] = true, [15] = true, [16] = true, [21] = true },
}

-- Von außen: Türen/Motorhaube/Kofferraum nur, wenn das Fahrzeug aufgeschlossen ist
Config.OutsideDistance = 2.5
