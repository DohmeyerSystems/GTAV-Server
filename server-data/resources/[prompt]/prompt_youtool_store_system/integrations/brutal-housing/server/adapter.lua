--[[
    brutal_housing Server Adapter — framework-agnostic

    Brutal Scripts' housing exposes no server exports. Ownership is read from
    its brutal_housing table on the server (owner = player identifier); items
    are delivered through brutal's client-local addFurniture event.

    Client events:     brutal_housing:client:addFurniture (PropertyID, Propname)

    Persistence path (per official docs):
      brutal_housing.furnitures (longtext JSON, per-property row)

    Property IDs are STRING labels: "H245" (house), "G34" (garage).
]]

BrutalHousingAdapter = BrutalHousingAdapter or {}

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool Brutal-Housing]', ...)
    end
end

-- brutal_housing stores ALL of a property's furniture in one JSON column and
-- persists it by shipping the entire blob over a single RELIABLE network event.
-- FiveM caps reliable events at 65536 bytes; once the blob crosses that, every
-- further placement disconnects the owner ("Reliable network event size overflow").
-- We measure the property's current blob and stop forwarding before it overflows,
-- so the player gets a clean refusal + refund instead of a crash.
local SAFE_BLOB_LIMIT  = 58000  -- bytes; ~7.5KB headroom under the 64KB hard cap
local EST_BYTES_PER_ITEM = 230  -- conservative; observed avg ~181 bytes/entry

-- brutal never answers a delivery: it silently drops a model missing from its
-- Config.Furnitures (install file not loaded), and nothing arrives once the buyer
-- is offline. So an item only counts as delivered when a NEW entry with its model
-- shows up in brutal's table (it lands ~200 ms after the event). The wait only
-- runs out on a failure; a late arrival after it would be a free item, so it is long.
local CONFIRM_TIMEOUT_MS = 10000

-- Reads a property's furniture entries as { [entryKey] = model } plus the blob's
-- byte length. Keys are brutal's entry id plus its occurrence, so two entries that
-- share an id still count twice. nil if it can't be read (callers then allow
-- placement — never block on an infrastructure error, only on a near-limit blob).
local function readFurniture(houseId)
    local intId = tonumber(tostring(houseId):match('%d+')) or houseId
    local ok, raw = pcall(MySQL.scalar.await, 'SELECT furnitures FROM brutal_housing WHERE id = ?', { intId })
    if not ok then
        Debug('furniture query failed (allowing placement):', tostring(raw))
        return nil
    end
    if not raw or raw == '' then return {}, 0 end
    local okJson, list = pcall(json.decode, raw)
    if not okJson or type(list) ~= 'table' then return nil end
    local entries, seenIds = {}, {}
    for i, e in ipairs(list) do
        if type(e) == 'table' and e.obj then
            local id = e.id ~= nil and tostring(e.id) or ('#' .. i)
            seenIds[id] = (seenIds[id] or 0) + 1
            entries[id .. '/' .. seenIds[id]] = e.obj
        end
    end
    return entries, #raw
end

-- Forwarded item indices whose model arrived as a new entry since `before`.
-- New entries are remembered across polls, so one the buyer already moved or
-- removed still counts, and the wait ends only when every model is complete.
local function confirmArrivals(houseId, before, items, forwarded)
    local need = {}
    for _, i in ipairs(forwarded) do
        local model = items[i].model
        need[model] = (need[model] or 0) + 1
    end
    local seen, arrived, readable = {}, {}, false
    local deadline = GetGameTimer() + CONFIRM_TIMEOUT_MS
    repeat
        local now = readFurniture(houseId)
        if now then
            readable = true
            for key, model in pairs(now) do
                if not before[key] and not seen[key] then
                    seen[key] = true
                    arrived[model] = (arrived[model] or 0) + 1
                end
            end
            local done = true
            for model, n in pairs(need) do
                if (arrived[model] or 0) < n then done = false break end
            end
            if done then break end
        end
        Wait(250)
    until GetGameTimer() > deadline
    if not readable then return forwarded end  -- table unreadable: keep the forwards
    local confirmed = {}
    for _, i in ipairs(forwarded) do
        local model = items[i].model
        if (arrived[model] or 0) > 0 then
            arrived[model] = arrived[model] - 1
            confirmed[#confirmed + 1] = i
        end
    end
    if #confirmed < #forwarded then
        print(('^3[YouTool brutal_housing] %d of %d item(s) never arrived in %s (brutal dropped them, '
            .. 'or the buyer left) and are refunded. If this repeats, run youtool_setup: '
            .. 'configs/youtool_catalog.lua may not be loaded in brutal_housing.^7')
            :format(#forwarded - #confirmed, #forwarded, tostring(houseId)))
    end
    return confirmed
end

-- ----------------------------------------------------------------
-- Helpers
-- ----------------------------------------------------------------
-- Ownership is read from brutal's own table on the server. brutal only exposes
-- it client-side (getUserHouses), and anything the client answers can be faked:
-- a cheater could claim another player's property and push furniture into it.
-- brutal ids are 'H' .. brutal_housing.id; garages ('G') hold no furniture.
local function getUserHouses(source)
    local identifier = FrameworkAdapter.GetIdentifier(source)
    if not identifier then return {} end
    local ok, rows = pcall(MySQL.query.await, 'SELECT id FROM brutal_housing WHERE owner = ?', { identifier })
    if not ok or type(rows) ~= 'table' then
        Debug('ownership query failed:', tostring(rows))
        return {}
    end
    local out = {}
    for _, row in ipairs(rows) do out[#out + 1] = 'H' .. tostring(row.id) end
    return out
end

local function ownsProperty(source, propertyId)
    local houses = getUserHouses(source)
    if type(houses) ~= 'table' then return false end
    local target = tostring(propertyId)
    for _, h in pairs(houses) do
        if tostring(h) == target then return true end
    end
    return false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function BrutalHousingAdapter.PlayerOwnsHouse(source)
    return #getUserHouses(source) > 0
end

function BrutalHousingAdapter.GetPlayerHouses(source)
    local raw = getUserHouses(source)
    local houses = {}
    for _, id in pairs(raw) do
        houses[#houses + 1] = {
            id      = tostring(id),
            name    = tostring(id),
            address = tostring(id),
        }
    end
    Debug('Found', #houses, 'properties for player')
    return houses
end

function BrutalHousingAdapter.AddFurniture(source, houseId, furniture)
    if not houseId then return false, "missing houseId" end
    if not furniture or not furniture.model then return false, "missing furniture model" end

    if not ownsProperty(source, houseId) then
        return false, loc('housing_not_your_property')
    end

    local before, bytes = readFurniture(houseId)
    if bytes and (bytes + EST_BYTES_PER_ITEM) > SAFE_BLOB_LIMIT then
        return false, loc('housing_brutal_full')
    end

    -- Brutal's docs show `TriggerEvent("brutal_housing:client:addFurniture", ...)` —
    -- a CLIENT-LOCAL trigger. If they registered with AddEventHandler only,
    -- a server-side TriggerClientEvent would not reach the handler.
    -- We route through our own net event and let the client fire brutal's
    -- local trigger.
    TriggerClientEvent('youtool:brutal:placeItem', source, tostring(houseId), furniture.model)
    Debug('Forwarded placeItem:', furniture.model, '→ property', houseId)
    -- Brutal's persistence is async: client receives event → fires local
    -- addFurniture → triggers server event → DB write. Waiting for the row also
    -- lets verifiers/sequential adds see it.
    if not before then Wait(250) return true, nil end
    if #confirmArrivals(houseId, before, { furniture }, { 1 }) == 0 then
        return false, loc('checkout_delivery_failed')
    end
    return true, nil
end

function BrutalHousingAdapter.AddMultipleFurniture(source, houseId, items)
    if not houseId then return false, 0, "missing houseId" end
    if not ownsProperty(source, houseId) then
        return false, 0, loc('housing_not_your_property')
    end

    -- Brutal's client read-modify-writes the furnitures JSON column on each
    -- placeItem. Firing N events back-to-back races the writes — last one
    -- wins (or all get dropped). Space them out so each full round-trip
    -- (server→client→brutal handler→server event→DB write) lands before
    -- the next event fires.
    -- Track the blob's running size so we stop BEFORE the reliable-event overflow.
    -- The writes are async (250ms apart) so the DB lags; we estimate growth
    -- locally from the one baseline query instead of re-querying each iteration.
    local before, bytes = readFurniture(houseId)
    bytes = bytes or 0
    local capHit = false
    local delivered = {}
    for i, furniture in ipairs(items) do
        if furniture and furniture.model then
            if (bytes + EST_BYTES_PER_ITEM) > SAFE_BLOB_LIMIT then
                capHit = true
                Debug(('storage cap reached at item %d/%d (~%d bytes) — refusing remainder'):format(i, #items, bytes))
                break
            end
            TriggerClientEvent('youtool:brutal:placeItem', source, tostring(houseId), furniture.model)
            delivered[#delivered + 1] = i
            bytes = bytes + EST_BYTES_PER_ITEM
            Debug('Forwarded placeItem', i, '/', #items, ':', furniture.model)
            Wait(250)
        end
    end
    if before and #delivered > 0 then delivered = confirmArrivals(houseId, before, items, delivered) end
    -- Items not forwarded or not confirmed are refunded at their own price by main.lua.
    local err = capHit and loc('housing_brutal_full_partial') or nil
    return #delivered > 0, #delivered, err, delivered
end

-- ----------------------------------------------------------------
-- Verification (test commands) — query brutal_housing.furnitures JSON.
-- Schema is private, so we accept several plausible field names per entry.
-- ----------------------------------------------------------------
function BrutalHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not model then return 0, 'missing model' end

    -- brutal property IDs are strings like "H18" (house) or "G34" (garage).
    -- DB column `id` is int — strip the prefix.
    -- gsub returns 2 values (string + count); wrap in parens or use match
    -- to keep just the string, otherwise tonumber sees count as a base arg.
    local intId = tonumber(tostring(houseId):match('%d+')) or houseId

    local raw = MySQL.scalar.await('SELECT furnitures FROM brutal_housing WHERE id = ?', { intId })
    if not raw or raw == '' then
        return 0, 'no furnitures column found for property ' .. tostring(houseId)
    end

    local ok, decoded = pcall(json.decode, raw)
    if not ok or type(decoded) ~= 'table' then
        return 0, 'furnitures column did not decode as JSON'
    end

    local count = 0
    for _, entry in pairs(decoded) do
        if type(entry) == 'table' then
            -- brutal stores furniture as { id, obj, coords, price, category, rotations, isplaced }
            local m = entry.obj or entry.model or entry.Propname or entry.propname or entry.object or entry.prop
            if m == model then count = count + 1 end
        elseif type(entry) == 'string' and entry == model then
            count = count + 1
        end
    end
    return count, nil
end

Debug('Adapter loaded')
