-- Fahrzeug-Interaktion. Tasten siehe config.lua, alles zusätzlich im Radialmenü [Y] → "Fahrzeug"
-- und von außen per ox_target [L-ALT] an Türen, Motorhaube und Kofferraum.

local SEAT_DOOR = { [-1] = 0, [0] = 1, [1] = 2, [2] = 3 }
local DOORS = {
    { index = 0, label = 'Fahrertür', bone = 'door_dside_f' },
    { index = 1, label = 'Beifahrertür', bone = 'door_pside_f' },
    { index = 2, label = 'Tür hinten links', bone = 'door_dside_r' },
    { index = 3, label = 'Tür hinten rechts', bone = 'door_pside_r' },
    { index = 4, label = 'Motorhaube', bone = 'bonnet' },
    { index = 5, label = 'Kofferraum', bone = 'boot' },
}
local WINDOWS = { [0] = 'Fenster vorne links', [1] = 'Fenster vorne rechts', [2] = 'Fenster hinten links', [3] = 'Fenster hinten rechts' }
local SEAT_LABELS = { [-1] = 'Fahrersitz', [0] = 'Beifahrersitz', [1] = 'Hinten links', [2] = 'Hinten rechts' }

local belt = false

local function notify(msg, kind)
    lib.notify({ title = 'Fahrzeug', description = msg, type = kind or 'inform', duration = 3000 })
end

local function send(vehicle, action, index)
    if not vehicle or not NetworkGetEntityIsNetworked(vehicle) then return end
    TriggerServerEvent('ds_fahrzeug:server:action', VehToNet(vehicle), action, index)
end

local function isDriver() return cache.vehicle and cache.seat == -1 end

---------------------------------------------------------------------------
-- Ausführen (beim Netzwerk-Besitzer) und Zustände für alle anzeigen
---------------------------------------------------------------------------

local function applyWindows(vehicle, windows)
    if not windows then return end
    for i = 0, 3 do
        if windows[tostring(i)] then RollDownWindow(vehicle, i) else RollUpWindow(vehicle, i) end
    end
end

RegisterNetEvent('ds_fahrzeug:client:apply', function(netId, action, index)
    if not NetworkDoesEntityExistWithNetworkId(netId) then return end
    local vehicle = NetToVeh(netId)
    if action == 'door' then
        if GetVehicleDoorAngleRatio(vehicle, index) > 0.05 then
            SetVehicleDoorShut(vehicle, index, false)
        else
            SetVehicleDoorOpen(vehicle, index, false, false)
        end
    elseif action == 'window' then
        applyWindows(vehicle, Entity(vehicle).state.ds_fenster)
    end
end)

AddStateBagChangeHandler('ds_fenster', nil, function(bagName, _, value)
    local vehicle = GetEntityFromStateBagName(bagName)
    if vehicle ~= 0 then applyWindows(vehicle, value) end
end)

AddStateBagChangeHandler('ds_blinker', nil, function(bagName, _, value)
    local vehicle = GetEntityFromStateBagName(bagName)
    if vehicle == 0 then return end
    SetVehicleIndicatorLights(vehicle, 1, value == 1 or value == 3) -- links
    SetVehicleIndicatorLights(vehicle, 0, value == 2 or value == 3) -- rechts
end)

-- Licht: 0 aus, 1 Abblendlicht, 2 Fernlicht. Erzwungen, damit es auch bei Motor aus brennt (Batterie, ds_mechaniker)
local function applyLicht(vehicle, value)
    value = tonumber(value) or 0
    SetVehicleLights(vehicle, value > 0 and 2 or 1)
    SetVehicleFullbeam(vehicle, value == 2)
end

AddStateBagChangeHandler('ds_licht', nil, function(bagName, _, value)
    local vehicle = GetEntityFromStateBagName(bagName)
    if vehicle ~= 0 then applyLicht(vehicle, value) end
end)

AddStateBagChangeHandler('ds_innenlicht', nil, function(bagName, _, value)
    local vehicle = GetEntityFromStateBagName(bagName)
    if vehicle ~= 0 then SetVehicleInteriorlight(vehicle, value == true) end
end)

---------------------------------------------------------------------------
-- Motor
---------------------------------------------------------------------------

-- Realismus: Die Spielfigur startet nie von selbst einen Motor (GTA-Standard wäre: beim Einsteigen
-- bzw. beim Gasgeben). Ped-Config-Flag 429 = "DisableStartingVehEngine". Gestartet wird nur mit [G].
local function blockAutoStart()
    SetPedConfigFlag(cache.ped, 429, true)
end
blockAutoStart()
lib.onCache('ped', function() Wait(0) blockAutoStart() end)

-- Absicherung: Motorzustand beim Einsteigen merken; war er aus, bleibt er aus
local engineBefore = {}
CreateThread(function()
    while true do
        local trying = GetVehiclePedIsTryingToEnter(cache.ped)
        if trying ~= 0 and engineBefore[trying] == nil then
            engineBefore[trying] = GetIsVehicleEngineRunning(trying)
        elseif trying == 0 and not cache.vehicle and next(engineBefore) then
            engineBefore = {} -- abgebrochenes Einsteigen: Merkliste leeren
        end
        Wait(trying ~= 0 and 50 or 300)
    end
end)

local function hasKeyFor(vehicle)
    return GetResourceState('ds_vehiclekeys') ~= 'started' or exports.ds_vehiclekeys:HasKeys(vehicle) or Entity(vehicle).state.hotwired
end

local starting = false
local function toggleEngine()
    if not isDriver() or starting then return end
    local vehicle = cache.vehicle
    if GetIsVehicleEngineRunning(vehicle) then
        SetVehicleEngineOn(vehicle, false, false, true) -- bleibt aus, bis man ihn wieder startet
        return notify('Motor aus')
    end
    if not hasKeyFor(vehicle) then return notify('Kein Schlüssel – [J] zum Kurzschließen.', 'error') end
    -- Motorschaden (ds_mechaniker): Anlasser dreht, Motor springt nicht oder nur schwer an
    if GetResourceState('ds_mechaniker') == 'started' then
        local ok, reason = exports.ds_mechaniker:CanStartEngine(vehicle)
        if not ok then
            starting = true
            Wait(1200)
            starting = false
            return notify(reason, 'error')
        end
    end
    -- kurzes Anlassen statt sofort an
    starting = true
    SetVehicleEngineOn(vehicle, true, false, true)
    Wait(600)
    starting = false
    notify('Motor an', 'success')
end

lib.onCache('seat', function(seat)
    if seat ~= -1 then return end
    CreateThread(function()
        Wait(0)
        local vehicle = cache.vehicle
        if not vehicle then return end
        if engineBefore[vehicle] == false then
            SetVehicleEngineOn(vehicle, false, true, true)
        end
        engineBefore[vehicle] = nil
        if not GetIsVehicleEngineRunning(vehicle) and hasKeyFor(vehicle) then
            lib.showTextUI(('[%s] Motor starten'):format(Config.Keys.engine), { icon = 'key' })
            local timeout = GetGameTimer() + 6000
            while cache.vehicle == vehicle and cache.seat == -1 and not GetIsVehicleEngineRunning(vehicle) and GetGameTimer() < timeout do Wait(100) end
            lib.hideTextUI()
        end
    end)
end)

---------------------------------------------------------------------------
-- Sicherheitsgurt (Anzeige im qbx_hud über LocalPlayer.state.seatbelt)
---------------------------------------------------------------------------

local function beltPossible(vehicle)
    return vehicle and not Config.Seatbelt.noBeltClasses[GetVehicleClass(vehicle)]
end

local function setBelt(value, silent)
    belt = value
    LocalPlayer.state:set('seatbelt', value, false)
    if silent then return end
    PlaySoundFrontend(-1, 'Faster_Click', 'RESPAWN_ONLINE_SOUNDSET', true)
    notify(value and 'Angeschnallt' or 'Abgeschnallt', value and 'success' or 'inform')
end

local function toggleBelt()
    if not cache.vehicle or not beltPossible(cache.vehicle) then return end
    setBelt(not belt)
end

local function eject(vehicle, speed)
    local ped = cache.ped
    local forward = GetEntityForwardVector(vehicle)
    local c = GetEntityCoords(ped)
    setBelt(false, true)
    SetEntityCoords(ped, c.x + forward.x * 1.5, c.y + forward.y * 1.5, c.z + 0.8, false, false, false, false)
    SetPedToRagdoll(ped, 4000, 4000, 0, false, false, false)
    SetEntityVelocity(ped, forward.x * speed * 0.6, forward.y * speed * 0.6, 3.0)
    ApplyDamageToPed(ped, math.floor(speed * 2.0), false)
    notify('Nicht angeschnallt – du wurdest aus dem Fahrzeug geschleudert!', 'error')
end

---Motor läuft beim Aussteigen weiter (wie im echten Leben) – GTA würde ihn sonst ausschalten
local function motorWeiterlaufen(vehicle)
    SetVehicleKeepEngineOnWhenAbandoned(vehicle, true)
    local ende = GetGameTimer() + 2500
    while GetGameTimer() < ende and DoesEntityExist(vehicle) do
        if not GetIsVehicleEngineRunning(vehicle) and NetworkHasControlOfEntity(vehicle) then SetVehicleEngineOn(vehicle, true, true, true) end
        Wait(0)
    end
end

local function vehicleLoop(vehicle)
    local previous = 0.0
    local lief = false
    while cache.vehicle == vehicle do
        if cache.seat == -1 then
            lief = GetIsVehicleEngineRunning(vehicle)
            DisableControlAction(0, 74, true) -- GTA-Scheinwerfertaste; Licht läuft über [H] (ds_licht)
            if lief and IsControlJustPressed(0, 75) then SetVehicleKeepEngineOnWhenAbandoned(vehicle, true) end
        end
        local speed = GetEntitySpeed(vehicle)
        if not belt and beltPossible(vehicle) and previous > Config.Seatbelt.ejectMinSpeed and previous - speed > Config.Seatbelt.ejectDelta then
            eject(vehicle, previous)
            break
        end
        if belt and Config.Seatbelt.blockExit then
            DisableControlAction(0, 75, true) -- Aussteigen
            if IsDisabledControlJustPressed(0, 75) then
                notify(('Du bist angeschnallt – erst [%s] abschnallen.'):format(Config.Keys.seatbelt), 'error')
            end
        end
        previous = speed
        Wait(0)
    end
    if lief and DoesEntityExist(vehicle) and not cache.vehicle then motorWeiterlaufen(vehicle) end
end

---------------------------------------------------------------------------
-- Blinker, Fenster, Innenlicht, Sitzplatz
---------------------------------------------------------------------------

local function indicator(value)
    if isDriver() then send(cache.vehicle, 'indicator', value) end
end

local function ownWindow()
    local index = cache.vehicle and SEAT_DOOR[cache.seat]
    if index then send(cache.vehicle, 'window', index) end
end

local function switchSeat(seat)
    local vehicle = cache.vehicle
    if not vehicle or cache.seat == seat then return end
    if GetEntitySpeed(vehicle) > 2.0 then return notify('Erst anhalten.', 'error') end
    if not IsVehicleSeatFree(vehicle, seat) then return notify('Der Platz ist besetzt.', 'error') end
    if belt then return notify(('Erst [%s] abschnallen.'):format(Config.Keys.seatbelt), 'error') end
    SetPedIntoVehicle(cache.ped, vehicle, seat)
end

---------------------------------------------------------------------------
-- Tasten
---------------------------------------------------------------------------

lib.addKeybind({ name = 'ds_fz_motor', description = 'Fahrzeug: Motor an/aus', defaultKey = Config.Keys.engine, onPressed = toggleEngine })
lib.addKeybind({ name = 'ds_fz_gurt', description = 'Fahrzeug: Anschnallen/Abschnallen', defaultKey = Config.Keys.seatbelt, onPressed = toggleBelt })
lib.addKeybind({ name = 'ds_fz_blinker_links', description = 'Fahrzeug: Blinker links', defaultKey = Config.Keys.indicatorLeft, onPressed = function() indicator(1) end })
lib.addKeybind({ name = 'ds_fz_blinker_rechts', description = 'Fahrzeug: Blinker rechts', defaultKey = Config.Keys.indicatorRight, onPressed = function() indicator(2) end })
lib.addKeybind({ name = 'ds_fz_warnblinker', description = 'Fahrzeug: Warnblinker', defaultKey = Config.Keys.hazard, onPressed = function() indicator(3) end })
local function licht()
    if not isDriver() then return end
    local v = ((tonumber(Entity(cache.vehicle).state.ds_licht) or 0) + 1) % 3
    send(cache.vehicle, 'licht', v)
    notify(v == 0 and 'Licht aus' or v == 1 and 'Abblendlicht an' or 'Fernlicht an')
end
lib.addKeybind({ name = 'ds_fz_licht', description = 'Fahrzeug: Licht (aus/Abblend/Fernlicht)', defaultKey = Config.Keys.licht, onPressed = licht })
lib.addKeybind({ name = 'ds_fz_fenster', description = 'Fahrzeug: eigenes Fenster hoch/runter', defaultKey = Config.Keys.window, onPressed = ownWindow })

---------------------------------------------------------------------------
-- Radialmenü [Y] → Fahrzeug
---------------------------------------------------------------------------

local doorItems = {}
for _, door in ipairs(DOORS) do
    doorItems[#doorItems + 1] = {
        label = door.label,
        icon = door.index == 4 and 'car-burst' or door.index == 5 and 'box-open' or 'door-open',
        onSelect = function() send(cache.vehicle, 'door', door.index) end,
    }
end
lib.registerRadial({ id = 'ds_fz_tueren', items = doorItems })

local windowItems = { { label = 'Alle Fenster', icon = 'up-down', onSelect = function() send(cache.vehicle, 'window', -1) end } }
for i = 0, 3 do
    windowItems[#windowItems + 1] = { label = WINDOWS[i], icon = 'up-down', onSelect = function() send(cache.vehicle, 'window', i) end }
end
lib.registerRadial({ id = 'ds_fz_fenster', items = windowItems })

lib.registerRadial({
    id = 'ds_fz_licht',
    items = {
        { label = 'Blinker links', icon = 'arrow-left', onSelect = function() indicator(1) end },
        { label = 'Warnblinker', icon = 'triangle-exclamation', onSelect = function() indicator(3) end },
        { label = 'Blinker rechts', icon = 'arrow-right', onSelect = function() indicator(2) end },
        { label = 'Licht', icon = 'lightbulb', onSelect = licht },
        { label = 'Innenlicht', icon = 'lightbulb', onSelect = function() if isDriver() then send(cache.vehicle, 'interior', 0) end end },
    },
})

lib.registerRadial({
    id = 'ds_fz_menu',
    items = {
        { label = 'Motor an/aus', icon = 'power-off', onSelect = toggleEngine },
        { label = 'Türen & Klappen', icon = 'door-open', menu = 'ds_fz_tueren' },
        { label = 'Fenster', icon = 'up-down', menu = 'ds_fz_fenster' },
        { label = 'Sitzplatz', icon = 'chair', menu = 'ds_fz_sitze' },
        { label = 'Blinker & Licht', icon = 'lightbulb', menu = 'ds_fz_licht' },
        { label = 'Anschnallen', icon = 'user-shield', onSelect = toggleBelt },
    },
})

local function registerSeats(vehicle)
    local items = {}
    local seats = GetVehicleModelNumberOfSeats(GetEntityModel(vehicle))
    for seat = -1, seats - 2 do
        items[#items + 1] = {
            label = SEAT_LABELS[seat] or ('Sitz %d'):format(seat + 2),
            icon = 'chair',
            onSelect = function() switchSeat(seat) end,
        }
    end
    lib.registerRadial({ id = 'ds_fz_sitze', items = items })
end

lib.onCache('vehicle', function(vehicle)
    if belt then setBelt(false, true) end
    if vehicle then
        registerSeats(vehicle)
        lib.addRadialItem({ id = 'ds_fahrzeug', label = 'Fahrzeug', icon = 'car', menu = 'ds_fz_menu' })
        CreateThread(function()
            local timeout = GetGameTimer() + 1000 -- cache wird direkt nach diesem Callback gesetzt
            while cache.vehicle ~= vehicle and GetGameTimer() < timeout do Wait(0) end
            if cache.vehicle == vehicle then vehicleLoop(vehicle) end
        end)
    else
        lib.removeRadialItem('ds_fahrzeug')
    end
end)

---------------------------------------------------------------------------
-- Von außen: ox_target an Türen, Motorhaube, Kofferraum
---------------------------------------------------------------------------

local targetOptions = {}
for _, door in ipairs(DOORS) do
    targetOptions[#targetOptions + 1] = {
        name = 'ds_fz_tuer_' .. door.index,
        icon = door.index == 5 and 'fa-solid fa-box-open' or door.index == 4 and 'fa-solid fa-car-burst' or 'fa-solid fa-door-open',
        label = ('%s öffnen/schließen'):format(door.label),
        -- Haube/Kofferraum über Position (vorne/hinten), nicht jedes Modell hat die Bones
        bones = door.index < 4 and { door.bone } or nil,
        offset = door.index == 4 and vec3(0.5, 1.0, 0.5) or door.index == 5 and vec3(0.5, 0.0, 0.5) or nil,
        distance = door.index >= 4 and 2.0 or Config.OutsideDistance,
        canInteract = function(entity)
            return not cache.vehicle and GetIsDoorValid(entity, door.index) and GetVehicleDoorLockStatus(entity) ~= 2
        end,
        onSelect = function(data) send(data.entity, 'door', door.index) end,
    }
end
exports.ox_target:addGlobalVehicle(targetOptions)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    lib.removeRadialItem('ds_fahrzeug')
    if belt then LocalPlayer.state:set('seatbelt', false, false) end
end)
