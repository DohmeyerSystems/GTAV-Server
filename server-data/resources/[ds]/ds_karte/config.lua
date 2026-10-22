Config = {}

-- Postleitzahlen: data/plz.json (GTA-Zone → PLZ, Ort, Stadtteil). Zonen ohne Eintrag (z. B. Meer) haben keine PLZ.

-- Kartenbereich (Weltkoordinaten), deckt Los Santos und Blaine County samt Küste ab
Config.Bereich = { x0 = -4200.0, y0 = -4300.0, x1 = 4700.0, y1 = 8300.0 }

-- Kartenscan (/kartescan, nur Team): liest Straßen, Zonen, Land/Wasser und Höhen aus dem Spiel
Config.Scan = {
    recht = 'group.admin',
    strassenRaster = 20,  -- m: Abstand der Abfragepunkte für Straßenknoten
    rasterFein = 50,      -- m: Raster für Zonen, Land/Wasser und Höhe
    block = 800,          -- m: Blockgröße für das Laden der Straßendaten
    timeout = 6000,       -- ms: so lange auf Straßendaten eines Blocks warten
}

-- Wegpunkt per /plz <Nummer>
Config.PlzBefehl = 'plz'
Config.AdresseBefehl = 'adresse'
