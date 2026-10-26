---------------------------------------------------------------------
-- PROMPT LOGISTICS — Server API (exports for other resources)
--
-- All exports respect Config.api toggles.
-- Config.api.enableAll = true overrides individual toggles.
--
-- Usage from another server resource:
--   exports.prompt_logistics_corp:isPlayerWorking(serverId)
--   exports.prompt_logistics_corp:getActiveDeliveries()
--   exports.prompt_logistics_corp:getDoorStates()
--   exports.prompt_logistics_corp:getStationStates()
--   exports.prompt_logistics_corp:setDoorState(spotIdx, isOpen)
--   exports.prompt_logistics_corp:cancelPlayerJob(serverId, reason)
--   exports.prompt_logistics_corp:setStockCount(packageName, count)
---------------------------------------------------------------------
if not IsDuplicityVersion() then return end

local function isEnabled(section, name)
    local api = Config.api
    if not api then return false end
    if api.enableAll then return true end
    return api[section] and api[section][name]
end

---------------------------------------------------------------------
-- isPlayerWorking(src) → false | { job, startedAt }
---------------------------------------------------------------------
exports('isPlayerWorking', function(src)
    if not isEnabled('exports', 'isPlayerWorking') then return false end
    src = tonumber(src)
    if not src then return false end

    -- Check delivery
    if activeDeliveries and activeDeliveries[src] then
        local d = activeDeliveries[src]
        return {
            job       = 'delivery',
            startedAt = d.startedAt,
            product   = d.productType,
            state     = d.state,
        }
    end

    -- Check forklift
    if activeForkliftJobs and activeForkliftJobs[src] then
        return {
            job       = 'forklift',
            startedAt = activeForkliftJobs[src].startedAt,
        }
    end

    -- Check packing
    if activePackers and activePackers[src] then
        return {
            job     = 'packing',
            station = activePackers[src].station,
        }
    end

    return false
end)

---------------------------------------------------------------------
-- getActiveDeliveries() → { [src] = { product, destination, phase, spotIndex } }
---------------------------------------------------------------------
exports('getActiveDeliveries', function()
    if not isEnabled('exports', 'getActiveDeliveries') then return {} end
    local result = {}
    if not activeDeliveries then return result end
    for src, d in pairs(activeDeliveries) do
        result[src] = {
            product     = d.productType,
            destination = d.destination and d.destination.label or nil,
            phase       = d.state,
            spotIndex   = d.truckSpotIndex,
            startedAt   = d.startedAt,
        }
    end
    return result
end)

---------------------------------------------------------------------
-- getDoorStates() → { [spotIdx] = bool }
---------------------------------------------------------------------
exports('getDoorStates', function()
    if not isEnabled('exports', 'getDoorStates') then return {} end
    return GlobalState['logistics_garage_doors'] or {}
end)

---------------------------------------------------------------------
-- getStationStates() → { [stationName] = { inUse, owner } }
---------------------------------------------------------------------
exports('getStationStates', function()
    if not isEnabled('exports', 'getStationStates') then return {} end
    return GlobalState.stations or {}
end)

---------------------------------------------------------------------
-- setDoorState(spotIdx, isOpen) → bool success
---------------------------------------------------------------------
exports('setDoorState', function(spotIdx, isOpen)
    if not isEnabled('exports', 'setDoorState') then return false end
    if not SetDoorState then return false end
    spotIdx = tonumber(spotIdx)
    if not spotIdx then return false end
    SetDoorState(spotIdx, isOpen and true or false)
    TriggerLogisticsEvent('doorStateChanged', spotIdx, isOpen and true or false, 'api')
    return true
end)

---------------------------------------------------------------------
-- cancelPlayerJob(src, reason) → bool success
---------------------------------------------------------------------
exports('cancelPlayerJob', function(src, reason)
    if not isEnabled('exports', 'cancelPlayerJob') then return false end
    src = tonumber(src)
    if not src then return false end
    reason = reason or 'api_cancel'

    -- Cancel delivery
    if activeDeliveries and activeDeliveries[src] then
        if EndDeliveryJob then
            EndDeliveryJob(src, reason)
        end
        return true
    end

    -- Cancel forklift
    if activeForkliftJobs and activeForkliftJobs[src] then
        local data = activeForkliftJobs[src]
        if data.netId then
            local entity = NetworkGetEntityFromNetworkId(data.netId)
            if entity and DoesEntityExist(entity) then
                DeleteEntity(entity)
            end
        end
        if data.spotIndex then
            -- reservedSpots is local in server.lua, but the forkliftJobEnded
            -- event on client will handle the rest of cleanup
        end
        TriggerLogisticsEvent('forkliftShiftEnd', src, reason)
        activeForkliftJobs[src] = nil
        activeForkliftRS[src] = nil
        TriggerClientEvent('prompt_logistics:forkliftJobEnded', src, reason)
        return true
    end

    -- Cancel packing — notify client to break packing loop
    if activePackers and activePackers[src] then
        local station = activePackers[src].station
        activePackers[src] = nil
        if station then
            GlobalState.stations[station] = nil
            TriggerClientEvent("prompt_logistics:updateStationState", -1, station, false, src)
        end
        TriggerLogisticsEvent('playerStoppedPacking', src, station, reason)
        return true
    end

    return false
end)

---------------------------------------------------------------------
-- setStockCount(packageName, count) → bool success
---------------------------------------------------------------------
exports('setStockCount', function(packageName, count)
    if not isEnabled('exports', 'setStockCount') then return false end
    count = tonumber(count)
    if not count or count < 0 then return false end

    local key = stockKeys and stockKeys[packageName]
    if not key then return false end

    GlobalState[key] = math.floor(count)
    if RecalcPalletState then RecalcPalletState() end
    TriggerLogisticsEvent('stockChanged', packageName, GlobalState[key])
    return true
end)
