Config = {}

-- Team-Recht für /gangs (Versteck setzen, Einfluss zurücksetzen). Anträge werden im Admin-Tablet (F10) bearbeitet.
Config.Recht = 'group.admin'

---------------------------------------------------------------------------
-- Gangs
---------------------------------------------------------------------------

-- Ränge (Qbox-Gang-Grades). Rang 3 ist der Boss; „verwalten“ = einladen und rauswerfen (niedrigere Ränge)
Config.Raenge = {
    [0] = { name = 'Anwärter' },
    [1] = { name = 'Mitglied' },
    [2] = { name = 'Rechte Hand', verwalten = true },
    [3] = { name = 'Boss', verwalten = true, isboss = true, bankAuth = true },
}
Config.BossRang = 3

Config.Antrag = {
    nameMin = 3, nameMax = 30,
    kuerzelMin = 2, kuerzelMax = 5,   -- erscheint als Graffiti-Tag
    konzeptMin = 150,                 -- Zeichen: Hintergrund, Ziele, Auftreten
    sperreTage = 3,                   -- nach Ablehnung erst wieder nach X Tagen
}
Config.MaxMitglieder = 20
Config.EinladungStunden = 24

-- Gang-Farben (Blip-Farbe für Gebiete, Tag-Farbe)
Config.Farben = {
    { key = 'gruen', label = 'Grün', hex = '#2fbf4a', blip = 2 },
    { key = 'lila', label = 'Lila', hex = '#9b4dd6', blip = 27 },
    { key = 'gelb', label = 'Gelb', hex = '#f2c418', blip = 5 },
    { key = 'blau', label = 'Blau', hex = '#2f7fe0', blip = 3 },
    { key = 'rot', label = 'Rot', hex = '#d6312f', blip = 1 },
    { key = 'orange', label = 'Orange', hex = '#f07c19', blip = 17 },
    { key = 'tuerkis', label = 'Türkis', hex = '#1fc2b8', blip = 15 },
    { key = 'pink', label = 'Pink', hex = '#e84fa6', blip = 8 },
    { key = 'weiss', label = 'Weiß', hex = '#f2f2f2', blip = 0 },
    { key = 'schwarz', label = 'Schwarz', hex = '#2a2a2a', blip = 40 },
}

---------------------------------------------------------------------------
-- Gebiete: GTA-Stadtteile (Zonen aus ds_karte). Nur diese Stadtteile können besetzt werden.
---------------------------------------------------------------------------
Config.Gebiete = {
    -- Süd-Los Santos
    'DAVIS', 'STRAW', 'CHAMH', 'RANCHO', 'BANNING',
    -- Ost-Los Santos
    'CYPRE', 'EBURO', 'MURRI', 'LMESA', 'MIRR', 'EAST_V',
    -- Hafen / Innenstadt-Rand
    'ELYSIAN', 'TEXTI', 'KOREAT',
    -- West
    'VESP', 'VCANA', 'BEACH', 'DELPE',
    -- Blaine County
    'SANDY', 'GRAPES', 'PALETO', 'SLAB', 'HARMO',
}

Config.Einfluss = {
    max = 100,              -- Summe aller Gangs je Gebiet höchstens 100
    besitzAb = 40,          -- ab diesem Einfluss (und als Stärkste) gehört der Gang das Gebiet
    verdraengen = 0.5,      -- jeder Gewinn senkt die anderen Gangs um diesen Anteil davon
    verkauf = 1.0,          -- je verkauftem Stück Drogen im Gebiet
    praesenz = 0.4,         -- je Mitglied im Gebiet und Intervall
    praesenzMax = 3,        -- höchstens so viele Mitglieder zählen gleichzeitig
    praesenzMinuten = 5,
    ausschalten = 3.0,      -- gegnerisches Mitglied im Gebiet bewusstlos gemacht
    ausschaltenSperre = 30, -- Minuten: dasselbe Opfer zählt erst danach wieder
    tag = 5.0,              -- neues Graffiti
    tagEntfernt = 5.0,      -- eigenes Graffiti wurde entfernt/übersprüht
    tagHalten = 0.5,        -- je bestehendem Graffiti pro Stunde (hält das Gebiet)
    verfall = 2.0,          -- Punkte pro Stunde, die jede Gang in jedem Gebiet verliert
}

-- Boni im eigenen Gebiet (ds_krimi Straßenverkauf)
Config.Boni = {
    preis = 1.20,           -- +20 % Verkaufspreis
    polizeiRuf = 0.5,       -- Passanten rufen nur halb so oft die Polizei
}

-- Gebiete auf der Karte: nur für Gangmitglieder (true = alle Spieler sehen die Gebiete)
Config.KarteFuerAlle = false

---------------------------------------------------------------------------
-- Graffiti
---------------------------------------------------------------------------
Config.Graffiti = {
    item = 'spraydose',              -- 1 Dose = 1 Tag
    entferner = 'graffiti_entferner', -- Reiniger (Verbrauch: 1 je Tag)
    entfernerJobs = { police = true }, -- im Dienst ohne Reiniger
    dauer = 12000, entfernenDauer = 15000,
    maxJeGangGebiet = 4,             -- Tags je Gang und Gebiet
    abstand = 6.0,                   -- Mindestabstand zwischen zwei Tags
    reichweite = 2.5,                -- Abstand zur Wand beim Sprühen
    haltbarTage = 14,                -- danach verblasst ein Tag
    breite = 2.2, hoehe = 1.1,       -- Größe in Metern
    sicht = 45.0,                    -- Zeichenentfernung
    drehung = 0.0,                   -- Korrektur in Grad, falls Tags verdreht an der Wand erscheinen
    polizeiRuf = 0.15,               -- Chance, dass ein Anwohner die Polizei ruft
}

---------------------------------------------------------------------------
-- Versteck: Lager und Kasse (Team setzt den Ort mit /gangs)
---------------------------------------------------------------------------
Config.Versteck = {
    slots = 60,
    gewicht = 600000,
    kasseAuszahlen = 2,      -- ab diesem Rang (Rechte Hand)
}
Config.Schwarzgeld = 'black_money'

---------------------------------------------------------------------------
-- Crew-Tablet (Item): Verwaltung für Mitglieder – Übersicht, Mitglieder/Ränge, Gebiete, Kasse, Ansagen.
-- Das Handy (Crew-App) zeigt nur noch Kurzinfo, Einladungen und den Gründungsantrag.
---------------------------------------------------------------------------
Config.Tablet = {
    item = 'crew_tablet',
    itemNoetig = false,      -- false: App „Crew“ im Haupt-Tablet (ds_tablet) für jedes Mitglied; true: nur mit verschlüsseltem Crew-Tablet (Item) im Inventar
    einladenAbstand = 3.0,   -- „Person neben mir einladen“: höchstens so weit weg (Meter)
    ansageMax = 300,         -- Zeichen je Ansage
    ansagenAnzeigen = 15,    -- so viele Ansagen zeigt das Tablet
    buchungenAnzeigen = 40,
}
