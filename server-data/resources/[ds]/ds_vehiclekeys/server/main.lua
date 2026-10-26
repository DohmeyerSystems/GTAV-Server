-- Schlüssel:
--   * Item 'fahrzeugschluessel' mit metadata.plate (dauerhaft, kann weitergegeben/gestohlen werden)
--   * temporäre Schlüssel (Admin-/Dienstfahrzeuge) im Player-State 'ds_tempKeys' (weg nach Relog)
-- Ein kurzgeschlossenes oder per Carjacking übernommenes Fahrzeug hat Entity-State 'hotwired'
-- und 'ds_gestohlen' = { zeit, art } (ds_streife: Kennzeichen-Scanner meldet es nach einer Weile als gestohlen).

local lastLockpick = {} -- source -> os.time()

local function gestohlen(vehicle, art)
    local st = Entity(vehicle).state
    if not st.ds_gestohlen then st:set('ds_gestohlen', { zeit = os.time(), art = art }, true) end
end

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

---@param plate string?
---@return string
local function normPlate(plate)
    return qbx.string.trim(tostring(plate or '')):upper()
end

local function vehiclePlate(vehicle)
    return normPlate(GetVehicleNumberPlateText(vehicle))
end

---@param src number
---@param plate string
---@return boolean
local function hasKey(src, plate)
    plate = normPlate(plate)
    local temp = Player(src).state.ds_tempKeys
    if temp and temp[plate] then return true end

    local slots = exports.ox_inventory:Search(src, 'slots', Config.KeyItem) or {}
    for _, slot in pairs(slots) do
        if slot.metadata and normPlate(slot.metadata.plate) == plate then return true end
    end
    return false
end

---Physischen Schlüssel ins Inventar geben
---@param src number
---@param plate string
---@param vehicleLabel? string z. B. "Karin Sultan"
---@return boolean
local function giveKeyItem(src, plate, vehicleLabel)
    plate = normPlate(plate)
    local ok = exports.ox_inventory:AddItem(src, Config.KeyItem, 1, {
        plate = plate,
        label = ('Schlüssel %s'):format(plate),
        description = vehicleLabel and ('%s  \nKennzeichen: %s'):format(vehicleLabel, plate) or ('Kennzeichen: %s'):format(plate),
    })
    return ok == true
end

---Temporärer Schlüssel (kein Item)
local function giveTempKey(src, plate)
    plate = normPlate(plate)
    local state = Player(src).state
    local keys = state.ds_tempKeys or {}
    keys[plate] = true
    state:set('ds_tempKeys', keys, true)
end

---Alle physischen Schlüssel eines Kennzeichens bei einem Spieler entfernen (z. B. nach Kennzeichenwechsel)
local function removeKeyItems(src, plate)
    plate = normPlate(plate)
    local slots = exports.ox_inventory:Search(src, 'slots', Config.KeyItem) or {}
    for _, slot in pairs(slots) do
        if slot.metadata and normPlate(slot.metadata.plate) == plate then
            exports.ox_inventory:RemoveItem(src, Config.KeyItem, slot.count, nil, slot.slot)
        end
    end
end

exports('HasKey', hasKey)
exports('GiveKeyItem', giveKeyItem)
exports('GiveTempKey', giveTempKey)
exports('RemoveKeyItems', removeKeyItems)
exports('NormalizePlate', normPlate)

-- Kompatibilität zu qbx_vehiclekeys (qbx_core /car, Admin-Menü): temporärer Schlüssel
exports('GiveKeys', function(src, vehicle)
    if not vehicle or not DoesEntityExist(vehicle) then return false end
    giveTempKey(src, vehiclePlate(vehicle))
    return true
end)

exports('SetLockState', function(vehicle, state)
    if not vehicle or not DoesEntityExist(vehicle) then return end
    SetVehicleDoorsLocked(vehicle, (state == 'lock' or state == 2 or state == true) and 2 or 1)
end)

---------------------------------------------------------------------------
-- Auf-/Abschließen
---------------------------------------------------------------------------

local function getVehicleNear(src, netId, maxDistance)
    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(vehicle)) > maxDistance then return nil end
    return vehicle
end

lib.callback.register('ds_vehiclekeys:server:toggleLock', function(src, netId)
    local vehicle = getVehicleNear(src, netId, Config.LockDistance + 3.0)
    if not vehicle or not hasKey(src, vehiclePlate(vehicle)) then return nil end

    local newState = GetVehicleDoorLockStatus(vehicle) == 2 and 1 or 2
    SetVehicleDoorsLocked(vehicle, newState)
    return newState
end)

---------------------------------------------------------------------------
-- NPC-Fahrzeuge (geparkt): beim ersten Zugriff ggf. abschließen
---------------------------------------------------------------------------

lib.callback.register('ds_vehiclekeys:server:initVehicle', function(src, netId)
    local vehicle = getVehicleNear(src, netId, 15.0)
    if not vehicle then return nil end
    local state = Entity(vehicle).state
    if state.ds_init or state.vehicleid then return GetVehicleDoorLockStatus(vehicle) end
    state:set('ds_init', true, true)

    if GetPedInVehicleSeat(vehicle, -1) == 0 and math.random() < Config.NpcLockedChance then
        SetVehicleDoorsLocked(vehicle, 2)
    end
    return GetVehicleDoorLockStatus(vehicle)
end)

---------------------------------------------------------------------------
-- Aufbrechen
---------------------------------------------------------------------------

lib.callback.register('ds_vehiclekeys:server:canLockpick', function(src, itemName)
    if not Config.Lockpick.items[itemName] then return false end
    local now = os.time()
    if lastLockpick[src] and now - lastLockpick[src] < Config.Lockpick.cooldown then return false end
    return exports.ox_inventory:Search(src, 'count', itemName) > 0
end)

RegisterNetEvent('ds_vehiclekeys:server:lockpickResult', function(netId, itemName, success)
    local src = source
    local itemConfig = Config.Lockpick.items[itemName]
    if not itemConfig then return end

    local now = os.time()
    if lastLockpick[src] and now - lastLockpick[src] < Config.Lockpick.cooldown then return end
    lastLockpick[src] = now

    local vehicle = getVehicleNear(src, netId, 4.0)
    if not vehicle or exports.ox_inventory:Search(src, 'count', itemName) < 1 then return end

    if success then
        SetVehicleDoorsLocked(vehicle, 1)
        Entity(vehicle).state:set('ds_init', true, true)
    end

    local broke = math.random() < itemConfig.breakChance
    if broke then
        exports.ox_inventory:RemoveItem(src, itemName, 1)
        lib.notify(src, { title = 'Fahrzeug', description = 'Dein Dietrich ist abgebrochen.', type = 'error' })
    end

    log('fahrzeug', ('Aufbruchversuch %s (%s)'):format(success and 'erfolgreich' or 'fehlgeschlagen', vehiclePlate(vehicle)), {
        source = src, fields = { { name = 'Werkzeug', value = itemName .. (broke and ' (abgebrochen)' or ''), inline = true } },
    })
end)

---------------------------------------------------------------------------
-- Kurzschließen / Carjacking
---------------------------------------------------------------------------

local function isDriver(src, vehicle)
    return GetPedInVehicleSeat(vehicle, -1) == GetPlayerPed(src)
end

RegisterNetEvent('ds_vehiclekeys:server:hotwired', function(netId)
    local src = source
    local vehicle = getVehicleNear(src, netId, 5.0)
    if not vehicle or not isDriver(src, vehicle) then return end
    Entity(vehicle).state:set('hotwired', true, true)
    gestohlen(vehicle, 'kurzgeschlossen')
    log('fahrzeug', ('Fahrzeug kurzgeschlossen (%s)'):format(vehiclePlate(vehicle)), { source = src })
end)

RegisterNetEvent('ds_vehiclekeys:server:carjacked', function(netId)
    local src = source
    local vehicle = getVehicleNear(src, netId, 5.0)
    if not vehicle or not isDriver(src, vehicle) or Entity(vehicle).state.vehicleid then return end
    -- Nur wenn der Motor läuft (Schlüssel steckt) – geparkte Autos müssen weiterhin kurzgeschlossen werden
    if not GetIsVehicleEngineRunning(vehicle) then return end
    -- Schlüssel steckt bei NPC-Fahrzeugen noch – Motor läuft weiter
    Entity(vehicle).state:set('hotwired', true, true)
    gestohlen(vehicle, 'carjacking')
    log('fahrzeug', ('Carjacking (%s)'):format(vehiclePlate(vehicle)), { source = src })
end)

---------------------------------------------------------------------------
-- Team / Admin
---------------------------------------------------------------------------

-- Admin-Menü (qbx_adminmenu) löst clientseitig 'qb-vehiclekeys:client:AddKeys' aus
RegisterNetEvent('ds_vehiclekeys:server:adminTempKey', function(plate)
    local src = source
    if not IsPlayerAceAllowed(src, 'ds.vehiclekeys.admin') or type(plate) ~= 'string' then return end
    giveTempKey(src, plate)
end)

lib.addCommand('givekey', {
    help = 'Fahrzeugschlüssel als Item geben (Team)',
    params = {
        { name = 'id', type = 'playerId', help = 'Spieler-ID' },
        { name = 'kennzeichen', type = 'longString', help = 'Kennzeichen (leer = Fahrzeug, in dem der Spieler sitzt)', optional = true },
    },
    restricted = 'group.admin',
}, function(src, args)
    local plate = args.kennzeichen
    if not plate then
        local vehicle = GetVehiclePedIsIn(GetPlayerPed(args.id), false)
        if vehicle == 0 then return end
        plate = GetVehicleNumberPlateText(vehicle)
    end
    if giveKeyItem(args.id, plate) then
        log('team', ('/givekey %s'):format(normPlate(plate)), { source = src, target = args.id })
    end
end)

AddEventHandler('playerDropped', function()
    lastLockpick[source] = nil
end)
