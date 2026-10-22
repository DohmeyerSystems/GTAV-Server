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

local function board(seat)
    if seat == nil then -- Bus: ersten freien Sitz suchen
        seat = 0
        for i = 0, GetVehicleMaxNumberOfPassengers(ride.vehicle) - 1 do
            if IsVehicleSeatFree(ride.vehicle, i) then seat = i break end
        end
    end
    TaskWarpPedIntoVehicle(cache.ped, ride.vehicle, seat)
    Wait(300)
    startRide()
end

---Ziel wählen. cb(destination, target, label)
local function chooseDestination(kind, exclude, cb)
    local options = {}
    local list = kind == 'bus' and Config.Bus.stops or nil
    local function add(index)
        local d = Config.Destinations[index]
        if not d or index == exclude then return end
        options[#options + 1] = {
            title = d.label,
            description = kind == 'bus' and money(Config.Bus.price) or ('ca. %s'):format(money(estimate(kind, d.coords))),
            icon = kind == 'bus' and 'bus' or 'taxi',
            onSelect = function() cb(index, d.coords, d.label) end,
        }
    end
    if list then for _, index in ipairs(list) do add(index) end else for index in ipairs(Config.Destinations) do add(index) end end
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
    lib.registerContext({ id = 'ds_nahverkehr_ziel', title = kind == 'bus' and 'Bus – Ziel wählen' or 'Taxi – Ziel wählen', options = options })
    lib.showContext('ds_nahverkehr_ziel')
end

local function available(kind)
    if ride then notify('Du bist bereits unterwegs.', 'error') return false end
    local ok, msg = lib.callback.await('ds_nahverkehr:server:available', false, kind)
    if not ok then notify(msg, 'error') end
    return ok
end

---------------------------------------------------------------------------
-- Taxi: am Taxistand (sofort) oder per /taxi (kommt angefahren)
---------------------------------------------------------------------------

local function taxiFromStand(stand)
    if not available('taxi') then return end
    chooseDestination('taxi', nil, function(destination, target, label)
        local vehicle, driver = spawnService('taxi', roadNode(stand.coords))
        ride = { kind = 'taxi', vehicle = vehicle, driver = driver, destination = destination, target = target, label = label }
        board(2)
    end)
end

local function callTaxi()
    if ride and ride.kind == 'taxi' and ride.waiting then
        notify('Taxi storniert.')
        return endRide(true)
    end
    if not available('taxi') then return end
    chooseDestination('taxi', nil, function(destination, target, label)
        local me = GetEntityCoords(cache.ped)
        local pickup = roadNode(me)
        local found, pos, heading = GetNthClosestVehicleNodeWithHeading(me.x, me.y, me.z, 30, 1, 3.0, 2.5)
        local spawn = found and vec4(pos.x, pos.y, pos.z, heading) or pickup
        local vehicle, driver = spawnService('taxi', spawn)
        local r = { kind = 'taxi', vehicle = vehicle, driver = driver, destination = destination, target = target, label = label, waiting = true }
        ride = r
        r.blip = AddBlipForEntity(vehicle)
        SetBlipSprite(r.blip, 198)
        SetBlipColour(r.blip, 5)
        TaskVehicleDriveToCoordLongrange(driver, vehicle, pickup.x, pickup.y, pickup.z, Config.Taxi.speed, 786603, 8.0)
        notify('Ein Taxi ist unterwegs zu dir. Erneut /taxi = stornieren.')
        lib.showTextUI('Taxi kommt  ·  [E] Wartezeit überspringen', { position = 'bottom-center' })

        CreateThread(function()
            local hint = 'wait'
            local function setHint(kind, text)
                if hint ~= kind then hint = kind lib.showTextUI(text, { position = 'bottom-center' }) end
            end
            while ride == r and r.waiting do
                if not DoesEntityExist(vehicle) then return endRide(false) end
                local here = GetEntityCoords(cache.ped)
                local dist = #(GetEntityCoords(vehicle) - here)
                if IsControlJustReleased(0, Config.SkipKey) and dist > 25.0 then
                    teleportVehicle(vehicle, roadNode(here))
                    TaskVehicleTempAction(driver, vehicle, 27, 3000)
                end
                if dist < 20.0 and GetEntitySpeed(vehicle) < 1.0 then
                    setHint('board', '[E] Einsteigen')
                    if IsControlJustReleased(0, Config.SkipKey) then
                        r.waiting = false
                        lib.hideTextUI()
                        if r.blip then RemoveBlip(r.blip) r.blip = nil end
                        return board(2)
                    end
                elseif dist >= 20.0 then
                    setHint('wait', 'Taxi kommt  ·  [E] Wartezeit überspringen')
                end
                if dist > 250.0 and #(here - pickup.xyz) > 150.0 then
                    notify('Du hast dich zu weit entfernt – Taxi storniert.', 'error')
                    return endRide(true)
                end
                Wait(0)
            end
        end)
    end)
end

if Config.Taxi.enabled then
    RegisterCommand(Config.Taxi.command, callTaxi, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Taxi.command, 'NPC-Taxi rufen (erneut = stornieren)')
end

---------------------------------------------------------------------------
-- Haltestellen, Taxistände, Blips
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

local zones = {}

---[E]-Hinweis an einem Punkt (zusätzlich zu ox_target)
local function pressPoint(coords, label, icon, onSelect)
    local shown = false
    lib.points.new({
        coords = coords,
        distance = 2.8,
        nearby = function()
            if cache.vehicle or ride then
                if shown then lib.hideTextUI() shown = false end
                return
            end
            if not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if IsControlJustReleased(0, 38) then
                lib.hideTextUI()
                shown = false
                CreateThread(onSelect)
            end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

if Config.Taxi.enabled then
    for _, stand in ipairs(Config.Taxi.stands) do
        addBlip(stand.coords, 198, 5, stand.label)
        zones[#zones + 1] = exports.ox_target:addSphereZone({
            coords = stand.coords.xyz, radius = 2.5, debug = false,
            options = { { name = 'ds_taxi', icon = 'fa-solid fa-taxi', label = 'Taxi nehmen', onSelect = function() taxiFromStand(stand) end } },
        })
        pressPoint(stand.coords.xyz, 'Taxi nehmen', 'taxi', function() taxiFromStand(stand) end)
    end
end

if Config.Bus.enabled then
    for _, index in ipairs(Config.Bus.stops) do
        local stop = Config.Destinations[index]
        if stop then
            addBlip(stop.coords, 513, 3, 'Bushaltestelle ' .. stop.label)
            local function takeBus()
                if not available('bus') then return end
                chooseDestination('bus', index, function(destination, target, label)
                    local vehicle, driver = spawnService('bus', roadNode(stop.coords))
                    ride = { kind = 'bus', vehicle = vehicle, driver = driver, destination = destination, target = target, label = label }
                    board(nil) -- erster freier Sitz
                end)
            end
            zones[#zones + 1] = exports.ox_target:addSphereZone({
                coords = stop.coords, radius = 2.5, debug = false,
                options = { { name = 'ds_bus', icon = 'fa-solid fa-bus', label = ('Bus nehmen (%s)'):format(money(Config.Bus.price)), onSelect = takeBus } },
            })
            pressPoint(stop.coords, ('Bus nehmen (%s)'):format(money(Config.Bus.price)), 'bus', takeBus)
        end
    end
end

-- Taxistände und Haltestellen in der Nähe sichtbar machen
CreateThread(function()
    local points = {}
    for _, stand in ipairs(Config.Taxi.enabled and Config.Taxi.stands or {}) do points[#points + 1] = { coords = stand.coords.xyz, color = { 250, 204, 21 } } end
    for _, index in ipairs(Config.Bus.enabled and Config.Bus.stops or {}) do
        local stop = Config.Destinations[index]
        if stop then points[#points + 1] = { coords = stop.coords, color = { 59, 130, 246 } } end
    end
    while true do
        local sleep = 1000
        local me = GetEntityCoords(cache.ped)
        for _, p in ipairs(points) do
            if #(me - p.coords) < 25.0 then
                sleep = 0
                DrawMarker(1, p.coords.x, p.coords.y, p.coords.z - 1.0, 0, 0, 0, 0, 0, 0, 2.0, 2.0, 0.4, p.color[1], p.color[2], p.color[3], 120, false, false, 2, false, nil, nil, false)
            end
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    endRide(false)
    for _, id in ipairs(zones) do exports.ox_target:removeZone(id) end
end)
