-- Firmen-App: Branchenbuch, Jobbörse mit Bewerbung, „Mein Betrieb“ fürs Personal. Die Logik liegt in ds_firmen;
-- Aktionen der eigenen Firma laufen über exports.ds_firmen:HandyApi (nur freigegebene Aktionen, gleiche Rechteprüfung wie am Tablet).

local APP = 'firmen'
local function bereit() return GetResourceState('ds_firmen') == 'started' end

local function online(src, mb)
    local item, meta, g = Handy.mitApp(src, APP)
    if not item then return nil, meta end
    local ok, fehler = Handy.internet(src, meta, g, mb or Config.AppDaten[APP] or 0, 'Firmen')
    if not ok then return nil, fehler end
    return item
end

local function weiter(src, fn, mb)
    if not bereit() then return false, 'Dienst nicht verfügbar.' end
    local item, fehler = online(src, mb)
    if not item then return false, fehler end
    return fn()
end

lib.callback.register('ds_handy:server:firmen', function(src)
    return weiter(src, function()
        local f = exports.ds_firmen
        return true, { verzeichnis = f:Verzeichnis(), stellen = f:OffeneStellen(), bewerbungen = f:MeineBewerbungen(src), betriebe = f:GetFirmen(src) }
    end)
end)

lib.callback.register('ds_handy:server:firmaProfil', function(src, id)
    return weiter(src, function()
        local p = exports.ds_firmen:FirmaProfil(tonumber(id))
        if not p then return false, 'Diese Firma gibt es nicht mehr.' end
        return true, p
    end, 0.1)
end)

lib.callback.register('ds_handy:server:firmaBewerben', function(src, stelle, text)
    return weiter(src, function() return exports.ds_firmen:Bewerben(src, tonumber(stelle), text) end, 0.02)
end)

lib.callback.register('ds_handy:server:firmaZurueckziehen', function(src, id)
    return weiter(src, function() return exports.ds_firmen:BewerbungZurueckziehen(src, tonumber(id)) end, 0.01)
end)

---Aktion der eigenen Firma → { ok, daten | meldung }
lib.callback.register('ds_handy:server:firmaApi', function(src, aktion, firma, daten)
    if type(aktion) ~= 'string' then return false end
    return weiter(src, function() return true, exports.ds_firmen:HandyApi(src, aktion, tonumber(firma), type(daten) == 'table' and daten or {}) end, 0.05)
end)
