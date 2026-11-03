-- Notfallversorgung (Client): Bewusstlose in der Nähe erkennen, Menü am Patienten [E], Patientenansicht (Draufsicht),
-- Minispiele (Puls, Atmung, Blutung, Herzdruckmassage), Defibrillator, Übungspuppe, Leichensack.
-- Alle Ergebnisse prüft und speichert der Server (server/kreislauf.lua); hier wird nur angezeigt und weitergereicht.
local N = Config.Notfall
local KEY_E = 38
local KNIEN = { dict = 'amb@medic@standing@tendtodead@base', clip = 'base' }
local HDM = { dict = 'mini@cpr@char_a@cpr_str', clip = 'cpr_pumpchest' }
local TOT = { dict = 'dead', clip = 'dead_a' }
local BONES = { kopf = 31086, brust = 24818, bauch = 11816, arm_l = 45509, arm_r = 40269, bein_l = 63931, bein_r = 36864 }

local function notify(msg, art) lib.notify({ title = 'Notfall', description = msg, type = art or 'inform', duration = 7000 }) end
local function nui(aktion, daten) daten = daten or {} daten.aktion = aktion SendNUIMessage(daten) end

---------------------------------------------------------------------------
-- Patienten in der Nähe: Spieler (bewusstlos) und Übungspuppen
---------------------------------------------------------------------------

---@return table|nil { key, ped, sid?, name }
local function naechsterPatient()
    local eigen = cache.ped
    local c = GetEntityCoords(eigen)
    local best, bestD
    for _, pid in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(pid)
        if ped ~= eigen and DoesEntityExist(ped) then
            local sid = GetPlayerServerId(pid)
            if Player(sid).state.dead or Player(sid).state.ds_aufPlatz then -- bewusstlos oder wach auf einem Behandlungsplatz
                local d = #(c - GetEntityCoords(ped))
                if d <= N.reichweite and (not bestD or d < bestD) then best, bestD = { key = 'p:' .. sid, ped = ped, sid = sid }, d end
            end
        end
    end
    for _, ped in ipairs(GetGamePool('CPed')) do
        if not IsPedAPlayer(ped) and NetworkGetEntityIsNetworked(ped) and Entity(ped).state.ds_puppe then
            local d = #(c - GetEntityCoords(ped))
            if d <= N.reichweite and (not bestD or d < bestD) then best, bestD = { key = 'n:' .. PedToNet(ped), ped = ped }, d end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- Zustand der Versorgung
---------------------------------------------------------------------------

local A = nil -- { key, ped, sid, modus = 'menu'|'ansicht'|'spiel'|'defi', zurueck = 'menu'|'ansicht', info, anim, cam }

local function animSpielen(a)
    lib.requestAnimDict(a.dict)
    TaskPlayAnim(cache.ped, a.dict, a.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
end

local function haltung(a)
    if not A then return end
    if A.anim == a then return end
    A.anim = a
    if a then
        TaskTurnPedToFaceEntity(cache.ped, A.ped, 600)
        Wait(600)
        if A and A.anim == a then animSpielen(a) end
    else
        StopAnimTask(cache.ped, KNIEN.dict, KNIEN.clip, 1.5)
        StopAnimTask(cache.ped, HDM.dict, HDM.clip, 1.5)
    end
end

local function kameraWeg()
    if A and A.cam then
        RenderScriptCams(false, true, 500, true, false)
        DestroyCam(A.cam, false)
        A.cam = nil
    end
end

local function beenden()
    if not A then return end
    kameraWeg()
    haltung(nil)
    A = nil
    nui('zu')
    SetNuiFocus(false, false)
end

local function info()
    local i, grund = lib.callback.await('ds_medical:server:notfallInfo', false, A.key)
    if not i then notify(grund or 'Der Patient braucht keine Versorgung mehr.', 'error') beenden() return nil end
    A.info = i
    return i
end

local function bildschirm(ped, bone)
    local p = bone and GetPedBoneCoords(ped, bone, 0.0, 0.0, 0.0) or GetEntityCoords(ped)
    local ok, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
    return ok and x or nil, y
end

---------------------------------------------------------------------------
-- Menü am Patienten
---------------------------------------------------------------------------

local function eintraege(i)
    local r, m, l = i.rechte or {}, i.material or {}, {}
    local function neu(id, label, icon, ok, aus, hinweis)
        if ok then l[#l + 1] = { id = id, label = label, icon = icon, aus = aus or nil, hinweis = aus and hinweis or nil } end
    end
    if i.ansprechbar and not i.wach then neu('aufhelfen', 'Aufhelfen', 'aufhelfen', r.aufhelfen) end
    neu('puls', 'Puls fühlen', 'puls', r.puls)
    neu('atmung', 'Atmung prüfen', 'atmung', r.atmung)
    if i.blutet then neu('blutung', 'Blutung stillen', 'blutung', r.blutung, (m.verband or 0) < 1, 'Kein Verband') end
    neu('hdm', 'Herzdruckmassage', 'hdm', r.hdm)
    neu('ansicht', 'Patient untersuchen', 'untersuchen', r.ansicht)
    neu('defi', 'Defibrillator', 'defi', r.defi, (m.defi or 0) < 1, 'Kein Gerät')
    neu('adrenalin', 'Adrenalin 1 mg', 'adrenalin', r.adrenalin, (m.adrenalin or 0) < 1, 'Fehlt')
    neu('infusion', 'Infusion', 'infusion', r.infusion, (m.infusion or 0) < 1, 'Fehlt')
    if Klinik then Klinik.eintraege(i, neu) end
    if A.sid and not i.wach and not i.platz then neu('tragen', 'Tragen', 'tragen', true) end
    if i.tot then neu('leichensack', 'Tod feststellen', 'sack', r.leichensack, (m.leichensack or 0) < 1, 'Kein Leichensack') end
    return l
end

local function menuZeigen()
    local i = info()
    if not i then return end
    A.modus, A.zurueck = 'menu', 'menu'
    haltung(nil)
    local x, y = bildschirm(A.ped, BONES.brust)
    nui('menu', { eintraege = eintraege(i), name = i.name, x = x and math.min(0.8, x + 0.04) or 0.55, y = y or 0.5 })
    SetNuiFocus(true, true)
end

---------------------------------------------------------------------------
-- Patientenansicht: Kamera von oben, Zonen mit Linien, Verletzungsliste
---------------------------------------------------------------------------

local function ansichtKamera()
    local ped = A.ped
    local kopf = GetPedBoneCoords(ped, BONES.kopf, 0.0, 0.0, 0.0)
    local fuss = (GetPedBoneCoords(ped, BONES.bein_l, 0.0, 0.0, 0.0) + GetPedBoneCoords(ped, BONES.bein_r, 0.0, 0.0, 0.0)) / 2
    local mitte = (kopf + fuss) / 2
    local d = kopf - fuss
    -- Kopf nach oben im Bild: Blickrichtung (Gier) entlang der Körperachse
    local gier = math.deg(math.atan(-d.x, d.y))
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', mitte.x, mitte.y, mitte.z + 2.3, -89.5, 0.0, gier, 55.0, false, 2)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 600, true, false)
    A.cam = cam
end

local function ansichtZeigen()
    local i = info()
    if not i then return end
    if not (i.rechte or {}).ansicht then notify('Nur Rettungsdienst/Krankenhaus im Dienst.', 'error') return menuZeigen() end
    A.modus, A.zurueck = 'ansicht', 'ansicht'
    haltung(KNIEN)
    if not A.cam then ansichtKamera() end
    nui('ansicht', { info = i })
    SetNuiFocus(true, true)
end

local function zurueck()
    if not A then return end
    if A.zurueck == 'ansicht' then ansichtZeigen() else menuZeigen() end
end

-- Laufend: Menü-Position, Bone-Marken, Abbruch bei Entfernung/eigener Bewusstlosigkeit
CreateThread(function()
    local letzteDaten = 0
    while true do
        if not A then
            Wait(500)
        else
            local weg = not DoesEntityExist(A.ped) or #(GetEntityCoords(cache.ped) - GetEntityCoords(A.ped)) > N.reichweite + 1.5
                or LocalPlayer.state.dead or (A.sid and not Player(A.sid).state.dead and not Player(A.sid).state.ds_aufPlatz)
            if weg then
                beenden()
            elseif A.modus == 'menu' then
                local x, y = bildschirm(A.ped, BONES.brust)
                if x then nui('menuPos', { x = math.min(0.8, x + 0.04), y = y }) end
            elseif A.modus == 'ansicht' then
                local pos = {}
                for zone, bone in pairs(BONES) do
                    local x, y = bildschirm(A.ped, bone)
                    if x then pos[zone] = { x, y } end
                end
                nui('marken', { pos = pos })
                if GetGameTimer() - letzteDaten > 2500 then
                    letzteDaten = GetGameTimer()
                    CreateThread(function()
                        local i = A and lib.callback.await('ds_medical:server:notfallInfo', false, A.key)
                        if i and A and A.modus == 'ansicht' then A.info = i nui('ansichtDaten', { info = i }) end
                    end)
                end
            end
            Wait(A and A.modus == 'ansicht' and 30 or 60)
        end
    end
end)

---------------------------------------------------------------------------
-- Aktionen (aus Menü oder Ansicht)
---------------------------------------------------------------------------

local function fortschritt(label, ms)
    SetNuiFocus(false, false)
    nui('zu')
    return lib.progressCircle({ duration = ms, label = label, position = 'bottom', useWhileDead = false, canCancel = true,
        disable = { move = true, car = true, combat = true } })
end

local function spiel(typ, cfg, daten, anim)
    A.modus = 'spiel'
    haltung(anim or KNIEN)
    nui('spiel', { typ = typ, cfg = cfg, daten = daten, name = A.info and A.info.name or '' })
    SetNuiFocus(true, true)
end

local AKTION = {}

function AKTION.puls()
    local d, grund = lib.callback.await('ds_medical:server:pulsDaten', false, A.key)
    if not d then notify(grund or 'Nicht möglich.', 'error') return zurueck() end
    spiel('puls', N.puls, d)
end

function AKTION.atmung()
    local d, grund = lib.callback.await('ds_medical:server:atmungDaten', false, A.key)
    if not d then notify(grund or 'Nicht möglich.', 'error') return zurueck() end
    spiel('atmung', N.atmung, d)
end

function AKTION.blutung()
    local d, grund = lib.callback.await('ds_medical:server:blutungStart', false, A.key)
    if not d then notify(grund or 'Nicht möglich.', 'error') return zurueck() end
    spiel('blutung', N.blutung, d)
end

function AKTION.hdm()
    spiel('hdm', N.hdm, {}, HDM)
end

function AKTION.ansicht() ansichtZeigen() end

function AKTION.defi()
    if not (A.info.rechte or {}).defi then notify('Nur Rettungsdienst/Krankenhaus im Dienst.', 'error') return zurueck() end
    A.modus = 'defi'
    haltung(KNIEN)
    nui('defi', { cfg = N.defi })
    SetNuiFocus(true, true)
end

local function mitFortschritt(label, ms, cb, ...)
    local args = { ... }
    haltung(KNIEN)
    if not fortschritt(label, ms) then notify('Abgebrochen.') return zurueck() end
    local ok, msg = lib.callback.await(cb, false, A and A.key, table.unpack(args))
    if not A then return end
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
    zurueck()
end

function AKTION.adrenalin() mitFortschritt('Adrenalin aufziehen und spritzen', 6000, 'ds_medical:server:adrenalin') end
function AKTION.infusion() mitFortschritt('Zugang legen, Infusion anhängen', 9000, 'ds_medical:server:infusion') end

function AKTION.behandeln(d)
    mitFortschritt('Verletzung versorgen', 7000, 'ds_medical:server:behandeln', d.beh, d.zone, tonumber(d.index))
end

function AKTION.aufhelfen()
    local sid = A.sid
    local ok, grund = lib.callback.await('ds_medical:server:aufhelfen', false, A.key)
    if not ok then notify(grund or 'Nicht möglich.', 'error') return zurueck() end
    beenden()
    if not sid then notify('Die Übungspuppe steht auf.', 'success') end
end

function AKTION.tragen()
    local sid = A.sid
    beenden()
    local ok, err = lib.callback.await('ds_medical:server:tragen', false, sid)
    if not ok and err then notify(err, 'error') end
end

function AKTION.leichensack()
    haltung(KNIEN)
    if not fortschritt('Tod feststellen, Leichensack schließen', 10000) then notify('Abgebrochen.') return zurueck() end
    local ok, grund = lib.callback.await('ds_medical:server:leichensack', false, A and A.key)
    if not ok then notify(grund or 'Nicht möglich.', 'error') return zurueck() end
    beenden()
end

local function ausfuehren(id, d)
    local f = AKTION[id] or (Klinik and Klinik.aktion[id])
    if not A or not f then return end
    CreateThread(function() f(d or {}) end)
end

-- Schnittstelle für client/klinik.lua (gleiche Oberfläche, gleicher Patient)
Notfall = {
    aktiv = function() return A end,
    nui = nui, notify = notify, zurueck = function() zurueck() end, beenden = function() beenden() end,
    haltung = function(a) haltung(a) end, fortschritt = function(l, ms) return fortschritt(l, ms) end, KNIEN = KNIEN,
    oeffnen = function(key, ped, sid)
        if A then return end
        A = { key = key, ped = ped, sid = sid, modus = 'menu', zurueck = 'menu' }
        menuZeigen()
    end,
}

---------------------------------------------------------------------------
-- NUI-Rückrufe
---------------------------------------------------------------------------

RegisterNUICallback('menuWahl', function(d, cb) cb(1) ausfuehren(d.id) end)
RegisterNUICallback('ansichtAktion', function(d, cb) cb(1) ausfuehren(d.id, d) end)

RegisterNUICallback('schliessen', function(_, cb)
    cb(1)
    if A and A.modus == 'ansicht' then kameraWeg() return CreateThread(menuZeigen) end
    beenden()
end)

RegisterNUICallback('pulsFertig', function(d, cb)
    cb(1)
    if not A then return end
    CreateThread(function()
        local ok = lib.callback.await('ds_medical:server:pulsBefund', false, A.key, tonumber(d.wert) or 0, d.ort)
        if ok then notify(((tonumber(d.wert) or 0) > 0 and 'Puls: ca. %d/min' or 'Kein Puls tastbar.'):format(tonumber(d.wert) or 0), 'success') end
        zurueck()
    end)
end)

RegisterNUICallback('atmungFertig', function(d, cb)
    cb(1)
    if not A then return end
    CreateThread(function()
        lib.callback.await('ds_medical:server:atmungBefund', false, A.key, d.wert)
        zurueck()
    end)
end)

RegisterNUICallback('blutungFertig', function(d, cb)
    cb(1)
    if not A then return end
    CreateThread(function()
        local ok, ergebnis = lib.callback.await('ds_medical:server:blutungFertig', false, A.key, d.erfolg == true)
        if ok and ergebnis == true then notify('Blutung gestillt, Druckverband sitzt.', 'success')
        elseif ok then notify('Der Verband sitzt nicht – es blutet weiter. Noch einmal versuchen.', 'error')
        else notify(type(ergebnis) == 'string' and ergebnis or 'Nicht möglich.', 'error') end
        zurueck()
    end)
end)

RegisterNUICallback('hdmZyklus', function(d, cb)
    cb(1)
    if not A then return end
    CreateThread(function()
        local ok, r = lib.callback.await('ds_medical:server:hdmZyklus', false, A.key, tonumber(d.q) or 0)
        if not ok then
            if r then notify(r, 'error') zurueck() end
            return
        end
        if A and A.modus == 'spiel' and type(r) == 'table' then nui('hdmStatus', { rosc = r.rosc, stillstand = r.stillstand }) end
    end)
end)

RegisterNUICallback('hdmEnde', function(_, cb) cb(1) if A then CreateThread(zurueck) end end)
RegisterNUICallback('spielAbbruch', function(_, cb) cb(1) if A then CreateThread(zurueck) end end)
RegisterNUICallback('defiZu', function(_, cb) cb(1) if A then CreateThread(zurueck) end end)

RegisterNUICallback('defiAnalyse', function(_, cb)
    if not A then return cb({ fehler = 'Kein Patient.' }) end
    local i, grund = lib.callback.await('ds_medical:server:defiAnalyse', false, A.key)
    cb(i or { fehler = grund or 'Analyse nicht möglich.' })
end)

RegisterNUICallback('defiSchock', function(d, cb)
    if not A then return cb({ fehler = 'Kein Patient.' }) end
    local i, grund = lib.callback.await('ds_medical:server:defiSchock', false, A.key, tonumber(d.energie))
    if i and DoesEntityExist(A.ped) then
        -- Rückstoß des Schocks als kurzer Bildschirmeffekt
        ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.15)
    end
    cb(i or { fehler = grund or 'Schock nicht möglich.' })
end)

---------------------------------------------------------------------------
-- Hinweis und Taste E am Patienten
---------------------------------------------------------------------------

CreateThread(function()
    local gezeigt = false
    while true do
        local p
        if not A and not LocalPlayer.state.dead and not cache.vehicle and not LocalPlayer.state.ds_traegt and not LocalPlayer.state.ds_getragen
            and not TrageGeschoben and not LocalPlayer.state.ds_aufPlatz then
            p = naechsterPatient()
        end
        if p and not gezeigt then
            lib.showTextUI(('[%s] Notfallversorgung'):format(N.taste), { icon = 'kit-medical' })
            gezeigt = true
        elseif not p and gezeigt then
            lib.hideTextUI()
            gezeigt = false
        end
        if p then
            local bis = GetGameTimer() + 250
            while GetGameTimer() < bis do
                if IsControlJustReleased(0, KEY_E) and not A then
                    lib.hideTextUI()
                    gezeigt = false
                    A = { key = p.key, ped = p.ped, sid = p.sid, modus = 'menu', zurueck = 'menu' }
                    menuZeigen()
                    break
                end
                Wait(0)
            end
        else
            Wait(400)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= cache.resource or not A then return end
    if A.cam then RenderScriptCams(false, false, 0, true, false) DestroyCam(A.cam, false) end
    SetNuiFocus(false, false)
end)

---------------------------------------------------------------------------
-- Übungspuppe (Team): wird beim Ersteller erzeugt und vom Server als Patient geführt
---------------------------------------------------------------------------

local aufgestanden = {} -- [netId] = true

RegisterNetEvent('ds_medical:client:puppe', function(model, ziel)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) then return notify('Modell der Puppe fehlt.', 'error') end
    lib.requestModel(hash)
    -- ziel: Einsatzort einer Übung (ds_uebung), sonst vor dem Ersteller
    local c = ziel and vector3(ziel.x, ziel.y, ziel.z) or GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.4, 0.0)
    local _, boden = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.0, false)
    local ped = CreatePed(4, hash, c.x, c.y, (boden ~= 0.0 and boden or c.z - 1.0), GetEntityHeading(cache.ped), true, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetEntityInvincible(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    lib.requestAnimDict(TOT.dict)
    TaskPlayAnim(ped, TOT.dict, TOT.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
    local bis = GetGameTimer() + 3000
    while not NetworkGetEntityIsNetworked(ped) and GetGameTimer() < bis do Wait(50) end
    if not lib.callback.await('ds_medical:server:puppeAnmelden', false, PedToNet(ped)) then DeleteEntity(ped) end
end)

-- Puppen liegen bleiben (wer die Puppe steuert, hält die Animation)
CreateThread(function()
    while true do
        Wait(1500)
        for _, ped in ipairs(GetGamePool('CPed')) do
            if not IsPedAPlayer(ped) and NetworkGetEntityIsNetworked(ped) and Entity(ped).state.ds_puppe and NetworkHasControlOfEntity(ped)
                and not aufgestanden[PedToNet(ped)] and not IsEntityPlayingAnim(ped, TOT.dict, TOT.clip, 3) then
                lib.requestAnimDict(TOT.dict)
                TaskPlayAnim(ped, TOT.dict, TOT.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
            end
        end
    end
end)

RegisterNetEvent('ds_medical:client:puppeAuf', function(net)
    aufgestanden[net] = true
    local ped = NetworkDoesNetworkIdExist(net) and NetToPed(net) or 0
    if ped ~= 0 and NetworkHasControlOfEntity(ped) then
        ClearPedTasks(ped)
        TaskWanderStandard(ped, 10.0, 10)
    end
end)

---------------------------------------------------------------------------
-- Leichensack: lokales Prop am Liegeort, der Körper wird ausgeblendet
---------------------------------------------------------------------------

RegisterNetEvent('ds_medical:client:leichensack', function(key, net)
    if A and A.key == key then beenden() end
    local ped = NetworkDoesNetworkIdExist(net) and NetToPed(net) or 0
    if ped == 0 or not DoesEntityExist(ped) then return end
    local c = GetEntityCoords(ped)
    if #(GetEntityCoords(cache.ped) - c) > 150.0 then return end
    local model = IsModelInCdimage(joaat(N.leichensack.model)) and N.leichensack.model or N.leichensack.ersatz
    local hash = lib.requestModel(joaat(model))
    local _, boden = GetGroundZFor_3dCoord(c.x, c.y, c.z + 0.5, false)
    local obj = CreateObject(hash, c.x, c.y, boden ~= 0.0 and boden or c.z - 0.9, false, false, false)
    SetEntityHeading(obj, GetEntityHeading(ped) + 90.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(hash)
    local eigen = key == 'p:' .. cache.serverId
    CreateThread(function()
        local bis = GetGameTimer() + (eigen and 6500 or 30000)
        while GetGameTimer() < bis and DoesEntityExist(ped) and #(GetEntityCoords(ped) - c) < 3.0 do
            SetEntityLocallyInvisible(ped)
            Wait(0)
        end
        Wait(eigen and 0 or 15000)
        if DoesEntityExist(obj) then DeleteEntity(obj) end
    end)
end)
