-- Crew-App (Client): die Oberfläche läuft als App „Crew“ im Tablet (ds_tablet, html/apps/crew.js).
-- Hier nur die Schnittstelle (Export TabletApi); Daten und Rechte prüft der Server (server/tablet.lua).

local function laden() return lib.callback.await('ds_gangs:server:tablet', false) end

-- Server-Aktionen (Whitelist)
local AKTION = {
    einladen = 'tabletEinladen', einladungZurueck = 'tabletEinladungZurueck', rang = 'tabletRang', rauswerfen = 'tabletRauswerfen',
    austreten = 'tabletAustreten', ansage = 'tabletAnsage', ansageLoeschen = 'tabletAnsageLoeschen',
}

local API = {}

API.neu = function() return { laden() } end

API.call = function(d)
    local name = AKTION[d.name]
    if not name then return { false } end
    local args = type(d.args) == 'table' and d.args or {}
    return { lib.callback.await('ds_gangs:server:' .. name, false, table.unpack(args, 1, #args)) }
end

-- nächste Person direkt neben mir (für „Person neben mir einladen“)
API.nachbar = function()
    local p = lib.getClosestPlayer(GetEntityCoords(cache.ped), Config.Tablet.einladenAbstand, false)
    if not p then return { false } end
    return { true, GetPlayerServerId(p), #(GetEntityCoords(cache.ped) - GetEntityCoords(GetPlayerPed(p))) }
end

API.wegpunkt = function(d)
    local x, y = tonumber(d.x), tonumber(d.y)
    if x and y then
        SetNewWaypoint(x + 0.0, y + 0.0)
        Gang.notify(('Wegpunkt gesetzt: %s'):format(tostring(d.name or '')), 'success')
    end
    return 1
end

exports('TabletApi', function(name, d)
    local fn = API[name]
    if not fn then return nil end
    return fn(type(d) == 'table' and d or {})
end)

-- Item „crew_tablet“ und alte Aufrufe: App „Crew“ im Tablet öffnen
exports('tablet', function()
    if GetResourceState('ds_tablet') ~= 'started' then return end
    local ok, d = laden()
    if not ok then return Gang.notify(d or 'Das Tablet zeigt nur einen Sperrbildschirm.', 'error') end
    exports.ds_tablet:Oeffnen('job_crew')
end)
