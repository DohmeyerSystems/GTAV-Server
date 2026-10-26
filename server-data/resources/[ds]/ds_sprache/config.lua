Config = {}

-- Megafon / Bühnen-Mikrofon: Taste halten (änderbar in den FiveM-Tastenbelegungen)
Config.Taste = 'PAGEDOWN'

-- Megafon im Einsatzfahrzeug (Fahrzeugklasse 18), Fahrer und Beifahrer
Config.Megafon = {
    reichweite = 60.0,          -- Meter
    klassen = { [18] = true },  -- Einsatzfahrzeuge
    -- Rückmeldung nur für den Sprecher (auch beim Bühnen-Mikrofon): Klicken beim Drücken/Loslassen, Rauschen solange gehalten.
    -- Lautstärke 0–1, 0 = aus. Die eigene Stimme hört man nicht (FiveM/Mumble gibt sie nicht zurück).
    klang = { klick = 0.35, rauschen = 0.05 },
}

-- Bühnen-Mikrofone (Team: /buehne). Standard-Reichweite und Stehbereich in Metern
Config.Buehne = { reichweite = 50.0, radius = 2.0, recht = 'group.admin' }

-- Gedämpft hören (Zuhörer-Sicht): Lautstärke 0–1 für Stimmen hinter Scheibe/Wand
Config.Gedaempft = {
    lautstaerke = 0.55,
    nur = 30.0,   -- nur Sprecher in dieser Entfernung prüfen (Meter)
}

-- Zustände des Sprechers
Config.Knebel = { reichweite = 1.5 }   -- geknebelt: nur noch gedämpftes Murmeln direkt daneben
Config.Stumm = { reichweite = 0.3 }    -- bewusstlos oder unter Wasser: praktisch niemand hört etwas

-- Reichweiten-Kreis: beim Umschalten der Sprechlautstärke (Taste ^) und beim Megafon/Mikrofon
Config.Kreis = {
    dauer = 2500,               -- ms, wie lange der Kreis nach dem Umschalten sichtbar bleibt
    farbe = { 255, 122, 69 },   -- Akzent Sunset
    alpha = 90,
    hoehe = 1.2,                -- Höhe der Kreiswand in Metern
}
