-- Ausrüstung (Client): Notfallrucksack abstellen/öffnen/aufheben, Rollstuhl aufstellen, sitzen, schieben, einpacken.
local N = Config.Notfall
local RUCK, ROLL = N.rucksack, N.rollstuhl
local KEY_G, KEY_X = 47, 73

local function notify(msg, art) lib.notify({ title = 'Ausrüstung', description = msg, type = art or 'inform', duration = 6000 }) end

local function modell(name, ersatz)
    local h = joaat(name)
    if not IsModelInCdimage(h) and ersatz then h = joaat(ersatz) end
    return lib.requestModel(h)
end

local function kontrolle(entity)
    local bis = GetGameTimer() + 2000
    NetworkRequestControlOfEntity(entity)
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < bis do
        Wait(50)
        NetworkRequestControlOfEntity(entity)
    end
    return NetworkHasControlOfEntity(entity)
end

---------------------------------------------------------------------------
-- Notfallrucksack: Platzieren (Vorschau, Mausrad drehen, Linksklick abstellen)
---------------------------------------------------------------------------

local platziert = false

local function platzieren(hash)
    local obj = CreateObject(hash, 0.0, 0.0, 0.0, false, false, false)
    SetEntityAlpha(obj, 170, false)
    SetEntityCollision(obj, false, false)
    local dreh = GetEntityHeading(cache.ped)
    local ergebnis
    lib.showTextUI('[Linksklick] Abstellen  \n[Mausrad] Drehen  \n[Rechtsklick] Abbrechen', { icon = 'briefcase-medical' })
    while true do
        DisableControlAction(0, 24, true) DisableControlAction(0, 25, true)
        DisableControlAction(0, 14, true) DisableControlAction(0, 15, true)
        DisableControlAction(0, 140, true) DisableControlAction(0, 141, true) DisableControlAction(0, 142, true)
        local start = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 0.2, 0.4)
        local ziel = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.3, -1.6)
        local ray = StartShapeTestLosProbe(start.x, start.y, start.z, ziel.x, ziel.y, ziel.z, 1 + 16, cache.ped, 4)
        local status, treffer, pos
        repeat status, treffer, pos = GetShapeTestResult(ray) Wait(0) until status ~= 1
        if IsDisabledControlPressed(0, 14) then dreh = dreh + 4.0 end
        if IsDisabledControlPressed(0, 15) then dreh = dreh - 4.0 end
        if treffer == 1 then
            SetEntityCoords(obj, pos.x, pos.y, pos.z, false, false, false, false)
            SetEntityHeading(obj, dreh)
            PlaceObjectOnGroundProperly(obj)
        end
        if IsDisabledControlJustPressed(0, 25) or IsEntityDead(cache.ped) then break end
        if IsDisabledControlJustPressed(0, 24) and treffer == 1 then
            local c = GetEntityCoords(obj)
            ergebnis = { x = c.x, y = c.y, z = c.z, w = dreh % 360.0 }
            break
        end
    end
    lib.hideTextUI()
    DeleteEntity(obj)
    return ergebnis
end

---Item-Knopf „Abstellen“ (ox_inventory) → exports.ds_medical:RucksackAbstellen(slot)
exports('RucksackAbstellen', function(slot)
    if platziert or cache.vehicle then return end
    platziert = true
    CreateThread(function()
        local hash = modell(RUCK.model, RUCK.ersatz)
        local p = platzieren(hash)
        SetModelAsNoLongerNeeded(hash)
        platziert = false
        if not p then return end
        lib.requestAnimDict('pickup_object')
        TaskPlayAnim(cache.ped, 'pickup_object', 'putdown_low', 8.0, -8.0, 1200, 0, 0, false, false, false)
        Wait(800)
        local ok, grund = lib.callback.await('ds_medical:server:rucksackAbstellen', false, slot, p)
        if not ok then notify(grund or 'Abstellen nicht möglich.', 'error') end
    end)
end)

-- Abgestellte Rucksäcke als lokale Props (aus GlobalState), mit Öffnen/Aufheben am Prop
local props = {} -- [id] = obj

local function rucksackOptionen(id)
    return {
        { name = 'ds_notfallrucksack_oeffnen', icon = 'fa-solid fa-briefcase-medical', label = 'Notfallrucksack öffnen', distance = 2.0,
            onSelect = function() lib.callback.await('ds_medical:server:rucksackOeffnen', false, id) end },
        { name = 'ds_notfallrucksack_aufheben', icon = 'fa-solid fa-hand', label = 'Aufheben', distance = 2.0,
            onSelect = function()
                lib.requestAnimDict('pickup_object')
                TaskPlayAnim(cache.ped, 'pickup_object', 'pickup_low', 8.0, -8.0, 1200, 0, 0, false, false, false)
                local ok, grund = lib.callback.await('ds_medical:server:rucksackAufheben', false, id)
                if not ok then notify(grund or 'Aufheben nicht möglich.', 'error') end
            end },
    }
end

local function rucksaeckeAbgleichen(liste)
    local da = {}
    for _, r in ipairs(liste or {}) do
        da[r.id] = true
        if not props[r.id] or not DoesEntityExist(props[r.id]) then
            local hash = modell(RUCK.model, RUCK.ersatz)
            local obj = CreateObject(hash, r.x, r.y, r.z, false, false, false)
            SetEntityHeading(obj, r.w or 0.0)
            PlaceObjectOnGroundProperly(obj)
            FreezeEntityPosition(obj, true)
            SetModelAsNoLongerNeeded(hash)
            exports.ox_target:addLocalEntity(obj, rucksackOptionen(r.id))
            props[r.id] = obj
        end
    end
    for id, obj in pairs(props) do
        if not da[id] then
            if DoesEntityExist(obj) then exports.ox_target:removeLocalEntity(obj) DeleteEntity(obj) end
            props[id] = nil
        end
    end
end

AddStateBagChangeHandler('ds_notfallrucksaecke', 'global', function(_, _, liste) rucksaeckeAbgleichen(liste) end)
CreateThread(function() Wait(1000) rucksaeckeAbgleichen(GlobalState.ds_notfallrucksaecke) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= cache.resource then return end
    for _, obj in pairs(props) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
end)

---------------------------------------------------------------------------
-- Rollstuhl
---------------------------------------------------------------------------

local function rollstuhlVon(net)
    local e = net and NetworkDoesNetworkIdExist(net) and NetToObj(net) or 0
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

local function zustand(e) return Entity(e).state.ds_rollstuhl end

---Item „Rollstuhl“ benutzen (client export) → Objekt vor dem Spieler, Server nimmt das Item
exports('rollstuhl', function()
    if cache.vehicle or LocalPlayer.state.ds_imRollstuhl or LocalPlayer.state.ds_schiebtRollstuhl then return end
    exports.ox_inventory:closeInventory()
    local hash = modell(ROLL.model)
    local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.0, 0.0)
    local obj = CreateObject(hash, c.x, c.y, c.z, true, true, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(obj, GetEntityHeading(cache.ped))
    PlaceObjectOnGroundProperly(obj)
    local bis = GetGameTimer() + 3000
    while not NetworkGetEntityIsNetworked(obj) and GetGameTimer() < bis do Wait(50) end
    local ok, grund = lib.callback.await('ds_medical:server:rollstuhlAufstellen', false, ObjToNet(obj))
    if not ok then
        if DoesEntityExist(obj) then DeleteEntity(obj) end
        notify(grund or 'Aufstellen nicht möglich.', 'error')
    end
end)

local function naechsterWacher(e)
    local c, best, bestD = GetEntityCoords(e), nil, nil
    for _, pid in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(pid)
        local sid = GetPlayerServerId(pid)
        if ped ~= cache.ped and not Player(sid).state.dead and not Player(sid).state.ds_imRollstuhl then
            local d = #(c - GetEntityCoords(ped))
            if d < 3.0 and (not bestD or d < bestD) then best, bestD = sid, d end
        end
    end
    return best
end

local function antwort(ok, grund) if not ok and grund then notify(grund, 'error') end end

exports.ox_target:addModel(ROLL.model, {
    { name = 'ds_rollstuhl_sitzen', icon = 'fa-solid fa-wheelchair', label = 'Hinsetzen', distance = 2.0,
        canInteract = function(e) local s = zustand(e) return s and not s.sitzt and not LocalPlayer.state.ds_schiebtRollstuhl end,
        onSelect = function(d) antwort(lib.callback.await('ds_medical:server:rollstuhlSitzen', false, ObjToNet(d.entity))) end },
    { name = 'ds_rollstuhl_hineinsetzen', icon = 'fa-solid fa-person-arrow-down-to-line', label = 'Person hineinsetzen', distance = 2.0,
        canInteract = function(e) local s = zustand(e) return s and not s.sitzt and naechsterWacher(e) ~= nil end,
        onSelect = function(d)
            local ziel = naechsterWacher(d.entity)
            if ziel then antwort(lib.callback.await('ds_medical:server:rollstuhlSitzen', false, ObjToNet(d.entity), ziel)) end
        end },
    { name = 'ds_rollstuhl_schieben', icon = 'fa-solid fa-hands', label = 'Schieben', distance = 2.0,
        canInteract = function(e) local s = zustand(e) return s and not s.schiebt and s.sitzt ~= cache.serverId and not LocalPlayer.state.ds_traegt end,
        onSelect = function(d) antwort(lib.callback.await('ds_medical:server:rollstuhlSchieben', false, ObjToNet(d.entity), true)) end },
    { name = 'ds_rollstuhl_aufstehen', icon = 'fa-solid fa-person', label = 'Person aufstehen lassen', distance = 2.0,
        canInteract = function(e) local s = zustand(e) return s and s.sitzt and s.sitzt ~= cache.serverId end,
        onSelect = function(d) antwort(lib.callback.await('ds_medical:server:rollstuhlAufstehen', false, ObjToNet(d.entity))) end },
    { name = 'ds_rollstuhl_einpacken', icon = 'fa-solid fa-box', label = 'Zusammenklappen', distance = 2.0,
        canInteract = function(e) local s = zustand(e) return s and not s.sitzt and not s.schiebt end,
        onSelect = function(d) antwort(lib.callback.await('ds_medical:server:rollstuhlEinpacken', false, ObjToNet(d.entity))) end },
})

-- Ich sitze: an den Rollstuhl gehängt, selbst fahren (W/S, A/D), [X] aufstehen
AddStateBagChangeHandler('ds_imRollstuhl', ('player:%s'):format(cache.serverId), function(_, _, net)
    if not net then return end
    CreateThread(function()
        Wait(100)
        local e = rollstuhlVon(net)
        if not e then return end
        local a = ROLL.sitzAnim
        lib.requestAnimDict(a.dict)
        AttachEntityToEntity(cache.ped, e, 0, ROLL.sitz.x, ROLL.sitz.y, ROLL.sitz.z, 0.0, 0.0, 180.0, false, false, false, false, 2, true)
        lib.showTextUI('[W/S] Fahren · [A/D] Lenken  \n[X] Aufstehen', { icon = 'wheelchair' })
        while LocalPlayer.state.ds_imRollstuhl == net and DoesEntityExist(e) do
            if not IsEntityPlayingAnim(cache.ped, a.dict, a.clip, 3) then TaskPlayAnim(cache.ped, a.dict, a.clip, 8.0, -8.0, -1, 1, 0, false, false, false) end
            DisableControlAction(0, 21, true) DisableControlAction(0, 22, true) DisableControlAction(0, 23, true)
            if IsControlJustReleased(0, KEY_X) then
                lib.callback.await('ds_medical:server:rollstuhlAufstehen', false, net)
                break
            end
            local s = zustand(e)
            -- selbst fahren, solange niemand schiebt (Rollstuhl wird dafür lokal gesteuert)
            if s and not s.schiebt then
                local vor = (IsControlPressed(0, 32) and 1 or 0) - (IsControlPressed(0, 33) and 1 or 0)
                local dreh = (IsControlPressed(0, 34) and 1 or 0) - (IsControlPressed(0, 35) and 1 or 0)
                if (vor ~= 0 or dreh ~= 0) and (NetworkHasControlOfEntity(e) or kontrolle(e)) then
                    local dt = GetFrameTime()
                    -- Rollstuhl-Modell schaut entgegen der Sitzrichtung: „vor“ ist für den Sitzenden −Y des Objekts
                    local p = GetOffsetFromEntityInWorldCoords(e, 0.0, -vor * 1.1 * dt, 0.0)
                    SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
                    SetEntityHeading(e, GetEntityHeading(e) + dreh * 70.0 * dt)
                    PlaceObjectOnGroundProperly(e)
                end
            end
            Wait(0)
        end
        lib.hideTextUI()
        DetachEntity(cache.ped, true, false)
        StopAnimTask(cache.ped, a.dict, a.clip, 1.0)
        local c = DoesEntityExist(e) and GetOffsetFromEntityInWorldCoords(e, 0.9, 0.0, 0.0) or GetEntityCoords(cache.ped)
        SetEntityCoords(cache.ped, c.x, c.y, c.z, false, false, false, false)
    end)
end)

-- Ich schiebe: Rollstuhl hängt vor mir, [G] loslassen
AddStateBagChangeHandler('ds_schiebtRollstuhl', ('player:%s'):format(cache.serverId), function(_, _, net)
    if not net then return end
    CreateThread(function()
        Wait(100)
        local e = rollstuhlVon(net)
        if not e or not kontrolle(e) then
            lib.callback.await('ds_medical:server:rollstuhlSchieben', false, net, false)
            return notify('Rollstuhl lässt sich nicht greifen.', 'error')
        end
        local o = ROLL.schieben
        AttachEntityToEntity(e, cache.ped, 0, o.x, o.y, o.z, 0.0, 0.0, 180.0, false, false, false, false, 2, true)
        lib.requestAnimDict('anim@heists@box_carry@')
        lib.showTextUI('[G] Loslassen', { icon = 'wheelchair' })
        while LocalPlayer.state.ds_schiebtRollstuhl == net and DoesEntityExist(e) and not LocalPlayer.state.dead do
            if not IsEntityPlayingAnim(cache.ped, 'anim@heists@box_carry@', 'idle', 3) then
                TaskPlayAnim(cache.ped, 'anim@heists@box_carry@', 'idle', 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            DisableControlAction(0, 21, true) DisableControlAction(0, 22, true) DisableControlAction(0, 24, true) DisableControlAction(0, 23, true)
            if IsControlJustReleased(0, KEY_G) then break end
            Wait(0)
        end
        lib.hideTextUI()
        StopAnimTask(cache.ped, 'anim@heists@box_carry@', 'idle', 1.0)
        if DoesEntityExist(e) then
            DetachEntity(e, true, true)
            PlaceObjectOnGroundProperly(e)
        end
        if LocalPlayer.state.ds_schiebtRollstuhl == net then lib.callback.await('ds_medical:server:rollstuhlSchieben', false, net, false) end
    end)
end)
