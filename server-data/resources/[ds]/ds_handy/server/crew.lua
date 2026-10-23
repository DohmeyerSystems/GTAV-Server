-- Crew-App: Gang-Verwaltung aus ds_gangs (Mitglieder, Gebiete, Kasse) und Gründungsantrag.
-- Nutzt Handy.* aus server/main.lua; die Logik liegt in ds_gangs.

local APP = 'crew'
local function bereit() return GetResourceState('ds_gangs') == 'started' end

local function online(src, mb)
    local item, meta, g = Handy.mitApp(src, APP)
    if not item then return nil, meta end
    local ok, fehler = Handy.internet(src, meta, g, mb or Config.AppDaten[APP] or 0, 'Crew')
    if not ok then return nil, fehler end
    return item
end

local function weiter(src, fn, mb)
    if not bereit() then return false, 'Dienst nicht verfügbar.' end
    local item, fehler = online(src, mb)
    if not item then return false, fehler end
    return fn()
end

lib.callback.register('ds_handy:server:crew', function(src)
    return weiter(src, function() return true, exports.ds_gangs:Daten(src) end)
end)

lib.callback.register('ds_handy:server:crewAntrag', function(src, d)
    return weiter(src, function() return exports.ds_gangs:Antrag(src, d) end, 0.05)
end)

lib.callback.register('ds_handy:server:crewEinladen', function(src, nummer)
    return weiter(src, function()
        local ziel = Handy.erreichbar(Handy.nummerFormat(nummer))
        if not ziel then return false, 'Unter dieser Nummer ist gerade niemand erreichbar.' end
        return exports.ds_gangs:Einladen(src, ziel)
    end, 0.02)
end)

lib.callback.register('ds_handy:server:crewAntwort', function(src, gang, annehmen)
    return weiter(src, function() return exports.ds_gangs:Antworten(src, gang, annehmen == true) end, 0.02)
end)

lib.callback.register('ds_handy:server:crewRang', function(src, cid, rang)
    return weiter(src, function() return exports.ds_gangs:Rang(src, cid, rang) end, 0.02)
end)

lib.callback.register('ds_handy:server:crewRauswerfen', function(src, cid)
    return weiter(src, function() return exports.ds_gangs:Rauswerfen(src, cid) end, 0.02)
end)

lib.callback.register('ds_handy:server:crewAustreten', function(src)
    return weiter(src, function() return exports.ds_gangs:Austreten(src) end, 0.02)
end)
