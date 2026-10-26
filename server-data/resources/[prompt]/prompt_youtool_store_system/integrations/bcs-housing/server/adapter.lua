--[[
    bcs_housing Server Adapter (framework-agnostic)
    
    Uses bcs_housing exports:
    - GetOwnedHomes(identifier) -> table of HomeObjects
    
    Writes directly to the furniture JSON column in the player table.
    bcs_housing's escrowed GiveFurniture event has a race condition when
    called in rapid succession (read-modify-write on the same JSON column)
    so only 1 of N items survives. We bypass it with a single atomic
    read -> append all -> write.
    
    Framework support:
    - QBCore / QBX : players.furniture  keyed by citizenid
    - ESX          : users.furniture    keyed by identifier
    
    bcs_housing stores furniture per-player (not per-house).
    The player places items in any owned house via /furnish.
]]

BCSHousingAdapter = BCSHousingAdapter or {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool BCS-Housing]', ...)
    end
end

-- ----------------------------------------------------------------
-- SQL helpers — match bcs_housing's own bridge queries exactly
-- QB / QBX / custom : players table, citizenid column
-- ESX               : users  table, identifier column
-- ----------------------------------------------------------------
local SQL = {}

CreateThread(function()
    Wait(600) -- let FrameworkAdapter detect first
    local fw = FrameworkAdapter.GetFramework()
    if fw == 'esx' then
        SQL.getFurniture  = "SELECT furniture FROM users WHERE identifier = ?"
        SQL.saveFurniture = "UPDATE users SET furniture = ? WHERE identifier = ?"
    else
        SQL.getFurniture  = "SELECT furniture FROM players WHERE citizenid = ?"
        SQL.saveFurniture = "UPDATE players SET furniture = ? WHERE citizenid = ?"
    end
    Debug('SQL target:', (fw == 'esx' and 'users.identifier' or 'players.citizenid'))
end)

-- ----------------------------------------------------------------
-- Home ownership (uses bcs_housing export)
-- ----------------------------------------------------------------
local function getPlayerHomes(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return {}, nil end

    local ok, result = pcall(exports.bcs_housing.GetOwnedHomes, exports.bcs_housing, identifier)
    if not ok then
        Debug('GetOwnedHomes failed:', tostring(result))
        return {}, identifier
    end

    return result or {}, identifier
end

-- ----------------------------------------------------------------
-- DB furniture read / write
-- ----------------------------------------------------------------
-- nil when the column can't be read: it must never be overwritten then, or the
-- player's existing furniture would be replaced by just the new items.
local function readPlayerFurniture(identifier)
    local ok, raw = pcall(MySQL.scalar.await, SQL.getFurniture, { identifier })
    if not ok then return nil end
    if raw == nil or raw == '' then return {} end
    local okDecode, decoded = pcall(json.decode, raw)
    if okDecode and type(decoded) == 'table' then
        return decoded
    end
    return nil
end

local function writePlayerFurniture(identifier, furnitures)
    local ok, affected = pcall(MySQL.update.await, SQL.saveFurniture, { json.encode(furnitures), identifier })
    return ok and (tonumber(affected) or 0) > 0
end

-- bcs shows the label stored with each owned item, so use the exact label our
-- install file gives that model in bcs's catalog (names there are de-duplicated
-- with "#2", "#3"...). Falls back to the item name, never the raw model.
local INSTALL_LABELS = nil
local function installLabel(model)
    if not INSTALL_LABELS then
        INSTALL_LABELS = {}
        local raw = LoadResourceFile(GetCurrentResourceName(), 'integrations/bcs-housing/bcs_install/youtool_furniture.lua')
        local chunk = raw and load(raw, '@youtool_furniture.lua')
        local ok, cat = pcall(chunk or function() end)
        if ok and type(cat) == 'table' and type(cat.list) == 'table' then
            for _, e in ipairs(cat.list) do
                if e.model and e.label then INSTALL_LABELS[e.model] = e.label end
            end
        end
    end
    return INSTALL_LABELS[model]
end

-- Single atomic batch: read once, append all, write once
local function batchAddFurniture(identifier, items)
    local furnitures = readPlayerFurniture(identifier)
    if not furnitures then return 0 end
    local before = #furnitures

    for _, item in ipairs(items) do
        table.insert(furnitures, {
            model    = item.model,
            label    = installLabel(item.model) or item.name or item.model,
            price    = item.price or 0,
            category = item.category or 'YouTool Store',
        })
    end

    if not writePlayerFurniture(identifier, furnitures) then return 0 end

    local added = #furnitures - before
    Debug('DB write:', added, 'items added, total now:', #furnitures, 'for', identifier)
    return added
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function BCSHousingAdapter.PlayerOwnsHouse(source)
    local homes = getPlayerHomes(source)
    return #homes > 0
end

function BCSHousingAdapter.GetPlayerHouses(source)
    local homes = getPlayerHomes(source)
    local houses = {}
    for _, home in ipairs(homes) do
        houses[#houses + 1] = {
            id      = home.identifier,
            name    = home.name or loc('housing_house_n', home.identifier),
            address = home.name or '',
        }
    end
    Debug('Found', #houses, 'houses for player')
    return houses
end

-- houseId accepted for interface compatibility; bcs_housing stores
-- furniture per-player, not per-house.
function BCSHousingAdapter.AddFurniture(source, houseId, furniture)
    local homes, identifier = getPlayerHomes(source)
    if #homes == 0 then return false, loc('housing_no_house') end
    if not identifier then return false, loc('housing_identifier_unresolved') end

    local added = batchAddFurniture(identifier, { furniture })
    if added > 0 then
        Debug('Gave furniture:', furniture.model, 'to player:', source)
        return true, nil
    end
    return false, loc('housing_add_failed')
end

function BCSHousingAdapter.AddMultipleFurniture(source, houseId, items)
    local homes, identifier = getPlayerHomes(source)
    if #homes == 0 then return false, 0, loc('housing_no_house') end
    if not identifier then return false, 0, loc('housing_identifier_unresolved') end

    Debug('Batch adding', #items, 'items for player:', source, '(' .. identifier .. ')')
    local added = batchAddFurniture(identifier, items)
    Debug('Batch complete:', added, '/', #items, 'items for player:', source)
    -- One write for the whole batch: either every item landed or none did.
    local delivered = {}
    if added == #items then
        for i = 1, #items do delivered[i] = i end
    end
    return added > 0, added, nil, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — bcs stores per-player JSON.
-- Counts entries with `model` matching, ignoring houseId.
-- ----------------------------------------------------------------
function BCSHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not model then
        return 0, 'missing model'
    end
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then
        return 0, 'could not resolve identifier'
    end
    if not SQL.getFurniture then
        return 0, 'SQL not initialized (framework still detecting)'
    end
    local ok, items = pcall(readPlayerFurniture, identifier)
    if not ok then
        return 0, 'read error: ' .. tostring(items)
    end
    local count = 0
    for _, item in ipairs(items) do
        if type(item) == 'table' and item.model == model then
            count = count + 1
        end
    end
    return count, nil
end

Debug('Adapter loaded')
