--[[
    qs-housing Server Adapter (framework-agnostic)
    
    Uses qs-housing's addDecorationToHouse export to add furniture.
    Uses FrameworkAdapter.GetIdentifier() for player identity resolution.
    
    Framework support:
    - QBCore / QBX : player_houses.citizenid
    - ESX          : player_houses.identifier
]]

QSHousingAdapter = QSHousingAdapter or {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool QS-Housing]', ...)
    end
end

-- ----------------------------------------------------------------
-- Framework-aware SQL column for player_houses table
-- QB / QBX : citizenid
-- ESX      : identifier
-- ----------------------------------------------------------------
local ownerColumn = 'citizenid'

CreateThread(function()
    Wait(600) -- let FrameworkAdapter detect first
    local fw = FrameworkAdapter.GetFramework()
    if fw == 'esx' then
        ownerColumn = 'identifier'
    end
    Debug('Owner column:', ownerColumn, '| framework:', fw)
end)

-- ----------------------------------------------------------------
-- Ownership queries
-- ----------------------------------------------------------------
function QSHousingAdapter.PlayerOwnsHouse(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return false end

    local result = MySQL.query.await(
        ('SELECT COUNT(*) as count FROM player_houses WHERE %s = ?'):format(ownerColumn),
        { identifier }
    )
    return result and result[1] and result[1].count > 0
end

function QSHousingAdapter.GetPlayerHouses(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return {} end

    local houses = {}
    local result = MySQL.query.await(
        ('SELECT ph.id, ph.house, hl.label FROM player_houses ph LEFT JOIN houselocations hl ON ph.house = hl.name WHERE ph.%s = ?'):format(ownerColumn),
        { identifier }
    )

    if result then
        for _, row in ipairs(result) do
            houses[#houses + 1] = {
                id      = row.house,
                dbId    = row.id,
                name    = row.label or row.house,
                address = row.house,
            }
        end
    end

    Debug('Found', #houses, 'houses for player')
    return houses
end

-- ----------------------------------------------------------------
-- Furniture via qs-housing export (framework-agnostic)
-- ----------------------------------------------------------------
local function addDecorationViaExport(houseId, modelName)
    Debug('Calling addDecorationToHouse:', houseId, modelName)

    local ok, result = pcall(exports['qs-housing'].addDecorationToHouse, exports['qs-housing'], houseId, {
        modelName = modelName,
        coords    = vector3(0.0, 0.0, 0.0),
        rotation  = vector3(0.0, 0.0, 0.0),
        inStash   = true,
        inHouse   = false,
        house     = houseId,
    })

    if not ok then
        Debug('Export error:', tostring(result))
        return false
    end

    Debug('Export result:', tostring(result))
    return result ~= false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function QSHousingAdapter.AddFurniture(source, houseId, furniture)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return false, loc('housing_no_identifier') end

    -- Verify ownership
    local ownership = MySQL.query.await(
        ('SELECT id FROM player_houses WHERE %s = ? AND house = ?'):format(ownerColumn),
        { identifier, houseId }
    )
    if not ownership or not ownership[1] then
        return false, loc('housing_not_your_house')
    end

    local success = addDecorationViaExport(houseId, furniture.model)
    if success then
        Debug('Added furniture:', furniture.model, 'to house:', houseId)
        TriggerClientEvent('youtool:client:refreshQSHousing', source)
        return true, nil
    end
    return false, loc('housing_qs_add_failed')
end

function QSHousingAdapter.AddMultipleFurniture(source, houseId, items)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return false, 0, loc('housing_no_identifier') end

    -- Verify ownership
    local ownership = MySQL.query.await(
        ('SELECT id FROM player_houses WHERE %s = ? AND house = ?'):format(ownerColumn),
        { identifier, houseId }
    )
    if not ownership or not ownership[1] then
        return false, 0, loc('housing_not_your_house')
    end

    local addedCount, delivered = 0, {}
    for i, furniture in ipairs(items) do
        Debug('Adding item', i, '/', #items, ':', furniture.model)
        if addDecorationViaExport(houseId, furniture.model) then
            addedCount = addedCount + 1
            delivered[#delivered + 1] = i
        else
            Debug('Failed to add:', furniture.model)
        end
    end

    if addedCount > 0 then
        TriggerClientEvent('youtool:client:refreshQSHousing', source)
    end

    Debug('Added', addedCount, '/', #items, 'items to house:', houseId)
    return addedCount > 0, addedCount, nil, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — counts how many rows of `model`
-- exist in qs-housing's `house_decorations` table for the given house.
-- ----------------------------------------------------------------
function QSHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not houseId or not model then
        return 0, 'missing houseId or model'
    end
    local ok, result = pcall(MySQL.query.await,
        'SELECT COUNT(*) AS c FROM house_decorations WHERE house = ? AND modelName = ?',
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

Debug('qs-housing adapter loaded (using addDecorationToHouse export)')
