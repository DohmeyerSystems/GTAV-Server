-- Alltag: Hygiene und Blase (Metadaten + Statebags fürs HUD), Aktionen, öffentliche Orte

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function notify(src, msg, kind) lib.notify(src, { title = 'Alltag', description = msg, type = kind or 'inform', duration = 7000 }) end
local function clamp(v) return math.max(0, math.min(100, v)) end

local werte = {} -- [src] = { hygiene, blase, anstrengung, hinweise = {} }

local function setzen(src, hygiene, blase)
    local w = werte[src]
    if not w then return end
    w.hygiene, w.blase = clamp(hygiene or w.hygiene), clamp(blase or w.blase)
    local st = Player(src).state
    st:set('hygiene', math.floor(w.hygiene + 0.5), true)
    st:set('blase', math.floor(w.blase + 0.5), true)
    st:set('stinkt', w.hygiene <= Config.Hygiene.stinkt, true)
end

local function speichern(src)
    local w = werte[src]
    local p = w and getPlayer(src)
    if not p then return end
    p.Functions.SetMetaData('hygiene', math.floor(w.hygiene * 10) / 10)
    p.Functions.SetMetaData('blase', math.floor(w.blase * 10) / 10)
end

local function laden(src)
    local p = getPlayer(src)
    if not p then return end
    local m = p.PlayerData.metadata or {}
    werte[src] = { hygiene = tonumber(m.hygiene) or 100, blase = tonumber(m.blase) or 0, anstrengung = 0, hinweise = {} }
    setzen(src)
end

AddEventHandler('QBCore:Server:PlayerLoaded', function(p) if p and p.PlayerData then laden(p.PlayerData.source) end end)
AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) speichern(src) werte[src] = nil end)
AddEventHandler('playerDropped', function() speichern(source) werte[source] = nil end)
CreateThread(function()
    Wait(2000)
    for _, id in ipairs(GetPlayers()) do laden(tonumber(id)) end
end)

local function hinweis(src, w, key, msg, kind)
    if w.hinweise[key] then return end
    w.hinweise[key] = true
    notify(src, msg, kind)
end

-- Jede Minute: Hygiene sinkt, Blase füllt sich; Folgen
local minute = 0
CreateThread(function()
    while true do
        Wait(60000)
        minute = minute + 1
        for src, w in pairs(werte) do
            local p = getPlayer(src)
            if p and not (p.PlayerData.metadata.isdead or p.PlayerData.metadata.inlaststand) then
                local hyg = w.hygiene - Config.Hygiene.proMinute - Config.Hygiene.anstrengung * math.min(1, w.anstrengung)
                local bl = w.blase + Config.Blase.proMinute
                w.anstrengung = 0
                if bl >= 100 then
                    -- Malheur
                    bl, hyg = 0, math.min(hyg, 10)
                    notify(src, 'Zu spät … du hast es nicht mehr zur Toilette geschafft. Du solltest dich dringend waschen und umziehen.', 'error')
                    w.hinweise.blaseH, w.hinweise.blaseD = nil, nil
                elseif bl >= Config.Blase.dringend then
                    hinweis(src, w, 'blaseD', 'Du musst ganz dringend auf die Toilette!', 'warning')
                elseif bl >= Config.Blase.hinweis then
                    hinweis(src, w, 'blaseH', 'Du solltest bald auf die Toilette.', 'inform')
                end
                if hyg <= Config.Hygiene.stinkt then
                    hinweis(src, w, 'stinkt', 'Du riechst unangenehm – andere bemerken es. Zeit für eine Dusche.', 'warning')
                    if minute % 5 == 0 then
                        local neu = math.min(100, (p.PlayerData.metadata.stress or 0) + Config.Hygiene.stressProIntervall)
                        p.Functions.SetMetaData('stress', neu)
                        TriggerClientEvent('hud:client:UpdateStress', src, neu)
                    end
                elseif hyg <= Config.Hygiene.hinweis then
                    hinweis(src, w, 'hyg', 'Du fühlst dich nicht mehr ganz frisch.', 'inform')
                end
                setzen(src, hyg, bl)
                if minute % 5 == 0 then speichern(src) end
            end
        end
    end
end)

-- Client meldet Anstrengung (Anteil der letzten Minute mit Sprinten/Schwimmen, 0–1)
RegisterNetEvent('ds_alltag:server:anstrengung', function(anteil)
    local w = werte[source]
    if w then w.anstrengung = math.max(0, math.min(1, tonumber(anteil) or 0)) end
end)

-- Getränk benutzt (Client prüft Durst-Wert des Items): Blase füllt sich
local zuletztGetrunken = {}
RegisterNetEvent('ds_alltag:server:getrunken', function()
    local src = source
    local w = werte[src]
    if not w or (zuletztGetrunken[src] and os.time() - zuletztGetrunken[src] < 4) then return end
    zuletztGetrunken[src] = os.time()
    setzen(src, nil, w.blase + Config.Blase.getraenk)
end)

---------------------------------------------------------------------------
-- Aktionen (zweistufig: start → nach Mindestdauer fertig)
---------------------------------------------------------------------------

local laufend = {} -- [src] = { art, ab }
local ORTE -- forward (öffentliche Orte)

lib.callback.register('ds_alltag:server:start', function(src, art, ortId)
    local a = Config.Aktionen[art]
    if not a or not werte[src] then return false end
    if ortId then
        local o = ORTE[tonumber(ortId)]
        if not o or o.art ~= art then return false end
        if #(GetEntityCoords(GetPlayerPed(src)) - vec3(o.x, o.y, o.z)) > 4.0 then return false, 'Zu weit entfernt.' end
        if (o.preis or 0) > 0 then
            local p = getPlayer(src)
            local bezahlt = p and (p.Functions.RemoveMoney('cash', o.preis, a.label) or p.Functions.RemoveMoney('bank', o.preis, a.label))
            if not bezahlt then return false, ('Kostet $%d – du hast nicht genug Geld.'):format(o.preis) end
        end
    end
    laufend[src] = { art = art, ab = GetGameTimer() }
    return true
end)

lib.callback.register('ds_alltag:server:fertig', function(src, art)
    local l, w, a = laufend[src], werte[src], Config.Aktionen[art]
    laufend[src] = nil
    if not l or not w or not a or l.art ~= art or GetGameTimer() - l.ab < a.dauer - 1500 then return false end
    local hyg, bl = w.hygiene, w.blase
    if a.blase then bl = a.blase end
    if a.hygiene then hyg = math.max(hyg, a.hygiene) end
    if a.hygienePlus then hyg = math.max(hyg, math.min(a.hygieneMax or 100, hyg + a.hygienePlus)) end
    if a.hygieneMinus then hyg = hyg - a.hygieneMinus end
    if a.stress then
        local p = getPlayer(src)
        local neu = math.max(0, (p.PlayerData.metadata.stress or 0) - a.stress)
        p.Functions.SetMetaData('stress', neu)
        TriggerClientEvent('hud:client:UpdateStress', src, neu)
    end
    w.hinweise = {}
    setzen(src, hyg, bl)
    speichern(src)
    return true
end)

AddEventHandler('playerDropped', function() laufend[source] = nil zuletztGetrunken[source] = nil end)

---------------------------------------------------------------------------
-- Öffentliche Toiletten / Duschen (/alltag, Team)
---------------------------------------------------------------------------

do
    local ok, t = pcall(json.decode, GetResourceKvpString('orte') or '')
    ORTE = ok and type(t) == 'table' and t or {}
    GlobalState.ds_alltag_orte = ORTE
end

local function orteSpeichern()
    SetResourceKvp('orte', json.encode(ORTE))
    GlobalState.ds_alltag_orte = ORTE
end

lib.addCommand('alltag', { help = 'Öffentliche Toiletten und Duschen setzen/entfernen', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_alltag:client:menue', src)
end)

lib.callback.register('ds_alltag:server:ort', function(src, aktion, wert)
    if not IsPlayerAceAllowed(src, 'command.alltag') then return false end
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    if aktion == 'setzen' then
        if not Config.Preise[wert] then return false end
        ORTE[#ORTE + 1] = { art = wert, x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped), preis = Config.Preise[wert] }
        orteSpeichern()
        return true, ('%s gesetzt ($%d).'):format(Config.Aktionen[wert].label, Config.Preise[wert])
    elseif aktion == 'entfernen' then
        local i = tonumber(wert)
        if not ORTE[i] then return false end
        table.remove(ORTE, i)
        orteSpeichern()
        return true, 'Entfernt.'
    end
    return false
end)

-- Für andere Resources (z. B. Duschen in der Wache, Essen in ds_alltag-Kochen)
exports('Werte', function(src) local w = werte[src] return w and { hygiene = w.hygiene, blase = w.blase } end)
exports('Setzen', function(src, hygiene, blase) setzen(src, hygiene, blase) end)
