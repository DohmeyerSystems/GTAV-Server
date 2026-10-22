Config = {}

-- Dokumente (Items aus ox_inventory) und die zugehörige Lizenz in metadata.licences
Config.Documents = {
    id_card = { label = 'Personalausweis', licence = 'id', color = '#2563eb' },
    driver_license = { label = 'Führerschein', licence = 'driver', color = '#db2777', extra = 'Klasse B (Pkw)' },
    weaponlicense = { label = 'Waffenschein', licence = 'weapon', color = '#b45309', extra = 'Kurzwaffen, Jagdwaffen' },
}

-- Vorzeigen: Spieler in diesem Umkreis sehen das Dokument
Config.ShowDistance = 3.0
Config.ShowDuration = 8000

-- Neue Charaktere: Startlizenzen (Führerschein muss in der Fahrschule gemacht werden)
Config.StartLicences = { id = true, driver = false, weapon = false }

-- Gebühren
Config.Fees = {
    theory = 500,        -- Führerschein Theorie
    practical = 1500,    -- Führerschein Praxis (inkl. Fahrzeug)
    weapon = 5000,       -- Waffenschein
    duplicate = { id_card = 100, driver_license = 250, weaponlicense = 500 },
}

-- Fahrschule (Strawberry). Koordinaten bitte ingame prüfen.
Config.DrivingSchool = {
    label = 'Fahrschule Los Santos',
    npc = { model = 'a_m_y_business_03', coords = vec4(239.47, -1380.96, 32.74, 140.0) },
    blip = { sprite = 525, color = 3 },
    vehicle = { model = 'blista', spawn = vec4(249.41, -1407.23, 30.41, 317.0) },
    speedLimit = 80,      -- km/h innerorts
    speedTolerance = 2,   -- Sekunden über dem Limit, bevor es ein Fehler ist
    maxErrors = 3,
    maxDamage = 100.0,    -- Karosserieschaden (0–1000), ab dem man durchfällt
    minDuration = 60,     -- Sekunden, die eine echte Fahrt mindestens dauert
    -- Strecke: Checkpoints der Reihe nach (bitte ingame abfahren/anpassen)
    route = {
        vec3(255.14, -1400.73, 29.54),
        vec3(271.87, -1370.57, 30.93),
        vec3(234.91, -1345.39, 29.54),
        vec3(217.82, -1410.52, 28.29),
        vec3(178.55, -1401.76, 28.73),
        vec3(113.16, -1365.28, 28.73),
        vec3(-73.54, -1364.34, 28.79),
        vec3(-56.0, -1250.0, 28.9),
        vec3(57.0, -1258.0, 29.0),
        vec3(201.0, -1305.0, 29.0),
        vec3(249.41, -1407.23, 30.41),
    },
}

-- Waffenbehörde (Empfang Mission Row PD)
Config.WeaponOffice = {
    label = 'Waffenbehörde (LSPD)',
    coords = vec3(441.24, -981.95, 30.69),
    recordDays = 14, -- keine Strafregister-Einträge mit diesen Kategorien in den letzten X Tagen
    blockingCategories = { G = true, W = true, D = true }, -- Gewalt, Waffen, Drogen (Präfix der Delikt-ID)
}

-- Bürgeramt: Ersatzdokumente (neben der Zulassungsstelle)
Config.CitizenOffice = {
    label = 'Bürgeramt',
    npc = { model = 'a_f_m_business_02', coords = vec4(-262.75, -964.5, 30.22, 205.0) },
}

-- Polizei/Team: Lizenzen manuell erteilen/entziehen (/lizenz)
Config.ManualGrantPoliceGrade = 3
