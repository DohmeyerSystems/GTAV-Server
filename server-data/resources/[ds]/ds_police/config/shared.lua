Config = {}

-- Polizei = Jobs mit diesem Typ (qbx_core shared/jobs.lua: police, bcso, sasp)
Config.JobType = 'leo'

-- Mission Row PD. Koordinaten bitte ingame prüfen/anpassen.
Config.Stations = {
    {
        label = 'Mission Row PD',
        duty = vec3(440.08, -974.92, 30.69),     -- Dienst an/aus (Empfang)
        cloakroom = vec3(454.6, -990.89, 30.69),  -- Umkleide (bei den Spinden)
        garage = {
            menu = vec3(458.9, -1017.2, 28.2),    -- Fahrzeug ausgeben/zurückgeben
            spawn = vec4(438.4, -1018.3, 27.7, 90.0),
        },
        laptop = vec3(441.8, -978.9, 30.69),      -- MDT-Laptop am Empfang
    },
}

-- Dienstfahrzeuge (Modell, Anzeigename, Mindestrang)
Config.Vehicles = {
    { model = 'police', label = 'Streifenwagen (Stanier)', grade = 0 },
    { model = 'police2', label = 'Streifenwagen (Buffalo)', grade = 1 },
    { model = 'police3', label = 'Interceptor', grade = 1 },
    { model = 'policeb', label = 'Motorrad', grade = 1 },
    { model = 'policet', label = 'Gefangenentransporter', grade = 0 },
    { model = 'fbi', label = 'Zivilfahrzeug (Buffalo)', grade = 2 },
    { model = 'fbi2', label = 'Zivil-SUV (Granger)', grade = 3 },
}

-- Handschellen
Config.Cuffs = {
    item = 'handcuffs',   -- wird benötigt (nicht verbraucht); nil = ohne Item
    duration = 3500,
}

-- Haft (xt-prison): maximale Minuten pro Verhängung vor Ort
Config.MaxJailMinutes = 120

-- Abschleppen/Beschlagnahmen: Gebühr, die der Halter beim Abschlepphof zahlt
Config.Impound = {
    depot = 'impoundlot', -- Garage aus qbx_garages
    fee = 500,
    duration = 6000,
}

-- Notruf der Bürger: /notruf <Text>
Config.Dispatch = {
    command = 'notruf',
    cooldown = 60,       -- Sekunden pro Bürger
    blipDuration = 300,  -- Sekunden
    keep = 50,           -- so viele Notrufe merkt sich die Leitstelle (für das MDT)
}

-- Notfallknopf für Beamte (Taste änderbar in den FiveM-Tastenbelegungen)
Config.PanicKey = 'F9'

-- Kollegen im Dienst auf der Karte anzeigen
Config.DutyBlips = { enabled = true, interval = 3000 }

-- Funkstatus (BOS-ähnlich)
Config.Statuses = {
    [1] = 'Einsatzbereit (Funk)',
    [2] = 'Einsatzbereit (Wache)',
    [3] = 'Einsatz übernommen',
    [4] = 'Am Einsatzort',
    [5] = 'Sprechwunsch',
    [6] = 'Nicht einsatzbereit',
}
