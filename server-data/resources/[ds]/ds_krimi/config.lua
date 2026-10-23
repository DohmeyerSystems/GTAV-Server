Config = {}

Config.Recht = 'group.admin' -- /krimi: Orte setzen (Geldwäscher, Hehler, tote Briefkästen, Banken)
Config.Schwarzgeld = 'black_money'

-- Mindestanzahl Polizei im Dienst (ds_police), sonst ist die Straftat nicht möglich
Config.Polizei = {
    verkauf = 1,     -- Straßenverkauf von Drogen
    laden = 2,       -- Kasse im Laden
    tresor = 3,      -- Tresor im Laden
    hehler = 1,      -- Fahrzeug-Auftrag
    bank = 4,        -- Fleeca-Bank
}

-- Geldwäsche beim Wäscher (NPC, Ort mit /krimi): Gebühr, Tageslimit je Charakter, Dauer
Config.Waesche = {
    gebuehr = 0.30,
    tageslimit = 25000,
    mindestens = 500,
    sekundenJe1000 = 4,
    ped = 'a_m_m_business_01',
    stickPreis = 1500, -- der Wäscher verkauft den Zugang zum Darknet (USB-Stick), bar
}

---------------------------------------------------------------------------
-- Drogen
---------------------------------------------------------------------------

Config.Pflanzen = {
    wachstumMin = 60,        -- Minuten bis zur Ernte (mit Wasser)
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
