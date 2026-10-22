local hotwireBlockedUntil = 0
local busy = false
-- Fahrzeuge, in denen der Schlüssel noch steckt (Carjacking / laufendes NPC-Auto): vehicle -> GetGameTimer()-Ablauf.
-- Überbrückt die Zeit, bis der Server 'hotwired' gesetzt hat – sonst blinkt [J] auf und der Motor geht aus.
local keyInIgnition = {}

local function notify(msg, kind)
    lib.notify({ title = 'Fahrzeug', description = msg, type = kind or 'inform' })
end

local function normPlate(plate)
    return qbx.string.trim(tostring(plate or '')):upper()
end

local function vehiclePlate(vehicle)
    return normPlate(GetVehicleNumberPlateText(vehicle))
end

---@param plate string
---@return boolean
local function hasKey(plate)
    plate = normPlate(plate)
    local temp = LocalPlayer.state.ds_tempKeys
    if temp and temp[plate] then return true end

    local slots = exports.ox_inventory:Search('slots', Config.KeyItem) or {}
    for _, slot in pairs(slots) do
        if slot.metadata and normPlate(slot.metadata.plate) == plate then return true end
    end
    return false
end

local function needsKey(vehicle)
    return not Config.NoKeyClasses[GetVehicleClass(vehicle)]
end

exports('HasKeys', function(vehicle)
    return not needsKey(vehicle) or hasKey(vehiclePlate(vehicle))
end)

local function netIdOf(vehicle)
    if not NetworkGetEntityIsNetworked(vehicle) then return nil end
    return NetworkGetNetworkIdFromEntity(vehicle)
end

local function playAnim(dict, clip, duration)
    lib.requestAnimDict(dict)
    TaskPlayAnim(cache.ped, dict, clip, 8.0, -8.0, duration or -1, 48, 0, false, false, false)
    RemoveAnimDict(dict)
end

---------------------------------------------------------------------------
-- Auf-/Abschließen [L]
---------------------------------------------------------------------------

local function toggleLock()
    local vehicle = cache.vehicle
    if not vehicle then
        local coords = GetEntityCoords(cache.ped)
        vehicle = lib.getClosestVehicle(coords, Config.LockDistance, false)
    end
    if not vehicle or not needsKey(vehicle) then return end

    local netId = netIdOf(vehicle)
    if not netId then return end

    if not hasKey(vehiclePlate(vehicle)) then
        return notify('Du hast keinen Schlüssel für dieses Fahrzeug.', 'error')
    end

    local newState = lib.callback.await('ds_vehiclekeys:server:toggleLock', false, netId)
    if not newState then return notify('Abschließen nicht möglich.', 'error') end

    if not cache.vehicle then playAnim('anim@heists@keycard@', 'exit', 1000) end
    -- kurzes Blinken als Rückmeldung
    CreateThread(function()
        for _ = 1, 2 do
            SetVehicleLights(vehicle, 2)
            Wait(150)
            SetVehicleLights(vehicle, 0)
            Wait(150)
        end
    end)
    notify(newState == 2 and 'Abgeschlossen' or 'Aufgeschlossen', newState == 2 and 'inform' or 'success')
end

lib.addKeybind({
    name = 'ds_vehiclekeys_lock',
    description = 'Fahrzeug auf-/abschließen',
    defaultKey = Config.LockKey,
    onPressed = toggleLock,
})

---------------------------------------------------------------------------
-- Motor nur mit Schlüssel; Kurzschließen [J]
---------------------------------------------------------------------------

local function canDrive(vehicle)
    if (keyInIgnition[vehicle] or 0) > GetGameTimer() then return true end
    return not needsKey(vehicle) or Entity(vehicle).state.hotwired or hasKey(vehiclePlate(vehicle))
end

local function hotwire()
    local vehicle = cache.vehicle
    if busy or not vehicle or cache.seat ~= -1 or canDrive(vehicle) then return end
    if GetGameTimer() < hotwireBlockedUntil then
        return notify(('Du zitterst noch – warte %d Sekunden.'):format(math.ceil((hotwireBlockedUntil - GetGameTimer()) / 1000)), 'error')
    end

    busy = true
    local success = lib.skillCheck(Config.Hotwire.difficulty, { 'w', 'a', 's', 'd' })
    if success then
        success = lib.progressBar({
            duration = Config.Hotwire.duration,
            label = 'Kurzschließen …',
            canCancel = true,
            disable = { move = true, car = true, combat = true },
            anim = { dict = 'veh@std@ds@base', clip = 'hotwire', flag = 16 },
        })
    end
    busy = false

    if success and cache.vehicle == vehicle then
        local netId = netIdOf(vehicle)
        if netId then TriggerServerEvent('ds_vehiclekeys:server:hotwired', netId) end
        notify('Motor kurzgeschlossen.', 'success')
    else
        hotwireBlockedUntil = GetGameTimer() + Config.Hotwire.cooldown * 1000
        notify('Kurzschließen fehlgeschlagen.', 'error')
    end
end

lib.addKeybind({
    name = 'ds_vehiclekeys_hotwire',
    description = 'Fahrzeug kurzschließen (ohne Schlüssel)',
    defaultKey = Config.Hotwire.key,
    onPressed = hotwire,
})

-- Fahrersitz überwachen: ohne Schlüssel bleibt der Motor aus
lib.onCache('seat', function(seat)
    if seat ~= -1 then return end
    CreateThread(function()
        local vehicle = cache.vehicle
        local hintShown = false
        local lastCheck, allowed = 0, false

        while cache.vehicle == vehicle and cache.seat == -1 do
            if GetGameTimer() - lastCheck > 1000 then
                lastCheck = GetGameTimer()
                local wasAllowed = allowed
                allowed = canDrive(vehicle)
                if allowed and not wasAllowed and lastCheck > 0 then
                    SetVehicleEngineOn(vehicle, true, false, true)
                end
                if not allowed and not hintShown then
                    lib.showTextUI(('[%s] Kurzschließen'):format(Config.Hotwire.key), { icon = 'bolt' })
                    hintShown = true
                elseif allowed and hintShown then
                    lib.hideTextUI()
                    hintShown = false
                end
            end
            if not allowed then
                SetVehicleEngineOn(vehicle, false, true, true)
            end
            Wait(0)
        end
        if hintShown then lib.hideTextUI() end
    end)
end)

---------------------------------------------------------------------------
-- Einsteigen: geparkte NPC-Autos (ggf. abgeschlossen) und Carjacking
---------------------------------------------------------------------------

---Schlüssel steckt: sofort fahrbereit, Server übernimmt das Fahrzeug, sobald man am Steuer sitzt
local function takeOverWhenSeated(vehicle, netId)
    keyInIgnition[vehicle] = GetGameTimer() + 10000
    CreateThread(function()
        local timeout = GetGameTimer() + 8000
        while GetGameTimer() < timeout and not (cache.vehicle == vehicle and cache.seat == -1) do Wait(50) end
        if cache.vehicle == vehicle and cache.seat == -1 then
            TriggerServerEvent('ds_vehiclekeys:server:carjacked', netId)
        else
            keyInIgnition[vehicle] = nil
        end
    end)
end

CreateThread(function()
    local lastTried = 0
    while true do
        local sleep = 250
        local vehicle = GetVehiclePedIsTryingToEnter(cache.ped)
        if vehicle ~= 0 and vehicle ~= lastTried then
            lastTried = vehicle
            sleep = 0
            local driver = GetPedInVehicleSeat(vehicle, -1)
            local netId = netIdOf(vehicle)

            if driver ~= 0 and not IsPedAPlayer(driver) then
                -- Carjacking: NPC-Fahrer nur mit Schusswaffe herausziehen
                if Config.CarjackRequiresWeapon and not IsPedArmed(cache.ped, 4) then
                    ClearPedTasks(cache.ped)
                    notify('Ohne Waffe bekommst du den Fahrer nicht aus dem Auto.', 'error')
                elseif netId then
                    takeOverWhenSeated(vehicle, netId)
                end
            elseif driver == 0 and netId and not Entity(vehicle).state.vehicleid and GetIsVehicleEngineRunning(vehicle) then
                -- Laufendes, verlassenes NPC-Auto (z. B. Fahrer geflüchtet): Schlüssel steckt noch
                takeOverWhenSeated(vehicle, netId)
            elseif driver == 0 and netId and not Entity(vehicle).state.ds_init and not Entity(vehicle).state.vehicleid then
                -- Geparktes Fahrzeug: Server entscheidet einmalig, ob es abgeschlossen ist
                local lockState = lib.callback.await('ds_vehiclekeys:server:initVehicle', false, netId)
                if lockState == 2 then
                    ClearPedTasks(cache.ped)
                    notify('Das Fahrzeug ist abgeschlossen.', 'error')
                end
            end
        elseif vehicle == 0 then
            lastTried = 0
        end
        Wait(sleep)
    end
end)

---------------------------------------------------------------------------
-- Aufbrechen mit Dietrich
---------------------------------------------------------------------------

local function lockpickItemInInventory()
    for name in pairs(Config.Lockpick.items) do
        if exports.ox_inventory:Search('count', name) > 0 then return name end
    end
end

local function lockpick(vehicle, itemName)
    if busy or not vehicle or GetVehicleDoorLockStatus(vehicle) ~= 2 then return end
    itemName = itemName or lockpickItemInInventory()
    if not itemName then return notify('Du hast keinen Dietrich.', 'error') end

    local netId = netIdOf(vehicle)
    if not netId or not lib.callback.await('ds_vehiclekeys:server:canLockpick', false, itemName) then
        return notify('Gerade nicht möglich.', 'error')
    end

    busy = true
    TaskTurnPedToFaceEntity(cache.ped, vehicle, 800)
    Wait(800)
    lib.requestAnimDict('veh@break_in@0h@p_m_one@')
    TaskPlayAnim(cache.ped, 'veh@break_in@0h@p_m_one@', 'low_force_entry_ds', 3.0, 3.0, -1, 17, 0, false, false, false)

    local success = lib.skillCheck(Config.Lockpick.items[itemName].difficulty, { 'w', 'a', 's', 'd' })
    StopAnimTask(cache.ped, 'veh@break_in@0h@p_m_one@', 'low_force_entry_ds', 1.0)
    RemoveAnimDict('veh@break_in@0h@p_m_one@')
    busy = false

    TriggerServerEvent('ds_vehiclekeys:server:lockpickResult', netId, itemName, success)

    if not success or math.random() < Config.Lockpick.alarmChance then
        NetworkRequestControlOfEntity(vehicle)
        SetVehicleAlarm(vehicle, true)
        SetVehicleAlarmTimeLeft(vehicle, 30000)
        StartVehicleAlarm(vehicle)
    end
    notify(success and 'Fahrzeug aufgebrochen.' or 'Aufbrechen fehlgeschlagen.', success and 'success' or 'error')
end

exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_vehiclekeys_lockpick',
        icon = 'fa-solid fa-unlock',
        label = 'Aufbrechen',
        distance = 2.0,
        bones = { 'door_dside_f', 'door_pside_f' },
        canInteract = function(entity)
            return GetVehicleDoorLockStatus(entity) == 2 and needsKey(entity) and lockpickItemInInventory() ~= nil
        end,
        onSelect = function(data) lockpick(data.entity) end,
    },
})

-- Benutzen des Dietrichs aus dem Inventar (qbx_consumables löst dieses Event aus)
RegisterNetEvent('lockpicks:UseLockpick', function(isAdvanced)
    local vehicle = lib.getClosestVehicle(GetEntityCoords(cache.ped), 3.0, false)
    if vehicle then lockpick(vehicle, isAdvanced and 'advancedlockpick' or 'lockpick') end
end)

---------------------------------------------------------------------------
-- Kompatibilität: Admin-Menü / alte Events
---------------------------------------------------------------------------

AddEventHandler('qb-vehiclekeys:client:AddKeys', function(plate)
    TriggerServerEvent('ds_vehiclekeys:server:adminTempKey', plate)
end)
