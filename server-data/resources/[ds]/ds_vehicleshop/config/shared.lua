Config = {}

-- Premium Deluxe Motorsport (PDM). Koordinaten bitte ingame prüfen/anpassen.
Config.Shop = {
    label = 'Premium Deluxe Motorsport',
    blip = { coords = vec3(-56.7, -1096.6, 26.4), sprite = 326, color = 3, scale = 0.8 },

    -- Verkäufer-NPC: hier öffnet sich der Katalog (ox_target)
    salesman = { model = 'ig_siemonyetarian', coords = vec4(-56.32, -1098.81, 25.42, 25.0) },

    -- Vorschau im Showroom (lokales Fahrzeug, nur für den Betrachter sichtbar)
    preview = vec4(-45.65, -1093.66, 25.44, 69.5),
    previewCam = vec3(-50.6, -1090.3, 27.2),
    -- Licht während der Vorschau (dunkle Räume im FM-Autohaus); nil = aus
    previewLicht = { reichweite = 9.0, decke = 2.0, strahler = 6.0 },

    -- Auslieferung gekaufter Fahrzeuge und Start der Probefahrt
    delivery = vec4(-56.79, -1109.85, 26.43, 71.5),
    testDrive = vec4(-7.84, -1081.35, 26.67, 121.83),

    -- Radius, in dem Händler verkaufen dürfen (um den Blip)
    dealerRadius = 60.0,
}

-- Welche Kategorien aus qbx_core/shared/vehicles.lua verkauft werden
Config.Categories = {
    compacts = 'Kompaktwagen',
    sedans = 'Limousinen',
    suvs = 'SUVs',
    coupes = 'Coupés',
    muscle = 'Muscle Cars',
    sportsclassics = 'Sportklassiker',
    sports = 'Sportwagen',
    super = 'Supersportwagen',
    motorcycles = 'Motorräder',
    offroad = 'Geländewagen',
    vans = 'Transporter',
    cycles = 'Fahrräder',
}

-- Einzelne Modelle ausschließen (z. B. zu stark oder unpassend)
Config.ExcludedModels = {
    -- vigilante = true,
}

-- Preise (docs/WIRTSCHAFT.md): Spanne je Kategorie. Innerhalb der Kategorie bleibt die
-- Reihenfolge der Qbox-Listenpreise erhalten; die Preise werden geometrisch gestaffelt
-- (billigstes Modell = von, teuerstes = bis).
Config.PriceTiers = {
    cycles = { 300, 1200 },
    motorcycles = { 2500, 45000 },
    compacts = { 8000, 22000 },
    sedans = { 12000, 45000 },
    vans = { 18000, 40000 },
    offroad = { 15000, 80000 },
    suvs = { 30000, 90000 },
    coupes = { 30000, 70000 },
    muscle = { 25000, 120000 },
    sports = { 70000, 250000 },
    sportsclassics = { 60000, 400000 },
    super = { 300000, 1500000 },
}

-- Feste Einzelpreise (gehen vor), z. B. für Ausreißer in den Qbox-Daten
Config.PriceOverrides = {
    pizzaboy = 3000, -- Qbox: $82.282 -> wäre sonst das teuerste Motorrad
}

-- Zusätzlicher Faktor auf alle Preise (1.0 = wie oben)
Config.PriceMultiplier = 1.0

-- Probefahrt
Config.TestDrive = { duration = 90 } -- Sekunden

-- Händler (Job aus qbx_core): Verkauf an Spieler mit Rabatt und Provision
Config.Dealer = {
    job = 'cardealer',
    maxDiscount = 10,     -- Prozent, die der Händler maximal nachlassen darf
    commission = 0.05,    -- Anteil des Verkaufspreises für den Händler
    toSociety = 1.0,      -- Anteil (nach Provision), der aufs Firmenkonto geht
}

-- Bei Kauf ohne Händler (direkt beim NPC): Anteil des Preises fürs Firmenkonto des Autohauses.
-- 0.0 = Geld verschwindet aus der Wirtschaft (empfohlen gegen Inflation)
Config.NpcSaleToSociety = 0.0

-- Muster für neue Kennzeichen (1 = Ziffer, A = Buchstabe), max. 8 Zeichen
Config.PlatePattern = '11AAA111'
