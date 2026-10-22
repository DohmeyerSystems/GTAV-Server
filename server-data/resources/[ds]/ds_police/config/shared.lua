Config = {}

-- Polizei = Jobs mit diesem Typ (qbx_core shared/jobs.lua: police, bcso, sasp)
Config.JobType = 'leo'

-- Mission Row PD. Die Punkte setzt das Team ingame mit /pdpunkt – das gilt sofort
-- und wird gespeichert (überschreibt diese Standardwerte). Standardwerte = altes Revier.
Config.Stations = {
    {
        label = 'Mission Row PD',
        duty = vec3(440.08, -974.92, 30.69),     -- Dienst an/aus
        cloakroom = vec3(454.6, -990.89, 30.69),  -- Umkleide (bei den Spinden)
        garage = {
            menu = vec3(458.9, -1017.2, 28.2),    -- Fahrzeug ausgeben/zurückgeben
            spawn = vec4(438.4, -1018.3, 27.7, 90.0),
        },
        laptop = vec3(441.8, -978.9, 30.69),      -- MDT-Computer
        waffenkammer = vec3(453.21, -980.03, 30.68), -- Waffenkammer (ox_inventory-Shop PoliceArmoury)
        spind = vec3(451.25, -994.28, 30.69),     -- persönlicher Spind (ox_inventory-Stash policelocker)
        asservaten = vec3(459.07, -984.07, 30.69), -- Asservatenkammer (ox_inventory policeevidence, Fachnummer)
        empfang = vec3(440.2, -976.0, 30.69),     -- Empfang: Bewerbungen (ds_karriere)
        waffenbehoerde = vec3(441.24, -981.95, 30.69), -- Waffenschein beantragen (ds_dokumente)
    },
}

-- Punkte, die /pdpunkt setzen kann (Reihenfolge = Menü)
Config.Punkte = {
    { key = 'duty', label = 'Dienst an/aus', icon = 'clipboard-user' },
    { key = 'cloakroom', label = 'Umkleide', icon = 'shirt' },
    { key = 'waffenkammer', label = 'Waffenkammer', icon = 'gun' },
    { key = 'spind', label = 'Spinde (persönlich)', icon = 'box-archive' },
    { key = 'asservaten', label = 'Asservatenkammer', icon = 'boxes-stacked' },
    { key = 'laptop', label = 'MDT-Computer', icon = 'laptop' },
    { key = 'empfang', label = 'Empfang (Bewerbungen, ds_karriere)', icon = 'file-signature' },
    { key = 'waffenbehoerde', label = 'Waffenbehörde (Waffenschein, ds_dokumente)', icon = 'id-card' },
    { key = 'garage', label = 'Fuhrpark: Ausgabe/Rückgabe', icon = 'warehouse' },
    { key = 'garagenSpawn', label = 'Fuhrpark: Ausparkplatz (im Fahrzeug, Blickrichtung zählt)', icon = 'car' },
}
Config.PunktRecht = 'group.admin'

-- Standardwerte merken (für „Zurücksetzen“ in /pdpunkt)
local STANDARD = {}
for i, s in ipairs(Config.Stations) do
    STANDARD[i] = table.clone(s)
    STANDARD[i].garage = table.clone(s.garage)
end

---Gespeicherte Punkte (GlobalState.ds_pd_punkte, gesetzt per /pdpunkt) auf Config.Stations anwenden.
---Beginnt immer bei den Standardwerten, damit zurückgesetzte Punkte wieder gelten.
function PunkteAnwenden(over)
    for i, s in ipairs(STANDARD) do
        for k, v in pairs(s) do Config.Stations[i][k] = v end
        Config.Stations[i].garage = table.clone(s.garage)
    end
    for idx, punkte in pairs(over or {}) do
        local station = Config.Stations[tonumber(idx)]
        if station then
            for key, p in pairs(punkte) do
                if key == 'garage' then station.garage.menu = vec3(p.x, p.y, p.z)
                elseif key == 'garagenSpawn' then station.garage.spawn = vec4(p.x, p.y, p.z, p.w or 0.0)
                else station[key] = vec3(p.x, p.y, p.z) end
            end
        end
    end
end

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
