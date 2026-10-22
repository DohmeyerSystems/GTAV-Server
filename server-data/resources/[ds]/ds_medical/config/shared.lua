Config = {}

-- Sekunden bewusstlos, bevor man ins Krankenhaus kommt (10 Minuten)
Config.RespawnTime = 600

-- true  = nach Ablauf automatisch ins Krankenhaus
-- false = nach Ablauf erscheint "[E] gedrückt halten"
Config.AutoRespawn = true

-- Job-Typ des Rettungsdienstes (qbx_core shared/jobs.lua -> ambulance.type = 'ems')
Config.EmsJobType = 'ems'

-- Wiederbeleben durch den Rettungsdienst
Config.Revive = {
    item = 'firstaid',   -- benötigtes Item (nil = keins)
    consumeItem = false, -- Item verbrauchen?
    duration = 10000,    -- Dauer in ms
    maxDistance = 3.0,
}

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
    dispatchSent = 'Notruf abgesetzt.',
    dispatchCooldown = 'Du kannst erst in %d Sekunden erneut einen Notruf absetzen.',
    dispatchReceived = 'Notruf: bewusstlose Person – %s',
    noEmsOnline = 'Notruf abgesetzt – derzeit ist kein Rettungsdienst im Dienst.',
}
