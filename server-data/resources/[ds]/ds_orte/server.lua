-- Orte-Werkzeug (Server): speichert verschobene Punkte in data/orte.json und verteilt sie per GlobalState.ds_orte.
-- Die betroffenen Resources übernehmen die Punkte beim Start (patch.lua) – danach neu starten.

local RES = GetCurrentResourceName()
local DEF = {}
for _, o in ipairs(Config.Orte) do DEF[o.key] = o end

local ORTE
do
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/orte.json') or '')
    ORTE = ok and type(d) == 'table' and d or {}
    -- Früher gesetzte Figuren-Punkte lagen auf Hüfthöhe (Figur stand ~1 m zu hoch): einmalig auf Fußhöhe korrigieren
    local korrigiert = false
    for key, v in pairs(ORTE) do
        if DEF[key] and DEF[key].boden and type(v) == 'table' and v.z and not v.boden then
            v.z, v.boden, korrigiert = math.floor((v.z - 1.0) * 100 + 0.5) / 100, true, true
        end
    end
    if korrigiert then SaveResourceFile(RES, 'data/orte.json', json.encode(ORTE, { indent = true, sort_keys = true }), -1) end
    GlobalState.ds_orte = ORTE
end
local offen = {} -- [resource] = Anzahl Änderungen seit dem letzten Neustart

local function log(msg, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Orte] ' .. msg, opts) else print('[ds_orte] ' .. msg) end
end

local function speichern()
    SaveResourceFile(RES, 'data/orte.json', json.encode(ORTE, { indent = true, sort_keys = true }), -1)
    GlobalState.ds_orte = ORTE
end

local function darf(src) return IsPlayerAceAllowed(src, 'command.orte') end
local function resVon(key) return key:match('^([^:]+):') end
local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

lib.addCommand('orte', { help = 'Orte-Werkzeug: Krankenhaus, Autohaus, Bankschalter, Laden-Verkäufer verschieben', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_orte:client:menu', src)
end)

lib.callback.register('ds_orte:server:liste', function(src)
    if not darf(src) then return end
    local status = {}
    for res in pairs(Config.Resources) do status[res] = GetResourceState(res) end
    return { orte = ORTE, offen = offen, status = status }
end)

lib.callback.register('ds_orte:server:setzen', function(src, key, c)
    local d = DEF[key]
    if not darf(src) or not d or type(c) ~= 'table' then return false, 'Nicht erlaubt.' end
    local x, y, z, w = zahl(c.x), zahl(c.y), zahl(c.z), zahl(c.w)
    if not x or not y or not z then return false, 'Ungültige Position.' end
    -- nur an der eigenen Position (oder im eigenen Fahrzeug) setzen
    if #(GetEntityCoords(GetPlayerPed(src)) - vec3(x, y, z)) > 8.0 then return false, 'Zu weit von deiner Position entfernt.' end
    local wert = { x = rund(x), y = rund(y), z = rund(z), w = (d.art ~= 'vec3') and rund(w or 0.0) or nil }
    if d.boden then wert.z, wert.boden = rund(z - 1.0), true end -- Figur: Fußhöhe statt Hüfthöhe
    ORTE[key] = wert
    for _, k in ipairs(d.auch or {}) do ORTE[k] = { x = wert.x, y = wert.y, z = wert.z } end
    speichern()
    local r = resVon(key)
    offen[r] = (offen[r] or 0) + 1
    for _, k in ipairs(d.auch or {}) do local r2 = resVon(k) offen[r2] = (offen[r2] or 0) + 1 end
    log(('%s setzt „%s“ (%s) auf %.2f, %.2f, %.2f'):format(GetPlayerName(src), d.label, d.gruppe, wert.x, wert.y, wert.z), { source = src })
    return true
end)

lib.callback.register('ds_orte:server:zuruecksetzen', function(src, key)
    local d = DEF[key]
    if not darf(src) or not d then return false end
    ORTE[key] = nil
    for _, k in ipairs(d.auch or {}) do ORTE[k] = nil end
    speichern()
    local r = resVon(key)
    offen[r] = (offen[r] or 0) + 1
    log(('%s setzt „%s“ (%s) auf den Standard zurück'):format(GetPlayerName(src), d.label, d.gruppe), { source = src })
    return true
end)

lib.callback.register('ds_orte:server:neustart', function(src, res)
    if not darf(src) or not Config.Resources[res] then return false end
    if GetResourceState(res) ~= 'started' then return false, ('%s läuft nicht.'):format(res) end
    log(('%s startet %s neu (neue Orte übernehmen)'):format(GetPlayerName(src), res), { source = src })
    ExecuteCommand(('restart %s'):format(res))
    offen[res] = nil
    return true
end)
