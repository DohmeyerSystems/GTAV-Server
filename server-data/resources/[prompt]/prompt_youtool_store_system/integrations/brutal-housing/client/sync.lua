--[[
    brutal_housing Client Sync

    Ownership is checked on the server (brutal_housing table). The client only
    fires brutal's local addFurniture event for items the server sends.
]]

local function isBrutalReady()
    return GetResourceState('brutal_housing') == 'started'
end

lib.callback.register('youtool:brutal:hasKeyToHouse', function(_, propertyId)
    if not isBrutalReady() or not propertyId then return false end
    local ok, result = pcall(function() return exports['brutal_housing']:hasKeyToHouse(propertyId) end)
    if not ok then return false end
    return result == true
end)

-- brutal_housing:client:addFurniture is a CLIENT-LOCAL event (per docs:
-- TriggerEvent, not TriggerServerEvent). The server adapter forwards via
-- this net event so we can fire the local trigger from the player's client.
RegisterNetEvent('youtool:brutal:placeItem', function(propertyId, propName)
    if not isBrutalReady() or not propertyId or not propName then return end
    TriggerEvent('brutal_housing:client:addFurniture', propertyId, propName)
end)
