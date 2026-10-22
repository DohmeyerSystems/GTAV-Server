-- NPC-Taxi und Bus. Fahrzeug und Fahrer werden vom Fahrgast-Client erzeugt (für andere sichtbar)
-- und nach der Fahrt wieder entfernt. [E] überspringt Wartezeit und Fahrt.

local ride = nil -- { kind, vehicle, driver, target, label, destination, blip }

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function notify(msg, kind)
    lib.notify({ title = 'Nahverkehr', description = msg, type = kind or 'inform', duration = 8000 })
end

local function roadNode(coords)
    local found, pos, heading = GetClosestVehicleNodeWithHeading(coords.x, coords.y, coords.z, 1, 3.0, 0)
    if found then return vec4(pos.x, pos.y, pos.z, heading) end
    return vec4(coords.x, coords.y, coords.z, 0.0)
end

local function estimate(kind, target)
    if kind == 'bus' then return Config.Bus.price end
    local km = #(GetEntityCoords(cache.ped).xy - target.xy) / 1000.0
    return math.floor(Config.Taxi.base + km * Config.Taxi.perKm)
end

local function spawnService(kind, at)
    local cfg = kind == 'taxi' and Config.Taxi or Config.Bus
    local vehicleModel = lib.requestModel(cfg.model)
    local driverModel = lib.requestModel(cfg.driver)
    local vehicle = CreateVehicle(vehicleModel, at.x, at.y, at.z, at.w, true, false)
    SetVehicleOnGroundProperly(vehicle)
    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleEngineOn(vehicle, true, true, false)
    SetVehicleDoorsLocked(vehicle, 1)
    SetVehicleNumberPlateText(vehicle, kind == 'taxi' and 'TAXI' or 'LSBUS')
    Entity(vehicle).state:set('ds_init', true, true) -- für ds_vehiclekeys: kein zufällig abgeschlossenes NPC-Auto
    local driver = CreatePedInsideVehicle(vehicle, 26, driverModel, -1, true, false)
    SetEntityAsMissionEntity(driver, true, true)
    SetBlockingOfNonTemporaryEvents(driver, true)
    SetPedCanBeDraggedOut(driver, false)
    SetEntityInvincible(driver, true)
    SetPedKeepTask(driver, true)
    SetDriverAbility(driver, 1.0)
    SetDriverAggressiveness(driver, 0.0)
    SetModelAsNoLongerNeeded(vehicleModel)
    SetModelAsNoLongerNeeded(driverModel)
    return vehicle, driver
end

local function endRide(driveAway)
    local r = ride
    ride = nil
    lib.hideTextUI()
    if not r then return end
    if r.blip and DoesBlipExist(r.blip) then RemoveBlip(r.blip) end
    local function remove()
        if DoesEntityExist(r.driver) then DeleteEntity(r.driver) end
        if DoesEntityExist(r.vehicle) then DeleteEntity(r.vehicle) end
    end
    if driveAway and DoesEntityExist(r.driver) and DoesEntityExist(r.vehicle) then
        TaskVehicleDriveWander(r.driver, r.vehicle, 15.0, 786603)
        SetTimeout(20000, remove)
    else
        remove()
    end
end

local function teleportVehicle(vehicle, node)
    DoScreenFadeOut(400)
    Wait(400)
    RequestCollisionAtCoord(node.x, node.y, node.z)
    SetEntityCoords(vehicle, node.x, node.y, node.z, false, false, false, false)
    SetEntityHeading(vehicle, node.w)
    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(vehicle) and GetGameTimer() < timeout do Wait(0) end
    SetVehicleOnGroundProperly(vehicle)
    Wait(300)
    DoScreenFadeIn(400)
end

local function drive()
    local r = ride
    local cfg = r.kind == 'taxi' and Config.Taxi or Config.Bus
    local node = roadNode(r.target)
    TaskVehicleDriveToCoordLongrange(r.driver, r.vehicle, node.x, node.y, node.z, cfg.speed, 786603, 15.0)
    lib.showTextUI(('Fahrt nach %s  ·  [E] Überspringen  ·  [F] Aussteigen'):format(r.label), { position = 'bottom-center' })

    local stuckSince
    while ride == r do
        if not DoesEntityExist(r.vehicle) or not DoesEntityExist(r.driver) then
            notify('Fahrt abgebrochen.', 'error')
            return endRide(false)
        end
        if not IsPedInVehicle(cache.ped, r.vehicle, false) then
            notify('Du bist ausgestiegen – die Fahrt ist beendet.')
            return endRide(true)
        end
        if #(GetEntityCoords(r.vehicle) - node.xyz) < 20.0 then break end
        if GetEntitySpeed(r.vehicle) < 0.5 then stuckSince = stuckSince or GetGameTimer() else stuckSince = nil end
        if IsControlJustReleased(0, Config.SkipKey) or (stuckSince and GetGameTimer() - stuckSince > Config.StuckSeconds * 1000) then
            teleportVehicle(r.vehicle, node)
            break
        end
        Wait(0)
    end
    if ride ~= r then return end

    TaskVehicleTempAction(r.driver, r.vehicle, 27, 3000) -- anhalten
    lib.hideTextUI()
    Wait(1200)
    notify(('Angekommen: %s.'):format(r.label), 'success')
    TaskLeaveVehicle(cache.ped, r.vehicle, 0)
    Wait(2500)
    endRide(true)
end

---Bezahlen und losfahren (Fahrgast sitzt bereits im Fahrzeug)
local function startRide()
    local ok, result = lib.callback.await('ds_nahverkehr:server:pay', false, ride.kind, ride.destination)
    if not ok then
        notify(result or 'Bezahlung fehlgeschlagen.', 'error')
        TaskLeaveVehicle(cache.ped, ride.vehicle, 0)
        Wait(2000)
        return endRide(true)
    end
    notify(('%s bezahlt. Gute Fahrt!'):format(money(result)), 'success')
    drive()
end

---Ziel wählen. cb(destination, target, label)
local function chooseDestination(kind, exclude, cb, onCancel)
    local options = {}
    local me = GetEntityCoords(cache.ped)
    local function add(index)
        local d = Config.Destinations[index]
        if not d or index == exclude or #(me - d.coords) < 400.0 then return end -- Ziele direkt nebenan ausblenden
        options[#options + 1] = {
            title = d.label,
            description = kind == 'bus' and money(Config.Bus.price) or ('ca. %s'):format(money(estimate(kind, d.coords))),
            icon = kind == 'bus' and 'bus' or 'taxi',
            onSelect = function() cb(index, d.coords, d.label) end,
        }
    end
    for index in ipairs(Config.Destinations) do add(index) end
    if kind == 'taxi' and Config.Taxi.waypoint then
        local blip = GetFirstBlipInfoId(8)
        if DoesBlipExist(blip) then
            local c = GetBlipInfoIdCoord(blip)
            table.insert(options, 1, {
                title = 'Zum Wegpunkt', icon = 'location-dot',
                description = ('ca. %s'):format(money(estimate(kind, vec3(c.x, c.y, c.z)))),
                onSelect = function() cb({ x = c.x, y = c.y, z = c.z }, vec3(c.x, c.y, c.z), 'Wegpunkt') end,
            })
        end
    end
    lib.registerContext({ id = 'ds_nahverkehr_ziel', title = kind == 'bus' and 'Bus – Ziel wählen' or 'Taxi – Wohin soll es gehen?', options = options, onExit = onCancel })
    lib.showContext('ds_nahverkehr_ziel')
end

local function available(kind)
    if ride then notify('Du bist bereits unterwegs.', 'error') return false end
    local ok, msg = lib.callback.await('ds_nahverkehr:server:available', false, kind)
    if not ok then notify(msg, 'error') end
    return ok
end

---------------------------------------------------------------------------
-- Fahrzeug kommt angefahren (Taxi rufen/heranwinken, Bus an der Haltestelle)
---------------------------------------------------------------------------

---Im Fahrzeug Ziel wählen (Taxi) und losfahren; ohne Ziel steigt man wieder aus
local function askDestinationInside()
    chooseDestination('taxi', nil, function(destination, target, label)
        if not ride then return end
        ride.destination, ride.target, ride.label = destination, target, label
        startRide()
    end, function()
        if ride and not ride.destination then
            notify('Kein Ziel genannt – du steigst wieder aus.')
            TaskLeaveVehicle(cache.ped, ride.vehicle, 0)
            SetTimeout(2000, function() endRide(true) end)
        end
    end)
end

---@param kind 'taxi'|'bus'
---@param opts { spawnNth: integer, text: string, destination?: any, target?: vector3, label?: string }
local function callService(kind, opts)
    local me = GetEntityCoords(cache.ped)
    local pickup = roadNode(me)
    local found, pos, heading = GetNthClosestVehicleNodeWithHeading(me.x, me.y, me.z, opts.spawnNth, 1, 3.0, 2.5)
    local spawn = found and vec4(pos.x, pos.y, pos.z, heading) or pickup
    local vehicle, driver = spawnService(kind, spawn)
    local cfg = kind == 'taxi' and Config.Taxi or Config.Bus
    local name = kind == 'taxi' and 'Taxi' or 'Bus'
    local r = { kind = kind, vehicle = vehicle, driver = driver, destination = opts.destination, target = opts.target, label = opts.label, waiting = true }
    ride = r
    r.blip = AddBlipForEntity(vehicle)
    SetBlipSprite(r.blip, kind == 'taxi' and 198 or 513)
    SetBlipColour(r.blip, 5)
    TaskVehicleDriveToCoordLongrange(driver, vehicle, pickup.x, pickup.y, pickup.z, cfg.speed, 786603, 8.0)
    notify(opts.text)

    CreateThread(function()
        local hint
        local function setHint(key, text)
            if hint ~= key then hint = key lib.showTextUI(text, { position = 'bottom-center' }) end
        end
        while ride == r and r.waiting do
            if not DoesEntityExist(vehicle) then return endRide(false) end
            local here = GetEntityCoords(cache.ped)
            local dist = #(GetEntityCoords(vehicle) - here)
            if dist < 20.0 and GetEntitySpeed(vehicle) < 1.0 then
                setHint('board', '[E] Einsteigen')
                if IsControlJustReleased(0, Config.SkipKey) then
                    r.waiting = false
                    lib.hideTextUI()
                    if r.blip then RemoveBlip(r.blip) r.blip = nil end
                    local seat = 2 -- Taxi: hinten rechts
                    if kind == 'bus' then
                        seat = 0
                        for i = 0, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
                            if IsVehicleSeatFree(vehicle, i) then seat = i break end
                        end
                    end
                    TaskWarpPedIntoVehicle(cache.ped, vehicle, seat)
                    Wait(300)
                    if r.destination then return startRide() end
                    return askDestinationInside()
                end
            else
                setHint('wait', ('%s kommt  ·  [E] Wartezeit überspringen'):format(name))
                if IsControlJustReleased(0, Config.SkipKey) and dist > 25.0 then
                    teleportVehicle(vehicle, roadNode(here))
                    TaskVehicleTempAction(driver, vehicle, 27, 3000)
                end
            end
            if dist > 250.0 and #(here - pickup.xyz) > 150.0 then
                notify(('Du hast dich zu weit entfernt – %s storniert.'):format(name), 'error')
                return endRide(true)
            end
            Wait(0)
        end
    end)
end

---------------------------------------------------------------------------
-- Taxi: heranwinken (an der Straße) bzw. rufen (/taxi, Radialmenü)
---------------------------------------------------------------------------

local function nearRoad()
    local me = GetEntityCoords(cache.ped)
    local found, pos = GetClosestVehicleNode(me.x, me.y, me.z, 0, 3.0, 0)
    return found and #(pos - me) < 12.0
end

local function hailTaxi()
    if ride and ride.kind == 'taxi' and ride.waiting then
        notify('Taxi storniert.')
        return endRide(true)
    end
    if cache.vehicle then return notify('Erst aussteigen.', 'error') end
    if not available('taxi') then return end
    local hail = nearRoad()
    if hail then
        lib.requestAnimDict('taxi_hail')
        TaskPlayAnim(cache.ped, 'taxi_hail', 'hail_taxi', 8.0, -8.0, 1600, 48, 0, false, false, false)
        RemoveAnimDict('taxi_hail')
    end
    callService('taxi', {
        spawnNth = hail and 18 or 35,
        text = hail and 'Du winkst – ein Taxi hat dich gesehen und hält gleich an.' or 'Ein Taxi ist unterwegs zu dir (nächste Straße). Erneut /taxi = stornieren.',
    })
end

if Config.Taxi.enabled then
    RegisterCommand(Config.Taxi.command, hailTaxi, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Taxi.command, 'Taxi heranwinken bzw. rufen (erneut = stornieren)')
    lib.addRadialItem({ id = 'ds_taxi', label = 'Taxi heranwinken', icon = 'taxi', onSelect = hailTaxi })
end

---------------------------------------------------------------------------
-- Taxistände: echte, wartende Taxis am Bordstein
---------------------------------------------------------------------------

local function addBlip(coords, sprite, color, label)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    SetBlipColour(blip, color)
    SetBlipScale(blip, 0.7)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(blip)
end

local standTaxis = {} -- index -> { vehicle, driver } (nur lokal sichtbar, Dekoration bis zum Einsteigen)

local function removeStandTaxi(index)
    local t = standTaxis[index]
    if not t then return end
    if DoesEntityExist(t.vehicle) then exports.ox_target:removeLocalEntity(t.vehicle) DeleteEntity(t.vehicle) end
    if DoesEntityExist(t.driver) then DeleteEntity(t.driver) end
    standTaxis[index] = nil
end

local function takeStandTaxi(index, stand)
    if not available('taxi') then return end
    removeStandTaxi(index)
    local vehicle, driver = spawnService('taxi', stand.coords)
    ride = { kind = 'taxi', vehicle = vehicle, driver = driver, fromStand = index }
    TaskWarpPedIntoVehicle(cache.ped, vehicle, 2)
    Wait(300)
    askDestinationInside()
end

local function spawnStandTaxi(index, stand)
    local c = stand.coords
    local vehicleModel = lib.requestModel(Config.Taxi.model)
    local driverModel = lib.requestModel(Config.Taxi.driver)
    local vehicle = CreateVehicle(vehicleModel, c.x, c.y, c.z, c.w, false, false)
    SetVehicleOnGroundProperly(vehicle)
    SetVehicleDoorsLocked(vehicle, 2) -- nur über "Taxi nehmen"
    SetVehicleNumberPlateText(vehicle, 'TAXI')
    FreezeEntityPosition(vehicle, true)
    local driver = CreatePedInsideVehicle(vehicle, 26, driverModel, -1, false, false)
    SetBlockingOfNonTemporaryEvents(driver, true)
    SetEntityInvincible(driver, true)
    SetModelAsNoLongerNeeded(vehicleModel)
    SetModelAsNoLongerNeeded(driverModel)
    exports.ox_target:addLocalEntity(vehicle, {
        { name = 'ds_taxi_stand', icon = 'fa-solid fa-taxi', label = 'Taxi nehmen', distance = 3.0, onSelect = function() takeStandTaxi(index, stand) end },
    })
    standTaxis[index] = { vehicle = vehicle, driver = driver }
end

if Config.Taxi.enabled then
    for index, stand in ipairs(Config.Taxi.stands) do
        addBlip(stand.coords, 198, 5, stand.label)
        local shown = false
        lib.points.new({
            coords = stand.coords.xyz,
            distance = 80.0,
            nearby = function(self)
                local busy = ride and ride.fromStand == index
                if not standTaxis[index] and not busy then spawnStandTaxi(index, stand) end
                local close = standTaxis[index] and not cache.vehicle and not ride
                    and #(GetEntityCoords(cache.ped) - GetEntityCoords(standTaxis[index].vehicle)) < 3.5
                if close and not shown then lib.showTextUI('[E] Taxi nehmen', { icon = 'taxi' }) shown = true end
                if not close and shown then lib.hideTextUI() shown = false end
                if close and IsControlJustReleased(0, 38) then
                    lib.hideTextUI()
                    shown = false
                    CreateThread(function() takeStandTaxi(index, stand) end)
                end
            end,
            onExit = function()
                removeStandTaxi(index)
                if shown then lib.hideTextUI() shown = false end
            end,
        })
    end
end

---------------------------------------------------------------------------
-- Bus: jede echte Bushaltestelle in GTA wird erkannt
---------------------------------------------------------------------------

local busStopModels = {}
for _, model in ipairs(Config.Bus.stopModels) do busStopModels[joaat(model)] = true end

local nearStop = nil

local function openBusStop()
    if not available('bus') then return end
    chooseDestination('bus', nil, function(destination, target, label)
        callService('bus', {
            spawnNth = 25, destination = destination, target = target, label = label,
            text = ('Bus nach %s kommt gleich. Warte an der Haltestelle.'):format(label),
        })
    end)
end

CreateThread(function()
    while Config.Bus.enabled do
        local found
        if not cache.vehicle and not ride then
            local me = GetEntityCoords(cache.ped)
            for _, obj in ipairs(GetGamePool('CObject')) do
                if busStopModels[GetEntityModel(obj)] and #(GetEntityCoords(obj) - me) < 3.5 then found = obj break end
            end
        end
        nearStop = found
        Wait(500)
    end
end)

CreateThread(function()
    local shown = false
    while Config.Bus.enabled do
        if nearStop and not ride and not cache.vehicle then
            if not shown then lib.showTextUI(('[E] Bushaltestelle – Fahrplan (%s)  ·  Sitzen: Alt-Taste'):format(money(Config.Bus.price)), { icon = 'bus' }) shown = true end
            if IsControlJustReleased(0, 38) then
                lib.hideTextUI()
                shown = false
                openBusStop()
                Wait(500)
            end
            Wait(0)
        else
            if shown then lib.hideTextUI() shown = false end
            Wait(250)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    endRide(false)
    for index in pairs(standTaxis) do removeStandTaxi(index) end
    lib.removeRadialItem('ds_taxi')
end)
