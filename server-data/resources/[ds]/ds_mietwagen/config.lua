Config = {}

-- Stationen. Koordinaten bitte einmal ingame prüfen (Admin-Tablet → Werkzeuge → Koordinaten kopieren).
--   ped     = Mitarbeiter am Schalter (ox_target)
--   spawns  = Parkplätze, auf denen Mietwagen bereitgestellt werden (erster freier wird genutzt)
--   dropoff = Rückgabepunkt: mit dem Mietwagen hineinfahren und [E] drücken
Config.Stations = {
    {
        label = 'Mietwagen Flughafen LSIA',
        ped = { model = 'a_m_y_business_02', coords = vec4(-1034.6, -2733.4, 20.17, 150.0) },
        spawns = {
            vec4(-1029.3, -2728.0, 20.0, 240.0),
            vec4(-1024.9, -2730.6, 20.0, 240.0),
            vec4(-1020.5, -2733.2, 20.0, 240.0),
        },
        dropoff = vec3(-1025.0, -2730.0, 20.0),
    },
    {
        label = 'Mietwagen Legion Square',
        ped = { model = 'a_f_y_business_01', coords = vec4(214.4, -807.0, 30.8, 250.0) },
        spawns = {
            vec4(229.3, -805.0, 30.5, 157.0),
            vec4(232.6, -796.0, 30.5, 157.0),
        },
        dropoff = vec3(230.0, -800.0, 30.5),
    },
}

Config.Blip = { sprite = 225, color = 5, scale = 0.75 }

-- price = Mietpreis je 30 Minuten, deposit = Kaution, klasse = nötige Führerscheinklasse (false = keine)
Config.Vehicles = {
    { model = 'faggio', label = 'Pegassi Faggio (Roller)', price = 40, deposit = 250, klasse = 'AM' },
    { model = 'panto', label = 'Benefactor Panto', price = 90, deposit = 1000, klasse = 'B' },
    { model = 'blista', label = 'Dinka Blista', price = 120, deposit = 1500, klasse = 'B' },
    { model = 'asea', label = 'Declasse Asea', price = 150, deposit = 2000, klasse = 'B' },
    { model = 'premier', label = 'Declasse Premier', price = 170, deposit = 2500, klasse = 'B' },
    { model = 'speedo', label = 'Vapid Speedo (Transporter)', price = 250, deposit = 4000, klasse = 'B' },
    { model = 'baller', label = 'Gallivanter Baller (SUV)', price = 300, deposit = 5000, klasse = 'B' },
}

-- Mietdauer: Preis = price × factor (längere Miete wird pro Minute günstiger)
Config.Durations = {
    { minutes = 30, factor = 1.0 },
    { minutes = 60, factor = 1.8 },
    { minutes = 120, factor = 3.2 },
    { minutes = 240, factor = 5.6 },
}

Config.WarnMinutes = 5          -- Erinnerung vor Ablauf
Config.LateFeePer10Min = 100    -- Verspätung je angefangene 10 Minuten (aus der Kaution)
Config.MaxOverdueMinutes = 30   -- danach wird der Wagen auch abgeholt, wenn noch jemand drin sitzt
Config.MinDamage = 0.02         -- Kratzer unter 2 % werden nicht berechnet
Config.PlatePrefix = 'MIET'     -- Kennzeichen: MIET + 4 Ziffern
Config.KeyLabel = 'Mietwagen'
