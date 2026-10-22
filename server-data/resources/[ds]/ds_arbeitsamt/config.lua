Config = {}

-- Arbeitsamt (Rathaus Rockford Hills). Koordinaten bitte ingame prüfen
-- (Admin-Tablet → Werkzeuge → Koordinaten kopieren).
Config.Office = {
    label = 'Arbeitsamt',
    npc = { model = 'a_f_y_business_04', coords = vec4(-544.9, -204.4, 38.22, 210.0) },
    blip = { sprite = 407, color = 2 },
}

-- Gebiete für Touren. Ziele werden zur Laufzeit am nächsten echten Straßenpunkt im Gebiet erzeugt.
Config.Districts = {
    vespucci = { label = 'Vespucci', coords = vec3(-1150.0, -1050.0, 2.0) },
    littleseoul = { label = 'Little Seoul', coords = vec3(-650.0, -950.0, 22.0) },
    rockford = { label = 'Rockford Hills', coords = vec3(-750.0, -250.0, 37.0) },
    burton = { label = 'Burton', coords = vec3(-450.0, -350.0, 34.0) },
    vinewood = { label = 'Vinewood', coords = vec3(250.0, 150.0, 104.0) },
    mirrorpark = { label = 'Mirror Park', coords = vec3(1100.0, -550.0, 57.0) },
    lamesa = { label = 'La Mesa', coords = vec3(850.0, -1150.0, 26.0) },
    pillbox = { label = 'Pillbox Hill', coords = vec3(150.0, -850.0, 30.0) },
    strawberry = { label = 'Strawberry', coords = vec3(200.0, -1450.0, 29.0) },
    davis = { label = 'Davis', coords = vec3(100.0, -1750.0, 29.0) },
    chamberlain = { label = 'Chamberlain Hills', coords = vec3(-150.0, -1550.0, 34.0) },
    -- Überland (LKW)
    sandy = { label = 'Sandy Shores', coords = vec3(1900.0, 3700.0, 32.0) },
    grapeseed = { label = 'Grapeseed', coords = vec3(1700.0, 4900.0, 42.0) },
    paleto = { label = 'Paleto Bay', coords = vec3(-150.0, 6300.0, 31.0) },
    harmony = { label = 'Harmony', coords = vec3(550.0, 2700.0, 42.0) },
    chumash = { label = 'Chumash', coords = vec3(-3150.0, 1100.0, 20.0) },
}

Config.StopMinDistance = 150.0  -- neues Ziel mind. so weit vom letzten entfernt
Config.StopMinSeconds = 15      -- so lange dauert ein Ziel mindestens (Schutz gegen Ausnutzen)
Config.Deposit = 250            -- Kaution für das Firmenfahrzeug, zurück bei Schichtende am Depot

-- Jobs. Name = Job aus qbx_core/shared/jobs.lua. Grundlohn kommt von Qbox ($100 / 10 Min. im Dienst),
-- dazu Lohn pro Tour (Ziel laut docs/WIRTSCHAFT.md: $2.000–3.000 pro Stunde insgesamt).
Config.Jobs = {
    garbage = {
        label = 'Müllabfuhr',
        icon = 'trash',
        description = 'Mit dem Müllwagen Tonnen leeren: Säcke aus der Tonne holen und hinten in den Wagen werfen.',
        klasse = 'C',           -- Führerscheinklasse (ds_dokumente)
        depot = { coords = vec3(-313.84, -1522.82, 27.56), spawn = vec4(-341.39, -1567.71, 25.23, 58.0) },
        blip = { sprite = 318, color = 25 },
        vehicle = 'trash',
        plate = 'MUELL',
        districts = { 'strawberry', 'davis', 'chamberlain', 'lamesa', 'pillbox', 'littleseoul' },
        bags = { 1, 3 },          -- Säcke pro Tonne (zufällig)
        payPerBag = 12,
        stopRadius = 25.0,
        vehicleRadius = 30.0,     -- Müllwagen muss in der Nähe stehen
    },
    paketdienst = {
        label = 'Paketdienst',
        icon = 'box',
        description = 'Transporter mit Paketen beladen und an Haustüren zustellen. Paket hinten aus dem Wagen nehmen und zur Tür tragen.',
        klasse = 'B',           -- Führerscheinklasse (ds_dokumente)
        depot = { coords = vec3(-463.5, -808.2, 30.54), spawn = vec4(-472.24, -813.61, 30.3, 179.88) },
        blip = { sprite = 478, color = 5 },
        vehicle = 'boxville2',
        plate = 'POST',
        districts = { 'vinewood', 'mirrorpark', 'rockford', 'burton', 'vespucci', 'littleseoul' },
        packages = 10,            -- Pakete pro Ladung, danach zurück zum Depot
        payPerPackage = 40,
        stopRadius = 15.0,
        vehicleRadius = 60.0,
    },
    bus = {
        label = 'Busfahrer',
        icon = 'bus',
        description = 'Eine Buslinie durch die Stadt fahren. An jeder Haltestelle anhalten und warten, bis die Fahrgäste ein- und ausgestiegen sind.',
        klasse = 'D',           -- Führerscheinklasse (ds_dokumente)
        depot = { coords = vec3(462.22, -641.15, 28.45), spawn = vec4(462.0, -620.0, 28.5, 215.0) },
        blip = { sprite = 513, color = 3 },
        vehicle = 'bus',
        plate = 'LINIE',
        line = { 'pillbox', 'littleseoul', 'vespucci', 'rockford', 'burton', 'vinewood', 'mirrorpark', 'lamesa', 'strawberry', 'davis' },
        payPerStop = 25,
        lineBonus = 150,          -- für eine komplette Runde
        stopRadius = 15.0,
        waitSeconds = 6,
    },
    trucker = {
        label = 'LKW-Fahrer',
        icon = 'truck',
        description = 'Auflieger im Hafen ankuppeln (rückwärts heranfahren), quer durchs Land liefern und zurückkommen. Lange Fahrten, gut bezahlt.',
        klasse = 'CE',           -- Führerscheinklasse (ds_dokumente)
        depot = { coords = vec3(153.68, -3211.88, 5.91), spawn = vec4(141.12, -3204.31, 5.85, 267.0), trailer = vec4(170.0, -3180.0, 5.85, 270.0) },
        blip = { sprite = 477, color = 21 },
        vehicle = 'phantom',
        trailer = 'trailers2',
        plate = 'LKW',
        districts = { 'sandy', 'grapeseed', 'paleto', 'harmony', 'chumash' },
        payBase = 60,
        payPerMeter = 0.03,       -- Luftlinie Depot -> Ziel
        returnPay = 50,           -- Rückmeldung am Depot
        stopRadius = 30.0,
    },
}
