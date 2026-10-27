-- Streife (Client): Einsatzausrüstung am Heck, Objekte tragen und mit [E] abstellen (Vorschau, Mausrad dreht),
-- einsammeln, Fackeln (Flamme + rotes Licht), Nagelbänder (Reifen platt beim Überfahren), Waffenhalterung.

local A, H = Config.Ausruestung, Config.Halterung

local function notify(msg, kind) lib.notify({ title = 'Streife', description = msg, type = kind or 'inform' }) end
local function imDienst()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == 'leo' and job.onduty == true
end
local function dienstfahrzeug(veh) return veh and veh ~= 0 and Entity(veh).state.ds_dutyVehicle == true end

-- Haltung beim Tragen: Anim + Befestigung (Knochen, Versatz, Drehung) – Werte ggf. ingame feinjustieren
local HALTUNG = {
    hand = { dict = 'anim@heists@narcotics@trash', anim = 'walk', bone = 57005, pos = vec3(0.12, 0.0, -0.06), rot = vec3(-90.0, 0.0, 0.0) },
    kiste = { dict = 'anim@heists@box_carry@', anim = 'idle', bone = 60309, pos = vec3(0.05, 0.12, 0.25), rot = vec3(-140.0, 290.0, 0.0) },
}

---------------------------------------------------------------------------
-- Tragen und Abstellen
---------------------------------------------------------------------------

local tragen -- { key, prop, geist, dreh }

local function tragenEnde()
    if not tragen then return end
    for _, e in ipairs({ tragen.prop, tragen.geist }) do if e and DoesEntityExist(e) then DeleteEntity(e) end end
    local h = HALTUNG[A.objekte[tragen.key].tragen]
    StopAnimTask(cache.ped, h.dict, h.anim, 2.0)
    tragen = nil
    lib.hideTextUI()
end

local function zielPosition()
    local def = A.objekte[tragen.key]
    local abstand = tragen.key == 'nagelband' and 1.8 or 1.0
    local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, abstand, 0.0)
    local ok, z = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.0, false)
    return vec3(c.x, c.y, ok and z or c.z - 0.98), (GetEntityHeading(cache.ped) + tragen.dreh) % 360.0, def
end

local function abstellen()
    local pos, heading = zielPosition()
    if not lib.progressBar({ duration = 1000, label = 'Abstellen …', canCancel = true, disable = { move = true, combat = true },
        anim = { dict = 'pickup_object', clip = 'pickup_low' } }) then return end
    local ok, msg = lib.callback.await('ds_streife:server:aufstellen', false, { x = pos.x, y = pos.y, z = pos.z }, heading)
    if not ok then return notify(msg or 'Nicht möglich.', 'error') end
    tragenEnde()
end

local function tragenStart(key)
    local def = A.objekte[key]
    local h = HALTUNG[def.tragen]
    local modell = joaat(def.modell)
    if not pcall(lib.requestModel, modell, 3000) then return notify('Modell nicht geladen.', 'error') end
    pcall(lib.requestAnimDict, h.dict, 2000)
    SetCurrentPedWeapon(cache.ped, `WEAPON_UNARMED`, true)
    local c = GetEntityCoords(cache.ped)
    local prop = CreateObject(modell, c.x, c.y, c.z + 0.5, true, true, false)
    SetEntityCollision(prop, false, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, h.bone), h.pos.x, h.pos.y, h.pos.z, h.rot.x, h.rot.y, h.rot.z, true, true, false, true, 1, true)
    local geist = CreateObject(modell, c.x, c.y, c.z, false, false, false)
    SetEntityAlpha(geist, 140, false)
    SetEntityCollision(geist, false, false)
    FreezeEntityPosition(geist, true)
    SetModelAsNoLongerNeeded(modell)
    tragen = { key = key, prop = prop, geist = geist, dreh = key == 'nagelband' and 90.0 or 0.0 }
    lib.showTextUI(('[E] %s abstellen  \n[Mausrad] drehen · am Heck: Zurücklegen'):format(def.label), { position = 'bottom-center', icon = def.icon })

    CreateThread(function()
        while tragen do
            local t = tragen
            if not IsEntityPlayingAnim(cache.ped, h.dict, h.anim, 3) and not cache.vehicle then
                TaskPlayAnim(cache.ped, h.dict, h.anim, 3.0, 3.0, -1, 49, 0, false, false, false)
            end
            for _, ctl in ipairs({ 14, 15, 16, 17, 21, 22, 23, 24, 25, 37, 44, 140, 141, 142, 257, 263 }) do DisableControlAction(0, ctl, true) end
            if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17) then t.dreh = t.dreh + 15.0 end
            if IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16) then t.dreh = t.dreh - 15.0 end
            local pos, heading = zielPosition()
            SetEntityCoordsNoOffset(t.geist, pos.x, pos.y, pos.z, false, false, false)
            SetEntityHeading(t.geist, heading)
            if cache.vehicle or LocalPlayer.state.dead or LocalPlayer.state.ds_cuffed then
                SetEntityVisible(t.geist, false, false)
            else
                SetEntityVisible(t.geist, true, false)
                if IsControlJustPressed(0, 38) then abstellen() end
            end
            Wait(0)
        end
    end)
end

---------------------------------------------------------------------------
-- Kofferraum-Menü
---------------------------------------------------------------------------

local function menue(veh)
    local netId = VehToNet(veh)
    local d = lib.callback.await('ds_streife:server:ausruestung', false, netId)
    if not d then return notify('Nicht möglich.', 'error') end
    local v = d.vorrat
    local opts = {}
    for _, key in ipairs({ 'kegel', 'absperrung', 'fackel', 'nagelband' }) do
        local def = A.objekte[key]
        local n = v.objekte[key] or 0
        opts[#opts + 1] = { title = def.label, description = ('%d von %d im Fahrzeug · in die Hand nehmen'):format(n, def.anzahl), icon = def.icon,
            disabled = n < 1 or tragen ~= nil, onSelect = function()
                local ok, msg = lib.callback.await('ds_streife:server:nehmen', false, netId, key)
                if not ok then return notify(msg or 'Nicht möglich.', 'error') end
                tragenStart(key)
            end }
    end
    for _, i in ipairs(A.items) do
        local n = v.items[i.item] or 0
        opts[#opts + 1] = { title = i.label, description = ('%d im Fahrzeug · %d nehmen'):format(n, math.min(i.je or 1, n)), icon = 'box-open', disabled = n < 1, onSelect = function()
            local ok, msg = lib.callback.await('ds_streife:server:item', false, netId, i.item)
            notify(msg or (ok and 'Genommen.' or 'Nicht möglich.'), ok and 'success' or 'error')
            if ok then menue(veh) end
        end }
    end
    opts[#opts + 1] = { title = 'Auffüllen', description = 'Nur an der Wache (Fuhrpark)', icon = 'rotate', onSelect = function()
        local ok, msg = lib.callback.await('ds_streife:server:auffuellen', false, netId)
        notify(msg or (ok and 'Aufgefüllt.' or 'Nicht möglich.'), ok and 'success' or 'error')
        if ok then menue(veh) end
    end }
    lib.registerContext({ id = 'ds_streife_kofferraum', title = 'Einsatzausrüstung', options = opts })
    lib.showContext('ds_streife_kofferraum')
end

exports.ox_target:addGlobalVehicle({
    { name = 'ds_streife_ausruestung', icon = 'fa-solid fa-toolbox', label = 'Einsatzausrüstung', bones = { 'boot' }, distance = 1.6,
      canInteract = function(veh) return not tragen and imDienst() and dienstfahrzeug(veh) and GetVehicleClass(veh) == 18 end,
      onSelect = function(d) menue(d.entity) end },
    -- sonst wäre die Option einfach unsichtbar: Polizei sieht am Einsatzfahrzeug, warum keine Ausrüstung da ist
    { name = 'ds_streife_ausruestung_fehlt', icon = 'fa-solid fa-toolbox', label = 'Einsatzausrüstung', bones = { 'boot' }, distance = 1.6,
      canInteract = function(veh)
          if tragen or GetVehicleClass(veh) ~= 18 or (imDienst() and dienstfahrzeug(veh)) then return false end
          local job = exports.qbx_core:GetPlayerData()?.job
          return job ~= nil and job.type == 'leo'
      end,
      onSelect = function(d)
          if not imDienst() then return notify('Du bist nicht im Dienst – an der Wache „Dienst an/aus“.', 'error') end
          notify('Ausrüstung haben nur Dienstfahrzeuge aus dem Fuhrpark der Wache. Dieses Fahrzeug wurde anders erzeugt.', 'error')
      end },
    { name = 'ds_streife_zuruecklegen', icon = 'fa-solid fa-box', label = 'Zurücklegen', bones = { 'boot' }, distance = 1.8,
      canInteract = function(veh) return tragen ~= nil and dienstfahrzeug(veh) end,
      onSelect = function(d)
          local ok, msg = lib.callback.await('ds_streife:server:zuruecklegen', false, VehToNet(d.entity))
          if not ok then return notify(msg or 'Nicht möglich.', 'error') end
          tragenEnde()
      end },
})

---------------------------------------------------------------------------
-- Einsammeln
---------------------------------------------------------------------------

local modelle = {}
for _, def in pairs(A.objekte) do modelle[#modelle + 1] = def.modell end
exports.ox_target:addModel(modelle, {
    { name = 'ds_streife_einsammeln', icon = 'fa-solid fa-hand', label = 'Einsammeln', distance = A.einsammeln,
      canInteract = function(e) local k = Entity(e).state.ds_streife_obj return k and imDienst() and (not tragen or A.objekte[k].brennt) end,
      onSelect = function(d)
          local brennt = A.objekte[Entity(d.entity).state.ds_streife_obj].brennt
          if not lib.progressBar({ duration = 900, label = brennt and 'Fackel löschen …' or 'Aufheben …', canCancel = true, disable = { move = true, combat = true },
              anim = { dict = 'pickup_object', clip = 'pickup_low' } }) then return end
          local ok, key, msg = lib.callback.await('ds_streife:server:einsammeln', false, ObjToNet(d.entity))
          if not ok then return notify(key or 'Nicht möglich.', 'error') end
          if key then tragenStart(key) elseif msg then notify(msg, 'success') end
      end },
})

-- nach Neustart des Clients: wieder in die Hand nehmen
CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    local key = lib.callback.await('ds_streife:server:traegt', false)
    if key then tragenStart(key) end
end)

---------------------------------------------------------------------------
-- Fackeln (Flamme + Licht) und Nagelbänder
---------------------------------------------------------------------------

local function objekt(id)
    id = tonumber(id)
    if not id or not NetworkDoesNetworkIdExist(id) then return nil end
    local e = NetToObj(id)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

local flammen = {} -- [netId] = ptfx handle
CreateThread(function()
    while true do
        local liste = GlobalState.ds_streife_objekte or {}
        local pos = GetEntityCoords(cache.ped)
        local naheFackeln = {}
        for id, o in pairs(liste) do
            if o.k == 'fackel' and #(pos - vec3(o.x, o.y, o.z)) < 120.0 then
                local e = objekt(id)
                if e then
                    naheFackeln[#naheFackeln + 1] = vec3(o.x, o.y, o.z)
                    if not flammen[id] then
                        RequestNamedPtfxAsset('core')
                        local bis = GetGameTimer() + 1000
                        while not HasNamedPtfxAssetLoaded('core') and GetGameTimer() < bis do Wait(0) end
                        UseParticleFxAsset('core')
                        flammen[id] = StartParticleFxLoopedOnEntity('exp_grd_flare', e, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, false, false, false)
                    end
                end
            end
        end
        for id, h in pairs(flammen) do
            if not liste[id] then StopParticleFxLooped(h, false) flammen[id] = nil end
        end
        -- rotes Flackerlicht, solange Fackeln in der Nähe sind
        local bis = GetGameTimer() + 1000
        if #naheFackeln > 0 then
            while GetGameTimer() < bis do
                local f = 0.8 + math.random() * 0.4
                for _, c in ipairs(naheFackeln) do DrawLightWithRange(c.x, c.y, c.z + 0.25, 255, 45, 25, 7.0 * f, 3.0 * f) end
                Wait(0)
            end
        else
            Wait(1000)
        end
    end
end)

-- Nagelband: nur der Fahrer prüft das eigene Fahrzeug (Reifenschäden synchronisiert der Besitzer)
local RAEDER = { wheel_lf = 0, wheel_rf = 1, wheel_lm1 = 2, wheel_rm1 = 3, wheel_lr = 4, wheel_rr = 5 }
local MASSE = {}
local function masse(e)
    local m = GetEntityModel(e)
    if not MASSE[m] then
        local mn, mx = GetModelDimensions(m)
        local dx, dy = mx.x - mn.x, mx.y - mn.y
        MASSE[m] = { lang = dx >= dy and 'x' or 'y', halbL = math.max(dx, dy) / 2 + 0.1, halbB = math.min(dx, dy) / 2 + 0.25 }
    end
    return MASSE[m]
end

CreateThread(function()
    while true do
        local veh = cache.vehicle
        local warte = 500
        if veh and cache.seat == -1 then
            local pos = GetEntityCoords(veh)
            for id, o in pairs(GlobalState.ds_streife_objekte or {}) do
                if o.k == 'nagelband' then
                    local d = #(pos - vec3(o.x, o.y, o.z))
                    if d < 40.0 then warte = 50 end
                    if d < 8.0 then
                        local e = objekt(id)
                        if e then
                            local m = masse(e)
                            for bone, idx in pairs(RAEDER) do
                                local b = GetEntityBoneIndexByName(veh, bone)
                                if b ~= -1 and not IsVehicleTyreBurst(veh, idx, false) then
                                    local off = GetOffsetFromEntityGivenWorldCoords(e, GetWorldPositionOfEntityBone(veh, b))
                                    local l, q = m.lang == 'x' and off.x or off.y, m.lang == 'x' and off.y or off.x
                                    if math.abs(l) <= m.halbL and math.abs(q) <= m.halbB and math.abs(off.z) < 0.8 then
                                        SetVehicleTyreBurst(veh, idx, false, 1000.0)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        Wait(warte)
    end
end)

---------------------------------------------------------------------------
-- Waffenhalterung (Radialmenü: Y → Streife → Waffenhalterung)
---------------------------------------------------------------------------

function StreifeHalterung()
    local veh = cache.vehicle
    if not veh or not dienstfahrzeug(veh) or GetVehicleClass(veh) ~= 18 or (cache.seat ~= -1 and cache.seat ~= 0) or not imDienst() then
        return notify('Die Halterung ist vorn im Streifenwagen (Dienstfahrzeug, im Dienst).', 'error')
    end
    local netId = VehToNet(veh)
    local l = lib.callback.await('ds_streife:server:halterung', false, netId)
    if not l then return notify('Nicht möglich.', 'error') end
    local opts = {}
    for _, w in ipairs(l) do
        if w.drin then
            opts[#opts + 1] = { title = ('%s entnehmen'):format(w.label), description = w.erlaubt and 'Entriegeln und herausnehmen (geladen)' or 'Für deinen Rang nicht freigegeben',
                icon = 'lock-open', disabled = not w.erlaubt, onSelect = function()
                    if not lib.progressBar({ duration = H.dauer, label = 'Halterung entriegeln …', canCancel = true, disable = { combat = true } }) then return end
                    local ok, msg = lib.callback.await('ds_streife:server:waffeNehmen', false, netId, w.waffe)
                    notify(ok and ('%s entnommen.'):format(w.label) or msg or 'Nicht möglich.', ok and 'success' or 'error')
                end }
        else
            opts[#opts + 1] = { title = ('%s zurücklegen'):format(w.label), description = w.meine and 'Du hast sie entnommen' or 'Ein Kollege hat sie entnommen',
                icon = 'lock', onSelect = function()
                    if not lib.progressBar({ duration = H.dauer, label = 'Einrasten …', canCancel = true, disable = { combat = true } }) then return end
                    local ok, msg = lib.callback.await('ds_streife:server:waffeZurueck', false, netId, w.waffe)
                    notify(ok and ('%s gesichert.'):format(w.label) or msg or 'Nicht möglich.', ok and 'success' or 'error')
                end }
        end
    end
    lib.registerContext({ id = 'ds_streife_halterung', title = 'Waffenhalterung', options = opts })
    lib.showContext('ds_streife_halterung')
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    tragenEnde()
    for _, h in pairs(flammen) do StopParticleFxLooped(h, false) end
end)
