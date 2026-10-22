-- Kartenscan: nimmt die Teile vom Client an und speichert data/karte.json

local scans = {} -- [src] = { knoten = {} }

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
    local ok = SaveResourceFile(GetCurrentResourceName(), 'data/karte.json', json.encode(daten), -1)
    local text = ('Kartenscan gespeichert: %d Knoten, %d Straßen, Raster %dx%d. Jetzt „restart ds_karte“ (oder Server-Neustart), damit die Spieler die Karte bekommen.')
        :format(#s.knoten, #(d.strassen or {}), d.raster.nx or 0, d.raster.ny or 0)
    log(text, { source = src })
    lib.notify(src, { title = 'Kartenscan', description = ok and text or 'Speichern fehlgeschlagen (Schreibrechte im Resource-Ordner?).', type = ok and 'success' or 'error', duration = 20000 })
end)

AddEventHandler('playerDropped', function() scans[source] = nil end)
