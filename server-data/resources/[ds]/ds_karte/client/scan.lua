-- Kartenscan (Team, /kartescan): liest die Karte aus dem Spiel aus und schickt sie an den Server.
-- 1. Feines Raster: Zone, Land/Wasser, Geländehöhe (Höhenkarte ist immer geladen, kein Teleport nötig)
-- 2. Straßen: Blockweise Straßenknoten laden und abfragen (Position, Straßenname, Feldweg)
-- Modus „teleport“: fliegt jeden Block an, falls Straßendaten aus der Ferne nicht laden.

local laeuft = false
local versteckt -- Startposition, solange der Spieler zum Anfliegen unsichtbar ist

local function verstecken(ped)
    if versteckt then return end
    versteckt = GetEntityCoords(ped)
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityInvincible(ped, true)
end

local function zurueck(ped)
    if not versteckt then return end
    SetEntityCoordsNoOffset(ped, versteckt.x, versteckt.y, versteckt.z, false, false, false)
    FreezeEntityPosition(ped, false)
    SetEntityVisible(ped, true, false)
    SetEntityInvincible(ped, false)
    versteckt = nil
end

local function strassenLaden(bx, by, x2, y2, timeout)
    local ende = GetGameTimer() + timeout
    while not RequestPathsPreferAccurateBoundingstruct(bx, by, x2, y2) and GetGameTimer() < ende do Wait(50) end
    return AreNodesLoadedForArea(bx, by, x2, y2)
end

local function notify(msg, kind) lib.notify({ title = 'Kartenscan', description = msg, type = kind or 'inform', duration = 10000 }) end
local function fortschritt(text) lib.showTextUI(text, { icon = 'map', position = 'top-center' }) end

local function rasterScan(B, schritt)
    local nx = math.floor((B.x1 - B.x0) / schritt) + 1
    local ny = math.floor((B.y1 - B.y0) / schritt) + 1
    local zonen, zonenIndex = {}, {}
    local zone, hoehe = {}, {}
    local n = 0
    for j = 0, ny - 1 do
        local y = B.y0 + j * schritt
        for i = 0, nx - 1 do
            local x = B.x0 + i * schritt
            local top = GetHeightmapTopZForPosition(x, y)
            local unten = GetHeightmapBottomZForPosition(x, y)
            -- Wasser: Wasserfläche über dem Boden (Seen, Flüsse) oder Meer (Höhenkarte liefert dort ≤ 0)
            local wasser, wh = GetWaterHeightNoWaves(x, y, math.max(top, 0.0) + 50.0)
            if not wasser then wasser, wh = GetWaterHeight(x, y, math.max(top, 0.0) + 50.0) end
            local istWasser = (wasser and wh > unten + 0.5 and wh > top - 1.0) or top <= 0.0
            local name = GetNameOfZone(x, y, istWasser and wh or top)
            local zi = zonenIndex[name]
            if not zi then
                zonen[#zonen + 1] = name
                zi = #zonen
                zonenIndex[name] = zi
            end
            n += 1
            zone[n] = zi
            hoehe[n] = istWasser and -9999 or math.floor(top + 0.5)
        end
        if j % 4 == 0 then
            fortschritt(('Kartenscan 1/2: Gelände %d %%'):format(math.floor(j / ny * 100)))
            Wait(0)
        end
        if not laeuft then return end
    end
    return { nx = nx, ny = ny, schritt = schritt, zonen = zonen, zone = zone, hoehe = hoehe }
end

---Liegt im Block überhaupt Land? (reine Meeresblöcke überspringen)
local function blockHatLand(raster, B, bx, by, x2, y2)
    local s = raster.schritt
    for x = bx, x2, s do
        for y = by, y2, s do
            local i = math.floor((x - B.x0) / s + 0.5)
            local j = math.floor((y - B.y0) / s + 0.5)
            if i >= 0 and j >= 0 and i < raster.nx and j < raster.ny and raster.hoehe[j * raster.nx + i + 1] ~= -9999 then return true end
        end
    end
    return false
end

local function strassenScan(B, S, teleport, raster)
    local gesehen, strassen, strassenIndex = {}, {}, {}
    local bloecke, fehl, gesamt = 0, 0, 0
    local bx0 = B.x0
    local anzahl = math.ceil((B.x1 - B.x0) / S.block) * math.ceil((B.y1 - B.y0) / S.block)
    local ped = cache.ped
    for bx = bx0, B.x1, S.block do
        for by = B.y0, B.y1, S.block do
            if not laeuft then return end
            bloecke += 1
            local x2, y2 = bx + S.block, by + S.block
            if not blockHatLand(raster, B, bx, by, x2, y2) then goto weiter end
            fortschritt(('Kartenscan 2/2: Straßen, Block %d/%d (%d Knoten)'):format(bloecke, anzahl, gesamt))
            -- erst aus der Ferne laden; klappt das nicht, den Block anfliegen (unsichtbar, eingefroren) und erneut laden
            local geladen = not teleport and strassenLaden(bx, by, x2, y2, S.timeout)
            if not geladen then
                verstecken(ped)
                local cx, cy = bx + S.block / 2, by + S.block / 2
                SetEntityCoordsNoOffset(ped, cx, cy, GetHeightmapTopZForPosition(cx, cy) + 250.0, false, false, false)
                Wait(300)
                geladen = strassenLaden(bx, by, x2, y2, S.timeout * 2)
            end
            if not geladen then fehl += 1 end
            local knoten = {}
            for x = bx, x2 - 1, S.strassenRaster do
                for y = by, y2 - 1, S.strassenRaster do
                    local z = GetHeightmapTopZForPosition(x, y)
                    for nth = 1, 2 do
                        local id = GetNthClosestVehicleNodeId(x, y, z, nth, 1, 3.0, 0)
                        if id and id ~= 0 and IsVehicleNodeIdValid(id) then
                            local p = GetVehicleNodePosition(id)
                            -- nur Knoten in diesem Block (sonst doppelt), auf 1 m genau
                            if p.x >= bx and p.x < x2 and p.y >= by and p.y < y2 then
                                local key = ('%d:%d'):format(math.floor(p.x), math.floor(p.y))
                                if not gesehen[key] then
                                    gesehen[key] = true
                                    local h = GetStreetNameAtCoord(p.x, p.y, p.z)
                                    local name = GetStreetNameFromHashKey(h)
                                    local si = strassenIndex[name]
                                    if not si then
                                        strassen[#strassen + 1] = name
                                        si = #strassen
                                        strassenIndex[name] = si
                                    end
                                    local aus = GetVehicleNodeIsSwitchedOff(id) and 1 or 0
                                    knoten[#knoten + 1] = { math.floor(p.x + 0.5), math.floor(p.y + 0.5), si, aus }
                                end
                            end
                        end
                    end
                end
                Wait(0)
            end
            gesamt += #knoten
            if #knoten > 0 then TriggerLatentServerEvent('ds_karte:server:scanKnoten', 250000, knoten) end
            ::weiter::
        end
    end
    return { strassen = strassen, bloecke = bloecke, fehl = fehl, knoten = gesamt }
end

RegisterNetEvent('ds_karte:client:scan', function(modus)
    if GetInvokingResource() then return end
    if laeuft then
        laeuft = false
        return notify('Scan wird abgebrochen …', 'warning')
    end
    laeuft = true
    local teleport = modus == 'teleport'
    CreateThread(function()
        local ped = cache.ped
        local start = GetEntityCoords(ped)
        local B, S = Config.Bereich, Config.Scan
        notify('Scan gestartet. Blöcke, deren Straßen aus der Ferne nicht laden, fliegt dein Charakter unsichtbar an. Nochmal /kartescan bricht ab.')
        TriggerServerEvent('ds_karte:server:scanStart')
        local raster = rasterScan(B, S.rasterFein)
        local strassen = raster and laeuft and strassenScan(B, S, teleport, raster)
        zurueck(ped)
        if #(GetEntityCoords(ped) - start) > 5.0 then SetEntityCoordsNoOffset(ped, start.x, start.y, start.z, false, false, false) end
        lib.hideTextUI()
        if not laeuft or not strassen then
            laeuft = false
            TriggerServerEvent('ds_karte:server:scanAbbruch')
            return notify('Scan abgebrochen, nichts gespeichert.', 'error')
        end
        laeuft = false
        TriggerLatentServerEvent('ds_karte:server:scanEnde', 250000, {
            bereich = B, raster = raster, strassen = strassen.strassen,
            info = { bloecke = strassen.bloecke, fehl = strassen.fehl, knoten = strassen.knoten },
        })
        notify(('Scan fertig: %d Straßenknoten, %d Straßen. %s Wird gespeichert …'):format(strassen.knoten, #strassen.strassen,
            strassen.fehl > 0 and ('%d Blöcke ohne Straßendaten (auch nach Anfliegen).'):format(strassen.fehl) or ''), 'success')
    end)
end)
