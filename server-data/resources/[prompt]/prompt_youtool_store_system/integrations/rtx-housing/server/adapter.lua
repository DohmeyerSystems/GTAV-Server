--[[
    rtx_housing Server Adapter (framework-agnostic)
    
    Uses rtx_housing exports exclusively -- no SQL, no framework detection.
    
    Exports used:
    - GetPlayerOwnedProperties(source)              -> table of properties
    - AddPropertyFurniture(propertyId, side, model)  -> adds furniture to property
    
    GetPlayerOwnedProperties accepts a server ID or identifier directly,
    making this adapter fully framework-agnostic.
    
    Furniture is stored per-property (not per-player). The player selects
    which property to furnish at checkout. Items go to the "inside" side
    by default.
]]

RTXHousingAdapter = RTXHousingAdapter or {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool RTX-Housing]', ...)
    end
end

-- ----------------------------------------------------------------
-- Home ownership — rtx_housing v28.0+ server export GetPlayerOwnedProperties.
-- It returns a DICTIONARY keyed by houseid (string), not an array.
-- e.g. { ['702701064'] = {propertyname="...", ...}, ['300503297'] = {...} }
-- ----------------------------------------------------------------
-- Server export only (rtx v28.0+). Older versions answered through the client,
-- which a cheater could fake to claim another player's property.
local function getPlayerProperties(source)
    local ok, result = pcall(exports.rtx_housing.GetPlayerOwnedProperties, exports.rtx_housing, source)
    if ok and type(result) == 'table' then
        return result
    end
    Debug('GetPlayerOwnedProperties failed:', tostring(result))
    return {}
end

local function countProperties(props)
    local n = 0
    for _ in pairs(props) do n = n + 1 end
    return n
end

function RTXHousingAdapter.PlayerOwnsHouse(source)
    local properties = getPlayerProperties(source)
    return countProperties(properties) > 0
end

function RTXHousingAdapter.GetPlayerHouses(source)
    local properties = getPlayerProperties(source)
    local houses = {}
    for propId, prop in pairs(properties) do
        local hid = prop.houseid or tostring(propId)
        houses[#houses + 1] = {
            id      = hid,
            name    = prop.propertyname or loc('housing_property_n', tostring(hid)),
            address = prop.adress or '',
        }
    end
    Debug('Found', #houses, 'properties for player')
    return houses
end

-- ----------------------------------------------------------------
-- Furniture via rtx_housing export (framework-agnostic, no race condition)
-- ----------------------------------------------------------------
local function addFurnitureToProperty(propertyId, modelName)
    -- GetPlayerOwnedProperties hands out string houseids; rtx's docs type propertyId as a number.
    local ok, result = pcall(exports.rtx_housing.AddPropertyFurniture, exports.rtx_housing, tonumber(propertyId) or propertyId, 'inside', modelName)
    if not ok or result == false then
        Debug('AddPropertyFurniture failed:', modelName, '-', tostring(result))
        return false
    end
    return true
end

-- rtx v30 loads a property's furniture lazily (on first entry). Adding to a
-- property that isn't loaded yet writes into an empty list that is never saved
-- and is replaced from the DB when someone enters — the item is lost. v28 has
-- no such flag (nil), so only an explicit false blocks the delivery.
local LAZY_LOAD_ERR = loc('housing_rtx_not_loaded')
local function furnitureNotLoaded(propertyId)
    local ok, data = pcall(exports.rtx_housing.GetPropertyData, exports.rtx_housing, tonumber(propertyId) or propertyId)
    return ok and type(data) == 'table' and data.furnitureloaded == false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function RTXHousingAdapter.AddFurniture(source, houseId, furniture)
    local properties = getPlayerProperties(source)
    if countProperties(properties) == 0 then return false, loc('housing_no_property') end

    -- Ownership check: houseId must be a key or match a houseid value
    local ownsProperty = false
    for propId, prop in pairs(properties) do
        if tostring(propId) == tostring(houseId) or tostring(prop.houseid) == tostring(houseId) then
            ownsProperty = true
            break
        end
    end
    if not ownsProperty then return false, loc('housing_not_your_property') end
    if furnitureNotLoaded(houseId) then return false, LAZY_LOAD_ERR end

    if addFurnitureToProperty(houseId, furniture.model) then
        Debug('Added furniture:', furniture.model, 'to property:', houseId)
        return true, nil
    end
    return false, loc('housing_add_failed')
end

function RTXHousingAdapter.AddMultipleFurniture(source, houseId, items)
    local properties = getPlayerProperties(source)
    if countProperties(properties) == 0 then return false, 0, loc('housing_no_property') end

    local ownsProperty = false
    for propId, prop in pairs(properties) do
        if tostring(propId) == tostring(houseId) or tostring(prop.houseid) == tostring(houseId) then
            ownsProperty = true
            break
        end
    end
    if not ownsProperty then return false, 0, loc('housing_not_your_property') end
    if furnitureNotLoaded(houseId) then return false, 0, LAZY_LOAD_ERR end

    local delivered = {}
    for i, furniture in ipairs(items) do
        Debug('Adding item', i, '/', #items, ':', furniture.model)
        if addFurnitureToProperty(houseId, furniture.model) then
            delivered[#delivered + 1] = i
        else
            Debug('Failed to add:', furniture.model)
        end
    end

    Debug('Added', #delivered, '/', #items, 'items to property:', houseId)
    return #delivered > 0, #delivered, nil, delivered
end

-- ----------------------------------------------------------------
-- Verification — schema confirmed via direct DB inspection on a live
-- rtx_housing server (2026-04-27). Shape:
--   houses.furniture (MEDIUMTEXT JSON) = {
--     <side>  = {                              -- e.g. "inside", "outside"
--       currentpreset = "default",
--       presetOrder   = [ "default", ... ],
--       presets = {
--         <presetName> = {                     -- e.g. "default"
--           items = {
--             <entryId> = {                    -- string-keyed id (e.g. "809")
--               label  = "<model>",            -- prop name
--               object = "<model>",            -- prop name (mirrors label)
--               pin    = "...",
--               ...
--             }, ...
--           }
--         }, ...
--       }
--     }, ...
--   }
-- ----------------------------------------------------------------
function RTXHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not houseId or not model then
        return 0, 'missing houseId or model'
    end
    local ok, raw = pcall(MySQL.scalar.await,
        'SELECT furniture FROM houses WHERE houseid = ?',
        { tostring(houseId) }
    )
    if not ok then
        return nil, 'sql error: ' .. tostring(raw)
    end
    if raw == nil then
        return nil, 'no houses row for houseid=' .. tostring(houseId)
    end
    if raw == '' then
        return 0, nil
    end
    local decodeOk, decoded = pcall(json.decode, raw)
    if not decodeOk then
        return nil, 'json decode failed: ' .. tostring(decoded)
    end
    if type(decoded) ~= 'table' then
        return 0, nil
    end

    local count = 0
    for _, sideData in pairs(decoded) do
        if type(sideData) == 'table' and type(sideData.presets) == 'table' then
            for _, preset in pairs(sideData.presets) do
                if type(preset) == 'table' and type(preset.items) == 'table' then
                    for _, entry in pairs(preset.items) do
                        if type(entry) == 'table' then
                            if entry.object == model or entry.label == model then
                                count = count + 1
                            end
                        end
                    end
                end
            end
        end
    end

    return count, nil
end

Debug('Adapter loaded (pure exports, no SQL)')
