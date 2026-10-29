-- Koordinaten aller Resources sammeln: Configs (shared_scripts) in einer Sandbox lesen, verschobene Orte (ds_orte)
-- und ingame gesetzte Punkte (GlobalState) dazunehmen. Nichts davon wird verändert.
Punkte = {}

local VEC = {}
VEC.__index = function(v, k)
    if k == 'xyz' then return setmetatable({ x = rawget(v, 'x'), y = rawget(v, 'y'), z = rawget(v, 'z') }, VEC) end
    if k == 'xy' then return setmetatable({ x = rawget(v, 'x'), y = rawget(v, 'y') }, VEC) end
end
local function vec(x, y, z, w)
    if type(x) == 'table' then x, y, z, w = x.x or x[1], x.y or x[2], x.z or x[3], x.w or x[4] end
    return setmetatable({ x = tonumber(x) or 0.0, y = tonumber(y) or 0.0, z = tonumber(z), w = tonumber(w) }, VEC)
end
local function rechnen(f)
    return function(a, b)
        local function wert(v, k) if type(v) == 'number' then return v end return type(v) == 'table' and rawget(v, k) or 0 end
        return vec(f(wert(a, 'x'), wert(b, 'x')), f(wert(a, 'y'), wert(b, 'y')), f(wert(a, 'z'), wert(b, 'z')))
    end
end
VEC.__add = rechnen(function(a, b) return a + b end)
VEC.__sub = rechnen(function(a, b) return a - b end)
VEC.__mul = rechnen(function(a, b) return a * b end)
VEC.__len = function(v) return math.sqrt(v.x ^ 2 + v.y ^ 2 + (v.z or 0) ^ 2) end

-- Platzhalter für alles, was eine Config beim Laden aufruft, aber hier keine Rolle spielt (lib, exports, …)
local leer
leer = setmetatable({}, { __index = function() return leer end, __call = function() return leer end, __newindex = function() end })

local SICHER = { 'assert', 'error', 'ipairs', 'next', 'pairs', 'pcall', 'print', 'rawequal', 'rawget', 'rawlen', 'rawset', 'select',
    'setmetatable', 'getmetatable', 'tonumber', 'tostring', 'type', 'xpcall', 'string', 'table', 'math', 'utf8', 'json',
    'GetHashKey', 'joaat', 'IsDuplicityVersion' }

local function sandbox(res)
    local env = {}
    for _, k in ipairs(SICHER) do env[k] = _G[k] end
    env.table = setmetatable({ clone = function(t) local c = {} for k, v in pairs(t or {}) do c[k] = v end return c end }, { __index = table })
    env.unpack = table.unpack
    env.os = { time = os.time, date = os.date, clock = os.clock }
    env.vec, env.vec2, env.vec3, env.vec4 = vec, vec, vec, vec
    env.vector2, env.vector3, env.vector4 = vec, vec, vec
    env.quat = function() return leer end
    env.lib, env.exports, env.cache, env.locale = leer, leer, leer, function(s) return s end
    env.GlobalState, env.LocalPlayer = {}, leer
    env.GetConvar = function(_, d) return d end
    env.GetConvarInt = function(_, d) return d end
    env.GetCurrentResourceName = function() return res end
    env.GetResourceState = function(r) return GetResourceState(r) end
    env.LoadResourceFile = LoadResourceFile
    env.CreateThread, env.SetTimeout, env.Wait = function() end, function() end, function() end
    env.RegisterNetEvent, env.AddEventHandler, env.TriggerEvent = function() end, function() end, function() end
    env._G = env
    return env -- nichts aus der eigenen Umgebung durchreichen (sonst schriebe eine fremde Config in unsere Config)
end

local function istPunkt(v)
    local t = type(v)
    if t == 'vector3' or t == 'vector4' then return true end
    if t ~= 'table' then return false end
    return type(rawget(v, 'x')) == 'number' and type(rawget(v, 'y')) == 'number' and type(rawget(v, 'z')) == 'number'
end

-- Weltkoordinate? (Versätze, Drehungen und Farben liegen nahe 0)
local function inDerWelt(v) return math.abs(v.x) + math.abs(v.y) > 30 and math.abs(v.x) < 9000 and math.abs(v.y) < 9000 end

-- Keine Orte: Drehungen, Versätze, Größen, Farben
local KEIN_ORT = { rot = true, rotation = true, offset = true, versatz = true, groesse = true, size = true, scale = true, farbe = true, color = true, drehung = true }

local function rund(v) return v and math.floor(v * 100 + 0.5) / 100 or nil end

---Alle Punkte in einer Tabelle: pfad = 'Config.Hospitals.1.respawn'
local function sammeln(t, pfad, aus, gesehen, tiefe)
    if tiefe > 10 or gesehen[t] then return end
    gesehen[t] = true
    local schluessel = {}
    for k in pairs(t) do if type(k) == 'string' or type(k) == 'number' then schluessel[#schluessel + 1] = k end end
    table.sort(schluessel, function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == 'number'
    end)
    for _, k in ipairs(schluessel) do
        local v = t[k]
        local p = pfad == '' and tostring(k) or (pfad .. '.' .. tostring(k))
        if KEIN_ORT[tostring(k):lower()] then
            -- überspringen
        elseif istPunkt(v) then
            local w = (type(v) == 'vector4' or type(v) == 'table') and v.w or nil
            if inDerWelt(v) then aus[#aus + 1] = { pfad = p, x = rund(v.x), y = rund(v.y), z = rund(v.z), w = rund(tonumber(w)) } end
        elseif type(v) == 'table' then
            sammeln(v, p, aus, gesehen, tiefe + 1)
        end
    end
end

---Konfig-Dateien einer Resource aus dem Manifest (shared_scripts, dazu server/client-Skripte mit „config“ im Namen)
local function dateien(res)
    local l = {}
    for _, art in ipairs({ 'shared_script', 'server_script', 'client_script' }) do
        for i = 0, GetNumResourceMetadata(res, art) - 1 do
            local f = GetResourceMetadata(res, art, i)
            if f and not f:find('*', 1, true) and (art == 'shared_script' or f:lower():find('config', 1, true)) then
                local r2, pfad = f:match('^@([^/]+)/(.+)$')
                if not r2 then l[#l + 1] = { res, f }
                elseif r2 ~= 'ox_lib' and r2 ~= 'oxmysql' and r2 ~= 'ds_orte' and r2 ~= 'qbx_core' then l[#l + 1] = { r2, pfad } end
            end
        end
    end
    return l
end

local cache = {} -- [res] = { zeit, liste, fehler }

---Punkte einer Resource lesen → liste, fehler (60 s zwischengespeichert)
function Punkte.ausConfig(res)
    local c = cache[res]
    if c and os.time() - c.zeit < 60 then return c.liste, c.fehler end
    local liste, fehler = Punkte.lesen(res)
    cache[res] = { zeit = os.time(), liste = liste, fehler = fehler }
    return liste, fehler
end

function Punkte.lesen(res)
    local env = sandbox(res)
    local vorher = {}
    for k in pairs(env) do vorher[k] = true end
    local fehler = {}
    local doppelt = {}
    for _, d in ipairs(dateien(res)) do
        local key = d[1] .. '/' .. d[2]
        if not doppelt[key] then
            doppelt[key] = true
            local code = LoadResourceFile(d[1], d[2])
            if code then
                local fn, err = load(code, ('@%s/%s'):format(d[1], d[2]), 't', env)
                if fn then
                    local ok, e = pcall(fn)
                    if not ok then fehler[#fehler + 1] = ('%s: %s'):format(d[2], tostring(e):sub(1, 160)) end
                else
                    fehler[#fehler + 1] = ('%s: %s'):format(d[2], tostring(err):sub(1, 160))
                end
            end
        end
    end
    local aus = {}
    local namen = {}
    for k, v in pairs(env) do if not vorher[k] and type(v) == 'table' and type(k) == 'string' then namen[#namen + 1] = k end end
    table.sort(namen)
    for _, k in ipairs(namen) do sammeln(env[k], k, aus, {}, 0) end
    return aus, fehler
end

---Ein Punkt aus der Config einer Resource (z. B. Standardort vor dem ingame Setzen)
function Punkte.standard(res, pfad)
    for _, p in ipairs((Punkte.ausConfig(res))) do if p.pfad == pfad then return p end end
end

---Verschobene Orte aus ds_orte (Schlüssel 'resource:pfad')
local function orte()
    local ok, d = pcall(json.decode, LoadResourceFile('ds_orte', 'data/orte.json') or '')
    return ok and type(d) == 'table' and d or {}
end

---Alle Punkte, nach Gruppen: { { id, titel, res, punkte = { { id, pfad, x, y, z, w, orte } } }, fehler }
function Punkte.alle()
    local gruppen, fehler = {}, {}
    local o = orte()
    for _, res in ipairs(Config.Resources) do
        if GetResourceState(res) ~= 'missing' then
            local l, f = Punkte.ausConfig(res)
            for _, e in ipairs(f) do fehler[#fehler + 1] = ('%s/%s'):format(res, e) end
            local kopie = {}
            for i, p in ipairs(l) do kopie[i] = { pfad = p.pfad, x = p.x, y = p.y, z = p.z, w = p.w } end
            l = kopie
            for _, p in ipairs(l) do
                p.id = res .. ':' .. p.pfad
                local v = o[p.id]
                if type(v) == 'table' and v.x then p.x, p.y, p.z, p.w, p.orte = v.x, v.y, v.z, v.w or p.w, true end
            end
            if #l > 0 then
                local titel = Config.Titel[res] or GetResourceMetadata(res, 'description', 0) or res
                gruppen[#gruppen + 1] = { id = res, titel = titel, res = res, punkte = l }
            end
        end
    end
    -- ingame gesetzte Punkte (per Befehl, gespeichert in der jeweiligen Resource)
    for _, q in ipairs(Config.Ingame) do
        local wert = GlobalState[q.state]
        local l = {}
        if type(wert) == 'table' or istPunkt(wert) then
            if istPunkt(wert) then
                l[1] = { pfad = q.state, x = rund(wert.x), y = rund(wert.y), z = rund(wert.z), w = rund(tonumber(wert.w)) }
            else
                sammeln(wert, q.state, l, {}, 0)
            end
        end
        for _, p in ipairs(l) do p.id = 'gs:' .. p.pfad end
        if #l > 0 then gruppen[#gruppen + 1] = { id = 'gs:' .. q.state, titel = q.titel .. ' (ingame gesetzt)', res = q.res, punkte = l, befehl = q.befehl } end
    end
    return gruppen, fehler
end
