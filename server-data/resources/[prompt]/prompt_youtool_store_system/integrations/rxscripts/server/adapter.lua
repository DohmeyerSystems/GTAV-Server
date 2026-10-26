--[[
    rxscripts (RxHousing) Server Adapter — framework-agnostic, exports-only

    Uses RxHousing exports:
    - GetOwnedProperties(identifier) -> table of property tables
    - AddFurnitureToProperty(propertyId, category, furnitureId, status, deliveryTime, purchasePrice) -> id

    RxHousing requires the furniture item to exist in Config.Furniture
    before AddFurnitureToProperty will accept it. We register a single
    "YouTool Store" category at install time via a shared_script catalog
    file (see integration README). Items are keyed by disambiguated label
    derived from catalog.json — this adapter rebuilds the same model -> label
    map at runtime so it can resolve the correct furnitureId per call.

    Resource name in upstream is the folder name. Both 'RxHousing' (default)
    and 'rxscripts_housing' (if a user renamed) are accepted.
]]

RxScriptsHousingAdapter = RxScriptsHousingAdapter or {}

local CATEGORY         = 'YouTool Store'
local CATALOG_PATH     = 'data/catalog.json'

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool RxScripts]', ...)
    end
end

local function detectResourceName()
    if GetResourceState('RxHousing') == 'started' then return 'RxHousing' end
    if GetResourceState('rxscripts_housing') == 'started' then return 'rxscripts_housing' end
    return nil
end

-- ----------------------------------------------------------------
-- Build model -> label map from catalog.json using the SAME
-- disambiguation rule as integrations/rxscripts/rxhousing_install/youtool_catalog.lua
-- ----------------------------------------------------------------
local modelToLabel = {}
local catalogReady = false

CreateThread(function()
    Wait(500)
    local raw = LoadResourceFile(GetCurrentResourceName(), CATALOG_PATH)
    if not raw or raw == '' then
        print('[YouTool RxScripts] catalog.json not readable — adapter will not be able to resolve labels')
        return
    end

    local ok, catalog = pcall(json.decode, raw)
    if not ok or type(catalog) ~= 'table' or type(catalog.items) ~= 'table' then
        print('[YouTool RxScripts] catalog.json failed to decode')
        return
    end

    local seen = {}
    for _, item in ipairs(catalog.items) do
        if item.model and item.name then
            local base  = item.name
            seen[base]  = (seen[base] or 0) + 1
            local label = seen[base] == 1 and base or (base .. ' #' .. seen[base])
            modelToLabel[item.model] = label
        end
    end
    catalogReady = true
    Debug('label map built:', (function() local n = 0 for _ in pairs(modelToLabel) do n = n + 1 end return n end)(), 'models')
end)

-- ----------------------------------------------------------------
-- Identifier helper
-- ----------------------------------------------------------------
local function getIdentifier(source)
    if FrameworkAdapter and FrameworkAdapter.GetIdentifier then
        return FrameworkAdapter.GetIdentifier(source)
    end
    return nil
end

-- ----------------------------------------------------------------
-- Property ownership (RxHousing exports only)
-- ----------------------------------------------------------------
local function getOwnedProperties(source)
    local resource = detectResourceName()
    if not resource then return {}, nil end

    local identifier = getIdentifier(source)
    if not identifier then return {}, nil end

    local ok, result = pcall(function()
        return exports[resource]:GetOwnedProperties(identifier)
    end)
    if not ok then
        Debug('GetOwnedProperties failed:', tostring(result))
        return {}, identifier
    end
    return result or {}, identifier
end

local function ownsProperty(props, houseId)
    for _, p in ipairs(props) do
        local pid = p.id or p.propertyId or p.property_id
        if pid and tostring(pid) == tostring(houseId) then
            return true
        end
    end
    return false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function RxScriptsHousingAdapter.PlayerOwnsHouse(source)
    local props = getOwnedProperties(source)
    return #props > 0
end

function RxScriptsHousingAdapter.GetPlayerHouses(source)
    local props = getOwnedProperties(source)
    local houses = {}
    for _, p in ipairs(props) do
        local pid = p.id or p.propertyId or p.property_id
        if pid then
            houses[#houses + 1] = {
                id      = pid,
                name    = p.label or p.name or loc('housing_property_n', tostring(pid)),
                address = p.label or p.address or '',
            }
        end
    end
    Debug('Found', #houses, 'properties for player')
    return houses
end

-- Add a single furniture item via RxHousing export
function RxScriptsHousingAdapter.AddFurniture(source, houseId, furniture)
    local resource = detectResourceName()
    if not resource then return false, loc('housing_rx_not_running') end
    if not catalogReady then return false, loc('housing_rx_catalog_loading') end

    local label = modelToLabel[furniture.model]
    if not label then
        Debug('No catalog label for model:', furniture.model)
        return false, loc('housing_rx_not_in_catalog', tostring(furniture.model))
    end

    local props = getOwnedProperties(source)
    if #props == 0 then return false, loc('housing_no_property') end
    if not ownsProperty(props, houseId) then return false, loc('housing_not_your_property') end

    local ok, result = pcall(function()
        return exports[resource]:AddFurnitureToProperty(
            houseId,
            CATEGORY,
            label,
            'inventory',
            nil,
            furniture.price or 0
        )
    end)
    if ok and result then
        Debug('Added:', furniture.model, '(label='..label..') to property:', houseId)
        return true, nil
    end
    Debug('AddFurnitureToProperty rejected:', furniture.model, 'result=', tostring(result))
    return false, loc('housing_rx_rejected')
end

function RxScriptsHousingAdapter.AddMultipleFurniture(source, houseId, items)
    local resource = detectResourceName()
    if not resource then return false, 0, loc('housing_rx_not_running') end
    if not catalogReady then return false, 0, loc('housing_rx_catalog_loading') end

    local props = getOwnedProperties(source)
    if #props == 0 then return false, 0, loc('housing_no_property') end
    if not ownsProperty(props, houseId) then return false, 0, loc('housing_not_your_property') end

    local addedCount, delivered = 0, {}
    for i, furniture in ipairs(items) do
        local label = modelToLabel[furniture.model]
        if label then
            local ok, result = pcall(function()
                return exports[resource]:AddFurnitureToProperty(
                    houseId,
                    CATEGORY,
                    label,
                    'inventory',
                    nil,
                    furniture.price or 0
                )
            end)
            if ok and result then
                addedCount = addedCount + 1
                delivered[#delivered + 1] = i
            else
                Debug('Item', i, 'rejected:', furniture.model, 'result=', tostring(result))
            end
        else
            Debug('Item', i, 'no catalog label for model:', furniture.model)
        end
    end

    Debug('Batch complete:', addedCount, '/', #items)
    return addedCount > 0, addedCount, nil, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — RxHousing stores furniture in a
-- separate table `rx_housing_furniture` (id, propertyId, furnitureId,
-- category, label, model, position, status, ...). Counting rows
-- that match propertyId + model regardless of status — the test is
-- "did the item get registered against this property", not "is it
-- already placed".
-- ----------------------------------------------------------------
function RxScriptsHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not model then return 0, 'missing model' end

    local count = MySQL.scalar.await(
        'SELECT COUNT(*) FROM rx_housing_furniture WHERE propertyId = ? AND model = ?',
        { tonumber(houseId) or houseId, model }
    )
    return tonumber(count) or 0, nil
end

Debug('Adapter loaded')
