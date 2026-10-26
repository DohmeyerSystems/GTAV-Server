--[[
    nolag_properties Server Adapter

    Uses official exports only:
      GetAllProperties(owner, ownerType, includeRented)
      AddStoredFurniture(propertyId, model, 'inside')

    Status (2026-04-29): UNBLOCKED. nolag v2.4.10 ships with
    `custom/furniture/*.lua` in shared_scripts (was client_scripts),
    so our catalog injection now reaches the server-side validator.
    Bulk + single adds persist to properties_furniture as expected.

    Known nolag quirk: certain models are rejected by nolag's own
    indoor-placement validation regardless of catalog presence
    (e.g. `prop_coffee_cup_trailer` — likely flagged as a
    vehicle/trailer prop). AddStoredFurniture returns false for
    these. The adapter reports the rejection honestly so callers
    can decide whether to refund.
]]

NolagPropertiesAdapter = NolagPropertiesAdapter or {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool NoLag]', ...)
    end
end

-- Helper: get all properties for a player using the official export
-- Returns: table of {id, label, price, type, doorLocked, coords, hasKey}
local function getPlayerProperties(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return {}, nil end
    
    local success, result = pcall(function()
        return exports.nolag_properties:GetAllProperties(identifier, 'user', false)
    end)
    
    if not success then
        Debug('GetAllProperties export failed:', tostring(result))
        return {}, identifier
    end
    
    return result or {}, identifier
end

-- Check if player owns any property
function NolagPropertiesAdapter.PlayerOwnsHouse(source)
    local properties = getPlayerProperties(source)
    return #properties > 0
end

-- Get list of properties owned by player
function NolagPropertiesAdapter.GetPlayerHouses(source)
    local properties = getPlayerProperties(source)
    local houses = {}
    
    for _, prop in ipairs(properties) do
        table.insert(houses, {
            id = prop.id,
            name = prop.label or loc('housing_property_n', prop.id),
            address = prop.label or ''
        })
    end
    
    Debug('Found', #houses, 'properties for player')
    return houses
end

-- The player's property with this id, as nolag lists it (or nil). Ids are
-- compared as text: callers may pass '5' for nolag's 5, and nolag's own
-- export needs its id back unchanged.
local function ownedPropertyId(source, houseId)
    for _, prop in ipairs(getPlayerProperties(source)) do
        if tostring(prop.id) == tostring(houseId) then return prop.id end
    end
    return nil
end

-- Add single furniture item to property stash
function NolagPropertiesAdapter.AddFurniture(source, houseId, furniture)
    houseId = ownedPropertyId(source, houseId)
    if houseId == nil then
        return false, loc('housing_not_your_property')
    end

    local ok, result = pcall(function()
        return exports.nolag_properties:AddStoredFurniture(houseId, furniture.model, 'inside')
    end)

    if ok and result == true then
        Debug('Added furniture:', furniture.model, 'to property:', houseId)
        return true, nil
    end

    Debug('AddStoredFurniture rejected', furniture.model, '- result=', tostring(result))
    -- Don't speculate about *why* nolag rejected — only nolag's escrowed
    -- code knows. Just report the export's own response. Don't bake the
    -- model name into the string so the audit can group failures.
    return false, ('AddStoredFurniture returned %s'):format(tostring(result))
end

-- Add multiple furniture items to property stash
function NolagPropertiesAdapter.AddMultipleFurniture(source, houseId, items)
    houseId = ownedPropertyId(source, houseId)
    if houseId == nil then
        return false, 0, loc('housing_not_your_property')
    end

    local addedCount, delivered = 0, {}
    for i, furniture in ipairs(items) do
        local ok, result = pcall(function()
            return exports.nolag_properties:AddStoredFurniture(houseId, furniture.model, 'inside')
        end)
        if ok and result == true then
            addedCount = addedCount + 1
            delivered[#delivered + 1] = i
            Debug('Added', i, '/', #items, ':', furniture.model)
        else
            Debug('Rejected', i, '/', #items, ':', furniture.model, '- result=', tostring(result))
        end
    end

    Debug('Added', addedCount, '/', #items, 'items to propertyId=', houseId)
    local err
    if addedCount == 0 then
        err = loc('housing_nolag_rejected_all')
    elseif addedCount < #items then
        err = loc('housing_nolag_rejected_some', #items - addedCount, #items)
    end
    return addedCount > 0, addedCount, err, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — counts rows in nolag's
-- properties_furniture table for the given property + model.
-- ----------------------------------------------------------------
function NolagPropertiesAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not houseId or not model then
        return 0, 'missing houseId or model'
    end
    local ok, result = pcall(MySQL.query.await,
        'SELECT COUNT(*) AS c FROM properties_furniture WHERE propertyId = ? AND model = ?',
        { houseId, model }
    )
    if not ok then
        return 0, 'sql error: ' .. tostring(result)
    end
    if not result or not result[1] then
        return 0, 'no rows'
    end
    return tonumber(result[1].c) or 0, nil
end

Debug('nolag_properties adapter loaded (v2.4.10+ — catalog injection works server-side)')
