Config = {}

-- Postleitzahlen: data/plz.json (GTA-Zone → PLZ, Ort, Stadtteil). Zonen ohne Eintrag (z. B. Meer) haben keine PLZ.

-- Kartenbereich (Weltkoordinaten), deckt Los Santos und Blaine County samt Küste ab
Config.Bereich = { x0 = -4200.0, y0 = -4300.0, x1 = 4700.0, y1 = 8300.0 }

-- Kartenscan (/kartescan, nur Team): liest Straßen, Zonen, Land/Wasser und Höhen aus dem Spiel
Config.Scan = {
    recht = 'group.admin',
    strassenRaster = 20,  -- m: Abstand der Abfragepunkte für Straßenknoten
    rasterFein = 50,      -- m: Raster für Zonen, Land/Wasser und Höhe
    block = 500,          -- m: Blockgröße für das Laden der Straßendaten
    timeout = 4000,       -- ms: so lange auf Straßendaten eines Blocks warten (danach wird der Block angeflogen)
}

-- Hausnummern (aus den Scandaten): je Straßenseite alle „abstand“ Meter eine Nummer, links ungerade, rechts gerade.
-- Die Zählung beginnt am Straßenende, das dem nächsten Ortszentrum am nächsten liegt.
Config.Hausnummern = {
    abstand = 15,
    maxEntfernung = 70, -- m: weiter weg von jeder Straße gibt es keine Hausnummer
    zentren = {
        vec2(215.0, -920.0),    -- Los Santos (Legion Square)
        vec2(1850.0, 3700.0),   -- Sandy Shores
        vec2(-150.0, 6350.0),   -- Paleto Bay
        vec2(1690.0, 4820.0),   -- Grapeseed
        vec2(590.0, 2740.0),    -- Harmony
        vec2(-3150.0, 1100.0),  -- Chumash
    },
}

-- Wegpunkt per /plz <Nummer>
Config.PlzBefehl = 'plz'
Config.AdresseBefehl = 'adresse'
