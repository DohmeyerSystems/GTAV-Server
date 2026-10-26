--[[
    rcore_housing Server Adapter — framework-agnostic

    Ownership:  exports.rcore_housing:GetPlayerProperties(src)
                -> Property[] the player owns or rents (fixed for apartments in 1.1.4)
    Delivery:   exports.rcore_housing:RegisterFurnitureDelivery(propertyId, model,
                  amount, delayMinutes, playerId, label, price)
                -> { success = bool, error = string?, furnitureId = number? }

    No install step: rcore registers a model it doesn't know on its first delivery
    (is_addon = 1, with our picture, category and corporate base price) and keeps
    that row from then on. Models rcore already ships keep rcore's own row.

    Persistence:
      rcore_housing_property_furniture_stock  (property_id, furniture_id, count)  delay 0
      rcore_housing_property_furniture_orders (items JSON, ON_DELIVERY_TO_PROPERTY) delay > 0
      rcore_housing_property_furniture        placed items
      rcore_housing_furniture                 catalog (object = model)
]]

RcoreHousingAdapter = RcoreHousingAdapter or {}

local RES = 'rcore_housing'

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool rcore_housing]', ...)
    end
end

-- How a model rcore doesn't know yet shows up in rcore's furniture menus: our
-- picture, and the closest rcore category (rcore files categories under rooms).
-- Only used on the model's first delivery; rcore keeps the row afterwards.
local CATEGORY = {
    ['Living Room']            = 'living_decor',
    ['Decor & Accessories']    = 'living_decor',
    ['Lighting']               = 'living_lighting',
    ['Electronics']            = 'living_electronics',
    ['Bar & Entertainment']    = 'generic_decor',
    ['Office']                 = 'generic_decor',
    ['Commercial & Specialty'] = 'generic_misc',
    ['Miscellaneous']          = 'generic_misc',
    ['Garage & Workshop']      = 'generic_utilities',
    ['Storage']                = 'generic_storage',
    ['Kitchen']                = 'kitchen_decor',
    ['Dining Room']            = 'kitchen_tables',
    ['Bathroom & Laundry']     = 'bathroom_accessories',
    ['Bedroom']                = 'bedroom_decor',
    ['Outdoor & Patio']        = 'exterior_decor',
    ['Building & Doors']       = 'exterior_structures',
}
local ROOM = { living = 'livingRoom', kitchen = 'kitchen', bathroom = 'bathroom', bedroom = 'bedroom', exterior = 'exterior', generic = 'generic' }

local function catalogData(model)
    local item = catalogById and catalogById[model]
    local category = CATEGORY[item and item.category] or 'generic_misc'
    local outdoor = category:find('^exterior_') ~= nil
    return {
        img      = item and item.image and ('https://cfx-nui-%s/%s'):format(GetCurrentResourceName(), item.image) or nil,
        category = category,
        room     = ROOM[category:match('^(%a+)_')] or 'generic',
        interior = true,
        exterior = outdoor,
    }
end

-- Minutes until rcore's own delivery box appears at the property; 0 = straight
-- into the property's furniture stock.
local function deliveryDelay()
    local d = tonumber(Config.RcoreHousing and Config.RcoreHousing.deliveryDelay) or 0
    return math.max(0, math.floor(d))
end

-- ----------------------------------------------------------------
-- Ownership (server-side only: nothing the client says is trusted)
-- ----------------------------------------------------------------
local function playerProperties(source)
    local ok, list = pcall(function() return exports[RES]:GetPlayerProperties(source) end)
    if not ok or type(list) ~= 'table' then
        Debug('GetPlayerProperties failed:', tostring(list))
        return {}
    end
    return list
end

local function propertyId(p)
    if type(p) == 'table' then return tonumber(p.id) end
    return tonumber(p)
end

local function ownsProperty(source, houseId)
    local target = tonumber(houseId)
    if not target then return false end
    for _, p in ipairs(playerProperties(source)) do
        if propertyId(p) == target then return true end
    end
    return false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function RcoreHousingAdapter.PlayerOwnsHouse(source)
    return #playerProperties(source) > 0
end

function RcoreHousingAdapter.GetPlayerHouses(source)
    local houses = {}
    for _, p in ipairs(playerProperties(source)) do
        local id = propertyId(p)
        if id then
            local name = type(p) == 'table' and p.name or nil
            local address = type(p) == 'table' and p.address or nil
            houses[#houses + 1] = {
                id      = tostring(id),
                name    = tostring(name or ('#' .. id)),
                address = tostring(address or name or ('#' .. id)),
            }
        end
    end
    Debug('Found', #houses, 'properties for player', source)
    return houses
end

-- One rcore call per model (amount = units of that model): with a delay each
-- call becomes one rcore delivery, so per-unit calls would drop a box per item.
function RcoreHousingAdapter.AddMultipleFurniture(source, houseId, items)
    if not houseId then return false, 0, 'missing houseId' end
    if not ownsProperty(source, houseId) then
        return false, 0, loc('housing_not_your_property')
    end

    local groups, order = {}, {}
    for i, f in ipairs(items) do
        if type(f) == 'table' and type(f.model) == 'string' and f.model ~= '' then
            local g = groups[f.model]
            if not g then
                g = { idx = {}, label = f.name or f.model, price = 0 }
                groups[f.model] = g
                order[#order + 1] = f.model
            end
            g.idx[#g.idx + 1] = i
            -- Only used when rcore registers the model for the first time. rcore buys
            -- stock back at 100% of this price, so it must be the corporate base:
            -- the price the buyer paid would let a store loop its markup into the vault.
            g.price = math.max(g.price, math.floor(tonumber(f.base) or 0))
        end
    end

    local delay = deliveryDelay()
    local delivered, lastErr = {}, nil
    for _, model in ipairs(order) do
        local g = groups[model]
        local ok, res = pcall(function()
            return exports[RES]:RegisterFurnitureDelivery(tonumber(houseId), model, #g.idx, delay, source, g.label, g.price, catalogData(model))
        end)
        if ok and type(res) == 'table' and res.success then
            for _, i in ipairs(g.idx) do delivered[#delivered + 1] = i end
            -- a model rcore just registered keeps this price as its buy-back value
            local item = catalogById and catalogById[model]
            if item and PriceAdmin and PriceAdmin.RaiseFloor then PriceAdmin.RaiseFloor(item.id, g.price) end
            Debug(('delivered %dx %s -> property %s (furnitureId %s)'):format(#g.idx, model, tostring(houseId), tostring(res.furnitureId)))
        else
            lastErr = ok and type(res) == 'table' and res.error or tostring(res)
            print(('^3[YouTool rcore_housing] delivery of %s to %s refused: %s^7'):format(model, tostring(houseId), tostring(lastErr)))
        end
    end

    table.sort(delivered)
    local err = (#delivered < #items) and loc('checkout_delivery_failed') or nil
    return #delivered > 0, #delivered, err, delivered
end

function RcoreHousingAdapter.AddFurniture(source, houseId, furniture)
    local ok, count, err = RcoreHousingAdapter.AddMultipleFurniture(source, houseId, { furniture })
    return ok and count == 1, err
end

-- ----------------------------------------------------------------
-- Verification (setup check delivery test): stock + placed + still on the way
-- ----------------------------------------------------------------
function RcoreHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    local pid = tonumber(houseId)
    if not pid or not model then return 0, 'missing property or model' end

    local fid = MySQL.scalar.await('SELECT id FROM rcore_housing_furniture WHERE object = ? LIMIT 1', { model })
    if not fid then return 0, 'model not in rcore_housing_furniture' end

    local stock = tonumber(MySQL.scalar.await(
        'SELECT COALESCE(SUM(count), 0) FROM rcore_housing_property_furniture_stock WHERE property_id = ? AND furniture_id = ?',
        { pid, fid })) or 0
    local placed = tonumber(MySQL.scalar.await(
        'SELECT COUNT(*) FROM rcore_housing_property_furniture WHERE property_id = ? AND furniture_id = ?',
        { pid, fid })) or 0

    local onTheWay = 0
    local rows = MySQL.query.await(
        "SELECT items FROM rcore_housing_property_furniture_orders WHERE property_id = ? AND delivery_status = 'ON_DELIVERY_TO_PROPERTY'",
        { pid }) or {}
    for _, row in ipairs(rows) do
        local ok, list = pcall(json.decode, row.items or '')
        if ok and type(list) == 'table' then
            for _, it in ipairs(list) do
                if tonumber(it.furniture_id) == tonumber(fid) then onTheWay = onTheWay + (tonumber(it.count) or 0) end
            end
        end
    end
    return stock + placed + onTheWay, nil
end

-- ----------------------------------------------------------------
-- Price floors: rcore buys stock back at 100% of the price in its furniture list.
-- Where that is more than our corporate base, buying here and selling there
-- would make money, so those items cost at least rcore's price (memory only).
-- Re-read when either resource starts; rcore price edits apply after a restart.
-- ----------------------------------------------------------------
local function applyPriceFloors()
    if HousingAdapter.GetName() ~= RES or not (PriceAdmin and PriceAdmin.SetPriceFloors) then return end
    local ok, rows = pcall(MySQL.query.await, 'SELECT object, price FROM rcore_housing_furniture')
    if not ok or type(rows) ~= 'table' then
        print('^3[YouTool rcore_housing] could not read rcore_housing_furniture for price floors: ' .. tostring(rows) .. '^7')
        return
    end
    local idByModel = {}
    for id, item in pairs(catalogById or {}) do idByModel[item.model or id] = id end
    local floors = {}
    for _, r in ipairs(rows) do
        local id = idByModel[r.object]
        local p = math.ceil(tonumber(r.price) or 0)
        if id and p > (floors[id] or 0) then floors[id] = p end
    end
    RcoreHousingAdapter.floorCount = PriceAdmin.SetPriceFloors(floors)
    print(("[YouTool rcore_housing] %d item(s) priced at rcore's buyback price"):format(RcoreHousingAdapter.floorCount))
end

CreateThread(function()
    for _ = 1, 40 do                       -- adapter detection runs ~1 s after start
        if HousingAdapter.GetName() ~= 'none' then break end
        Wait(250)
    end
    applyPriceFloors()
    Wait(30000)                            -- again, in case rcore was still seeding its list
    applyPriceFloors()
end)

AddEventHandler('onResourceStart', function(name)
    if name ~= RES then return end
    CreateThread(function()
        Wait(3000)
        applyPriceFloors()
    end)
end)

Debug('Adapter loaded')
