--[[
    ps-housing Server Adapter (framework-agnostic)
    
    Uses ps-housing's external furniture API to properly add items.
    This ensures both the memory cache AND database are updated.
    Uses FrameworkAdapter.GetIdentifier() for player identity resolution.
    
    Framework support:
    - QBCore / QBX : properties.owner_citizenid
    - ESX          : properties.owner_citizenid  (ps-housing uses this column name on all frameworks)
]]

PSHousingAdapter = {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool PS-Housing]', ...)
    end
end

-- ----------------------------------------------------------------
-- Ownership queries
-- ----------------------------------------------------------------
function PSHousingAdapter.PlayerOwnsHouse(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then
        Debug('Could not get identifier for source:', source)
        return false
    end

    local result = MySQL.query.await(
        'SELECT COUNT(*) as count FROM properties WHERE owner_citizenid = ?',
        { identifier }
    )

    local owns = result and result[1] and result[1].count > 0
    Debug('PlayerOwnsHouse:', identifier, '=', owns)
    return owns
end

function PSHousingAdapter.GetPlayerHouses(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return {} end

    local properties = {}
    local result = MySQL.query.await(
        'SELECT property_id, street, apartment, region FROM properties WHERE owner_citizenid = ?',
        { identifier }
    )

    if result then
        for _, row in ipairs(result) do
            properties[#properties + 1] = {
                id      = row.property_id,
                name    = row.apartment or row.street or loc('housing_property_n', row.property_id),
                address = row.street or row.region or loc('housing_property_n', row.property_id),
            }
        end
    end

    Debug('Found', #properties, 'properties for player')
    return properties
end

-- ----------------------------------------------------------------
-- Furniture via ps-housing exports (framework-agnostic)
-- ----------------------------------------------------------------
function PSHousingAdapter.AddFurniture(source, propertyId, furniture)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return false, loc('housing_no_identifier') end

    -- Verify ownership
    local result = MySQL.query.await(
        'SELECT owner_citizenid FROM properties WHERE property_id = ?',
        { propertyId }
    )
    if not result or not result[1] then return false, loc('housing_property_not_found') end
    if result[1].owner_citizenid ~= identifier then return false, loc('housing_not_your_property') end

    local success, err = exports['ps-housing']:AddExternalFurniture(propertyId, {
        object = furniture.model,
        label  = furniture.name or furniture.model,
        price  = furniture.price or 0,
    })

    if success then
        Debug('Added furniture to property:', propertyId, '-', furniture.model)
    else
        Debug('Failed to add furniture:', err)
    end

    return success, err
end

function PSHousingAdapter.AddMultipleFurniture(source, propertyId, items)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return false, 0, loc('housing_no_identifier') end

    -- Verify ownership
    local result = MySQL.query.await(
        'SELECT owner_citizenid FROM properties WHERE property_id = ?',
        { propertyId }
    )
    if not result or not result[1] then return false, 0, loc('housing_property_not_found') end
    if result[1].owner_citizenid ~= identifier then return false, 0, loc('housing_not_your_property') end

    -- Format items for ps-housing
    local formattedItems = {}
    for _, furniture in ipairs(items) do
        formattedItems[#formattedItems + 1] = {
            object = furniture.model,
            label  = furniture.name or furniture.model,
            price  = furniture.price or 0,
        }
    end

    local success, addedCount, err = exports['ps-housing']:AddExternalFurnitures(propertyId, formattedItems)

    if success then
        Debug('Added', addedCount, 'furniture items to property:', propertyId)
    else
        Debug('Failed to add furniture:', err)
    end

    -- ps-housing adds the whole list in one call: all items or none.
    addedCount = tonumber(addedCount) or 0
    local delivered = {}
    if success and addedCount == #items then
        for i = 1, #items do delivered[i] = i end
    end
    return success, addedCount, err, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — decodes properties.furnitures JSON
-- and counts entries whose `object` matches the model.
-- ----------------------------------------------------------------
function PSHousingAdapter.VerifyFurniturePlaced(source, propertyId, model)
    if not propertyId or not model then
        return 0, 'missing propertyId or model'
    end
    local ok, result = pcall(MySQL.scalar.await,
        'SELECT furnitures FROM properties WHERE property_id = ?',
        { propertyId }
    )
    if not ok then
        return 0, 'sql error: ' .. tostring(result)
    end
    if not result then
        return 0, 'property has no furnitures column'
    end
    local decodeOk, items = pcall(json.decode, result)
    if not decodeOk or type(items) ~= 'table' then
        return 0, 'json decode failed'
    end
    local count = 0
    for _, item in ipairs(items) do
        if type(item) == 'table' and item.object == model then
            count = count + 1
        end
    end
    return count, nil
end

Debug('ps-housing adapter loaded (using external API)')
