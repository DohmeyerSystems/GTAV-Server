-- Kartenscan: nimmt die Teile vom Client an und speichert data/karte.json

local scans = {} -- [src] = { knoten = {} }
local RES = GetCurrentResourceName()
local PLZ = json.decode(LoadResourceFile(RES, 'data/plz.json') or '{}') or {}

---------------------------------------------------------------------------
-- Hausnummern: Daten laden bzw. berechnen und speichern
---------------------------------------------------------------------------

local function datenLaden()
    local ok, d = pcall(json.decode, LoadResourceFile(RES, 'data/karte.json') or '')
    return ok and type(d) == 'table' and d or nil
end

---Abstände entlang der Straßen berechnen und in karte.json schreiben
local function hausnummernBerechnen(daten)
    if not Hausnummern.laden(daten, true) then return false, 'Keine Scandaten – zuerst /kartescan.' end
    local start = os.clock()
    daten.abstand = Hausnummern.berechnen(Config.Hausnummern.zentren, function() Wait(0) end)
    daten.hausAbstand = Config.Hausnummern.abstand
    Hausnummern.laden(daten, true)
    local ok = SaveResourceFile(RES, 'data/karte.json', json.encode(daten), -1)
    return ok, ('Hausnummern berechnet (%d Knoten, %.1f s).'):format(#daten.knoten // 4, os.clock() - start)
end

CreateThread(function()
    local d = datenLaden()
    if not d or not d.knoten then return end
    if d.abstand then Hausnummern.laden(d, true) return end
    local ok, msg = hausnummernBerechnen(d) -- ältere Scans ohne Hausnummern nachrüsten
    print(('[ds_karte] %s%s'):format(msg, ok and ' Neustart von ds_karte nötig, damit die Spieler sie bekommen.' or ''))
end)

lib.addCommand('hausnummern', {
    help = 'Hausnummern aus dem letzten Kartenscan neu berechnen (z. B. nach Änderung von Config.Hausnummern)',
    restricted = Config.Scan.recht,
}, function(src)
    CreateThread(function()
        local d = datenLaden()
        if not d then return end
        local ok, msg = hausnummernBerechnen(d)
        msg = msg .. (ok and ' Jetzt „restart ds_karte“.' or '')
        if src == 0 then print(msg) else lib.notify(src, { title = 'Karte', description = msg, type = ok and 'success' or 'error', duration = 15000 }) end
    end)
end)

---Adresse auf dem Server (z. B. für Immobilien): aus den Scandaten
---@return { strasse: string?, nr: string?, km: string?, plz: string?, ort: string?, teil: string?, text: string }?
exports('Adresse', function(coords)
    if not coords or not Hausnummern.bereit() then return end
    local h = Hausnummern.an(coords.x, coords.y, nil, Config.Hausnummern.maxEntfernung)
    local p = PLZ[Hausnummern.zone(coords.x, coords.y) or '']
    local strasse = h and (h.nr and ('%s %s'):format(h.strasse, h.nr) or h.km and ('%s, km %s'):format(h.strasse, h.km) or h.strasse) or nil
    local ort = p and ('%s %s'):format(p.plz, p.ort) or nil
    return {
        strasse = h and h.strasse, nr = h and h.nr, km = h and h.km, plz = p and p.plz, ort = p and p.ort, teil = p and p.teil,
        text = table.concat({ strasse, ort and (ort .. (p.teil ~= p.ort and (' (%s)'):format(p.teil) or '')) }, ', '),
    }
end)

local function log(msg, opts) if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Karte] ' .. msg, opts) else print('[ds_karte] ' .. msg) end end

lib.addCommand('kartescan', {
    help = 'Karte aus dem Spiel auslesen (Straßen, PLZ-Gebiete, Gelände). Nochmal = abbrechen',
    params = { { name = 'modus', type = 'string', help = '„teleport“, falls Straßen aus der Ferne nicht laden', optional = true } },
    restricted = Config.Scan.recht,
}, function(src, args)
    if src == 0 then return print('Nur ingame möglich.') end
    TriggerClientEvent('ds_karte:client:scan', src, args.modus)
end)

RegisterNetEvent('ds_karte:server:scanStart', function()
    local src = source
    if not IsPlayerAceAllowed(src, 'command.kartescan') then return end -- Recht kommt von lib.addCommand (restricted)
    scans[src] = { knoten = {} }
end)

RegisterNetEvent('ds_karte:server:scanKnoten', function(teil)
    local s = scans[source]
    if not s or type(teil) ~= 'table' then return end
    for _, k in ipairs(teil) do
        if type(k) == 'table' and #k >= 3 then s.knoten[#s.knoten + 1] = k end
    end
end)

RegisterNetEvent('ds_karte:server:scanAbbruch', function() scans[source] = nil end)

RegisterNetEvent('ds_karte:server:scanEnde', function(d)
    local src = source
    local s = scans[src]
    scans[src] = nil
    if not s or type(d) ~= 'table' or type(d.raster) ~= 'table' then return end
    -- Knoten flach speichern: x, y, Straße, Feldweg (spart Platz)
    local flach = {}
    for _, k in ipairs(s.knoten) do
        flach[#flach + 1] = k[1]
        flach[#flach + 1] = k[2]
        flach[#flach + 1] = k[3]
        flach[#flach + 1] = k[4] or 0
    end
    local daten = {
        version = 1, erstellt = os.date('%Y-%m-%d %H:%M'), bereich = d.bereich,
        raster = d.raster, strassen = d.strassen, knoten = flach, info = d.info,
    }
    local ok = hausnummernBerechnen(daten)
    local text = ('Kartenscan gespeichert: %d Knoten, %d Straßen, Raster %dx%d. Jetzt „restart ds_karte“ (oder Server-Neustart), damit die Spieler die Karte bekommen.')
        :format(#s.knoten, #(d.strassen or {}), d.raster.nx or 0, d.raster.ny or 0)
    log(text, { source = src })
    lib.notify(src, { title = 'Kartenscan', description = ok and text or 'Speichern fehlgeschlagen (Schreibrechte im Resource-Ordner?).', type = ok and 'success' or 'error', duration = 20000 })
end)

AddEventHandler('playerDropped', function() scans[source] = nil end)
