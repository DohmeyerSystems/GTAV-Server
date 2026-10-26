-- Sprache (Server): Knebel und Bühnen-Mikrofone (data/buehnen.json → GlobalState.ds_buehnen)

local RES = GetCurrentResourceName()
local BUEHNEN

do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/buehnen.json') or '')
    BUEHNEN = ok and type(d) == 'table' and d or {}
    GlobalState.ds_buehnen = BUEHNEN
end

local function log(msg, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Sprache] ' .. msg, opts) end
end

local function nah(a, b, max) return #(GetEntityCoords(GetPlayerPed(a)) - GetEntityCoords(GetPlayerPed(b))) <= max end

---------------------------------------------------------------------------
-- Knebel
---------------------------------------------------------------------------

lib.callback.register('ds_sprache:server:knebel', function(src, ziel, an)
    ziel = tonumber(ziel)
    if not ziel or ziel == src or not GetPlayerName(ziel) or not nah(src, ziel, 2.5) then return false, 'Zu weit weg.' end
    if an then
        if Player(ziel).state.ds_cuffed ~= true then return false, 'Die Person muss gefesselt sein.' end
        Player(ziel).state:set('ds_geknebelt', true, true)
        log(('%s knebelt %s'):format(GetPlayerName(src), GetPlayerName(ziel)), { source = src, target = ziel })
    else
        Player(ziel).state:set('ds_geknebelt', false, true)
    end
    return true
end)

-- Handschellen ab → Knebel auch ab (sonst bliebe jemand dauerhaft stumm)
AddStateBagChangeHandler('ds_cuffed', nil, function(bag, _, wert)
    if wert then return end
    local src = tonumber(bag:match('^player:(%d+)$'))
    if src and Player(src).state.ds_geknebelt then Player(src).state:set('ds_geknebelt', false, true) end
end)

---------------------------------------------------------------------------
-- Bühnen-Mikrofone (/buehne)
---------------------------------------------------------------------------

lib.addCommand('buehne', { help = 'Bühnen-Mikrofone aufstellen und verwalten', restricted = Config.Buehne.recht }, function(src)
    TriggerClientEvent('ds_sprache:client:buehnen', src)
end)

local function speichern()
    SaveResourceFile(RES, 'data/buehnen.json', json.encode(BUEHNEN, { indent = true }), -1)
    GlobalState.ds_buehnen = BUEHNEN
end

lib.callback.register('ds_sprache:server:buehne', function(src, aktion, i, d)
    if not IsPlayerAceAllowed(src, 'command.buehne') then return false, 'Keine Berechtigung.' end
    if aktion == 'neu' then
        d = type(d) == 'table' and d or {}
        local name = type(d.name) == 'string' and d.name:gsub('[%c]', ''):sub(1, 40) or ''
        if #name < 2 then return false, 'Name fehlt.' end
        local c = GetEntityCoords(GetPlayerPed(src))
        BUEHNEN[#BUEHNEN + 1] = {
            name = name, x = math.floor(c.x * 100 + 0.5) / 100, y = math.floor(c.y * 100 + 0.5) / 100, z = math.floor(c.z * 100 + 0.5) / 100,
            reichweite = math.min(math.max(math.floor(tonumber(d.reichweite) or Config.Buehne.reichweite), 10), 120),
            radius = math.min(math.max(tonumber(d.radius) or Config.Buehne.radius, 1.0), 10.0),
        }
        speichern()
        log(('%s stellt Bühnen-Mikrofon „%s“ auf'):format(GetPlayerName(src), name), { source = src })
        return true, ('Mikrofon „%s“ aufgestellt.'):format(name)
    elseif aktion == 'loeschen' then
        local b = BUEHNEN[tonumber(i) or 0]
        if not b then return false end
        table.remove(BUEHNEN, tonumber(i))
        speichern()
        log(('%s entfernt Bühnen-Mikrofon „%s“'):format(GetPlayerName(src), b.name), { source = src })
        return true, 'Gelöscht.'
    end
    return false
end)
