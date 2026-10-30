Config = {}

-- Sekunden bewusstlos, bevor man ins Krankenhaus kommt (10 Minuten)
Config.RespawnTime = 600

-- true  = nach Ablauf automatisch ins Krankenhaus
-- false = nach Ablauf erscheint "[E] gedrückt halten"
Config.AutoRespawn = true

-- Job-Typ des Rettungsdienstes (qbx_core shared/jobs.lua -> ambulance.type = 'ems')
Config.EmsJobType = 'ems'

-- Wiederbeleben: Notfallversorgung (config/notfall.lua)

-- Notruf aus der Bewusstlosigkeit [G]
Config.Dispatch = {
    cooldown = 120,    -- Sekunden zwischen zwei Notrufen
    blipDuration = 300, -- Sekunden, die der Notruf-Marker für den Rettungsdienst sichtbar bleibt
}

-- Krankenhäuser: Respawn im nächstgelegenen. Koordinaten bitte ingame prüfen.
Config.Hospitals = {
    { label = 'Pillbox Hill Medical Center', respawn = vec4(298.6, -584.6, 43.26, 72.0), duty = vec3(307.2, -595.3, 43.28) },
    { label = 'Sandy Shores Medical Center', respawn = vec4(1839.4, 3672.9, 34.28, 210.0), duty = vec3(1835.3, 3674.4, 34.28) },
    { label = 'Paleto Bay Medical Center', respawn = vec4(-247.8, 6331.2, 32.43, 225.0), duty = vec3(-254.9, 6331.5, 32.43) },
}

Config.Text = {
    downed = 'Bewusstlos – Krankenhaus in %s  \n[G] Notruf an den Rettungsdienst',
    downedReady = 'Bewusstlos  \n[E] gedrückt halten: im Krankenhaus aufwachen',
    respawned = 'Du bist im %s aufgewacht. Du erinnerst dich nicht an die Umstände (New-Life-Rule).',
    revived = 'Du wurdest wiederbelebt.',
    ansprechbar = 'Du kommst langsam zu dir  \n[E] gedrückt halten: aufstehen',
    dispatchSent = 'Notruf abgesetzt.',
    dispatchCooldown = 'Du kannst erst in %d Sekunden erneut einen Notruf absetzen.',
    dispatchReceived = 'Notruf: bewusstlose Person – %s',
    noEmsOnline = 'Notruf abgesetzt – derzeit ist kein Rettungsdienst im Dienst.',
}

---------------------------------------------------------------------------
-- Wachen / Kliniken: Umkleide, Lager, Materialschrank, Fuhrpark
-- Gilt für alle Jobs mit Typ 'ems' (Rettungsdienst und Krankenhaus). Koordinaten bitte ingame prüfen.
---------------------------------------------------------------------------
Config.Wachen = {
    {
        label = 'Pillbox Hill Medical Center',
        umkleide = vec3(298.66, -598.33, 43.28),
        lager = vec3(309.78, -596.60, 43.28),
        material = vec3(306.37, -601.51, 43.28), -- Materialschrank (ox_inventory-Shop „Medicine“, Standort 1)
        fuhrpark = { menu = vec3(299.43, -575.95, 43.26), spawn = vec4(294.58, -574.76, 43.18, 35.8) },
        heli = { menu = vec3(339.91, -583.81, 74.16), spawn = vec4(351.58, -587.45, 74.16, 160.5) },
    },
    {
        label = 'Sandy Shores Medical Center',
        umkleide = vec3(1830.13, 3677.60, 34.28),
        lager = vec3(1832.39, 3679.62, 34.28),
        material = vec3(1833.82, 3677.39, 34.28), -- Standort 2
        fuhrpark = { menu = vec3(1839.20, 3666.80, 33.68), spawn = vec4(1836.30, 3661.40, 33.70, 210.0) },
    },
    {
        label = 'Paleto Bay Medical Center',
        umkleide = vec3(-251.05, 6315.81, 32.43),
        lager = vec3(-253.35, 6318.47, 32.43),
        material = vec3(-255.32, 6320.69, 32.43), -- Standort 3
        fuhrpark = { menu = vec3(-240.90, 6329.30, 32.40), spawn = vec4(-234.28, 6329.16, 32.15, 222.5) },
    },
}

-- Dienstfahrzeuge: jobs = Mindestrang je Job; heli = nur am Hubschrauberlandeplatz; livery = Lackierung
Config.Fahrzeuge = {
    { model = 'ambulance', label = 'Rettungswagen (RTW)', jobs = { ambulance = 0 }, trage = true },
    { model = 'lguard', label = 'Notarzteinsatzfahrzeug (NEF)', jobs = { ambulance = 3 } },
    { model = 'polmav', label = 'Rettungshubschrauber (RTH)', jobs = { ambulance = 3 }, heli = true, livery = 1 },
    { model = 'ambulance', label = 'Krankentransport (KTW)', jobs = { krankenhaus = 1 }, trage = true },
}
Config.Kennzeichen = 'RD%04d'

-- Gemeinsames Lager je Wache (Stash)
Config.Lager = { slots = 60, gewicht = 300000 }

---------------------------------------------------------------------------
-- Personen tragen (Feuerwehrgriff) – jeder; Wache Personen müssen zustimmen
---------------------------------------------------------------------------
Config.Tragen = {
    traeger = { dict = 'missfinale_c2mcs_1', clip = 'fin_c2_mcs_1_camman' },
    getragen = { dict = 'nm', clip = 'firemans_carry', pos = vec3(0.27, 0.15, 0.63), rot = vec3(0.5, 0.5, 180.0) },
    zustimmungSek = 15,
}

---------------------------------------------------------------------------
-- Trage (aus RTW/KTW). Modell: erstes vorhandene aus der Liste. Offsets ingame anpassen.
---------------------------------------------------------------------------
Config.Trage = {
    item = 'trage',             -- zusammengeklappt im Inventar (Krankenhaus, ohne Rettungswagen)
    modelle = { 'v_med_emptybed', 'v_med_bed1', 'v_med_bed2' },
    schieben = { pos = vec3(0.0, 1.35, -0.45), rot = vec3(0.0, 0.0, 90.0) },     -- Trage vor dem Schiebenden
    patient = { pos = vec3(0.0, 0.0, 1.05), rot = vec3(0.0, 0.0, 90.0) },        -- Patient auf der Trage
    fahrzeug = { pos = vec3(0.0, -1.6, 0.25), rot = vec3(0.0, 0.0, 90.0) },      -- Trage im RTW
    liegen = { dict = 'anim@gangops@morgue@table@', clip = 'body_search' },
    schiebAnim = { dict = 'anim@heists@box_carry@', clip = 'idle' },
}

---------------------------------------------------------------------------
-- Testhilfen (Team): /verletzen, /bewusstlos, /medtest – siehe README
---------------------------------------------------------------------------
Config.TestRecht = 'group.admin'
