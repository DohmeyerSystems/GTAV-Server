-- Aufzüge (Server): Daten in data/aufzuege.json, verteilt per GlobalState.ds_aufzuege, Zugangsprüfung je Etage.
-- Aufzug = { name, etagen = { { name, x, y, z, w, jobs = { [job] = Mindestrang } | nil, dienst = true|nil } } }

local RES = GetCurrentResourceName()
local AUFZUEGE

do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/aufzuege.json') or '')
    AUFZUEGE = ok and type(d) == 'table' and d or {}
    GlobalState.ds_aufzuege = AUFZUEGE
end

local function log(msg, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Aufzug] ' .. msg, opts) else print('[ds_aufzug] ' .. msg) end
end

local function speichern()
    SaveResourceFile(RES, 'data/aufzuege.json', json.encode(AUFZUEGE, { indent = true }), -1)
    GlobalState.ds_aufzuege = AUFZUEGE
end

local function darf(src) return IsPlayerAceAllowed(src, 'command.aufzug') end
local function text(v, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    return v ~= '' and v:sub(1, max or 40) or nil
end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

local function hier(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    return { x = rund(c.x), y = rund(c.y), z = rund(c.z), w = rund(GetEntityHeading(ped)) }
end

---Zugang: jobs = { police = 0, ambulance = 2 } (Mindestrang), dienst = nur im Dienst. Ohne jobs: alle.
local function zugang(src, etage)
    if not etage.jobs or not next(etage.jobs) then return true end
    local p = exports.qbx_core:GetPlayer(src)
    local j = p and p.PlayerData.job
    if not j then return false end
    local min = etage.jobs[j.name]
    if not min or (j.grade and j.grade.level or 0) < min then return false end
    if etage.dienst and not j.onduty then return false end
    return true
end

lib.callback.register('ds_aufzug:server:zugang', function(src, a, e)
    local auf = AUFZUEGE[tonumber(a) or 0]
    if not auf then return {} end
    local l = {}
    for i, etage in ipairs(auf.etagen) do l[i] = zugang(src, etage) end
    return l
end)

local zuletzt = {}
lib.callback.register('ds_aufzug:server:fahren', function(src, a, von, nach)
    local auf = AUFZUEGE[tonumber(a) or 0]
    local start, ziel = auf and auf.etagen[tonumber(von) or 0], auf and auf.etagen[tonumber(nach) or 0]
    if not start or not ziel or von == nach then return false end
    if zuletzt[src] and os.time() - zuletzt[src] < Config.Sperre then return false end
    if #(GetEntityCoords(GetPlayerPed(src)) - vec3(start.x, start.y, start.z)) > Config.Reichweite + 2.0 then return false, 'Zu weit vom Aufzug entfernt.' end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return false end
    if not zugang(src, ziel) then return false, 'Für diese Etage brauchst du eine Berechtigung.' end
    zuletzt[src] = os.time()
    return true, { x = ziel.x, y = ziel.y, z = ziel.z, w = ziel.w }
end)

AddEventHandler('playerDropped', function() zuletzt[source] = nil end)

---------------------------------------------------------------------------
-- Team: /aufzug
---------------------------------------------------------------------------

lib.addCommand('aufzug', { help = 'Aufzüge anlegen und bearbeiten (Etagen an deiner Position)', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_aufzug:client:admin', src)
end)

local aktionen = {}

function aktionen.neu(src, d)
    local name, etage = text(d.name), text(d.etage) or 'Erdgeschoss'
    if not name then return false, 'Name fehlt.' end
    local e = hier(src)
    e.name = etage
    AUFZUEGE[#AUFZUEGE + 1] = { name = name, etagen = { e } }
    return true, ('Aufzug „%s“ angelegt – jetzt in die nächste Etage gehen und sie hinzufügen.'):format(name), #AUFZUEGE
end

function aktionen.etage(src, d, auf)
    if #auf.etagen >= Config.MaxEtagen then return false, 'Zu viele Etagen.' end
    local e = hier(src)
    e.name = text(d.etage) or ('Etage %d'):format(#auf.etagen + 1)
    table.insert(auf.etagen, math.min(tonumber(d.position) or #auf.etagen + 1, #auf.etagen + 1), e)
    return true, ('Etage „%s“ hinzugefügt.'):format(e.name)
end

function aktionen.verschieben(src, d, auf)
    local e = auf.etagen[tonumber(d.i) or 0]
    if not e then return false end
    local p = hier(src)
    e.x, e.y, e.z, e.w = p.x, p.y, p.z, p.w
    return true, 'Haltepunkt verschoben.'
end

function aktionen.umbenennen(_, d, auf)
    if d.i then
        local e = auf.etagen[tonumber(d.i) or 0]
        if not e or not text(d.name) then return false end
        e.name = text(d.name)
    else
        if not text(d.name) then return false end
        auf.name = text(d.name)
    end
    return true, 'Umbenannt.'
end

function aktionen.zugang(_, d, auf)
    local e = auf.etagen[tonumber(d.i) or 0]
    if not e then return false end
    local jobs = {}
    for teil in tostring(d.jobs or ''):gmatch('[^,%s]+') do
        local job, rang = teil:match('^([%w_]+):?(%d*)$')
        if job then jobs[job:lower()] = tonumber(rang) or 0 end
    end
    e.jobs = next(jobs) and jobs or nil
    e.dienst = e.jobs and d.dienst == true or nil
    return true, e.jobs and 'Zugang eingeschränkt.' or 'Für alle freigegeben.'
end

function aktionen.sortieren(_, d, auf)
    local i, r = tonumber(d.i) or 0, tonumber(d.richtung) or 0
    local j = i + r
    if not auf.etagen[i] or not auf.etagen[j] then return false end
    auf.etagen[i], auf.etagen[j] = auf.etagen[j], auf.etagen[i]
    return true, 'Reihenfolge geändert.'
end

function aktionen.etageLoeschen(_, d, auf)
    if not auf.etagen[tonumber(d.i) or 0] then return false end
    table.remove(auf.etagen, tonumber(d.i))
    return true, 'Etage gelöscht.'
end

lib.callback.register('ds_aufzug:server:admin', function(src, aktion, a, d)
    if not darf(src) or not aktionen[aktion] then return false, 'Keine Berechtigung.' end
    d = type(d) == 'table' and d or {}
    local auf
    if aktion ~= 'neu' then
        auf = AUFZUEGE[tonumber(a) or 0]
        if not auf then return false, 'Aufzug nicht gefunden.' end
    end
    local ok, msg, extra = aktionen[aktion](src, d, auf)
    if ok then
        speichern()
        log(('%s: %s (%s)'):format(GetPlayerName(src), msg, auf and auf.name or d.name or '?'), { source = src })
    end
    return ok, msg, extra
end)

lib.callback.register('ds_aufzug:server:aufzugLoeschen', function(src, a)
    if not darf(src) or not AUFZUEGE[tonumber(a) or 0] then return false end
    local name = AUFZUEGE[tonumber(a)].name
    table.remove(AUFZUEGE, tonumber(a))
    speichern()
    log(('%s löscht den Aufzug „%s“'):format(GetPlayerName(src), name), { source = src })
    return true
end)
