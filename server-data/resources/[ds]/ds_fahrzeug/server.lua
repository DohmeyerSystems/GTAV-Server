-- Türen, Fenster, Blinker, Innenlicht: Der Server prüft, ob der Spieler das darf,
-- und lässt es vom Netzwerk-Besitzer des Fahrzeugs ausführen (nur dann wird es für alle synchronisiert).

local DOOR_HOOD, DOOR_TRUNK = 4, 5
local SEAT_DOOR = { [-1] = 0, [0] = 1, [1] = 2, [2] = 3 } -- Sitz -> eigene Tür/eigenes Fenster

local function seatOf(src, vehicle)
    local ped = GetPlayerPed(src)
    for seat = -1, 6 do
        if GetPedInVehicleSeat(vehicle, seat) == ped then return seat end
    end
end

local function vehicleFor(src, netId)
    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    return vehicle
end

local function allowed(src, vehicle, action, index)
    local seat = seatOf(src, vehicle)
    if action == 'door' then
        if index < 0 or index > 5 then return false end
        if seat == -1 then return true end
        if seat then return index == SEAT_DOOR[seat] or index == DOOR_TRUNK end -- Mitfahrer: eigene Tür + Kofferraum
        -- von außen: nah dran und aufgeschlossen
        local dist = #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(vehicle))
        return dist <= 8.0 and GetVehicleDoorLockStatus(vehicle) ~= 2
    elseif action == 'window' then
        if index < -1 or index > 3 or not seat then return false end -- -1 = alle
        return seat == -1 or index == SEAT_DOOR[seat]
    elseif action == 'indicator' or action == 'interior' or action == 'licht' then
        return seat == -1
    end
    return false
end

RegisterNetEvent('ds_fahrzeug:server:action', function(netId, action, index)
    local src = source
    local vehicle = vehicleFor(src, netId)
    index = tonumber(index)
    if not vehicle or type(action) ~= 'string' or not index or not allowed(src, vehicle, action, index) then return end
    local state = Entity(vehicle).state

    if action == 'indicator' then
        -- 0 aus, 1 links, 2 rechts, 3 Warnblinker; gleiche Taste nochmal = aus
        state:set('ds_blinker', state.ds_blinker == index and 0 or index, true)
        return
    elseif action == 'interior' then
        state:set('ds_innenlicht', not state.ds_innenlicht, true)
        return
    elseif action == 'licht' then
        -- leere Batterie (ds_mechaniker): kein Licht mehr
        local teile = state.ds_teile
        if index > 0 and teile and (tonumber(teile.batterie) or 100) <= 0 then return end
        state:set('ds_licht', index % 3, true)
        return
    end

    local value
    if action == 'window' then
        local windows = state.ds_fenster or {}
        local down = not (index == -1 and windows.alle or windows[tostring(index)])
        if index == -1 then
            windows = { alle = down }
            for i = 0, 3 do windows[tostring(i)] = down end
        else
            windows[tostring(index)] = down
        end
        state:set('ds_fenster', windows, true)
        value = down
    end

    local owner = NetworkGetEntityOwner(vehicle)
    TriggerClientEvent('ds_fahrzeug:client:apply', owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle), action, index, value)
end)
