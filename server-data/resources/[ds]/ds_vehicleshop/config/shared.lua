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

-- Preisfaktor auf den Listenpreis (1.0 = Listenpreis aus vehicles.lua)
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
