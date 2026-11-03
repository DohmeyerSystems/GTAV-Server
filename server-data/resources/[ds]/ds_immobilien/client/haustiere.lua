-- Haustiere (Client): Tier und Korb lokal am Objekt (drinnen nur in der eigenen Instanz, im Garten für alle in der Nähe),
-- einfaches Verhalten (herumlaufen, im Korb schlafen, bellen), Streicheln, Füttern, Gassi gehen (netzwerkweit sichtbar).

local function notify(msg, kind) lib.notify({ title = 'Haustier', description = msg, type = kind or 'inform', duration = 6000 }) end
local H = Config.Haustiere
local da = {} -- schluessel (immo:tid) -> { ped, korb, immo, tid, key }
local gassi = nil -- { ped, immo, tid }

local ANIM = {
    hund = { schlafen = { 'creatures@rottweiler@amb@sleep_in_kennel@', 'sleep_in_kennel' }, bellen = { 'creatures@rottweiler@amb@world_dog_barking@idle_a', 'idle_a' },
        sitzen = { 'creatures@rottweiler@amb@world_dog_sitting@base', 'base' } },
    katze = { schlafen = { 'creatures@cat@amb@world_cat_sleeping_ground@base', 'base' } },
}

local function korbModell()
    for _, m in ipairs(H.korb) do if IsModelInCdimage(joaat(m)) then return joaat(m) end end
end

local function anim(ped, a)
    if not a then return end
    if pcall(lib.requestAnimDict, a[1], 2000) then TaskPlayAnim(ped, a[1], a[2], 2.0, 2.0, -1, 1, 0, false, false, false) end
end

local function wegmachen(k)
    local d = da[k]
    if not d then return end
    if d.ped and DoesEntityExist(d.ped) then exports.ox_target:removeLocalEntity(d.ped) DeleteEntity(d.ped) end
    if d.korb and DoesEntityExist(d.korb) then DeleteEntity(d.korb) end
    da[k] = nil
end

local function zielOptionen(immo, t)
    return {
        { name = 'ds_immo_tier_info', icon = 'fa-solid fa-paw', label = ('%s · satt %d %%'):format(t.name, t.satt), distance = 2.5, onSelect = function()
            notify(('%s ist zu %d %% satt.%s'):format(t.name, t.satt, t.satt < 30 and ' Bitte füttern!' or ''), t.satt < 30 and 'warning' or 'inform')
        end },
        { name = 'ds_immo_tier_streicheln', icon = 'fa-solid fa-hand', label = 'Streicheln', distance = 2.0, onSelect = function()
            lib.requestAnimDict('amb@medic@standing@kneel@base', 2000)
            TaskPlayAnim(cache.ped, 'amb@medic@standing@kneel@base', 'base', 3.0, 3.0, 4000, 1, 0, false, false, false)
            lib.callback.await('ds_immo:server:tierStreicheln', false, immo, t.id)
            Wait(4000)
            ClearPedTasks(cache.ped)
        end },
        { name = 'ds_immo_tier_fuettern', icon = 'fa-solid fa-bowl-food', label = 'Füttern', distance = 2.0, onSelect = function()
            local ok, msg = lib.callback.await('ds_immo:server:tierFuettern', false, immo, t.id)
            notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
        end },
        { name = 'ds_immo_tier_gassi', icon = 'fa-solid fa-person-walking', label = t.tier == 'hund' and 'Gassi gehen' or 'Mitnehmen', distance = 2.0,
            canInteract = function() return gassi == nil and ImmoRolle(immo) ~= nil end, onSelect = function() ImmoGassi(immo, t) end },
    }
end

local function verhalten(d, t)
    CreateThread(function()
        local radius = H.bewegung[t.korb.bereich] or 4.0
        while da[d.key] == d and DoesEntityExist(d.ped) do
            local r = math.random(100)
            local a = ANIM[t.tier] or {}
            if r <= 15 and a.schlafen then
                TaskGoStraightToCoord(d.ped, t.korb.x, t.korb.y, t.korb.z, 1.0, 8000, t.korb.w or 0.0, 0.3)
                Wait(6000)
                anim(d.ped, a.schlafen)
                Wait(math.random(15000, 30000))
            elseif r <= 22 and a.bellen then
                anim(d.ped, a.bellen)
                Wait(math.random(2000, 4000))
            elseif r <= 30 and a.sitzen then
                anim(d.ped, a.sitzen)
                Wait(math.random(4000, 8000))
            else
                ClearPedTasks(d.ped)
                TaskWanderInArea(d.ped, t.korb.x, t.korb.y, t.korb.z, radius, 2.0, 4.0)
                Wait(math.random(7000, 12000))
            end
        end
    end)
end

local function erzeugen(immo, t, key)
    local hash = joaat(t.model or '')
    if not IsModelInCdimage(hash) then return end
    lib.requestModel(hash, 5000)
    local k = t.korb
    local d = { immo = immo, tid = t.id, key = key }
    local kh = korbModell()
    if kh then
        lib.requestModel(kh, 3000)
        d.korb = CreateObject(kh, k.x, k.y, k.z - 1.0, false, false, false)
        SetEntityHeading(d.korb, k.w or 0.0)
        PlaceObjectOnGroundProperly(d.korb)
        FreezeEntityPosition(d.korb, true)
        SetModelAsNoLongerNeeded(kh)
    end
    d.ped = CreatePed(28, hash, k.x + 0.6, k.y, k.z - 0.9, k.w or 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(d.ped, true)
    SetBlockingOfNonTemporaryEvents(d.ped, true)
    SetPedFleeAttributes(d.ped, 0, false)
    SetPedCanBeTargetted(d.ped, false)
    exports.ox_target:addLocalEntity(d.ped, zielOptionen(immo, t))
    da[key] = d
    verhalten(d, t)
end

-- Tiere in der Nähe erzeugen/entfernen
CreateThread(function()
    while true do
        Wait(2000)
        local pos = GetEntityCoords(cache.ped)
        local soll = {}
        for id, o in pairs(Objekte or {}) do
            for _, t in ipairs(o.haustiere or {}) do
                local k = t.korb
                local sichtbar = not t.unterwegs and k and (
                    (k.bereich == 'innen' and Drin and Drin.id == id) or
                    (k.bereich == 'garten' and not Drin and #(pos - vec3(k.x, k.y, k.z)) < 60.0))
                if sichtbar then
                    local key = ('%d:%d:%s:%d'):format(id, t.id, t.model or '', math.floor((k.x + k.y) * 10))
                    soll[key] = true
                    if not da[key] then erzeugen(id, t, key) end
                end
            end
        end
        for key in pairs(da) do if not soll[key] then wegmachen(key) end end
    end
end)

---------------------------------------------------------------------------
-- Gassi gehen: echtes (vernetztes) Tier folgt dem Spieler
---------------------------------------------------------------------------

local function gassiEnde(zurueck)
    if not gassi then return end
    local g = gassi
    gassi = nil
    if DoesEntityExist(g.ped) then
        exports.ox_target:removeEntity(NetworkGetNetworkIdFromEntity(g.ped))
        DeleteEntity(g.ped)
    end
    lib.callback.await('ds_immo:server:tierGassi', false, g.immo, g.tid, false)
    if zurueck then notify(('%s ist wieder zu Hause.'):format(g.name), 'success') end
end

function ImmoGassi(immo, t)
    if gassi then return end
    local ok, msg = lib.callback.await('ds_immo:server:tierGassi', false, immo, t.id, true)
    if not ok then return notify(msg or 'Nicht möglich.', 'error') end
    local hash = joaat(t.model)
    lib.requestModel(hash, 5000)
    local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, -1.0, 0.0)
    local ped = CreatePed(28, hash, c.x, c.y, c.z - 0.9, GetEntityHeading(cache.ped), true, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    gassi = { ped = ped, immo = immo, tid = t.id, name = t.name }
    exports.ox_target:addEntity(NetworkGetNetworkIdFromEntity(ped), {
        { name = 'ds_immo_gassi_ende', icon = 'fa-solid fa-house', label = ('%s nach Hause bringen'):format(t.name), distance = 2.5,
            canInteract = function() return gassi ~= nil and gassi.ped == ped end, onSelect = function() gassiEnde(true) end },
    })
    notify(('%s kommt mit. Zurück: am Tier „nach Hause bringen“ oder /tierheim.'):format(t.name), 'success')
    CreateThread(function()
        local folgt = false
        while gassi and gassi.ped == ped and DoesEntityExist(ped) do
            local dist = #(GetEntityCoords(ped) - GetEntityCoords(cache.ped))
            if cache.vehicle then
                -- im Fahrzeug: Tier steigt mit ein (Beifahrersitz hinten, wenn frei)
                if not IsPedInAnyVehicle(ped, false) then
                    for seat = 0, GetVehicleMaxNumberOfPassengers(cache.vehicle) - 1 do
                        if IsVehicleSeatFree(cache.vehicle, seat) then SetPedIntoVehicle(ped, cache.vehicle, seat) break end
                    end
                end
                folgt = false
            elseif IsPedInAnyVehicle(ped, false) then
                TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 16)
                folgt = false
            elseif dist > 3.0 and not folgt then
                TaskFollowToOffsetOfEntity(ped, cache.ped, 0.5, -1.0, 0.0, 5.0, -1, 1.5, true)
                folgt = true
            elseif dist > 60.0 then
                SetEntityCoords(ped, GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, -1.0, -0.9))
                folgt = false
            end
            Wait(1000)
        end
    end)
end

RegisterCommand('tierheim', function() if gassi then CreateThread(function() gassiEnde(true) end) end end, false)

---------------------------------------------------------------------------
-- Verwaltung → Haustiere
---------------------------------------------------------------------------

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

function ImmoHaustierMenue(id, zurueck)
    local o = Objekte[id]
    if not o then return end
    local options = {}
    local arten = {}
    for _, a in ipairs(H.arten) do arten[#arten + 1] = { value = a.id, label = ('%s (%s)%s'):format(a.label, money(a.preis), a.nurGarten and ' – nur Garten' or '') } end
    options[#options + 1] = { title = 'Haustier holen', description = ('Korb an deiner Position (drinnen oder auf dem Grundstück). Höchstens %d.'):format(H.max), icon = 'paw',
        disabled = #(o.haustiere or {}) >= H.max, onSelect = function()
            local input = lib.inputDialog('Haustier holen', {
                { type = 'select', label = 'Tier', options = arten, required = true },
                { type = 'input', label = 'Name', required = true, min = 2, max = 24 },
            })
            if not input then return end
            local ok, msg = lib.callback.await('ds_immo:server:tierKaufen', false, id, input[1], input[2])
            notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
        end }
    for _, t in ipairs(o.haustiere or {}) do
        options[#options + 1] = { title = t.name, description = ('satt %d %%%s · %s'):format(t.satt, t.unterwegs and ' · unterwegs' or '', t.korb.bereich == 'innen' and 'drinnen' or 'im Garten'),
            icon = 'paw', arrow = true, onSelect = function()
                lib.registerContext({ id = 'ds_immo_tier', title = t.name, menu = 'ds_immo_haustiere', options = {
                    { title = 'Umbenennen', icon = 'pen', onSelect = function()
                        local input = lib.inputDialog('Name', { { type = 'input', label = 'Name', default = t.name, required = true, min = 2, max = 24 } })
                        if input then local ok, msg = lib.callback.await('ds_immo:server:tierVerwalten', false, id, t.id, 'name', input[1]) notify(msg or '', ok and 'success' or 'error') end
                    end },
                    { title = 'Korb hierher stellen', icon = 'location-crosshairs', onSelect = function()
                        local ok, msg = lib.callback.await('ds_immo:server:tierVerwalten', false, id, t.id, 'korb')
                        notify(msg or '', ok and 'success' or 'error')
                    end },
                    { title = 'Im Tierheim abgeben', icon = 'heart-crack', onSelect = function()
                        if lib.alertDialog({ header = ('%s abgeben?'):format(t.name), content = 'Das Tier kommt ins Tierheim. Kein Geld zurück.', cancel = true, centered = true }) ~= 'confirm' then return end
                        local ok, msg = lib.callback.await('ds_immo:server:tierVerwalten', false, id, t.id, 'abgeben')
                        notify(msg or '', ok and 'success' or 'error')
                    end },
                } })
                lib.showContext('ds_immo_tier')
            end }
    end
    lib.registerContext({ id = 'ds_immo_haustiere', title = 'Haustiere', menu = zurueck, options = options })
    lib.showContext('ds_immo_haustiere')
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for k in pairs(da) do wegmachen(k) end
    if gassi and DoesEntityExist(gassi.ped) then DeleteEntity(gassi.ped) end
end)
