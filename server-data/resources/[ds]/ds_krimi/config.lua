Config = {}

Config.Recht = 'group.admin' -- /krimi: Orte setzen (Geldwäscher, Hehler, Banken)
Config.Schwarzgeld = 'black_money'

-- Mindestanzahl Polizei im Dienst (ds_police), sonst ist die Straftat nicht möglich
Config.Polizei = {
    verkauf = 0,     -- Straßenverkauf von Drogen
    laden = 0,       -- Kasse im Laden
    tresor = 0,      -- Tresor im Laden
    hehler = 0,      -- Fahrzeug-Auftrag
    bank = 0,        -- Fleeca-Bank
    juwelier = 0,    -- Juwelier (Vangelico)
}

-- Geldwäsche beim Wäscher (NPC, Ort mit /krimi): Gebühr, Tageslimit je Charakter, Dauer
Config.Waesche = {
    gebuehr = 0.30,
    tageslimit = 25000,
    mindestens = 500,
    sekundenJe1000 = 4,
    ped = 'a_m_m_business_01',
    -- Ware unter der Hand: Bezahlung nur mit Schwarzgeld, Tageslimit je Charakter
    ware = {
        { item = 'cannabis_samen', preis = 150, tagesMax = 10 },
        { item = 'koks_ziegel', preis = 6500, tagesMax = 2 },
        { item = 'hackgeraet', preis = 14000, tagesMax = 1 },
    },
}

---------------------------------------------------------------------------
-- Drogen
---------------------------------------------------------------------------

Config.Pflanzen = {
    wachstumMin = 3,        -- Minuten bis zur Ernte (mit Wasser)
    wasserMin = 25,          -- so lange reicht eine Wassergabe (dann wächst sie nicht weiter)
    vertrocknetMin = 45,     -- so lange ohne Wasser → Pflanze stirbt
    duengerFaktor = 1.25,    -- schneller wachsen
    ernte = { 8, 14 },       -- Gramm Blüten
    duengerBonus = 4,
    maxJeSpieler = 6,
    maxGesamt = 200,
    abstand = 1.5,           -- Mindestabstand zwischen Pflanzen
    props = { 'bkr_prop_weed_01_small_01c', 'bkr_prop_weed_med_01b', 'bkr_prop_weed_lrg_01b' },
    wasserItem = 'water',
}

-- Abpacken mit der Feinwaage
Config.Abpacken = {
    { key = 'gras', label = 'Gras abpacken (5 g je Tütchen)', zutaten = { cannabis_knospe = 5, tuetchen = 1 }, ergebnis = 'gras_tuete', menge = 1, dauer = 2500, max = 20 },
    { key = 'koks', label = 'Kokain strecken und abpacken (1 Ziegel → 25 Tütchen)', zutaten = { koks_ziegel = 1, backpulver = 2, tuetchen = 25 }, ergebnis = 'koks_tuete', menge = 25, dauer = 20000, max = 4 },
}

-- Straßenverkauf an Passanten (Target-Auge an einer NPC-Person)
Config.Verkauf = {
    preise = { gras_tuete = { 45, 75 }, koks_tuete = { 95, 160 } },
    maxStueck = 3,
    annahme = 0.65,          -- Chance, dass die Person kauft
    polizeiRuf = 0.12,       -- Chance, dass sie stattdessen die Polizei ruft (auch bei Ablehnung)
    sperreSek = 8,           -- Mindestabstand zwischen zwei Verkäufen
}

---------------------------------------------------------------------------
-- Ladenraub: Kasse (mit Waffe in der Hand) und Tresor (knacken oder bohren)
---------------------------------------------------------------------------
Config.Laden = {
    kassen = { 'prop_till_01', 'prop_till_02', 'prop_till_03' },
    kasseBeute = { 400, 1200 },
    kasseDauer = 20000,
    kasseSperre = 1800,      -- Sekunden bis dieselbe Kasse wieder voll ist
    tresore = { 'prop_ld_int_safe_01', 'p_v_43_safe_s' },
    tresorBeute = { 2500, 6000 },
    tresorDauer = 25000,     -- mit Bohrmaschine
    tresorSperre = 3600,
    alarmVerzoegerung = { 5, 20 }, -- Sekunden bis der stille Alarm bei der Polizei ankommt
}

---------------------------------------------------------------------------
-- Fahrzeug-Hehler: Auftrag an der Hehler-Abgabe holen, gesuchtes Modell stehlen und abliefern
---------------------------------------------------------------------------
Config.Hehler = {
    ped = 'g_m_y_mexgoon_01',
    kategorien = { 'sports', 'sportsclassics', 'super', 'muscle', 'suvs', 'sedans', 'coupes' },
    anteil = 0.12,           -- Auszahlung = Anteil am Autohauspreis × Zustand
    min = 1500, max = 15000,
    minuten = 40,            -- Zeit für einen Auftrag
    sperreMin = 20,          -- Pause nach einem Auftrag
}

---------------------------------------------------------------------------
-- Bankraub (Fleeca): Panel hacken (Laptop), Tresortür öffnet nach einer Wartezeit, Schließfächer aufbohren
---------------------------------------------------------------------------
Config.Bank = {
    tuerModelle = { 'v_ilev_gb_vauldr', 'hei_prop_heist_sec_door' },
    tuerWinkel = -100.0,     -- Drehung der Tür beim Öffnen
    tuerSek = 60,            -- nach dem Hack öffnet sich die Tür (Zeitschloss)
    offenMin = 15,           -- danach schließt der Tresor wieder
    sperreMin = 120,         -- Bank danach gesperrt (Tresor leer)
    fehlversuchSperreSek = 120,
    laptopKaputtChance = 0.5, -- bei Fehlversuch
    beute = { 3000, 6000 },  -- je Schließfach
    beuteDauer = 30000,
    hack = { bloecke = 4, sekunden = 35 }, -- mhacking (falls vorhanden), sonst Geschicklichkeitstest
}

---------------------------------------------------------------------------
-- Juwelierraub (Vangelico): Vitrinen mit Waffe einschlagen, Alarm sofort, Schmuck beim Hehler verkaufen.
-- Juwelier und Vitrinen setzt das Team mit /krimi (funktioniert mit jeder Juwelier-Map).
---------------------------------------------------------------------------
Config.Juwelier = {
    dauer = 5500,             -- ms je Vitrine
    sperreMin = 120,          -- danach ist der Laden leer (Vitrinen werden ersetzt)
    alarmVerzoegerung = { 4, 12 }, -- Sekunden bis der Einsatz bei der Polizei ankommt (Glasbruchmelder)
    alarmDauer = 180,         -- Sekunden Alarmsirene vor Ort
    -- Beute je Vitrine: Chance und Menge je Gegenstand
    beute = {
        { item = 'diamond_ring', chance = 0.7, menge = { 1, 4 } },
        { item = 'goldchain', chance = 0.6, menge = { 1, 3 } },
        { item = 'rolex', chance = 0.35, menge = { 1, 1 } },
        { item = 'diamond', chance = 0.12, menge = { 1, 1 } },
    },
    -- Ankauf beim Hehler in Schwarzgeld je Stück (heiße Ware: etwa 20–30 % vom Ladenpreis)
    ankauf = {
        diamond_ring = { 120, 260 },
        goldchain = { 250, 450 },
        rolex = { 900, 1400 },
        diamond = { 2500, 4000 },
        -- gestohlene Einrichtung aus Wohnungen (ds_immobilien)
        diebesgut_klein = { 40, 120 },
        diebesgut_mittel = { 150, 400 },
        diebesgut_gross = { 500, 1200 },
    },
    ankaufTagesMax = 40000,   -- je Charakter und Tag beim Hehler
}
