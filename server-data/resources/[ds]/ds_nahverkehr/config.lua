Config = {}

-- Ziele für Taxi und Bus. Der Fahrer hält an der nächsten Straße zu diesen Punkten.
Config.Destinations = {
    { label = 'Flughafen LSIA', coords = vec3(-1037.0, -2725.0, 20.1) },
    { label = 'Legion Square', coords = vec3(195.0, -850.0, 30.7) },
    { label = 'Fahrschule (Strawberry)', coords = vec3(239.0, -1390.0, 30.5) },
    { label = 'Bürgeramt / Zulassungsstelle', coords = vec3(-262.0, -975.0, 31.2) },
    { label = 'Krankenhaus Pillbox', coords = vec3(298.0, -584.0, 43.3) },
    { label = 'Polizeirevier Mission Row', coords = vec3(410.0, -980.0, 29.4) },
    { label = 'Autohaus (PDM)', coords = vec3(-60.0, -1110.0, 26.4) },
    { label = 'Pink Cage Motel', coords = vec3(320.0, -210.0, 54.1) },
    { label = 'Vespucci Beach', coords = vec3(-1200.0, -1490.0, 4.4) },
    { label = 'Sandy Shores', coords = vec3(1960.0, 3750.0, 32.3) },
    { label = 'Paleto Bay', coords = vec3(-150.0, 6320.0, 31.4) },
}

Config.Taxi = {
    enabled = true,
    command = 'taxi',             -- Taxi überall rufen
    model = 'taxi',
    driver = 'a_m_y_stlat_01',
    base = 40,                    -- Grundpreis
    perKm = 35,                   -- je Kilometer Luftlinie
    speed = 22.0,                 -- m/s (~80 km/h)
    waypoint = true,              -- auch "zum Wegpunkt" erlauben
    -- Taxistände: hier wartet ein Taxi mit Fahrer am Bordstein (Position = Parkplatz des Taxis)
    stands = {
        { label = 'Taxistand Flughafen', coords = vec4(-1041.5, -2723.5, 20.17, 240.0) },
        { label = 'Taxistand Legion Square', coords = vec4(198.5, -845.0, 30.7, 250.0) },
    },
    -- Wenn Spieler-Taxifahrer (Job "taxi") im Dienst sind: NPC-Taxi abschalten?
    disableWhenDriversOnDuty = false,
}

Config.Bus = {
    enabled = true,
    model = 'bus',
    driver = 's_m_m_gentransport',
    price = 25,                   -- Einheitspreis
    speed = 15.0,
    -- Bushaltestellen = diese Objekte in der GTA-Welt (Wartehäuschen). Davorstellen, [E] Fahrplan.
    stopModels = { 'prop_busstop_02', 'prop_busstop_04', 'prop_busstop_05' },
}

Config.SkipKey = 38           -- E: Wartezeit / Fahrt überspringen
Config.StuckSeconds = 25      -- steckt das Fahrzeug fest, wird automatisch übersprungen
