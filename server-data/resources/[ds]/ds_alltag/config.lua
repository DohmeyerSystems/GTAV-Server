Config = {}

-- Werte 0–100. Hygiene: 100 = frisch geduscht. Blase: 0 = leer, 100 = Malheur.
Config.Hygiene = {
    proMinute = 0.35,       -- normal (~4,5 Std. von 100 auf 0)
    anstrengung = 0.6,      -- zusätzlich je Minute Sprinten/Schwimmen
    hinweis = 40,           -- Hinweis „du solltest duschen“
    stinkt = 20,            -- darunter: Fliegen um die Figur (für alle sichtbar), Stress steigt
    stressProIntervall = 2, -- Stress alle 5 Minuten, solange man stinkt
}

Config.Blase = {
    proMinute = 0.5,        -- ~3 Std. von 0 auf 100
    getraenk = 12,          -- je Getränk (Items mit Durst-Wert)
    hinweis = 70,
    dringend = 90,          -- ab hier kein Sprinten mehr
}

-- Aktionen: dauer in ms; hygiene = neuer Mindestwert bzw. Zuwachs; blase = neuer Wert; stress = Abzug
Config.Aktionen = {
    toilette = { label = 'Toilette benutzen', icon = 'toilet', dauer = 15000, blase = 0, hygieneMinus = 2 },
    waschbecken = { label = 'Hände & Gesicht waschen', icon = 'hands-bubbles', dauer = 6000, hygienePlus = 15, hygieneMax = 70 },
    dusche = { label = 'Duschen', icon = 'shower', dauer = 20000, hygiene = 100, stress = 10, sauber = true },
    badewanne = { label = 'Baden', icon = 'bath', dauer = 35000, hygiene = 100, stress = 25, sauber = true },
}

-- Öffentliche Toiletten und Duschen: ingame mit /alltag setzen (Team). Preis in $ (bar, sonst Konto).
Config.Recht = 'group.admin'
Config.Preise = { toilette = 1, dusche = 5 }
