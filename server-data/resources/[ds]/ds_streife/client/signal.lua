-- Streife (Client): Sondersignal und Licht.
-- Fahrer eines Einsatzfahrzeugs (Klasse 18): Q Blaulicht, R Sirenenton, E Presslufthorn, Num 1/2/3 Flut-/Such-/Seitenlicht.
-- Alle Clients: GTA-Sirene stumm, Töne und Licht nach Entity-State ds_signal / ds_spot abspielen.

local S = Config.Signal
local muteNative = SetVehicleHasMutedSirens or DisableVehicleImpactExplosionActivation

local function einsatzfahrer()
    local veh = cache.vehicle
    return veh and cache.seat == -1 and Config.Fahrzeugklassen[GetVehicleClass(veh)] and veh or nil
end

---------------------------------------------------------------------------
-- Fahrer: Zustand schalten
---------------------------------------------------------------------------

local zustand = { l = false, t = 0, h = false, td = false, al = false, sp = false }

local function senden(veh)
    TriggerServerEvent('ds_streife:server:signal', VehToNet(veh), zustand)
end

-- beim Einsteigen den Zustand des Fahrzeugs übernehmen
lib.onCache('vehicle', function(veh)
    if veh and Config.Fahrzeugklassen[GetVehicleClass(veh)] then
        local s = Entity(veh).state.ds_signal or {}
        zustand = { l = s.l == true, t = s.t or 0, h = false, td = s.td == true, al = s.al == true, sp = s.sp == true }
    end
end)

-- Kommt der Zustand nicht beim Server an (Prüfung dort abgelehnt), das sagen statt still nichts zu tun
local pruefung = 0
local function bestaetigt(veh)
    pruefung = pruefung + 1
    local nr, soll = pruefung, zustand.l
    SetTimeout(1500, function()
        if nr ~= pruefung or cache.vehicle ~= veh then return end
        local s = Entity(veh).state.ds_signal
        if not s or s.l ~= soll then
            lib.notify({ title = 'Sondersignal', description = 'Der Server hat das Signal nicht übernommen. Bitte /streifecheck ausführen.', type = 'error' })
            print(('[ds_streife] Signal nicht übernommen: netId %s, Sitz %s, Klasse %s'):format(VehToNet(veh), cache.seat, GetVehicleClass(veh)))
        end
    end)
end

local function schalten(feld, wert)
    local veh = einsatzfahrer()
    if not veh then
        -- im Einsatzfahrzeug, aber nicht am Steuer: sagen, warum nichts passiert (sonst still – Q ist in normalen Autos das Radiorad)
        local v = cache.vehicle
        if v and Config.Fahrzeugklassen[GetVehicleClass(v)] and feld ~= 'h' then
            lib.notify({ title = 'Sondersignal', description = 'Blaulicht, Sirene und Scheinwerfer schaltet der Fahrer.', type = 'error' })
        end
        return
    end
    if feld == 't' then
        if not zustand.l then return lib.notify({ title = 'Sondersignal', description = 'Erst Blaulicht einschalten (Q).', type = 'error' }) end
        zustand.t = (zustand.t + 1) % (#S.toene + 1)
    elseif wert ~= nil then zustand[feld] = wert
    else zustand[feld] = not zustand[feld] end
    if feld == 'l' and not zustand.l then zustand.t = 0 end
    senden(veh)
    if feld == 'l' then bestaetigt(veh) end
end

lib.addKeybind({ name = 'ds_streife_blaulicht', description = 'Einsatzfahrzeug: Blaulicht an/aus', defaultKey = S.tasten.licht, onPressed = function() schalten('l') end })
lib.addKeybind({ name = 'ds_streife_sirene', description = 'Einsatzfahrzeug: Sirenenton wechseln (aus/Wail/Yelp/Priority)', defaultKey = S.tasten.sirene, onPressed = function() schalten('t') end })
lib.addKeybind({ name = 'ds_streife_horn', description = 'Einsatzfahrzeug: Presslufthorn (halten)', defaultKey = S.tasten.horn,
    onPressed = function() if einsatzfahrer() then schalten('h', true) end end,
    onReleased = function() if zustand.h then schalten('h', false) end end })
lib.addKeybind({ name = 'ds_streife_takedown', description = 'Einsatzfahrzeug: Frontflutlicht', defaultKey = S.tasten.takedown, onPressed = function() schalten('td') end })
lib.addKeybind({ name = 'ds_streife_such', description = 'Einsatzfahrzeug: Suchscheinwerfer (folgt dem Blick)', defaultKey = S.tasten.suchscheinwerfer, onPressed = function() schalten('sp') end })
lib.addKeybind({ name = 'ds_streife_seiten', description = 'Einsatzfahrzeug: Seitenlicht (Alley)', defaultKey = S.tasten.seitenlicht, onPressed = function() schalten('al') end })

function StreifeLicht(feld) schalten(feld) end -- für das Radialmenü

-- Fahrer: GTA-Steuerung überschreiben (Hupe schaltet sonst die Standardsirene, Q = Radiorad, R = Kinokamera)
CreateThread(function()
    while true do
        local veh = einsatzfahrer()
        if veh then
            DisableControlAction(0, 86, true)  -- Hupe
            DisableControlAction(0, 85, true)  -- Radiorad
            DisableControlAction(0, 80, true)  -- Kinokamera
            DisableControlAction(0, 81, true) DisableControlAction(0, 82, true) -- Radiosender
            Wait(0)
        else
            if zustand.h then zustand.h = false end
            Wait(300)
        end
    end
end)

-- Suchscheinwerfer folgt dem Blick (Fahrer oder Beifahrer)
CreateThread(function()
    local letzt = { h = 999, p = 999 }
    while true do
        local veh = cache.vehicle
        local s = veh and Entity(veh).state.ds_signal
        if s and s.sp and (cache.seat == -1 or cache.seat == 0) then
            local rot = GetGameplayCamRot(2)
            local h = ((rot.z - GetEntityHeading(veh)) + 540) % 360 - 180
            local p = math.max(-35.0, math.min(20.0, rot.x))
            if math.abs(h - letzt.h) > 2.0 or math.abs(p - letzt.p) > 2.0 then
                letzt = { h = h, p = p }
                TriggerServerEvent('ds_streife:server:spot', VehToNet(veh), h, p)
            end
            Wait(150)
        else
            Wait(500)
        end
    end
end)

---------------------------------------------------------------------------
-- Alle: Töne abspielen, Licht zeichnen
---------------------------------------------------------------------------

local aktiv = {} -- [veh] = { l, t, h, ton (Sound-ID), horn (Sound-ID) }

local function stop(id) if id then StopSound(id) ReleaseSoundId(id) end end

local function anwenden(veh, s)
    local c = aktiv[veh]
    if not c then
        c = { l = nil, t = 0, h = false }
        aktiv[veh] = c
        if muteNative then muteNative(veh, true) end
    end
    if s.l ~= c.l then SetVehicleSiren(veh, s.l == true) c.l = s.l end
    local ton = s.l and s.t or 0
    if ton ~= c.t then
        stop(c.ton) c.ton = nil
        if ton > 0 then
            c.ton = GetSoundId()
            PlaySoundFromEntity(c.ton, S.toene[ton].sound, veh, 0, false, 0)
        end
        c.t = ton
    end
    if (s.h == true) ~= c.h then
        stop(c.horn) c.horn = nil
        if s.h then c.horn = GetSoundId() PlaySoundFromEntity(c.horn, S.horn, veh, 0, false, 0) end
        c.h = s.h == true
    end
end

local function aufraeumen(veh)
    local c = aktiv[veh]
    if not c then return end
    stop(c.ton) stop(c.horn)
    aktiv[veh] = nil
end

local lichter = {} -- Fahrzeuge mit Flut-/Seiten-/Suchlicht in der Nähe

CreateThread(function()
    while true do
        local pos = GetEntityCoords(cache.ped)
        local gesehen, neu = {}, {}
        for _, veh in ipairs(GetGamePool('CVehicle')) do
            if Config.Fahrzeugklassen[GetVehicleClass(veh)] and #(GetEntityCoords(veh) - pos) < S.hoerweite then
                local s = Entity(veh).state.ds_signal
                if s or aktiv[veh] then
                    gesehen[veh] = true
                    anwenden(veh, s or { l = false, t = 0 })
                    if s and (s.td or s.al or s.sp) then neu[#neu + 1] = veh end
                elseif muteNative then
                    muteNative(veh, true) -- auch ohne Signal-Zustand keine GTA-Standardsirene
                end
            end
        end
        for veh in pairs(aktiv) do
            if not gesehen[veh] or not DoesEntityExist(veh) then aufraeumen(veh) end
        end
        lichter = neu
        Wait(250)
    end
end)

local function richtung(heading, pitch)
    local h, p = math.rad(heading), math.rad(pitch)
    return vec3(-math.sin(h) * math.cos(p), math.cos(h) * math.cos(p), math.sin(p))
end

CreateThread(function()
    local L = S.licht
    while true do
        if #lichter == 0 then
            Wait(250)
        else
            for _, veh in ipairs(lichter) do
                if DoesEntityExist(veh) then
                    local s = Entity(veh).state.ds_signal or {}
                    local hd = GetEntityHeading(veh)
                    if s.td then
                        local o = GetOffsetFromEntityInWorldCoords(veh, 0.0, 0.6, 1.0)
                        local d = richtung(hd, -6.0)
                        DrawSpotLight(o.x, o.y, o.z, d.x, d.y, d.z, 255, 252, 240, L.takedown.weite, L.takedown.helligkeit, 4.0, L.takedown.radius, 30.0)
                    end
                    if s.al then
                        for _, seite in ipairs({ -1, 1 }) do
                            local o = GetOffsetFromEntityInWorldCoords(veh, 0.75 * seite, 0.0, 1.0)
                            local d = richtung(hd - 90.0 * seite, -10.0)
                            DrawSpotLight(o.x, o.y, o.z, d.x, d.y, d.z, 255, 252, 240, L.seiten.weite, L.seiten.helligkeit, 4.0, L.seiten.radius, 30.0)
                        end
                    end
                    if s.sp then
                        local sp = Entity(veh).state.ds_spot or { h = 0.0, p = -5.0 }
                        local o = GetOffsetFromEntityInWorldCoords(veh, -0.95, 0.55, 0.65)
                        local d = richtung(hd + sp.h, sp.p)
                        DrawSpotLightWithShadow(o.x, o.y, o.z, d.x, d.y, d.z, 255, 250, 235, L.such.weite, L.such.helligkeit, 2.0, L.such.radius, 20.0, 0)
                    end
                end
            end
            Wait(0)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for veh in pairs(aktiv) do aufraeumen(veh) end
end)
