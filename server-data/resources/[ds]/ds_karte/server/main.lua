-- Kartenscan: nimmt die Teile vom Client an und speichert data/karte.json

local scans = {} -- [src] = { knoten = {} }
local RES = GetCurrentResourceName()
local PLZ = json.decode(LoadResourceFile(RES, 'data/plz.json') or '{}') or {}

---------------------------------------------------------------------------
-- Hausnummern: Daten laden bzw. berechnen und speichern
---------------------------------------------------------------------------

---karte.json laden: data/karte.json, sonst Ausweichdatei karte.json im Resource-Ordner (die neuere zählt)
local function datenLaden()
    local best
    for _, datei in ipairs({ 'data/karte.json', 'karte.json' }) do
        local ok, d = pcall(json.decode, LoadResourceFile(RES, datei) or '')
        if ok and type(d) == 'table' and d.knoten and (not best or (d.erstellt or '') > (best.erstellt or '')) then best = d end
    end
    return best
end

local letzterScan -- bleibt im Speicher, falls das Speichern scheitert (/kartespeichern)

local function existiert(pfad)
    local f = io.open(pfad, 'r')
    if f then f:close() return 'ja' end
    return 'nein'
end

---data/karte.json schreiben; klappt das nicht, Ausweichdatei karte.json im Resource-Ordner.
---Bei Fehler mit Grund und Hinweis, welche Dateien der Server tatsächlich sieht.
local function speichern(daten)
    local inhalt = json.encode(daten)
    local basis = GetResourcePath(RES)
    if SaveResourceFile(RES, 'data/karte.json', inhalt, -1) then return true end
    local versuche = {}
    for _, datei in ipairs({ 'data/karte.json', 'karte.json' }) do
        if datei == 'karte.json' and SaveResourceFile(RES, datei, inhalt, -1) then
            return true, nil, 'Gespeichert als karte.json im Resource-Ordner (data/ nicht beschreibbar).'
        end
        local pfad = ('%s/%s'):format(basis, datei)
        local f, err = io.open(pfad, 'w')
        if f then
            f:write(inhalt)
            f:close()
            return true, nil, datei ~= 'data/karte.json' and 'Gespeichert als karte.json im Resource-Ordner (data/ nicht beschreibbar).' or nil
        end
        versuche[#versuche + 1] = tostring(err)
    end
    return false, ('%s | Server sieht: fxmanifest.lua=%s, data/plz.json=%s (Pfad %s)'):format(table.concat(versuche, ' | '),
        existiert(basis .. '/fxmanifest.lua'), existiert(basis .. '/data/plz.json'), basis)
end

---Abstände entlang der Straßen berechnen und in karte.json schreiben
local function hausnummernBerechnen(daten)
    if not Hausnummern.laden(daten, true) then return false, 'Keine Scandaten – zuerst /kartescan.' end
    local start = os.clock()
    daten.abstand = Hausnummern.berechnen(Config.Hausnummern.zentren, function() Wait(0) end)
    daten.hausAbstand = Config.Hausnummern.abstand
    Hausnummern.laden(daten, true)
    letzterScan = daten
    local ok, fehler, hinweis = speichern(daten)
    if hinweis then print('[ds_karte] ' .. hinweis) end
    if not ok then
        local text = ('Speichern fehlgeschlagen: %s. Schreibrechte prüfen (Linux: sudo chown -R fivem:fivem <Repo>/server-data), dann /kartespeichern – ohne neuen Scan.'):format(fehler)
        print('[ds_karte] ' .. text)
        return false, text
    end
    return true, ('Hausnummern berechnet (%d Knoten, %.1f s).'):format(#daten.knoten // 4, os.clock() - start)
end

lib.addCommand('kartespeichern', {
    help = 'Letzten Kartenscan erneut speichern (nach behobenem Schreibfehler)',
    restricted = Config.Scan.recht,
}, function(src)
    local ok, fehler
    if letzterScan then ok, fehler = speichern(letzterScan) else fehler = 'Kein Scan im Speicher (Server neu gestartet?) – /kartescan wiederholen.' end
    local msg = ok and 'Karte gespeichert. Jetzt „restart ds_karte“.' or ('Speichern fehlgeschlagen: %s'):format(fehler)
    if src == 0 then print('[ds_karte] ' .. msg) else lib.notify(src, { title = 'Karte', description = msg, type = ok and 'success' or 'error', duration = 20000 }) end
end)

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

---Stadtteil (GTA-Zone) an einer Position auf dem Server: { code, teil, plz }
exports('Zone', function(coords)
    if not coords then return end
    local code = Hausnummern.zone(coords.x, coords.y)
    if not code then return end
    local p = PLZ[code]
    return { code = code, teil = p and p.teil or code, plz = p and p.plz }
end)

---Mittelpunkt und Fläche aller Zonen: [code] = { x, y, flaeche, teil }
exports('Zonen', function()
    local l = {}
    for code, z in pairs(Hausnummern.zonenInfo() or {}) do
        l[code] = { x = z.x, y = z.y, flaeche = z.flaeche, teil = PLZ[code] and PLZ[code].teil or code }
    end
    return l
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
    local ok, fehler = hausnummernBerechnen(daten)
    local text = ok and ('Kartenscan gespeichert: %d Knoten, %d Straßen, Raster %dx%d. Jetzt „restart ds_karte“ (oder Server-Neustart), damit die Spieler die Karte bekommen.')
        :format(#s.knoten, #(d.strassen or {}), d.raster.nx or 0, d.raster.ny or 0) or fehler
    log(text, { source = src })
    lib.notify(src, { title = 'Kartenscan', description = text, type = ok and 'success' or 'error', duration = 30000 })
end)

AddEventHandler('playerDropped', function() scans[source] = nil end)
