Config = {}

-- Dokumente (Items aus ox_inventory) und die zugehörige Lizenz in metadata.licences
Config.Documents = {
    id_card = { label = 'Personalausweis', licence = 'id', color = '#2563eb' },
    driver_license = { label = 'Führerschein', licence = 'driver', color = '#db2777' }, -- Klassen werden beim Vorzeigen eingesetzt
    weaponlicense = { label = 'Waffenschein', licence = 'weapon', color = '#b45309', extra = 'Kurzwaffen, Jagdwaffen' },
}

-- Vorzeigen: Spieler in diesem Umkreis sehen das Dokument
Config.ShowDistance = 3.0
Config.ShowDuration = 8000

-- Neue Charaktere: Startlizenzen (Führerschein muss in der Fahrschule gemacht werden)
Config.StartLicences = { id = true, driver = false, weapon = false }

-- Führerscheinklassen (vereinfacht nach EU-Recht). Jede Klasse: Theorie + Praxis.
-- Beim ersten Führerschein enthält die Theorie zusätzlich den Grundstoff (Verkehrsregeln).
--   voraussetzung = Klasse, die man vorher haben muss
--   fahrzeug      = Prüfungsfahrzeug, anhaenger = Auflieger (wird angekuppelt)
--   pruefer       = Prüfer sitzt mit im Fahrzeug (sonst Anweisungen per Funk, z. B. Motorrad)
--   parkRadius    = so genau muss am Ende eingeparkt werden (Meter)
--   spawn         = abweichender Startplatz (sonst Config.DrivingSchool.vehicle.spawn)
Config.Klassen = {
    { key = 'AM', label = 'Klasse AM', beschreibung = 'Roller und Mopeds bis 45 km/h', fahrzeug = 'faggio', pruefer = false, parkRadius = 4.0, gebuehr = { theorie = 250, praxis = 800 } },
    { key = 'A', label = 'Klasse A', beschreibung = 'Motorräder', fahrzeug = 'pcj', pruefer = false, parkRadius = 4.0, gebuehr = { theorie = 400, praxis = 1500 } },
    { key = 'B', label = 'Klasse B', beschreibung = 'Pkw bis 3,5 t (inkl. Transporter)', fahrzeug = 'blista', pruefer = true, parkRadius = 4.0, gebuehr = { theorie = 500, praxis = 1500 } },
    { key = 'C', label = 'Klasse C', beschreibung = 'Lkw über 3,5 t', voraussetzung = 'B', fahrzeug = 'mule', pruefer = true, parkRadius = 8.0, gebuehr = { theorie = 600, praxis = 3000 } },
    { key = 'CE', label = 'Klasse CE', beschreibung = 'Sattelzüge und Lkw mit Anhänger', voraussetzung = 'C', fahrzeug = 'hauler', anhaenger = 'trailers', pruefer = true, parkRadius = 15.0, gebuehr = { theorie = 800, praxis = 4000 } },
    { key = 'D', label = 'Klasse D', beschreibung = 'Busse', voraussetzung = 'B', fahrzeug = 'bus', pruefer = true, parkRadius = 10.0, gebuehr = { theorie = 800, praxis = 4000 } },
}

-- Gebühren (Führerschein: siehe Config.Klassen)
Config.Fees = {
    weapon = 5000,       -- Waffenschein
    duplicate = { id_card = 100, driver_license = 250, weaponlicense = 500 },
}

-- Fahrschule (Strawberry). Praktische Prüfung wie im echten Leben: Prüfer auf dem Beifahrersitz,
-- Fahraufträge mit GPS-Linie (keine Checkpoints), Bewertung nach Fehlerpunkten.
Config.DrivingSchool = {
    label = 'Fahrschule Los Santos',
    npc = { model = 'a_m_y_business_03', coords = vec4(239.47, -1380.96, 32.74, 140.0) },
    blip = { sprite = 525, color = 3 },
    -- Prüfungsfahrzeug: Start und Parkplatz zum Einparken am Ende
    vehicle = { model = 'blista', spawn = vec4(249.41, -1407.23, 30.41, 317.0) },
    examiner = 'a_m_m_business_01',

    speedLimit = 50,          -- km/h innerorts
    speedTolerance = 5,       -- km/h Toleranz
    speedGraceSeconds = 3,    -- so lange darf man drüber sein, bevor es ein Fehler ist
    severeOverspeed = 25,     -- km/h über dem Limit = sofort durchgefallen
    maxErrors = 3,            -- ab so vielen Fehlerpunkten durchgefallen
    maxDamage = 150.0,        -- Karosserieschaden (0–1000), ab dem man sofort durchfällt
    timeLimit = 15 * 60,      -- Sekunden
    minDuration = 180,        -- Sekunden, die eine echte Prüfung mindestens dauert
    tasks = 3,                -- Anzahl Fahraufträge, danach zurück und einparken

    -- Mögliche Fahrziele (Innenstadt). Der Prüfer wählt zufällig; das Ziel wird auf die nächste
    -- Straße gelegt, Autobahnen (Fwy/Highway) werden dabei ausgeschlossen.
    destinations = {
        { label = 'Legion Square', coords = vec3(195.0, -850.0, 30.7) },
        { label = 'Polizeirevier Mission Row', coords = vec3(410.0, -980.0, 29.4) },
        { label = 'Krankenhaus Pillbox', coords = vec3(298.0, -584.0, 43.3) },
        { label = 'Davis', coords = vec3(100.0, -1750.0, 29.0) },
        { label = 'Autohaus Premium Deluxe', coords = vec3(-60.0, -1110.0, 26.4) },
        { label = 'Bürgeramt', coords = vec3(-262.0, -975.0, 31.2) },
        { label = 'Strawberry Avenue', coords = vec3(260.0, -1250.0, 29.3) },
    },
}

-- Waffenbehörde (Empfang Mission Row PD)
Config.WeaponOffice = {
    label = 'Waffenbehörde (LSPD)',
    coords = vec3(441.24, -981.95, 30.69), -- Standard; gesetzt wird der Punkt mit /pdpunkt (ds_police, „Waffenbehörde“)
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

---Ort der Waffenbehörde: Revier-Punkt aus ds_police (/pdpunkt), sonst Config
function WaffenbehoerdeOrt()
    local p = GlobalState.ds_pd_punkte
    p = p and p['1'] and p['1'].waffenbehoerde
    return p and vec3(p.x, p.y, p.z) or Config.WeaponOffice.coords
end
