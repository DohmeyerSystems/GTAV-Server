-- Postleitzahlen und Adressen. PLZ = GTA-Zone an der Position (data/plz.json)

local PLZ = json.decode(LoadResourceFile(GetCurrentResourceName(), 'data/plz.json') or '{}') or {}
local nachNummer = {}
for zone, p in pairs(PLZ) do p.zone = zone nachNummer[p.plz] = p end

local function notify(msg, kind) lib.notify({ title = 'Karte', description = msg, type = kind or 'inform', duration = 8000 }) end

---PLZ-Eintrag an einer Position: { plz, ort, teil, zone } oder nil (z. B. auf dem Meer)
local function plzAn(coords)
    coords = coords or GetEntityCoords(cache.ped)
    return PLZ[GetNameOfZone(coords.x, coords.y, coords.z)]
end

-- Hausnummern: Scandaten einmal laden (Raster wird hier nicht gebraucht)
CreateThread(function()
    Wait(3000)
    local d
    for _, datei in ipairs({ 'data/karte.json', 'karte.json' }) do -- karte.json = Ausweichdatei des Servers
        local ok, x = pcall(json.decode, LoadResourceFile(GetCurrentResourceName(), datei) or '')
        if ok and type(x) == 'table' and x.knoten and (not d or (x.erstellt or '') > (d.erstellt or '')) then d = x end
    end
    if d then
        d.raster = nil
        Hausnummern.laden(d, false)
    end
end)

---Adresse an einer Position (mit Hausnummer, sobald die Karte gescannt ist)
---@return { strasse: string, nr: string?, km: string?, kreuzung: string?, plz: string?, ort: string?, teil: string?, text: string, kurz: string }
local function adresse(coords)
    coords = coords or GetEntityCoords(cache.ped)
    local s, k = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local strasse = GetStreetNameFromHashKey(s)
    local kreuzung = k ~= 0 and GetStreetNameFromHashKey(k) or nil
    if kreuzung == '' then kreuzung = nil end
    local h = Hausnummern.an(coords.x, coords.y, strasse, Config.Hausnummern.maxEntfernung)
    if h and h.strasse ~= strasse then h = nil end
    -- „Strawberry Ave 24“, auf Autobahnen „Olympic Fwy, km 3,4“, ohne Daten „Straße / Kreuzung“
    local zeile = h and h.nr and ('%s %s'):format(strasse, h.nr) or h and h.km and ('%s, km %s'):format(strasse, h.km)
        or ('%s%s'):format(strasse, kreuzung and (' / ' .. kreuzung) or '')
    local p = plzAn(coords)
    local ort = p and ('%s %s'):format(p.plz, p.ort) or 'ohne PLZ'
    local teil = p and p.teil ~= p.ort and (' (%s)'):format(p.teil) or ''
    return {
        strasse = strasse, nr = h and h.nr, km = h and h.km, kreuzung = kreuzung, plz = p and p.plz, ort = p and p.ort, teil = p and p.teil,
        text = ('%s, %s%s'):format(zeile, ort, teil),
        kurz = ('%s · %s'):format(zeile, p and ('%s %s'):format(p.plz, p.teil) or 'ohne PLZ'),
    }
end

exports('PLZ', plzAn)
exports('Adresse', adresse)
exports('PlzListe', function() return PLZ end)

---------------------------------------------------------------------------
-- Gebietsmitte je PLZ (einmalig grob abgetastet, für /plz-Wegpunkte)
---------------------------------------------------------------------------

local mitten

local function mittenBerechnen()
    if mitten then return mitten end
    local B, schritt = Config.Bereich, 100.0
    local punkte = {}
    local n = 0
    for x = B.x0, B.x1, schritt do
        for y = B.y0, B.y1, schritt do
            local zone = GetNameOfZone(x, y, 50.0)
            if PLZ[zone] then
                local l = punkte[zone]
                if not l then l = {} punkte[zone] = l end
                l[#l + 1] = vec2(x, y)
            end
            n += 1
            if n % 2000 == 0 then Wait(0) end
        end
    end
    mitten = {}
    for zone, l in pairs(punkte) do
        local sx, sy = 0.0, 0.0
        for _, p in ipairs(l) do sx, sy = sx + p.x, sy + p.y end
        local m = vec2(sx / #l, sy / #l)
        -- nächster Punkt, der wirklich in der Zone liegt (Gebiete können verwinkelt sein)
        local best, bestD = l[1], math.huge
        for _, p in ipairs(l) do
            local d = #(p - m)
            if d < bestD then best, bestD = p, d end
        end
        mitten[zone] = best
    end
    return mitten
end

exports('PlzMitte', function(plz)
    local p = nachNummer[tostring(plz)]
    if not p then return end
    return mittenBerechnen()[p.zone]
end)

RegisterCommand(Config.PlzBefehl, function(_, args)
    local nummer = tostring(args[1] or ''):gsub('%D', '')
    if nummer == '' then
        local p = plzAn()
        return notify(p and ('Du bist in %s %s (%s).'):format(p.plz, p.ort, p.teil) or 'Hier gibt es keine Postleitzahl.')
    end
    local p = nachNummer[nummer]
    if not p then return notify(('Die PLZ %s gibt es nicht.'):format(nummer), 'error') end
    local m = mittenBerechnen()[p.zone]
    if not m then return notify('Gebiet nicht gefunden.', 'error') end
    SetNewWaypoint(m.x, m.y)
    notify(('Wegpunkt gesetzt: %s %s (%s).'):format(p.plz, p.ort, p.teil), 'success')
end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.PlzBefehl, 'Wegpunkt zu einer Postleitzahl (ohne Nummer: eigene PLZ)', { { name = 'plz', help = 'z. B. 10115' } })

RegisterCommand(Config.AdresseBefehl, function()
    notify(adresse().text)
end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.AdresseBefehl, 'Aktuelle Adresse (Straße, PLZ, Ort) anzeigen')
