--[[
    prp-property (Prodigy Studios) Server Adapter

    Characters: prp-property keys everything by "stateId", which prp-bridge reads
                from the framework: QBCore/QBox citizenid, ESX identifier. That is
                what FrameworkAdapter.GetIdentifier returns.
    Ownership:  exports['prp-property']:GetPropertiesByOwner(stateId)    owned
                world_housing_access + HasHousingAccess(stateId, id, 'FURNISH')
                                                                    keys / tenants
    Delivery:   exports['prp-property']:AddFurnitureToProperty(housingId, model, 1, meta)
                -> success, reason ('not_loaded' | 'unknown_model' | 'full')
                One unplaced placeable_furniture_item per unit, into a placed
                furniture storage (PROPERTY_FURNITURE_<id>) or else the mailbox
                (MAILBOX_<locationId>, apartments MAILBOX_<housingId>). The owner
                places it from there with prp-property's furnish mode.

    No install step: since prp-property 1.1.0, models it doesn't list are accepted
    with the category we pass in the item metadata (older builds answer
    'unknown_model' and those pieces are refunded).
]]

PrpPropertyAdapter = PrpPropertyAdapter or {}

local RES = 'prp-property'

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool prp-property]', ...)
    end
end

-- prp-property's own category for the models it lists (furnishing/furniture_items.json),
-- so a piece bought here behaves exactly like the same piece bought there.
-- 'cabinets-visual' is prp's "looks like a cabinet, no storage" list: it only
-- counts when the model isn't in a real category too.
local prpCategory = nil
local function ownCategory(model)
    if prpCategory == nil then
        prpCategory = {}
        local raw = LoadResourceFile(RES, 'furnishing/furniture_items.json')
        local ok, data = pcall(json.decode, raw or '')
        if ok and type(data) == 'table' then
            for cat, entry in pairs(data) do
                if type(entry) == 'table' and type(entry.items) == 'table' then
                    for _, it in ipairs(entry.items) do
                        if type(it) == 'table' and it.object and (cat ~= 'cabinets-visual' or not prpCategory[it.object]) then
                            prpCategory[it.object] = cat
                        end
                    end
                end
            end
        end
    end
    return prpCategory[model]
end

-- Everything else: the closest prp-property leaf category. The category decides
-- what the placed piece does there (cabinets = storage, fridges = fridge, beds,
-- tv / lamps = electricity), so only clear matches get an interactive one.
local SUBCATEGORY = {
    ['Refrigerators']      = 'fridges',
    ['Bar Refrigeration']  = 'fridges',
    ['Beds']               = 'beds',
    ['Storage']            = 'cabinets',
    ['Filing Cabinets']    = 'cabinets',
    ['Tool Storage']       = 'cabinets',
    ['Boxes & Crates']     = 'boxes',
    ['Ceiling Lights']     = 'ceiling_lamp',
    ['Specialty Lighting'] = 'specialfx',
    ['Computers']          = 'computer',
    ['Monitors']           = 'computer',
    ['Peripherals']        = 'computer',
    ['Sofas']              = 'armchairs',
    ['Chairs']             = 'chairs',
    ['Office Chairs']      = 'chairs',
    ['Dining Chairs']      = 'chairs',
    ['Stools']             = 'chairs',
    ['Outdoor Chairs']     = 'chairs',
    ['Outdoor Benches']    = 'chairs',
    ['Tables']             = 'tables',
    ['Coffee Tables']      = 'tables',
    ['Side Tables']        = 'tables',
    ['Dining Tables']      = 'tables',
    ['Desks']              = 'desks',
    ['Rugs']               = 'rugs',
    ['Shelving']           = 'shelves',
    ['Doors']              = 'doors',
    ['Plants']             = 'flowers',
    ['Trees']              = 'flowers',
    ['Planters']           = 'flowers',
    ['Food']               = 'food',
    ['Drinks']             = 'food',
    ['Drinkware']          = 'food',
    ['Tableware']          = 'food',
    ['Serveware']          = 'food',
    ['Cookware']           = 'pots',
    ['Utensils']           = 'pots',
    ['Appliances']         = 'kitchen_appliances',
    ['Wall Art']           = 'art',
}
local CATEGORY = {
    ['Living Room']            = 'tables',
    ['Dining Room']            = 'tables',
    ['Lighting']               = 'lamp',
    ['Electronics']            = 'tv',
    ['Bar & Entertainment']    = 'bar',
    ['Kitchen']                = 'kitchen_appliances',
    ['Bathroom & Laundry']     = 'bathroomdecor',
    ['Garage & Workshop']      = 'mechanic',
    ['Storage']                = 'cabinets',
    ['Building & Doors']       = 'bricks',
}

local function itemMeta(unit)
    local item = catalogById and catalogById[unit.id or unit.model]
    local category = ownCategory(unit.model)
        or SUBCATEGORY[item and item.subcategory]
        or CATEGORY[item and item.category]
        or 'misc_decor'
    return {
        model    = unit.model,
        category = category,
        label    = unit.name or (item and item.name) or unit.model,
        imageURL = item and item.image and ('https://cfx-nui-%s/%s'):format(GetCurrentResourceName(), item.image) or nil,
    }
end

-- ----------------------------------------------------------------
-- Ownership (server-side only: nothing the client says is trusted)
-- ----------------------------------------------------------------
local function stateId(source)
    local id = FrameworkAdapter and FrameworkAdapter.GetIdentifier(source)
    if id == nil then return nil end
    id = tostring(id):match('^%s*(.-)%s*$')
    return id ~= '' and id or nil
end

local function call(fn, ...)
    local args = { ... }
    local ok, a, b = pcall(function() return exports[RES][fn](exports[RES], table.unpack(args)) end)
    if not ok then
        Debug(fn .. ' failed:', tostring(a))
        return nil
    end
    return a, b
end

-- GetPropertiesByOwner rows are { housing = <world_housing row>, location = <location> };
-- a flat housing row is accepted too.
local function housingOf(entry)
    if type(entry) ~= 'table' then return nil, nil end
    if type(entry.housing) == 'table' then return entry.housing, entry.location end
    return entry, nil
end

local function displayName(housing, location)
    local name = type(location) == 'table' and (location.property_name or location.name or location.label) or nil
    if not name and tonumber(housing.location_id) == -1 then name = 'Apartment' end
    return tostring(name or ('Property #' .. tostring(housing.id)))
end

-- { { id, name, address } } the player may furnish: owned, plus keys / rentals
-- that carry the FURNISH privilege. Ids are prp-property housing ids.
local function furnishable(source)
    local sid = stateId(source)
    if not sid then return {} end

    local list, seen = {}, {}
    local function add(housing, location)
        local id = housing and tonumber(housing.id)
        if not id or seen[id] then return end
        seen[id] = true
        local name = displayName(housing, location)
        list[#list + 1] = { id = tostring(id), name = name, address = name }
    end

    local owned = call('GetPropertiesByOwner', sid)
    if type(owned) == 'table' then
        for _, entry in ipairs(owned) do add(housingOf(entry)) end
    end

    local ok, rows = pcall(MySQL.query.await, 'SELECT housing_id FROM world_housing_access WHERE stateId = ?', { sid })
    if ok and type(rows) == 'table' then
        for _, row in ipairs(rows) do
            local hid = tonumber(row.housing_id)
            if hid and not seen[hid] and call('HasHousingAccess', sid, hid, 'FURNISH') then
                local housing = call('GetHousing', hid)
                if type(housing) == 'table' then
                    add(housing, call('GetLocationFromHousingId', hid))
                end
            end
        end
    end
    return list
end

local function canFurnish(source, houseId)
    local target = tostring(tonumber(houseId) or '')
    for _, h in ipairs(furnishable(source)) do
        if h.id == target then return true end
    end
    return false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function PrpPropertyAdapter.PlayerOwnsHouse(source)
    return #furnishable(source) > 0
end

function PrpPropertyAdapter.GetPlayerHouses(source)
    local houses = furnishable(source)
    Debug('Found', #houses, 'properties for player', source)
    return houses
end

-- One call per unit (amount = 1): when the storage fills up halfway, exactly the
-- units that didn't fit are refunded.
function PrpPropertyAdapter.AddMultipleFurniture(source, houseId, items)
    local hid = tonumber(houseId)
    if not hid then return false, 0, 'missing houseId' end
    if not canFurnish(source, hid) then
        return false, 0, loc('housing_not_your_property')
    end
    if call('IsHousingLoaded') == false then
        print('^3[YouTool prp-property] prp-property is still loading, delivery refused and refunded^7')
        return false, 0, loc('checkout_delivery_failed')
    end

    local delivered, refused, stop = {}, {}, nil
    for i, unit in ipairs(items) do
        if type(unit) == 'table' and type(unit.model) == 'string' and unit.model ~= '' and not refused[unit.model] then
            local ok, reason = call('AddFurnitureToProperty', hid, unit.model, 1, itemMeta(unit))
            if ok then
                delivered[#delivered + 1] = i
            else
                reason = tostring(reason or 'no answer')
                print(('^3[YouTool prp-property] %s refused for property %d: %s^7'):format(unit.model, hid, reason))
                if reason == 'unknown_model' then
                    refused[unit.model] = true          -- the other units of this model fail too
                else
                    stop = reason                       -- full / not_loaded: nothing else fits
                    break
                end
            end
        end
    end
    if stop == 'full' then
        print(('^3[YouTool prp-property] property %d: its furniture storage / mailbox is full, %d of %d item(s) refunded^7')
            :format(hid, #items - #delivered, #items))
    end
    Debug(('delivered %d/%d item(s) -> property %d'):format(#delivered, #items, hid))

    local err = (#delivered < #items) and loc('checkout_delivery_failed') or nil
    return #delivered > 0, #delivered, err, delivered
end

function PrpPropertyAdapter.AddFurniture(source, houseId, furniture)
    local ok, count, err = PrpPropertyAdapter.AddMultipleFurniture(source, houseId, { furniture })
    return ok and count == 1, err
end

-- ----------------------------------------------------------------
-- Verification (setup check delivery test): unplaced items of `model` in the
-- property's mailbox and furniture storages, plus placed pieces. ox_inventory only.
-- ----------------------------------------------------------------
function PrpPropertyAdapter.VerifyFurniturePlaced(source, houseId, model)
    local hid = tonumber(houseId)
    if not hid or not model then return 0, 'missing property or model' end
    if GetResourceState('ox_inventory') ~= 'started' then return nil, 'verification needs ox_inventory' end

    local housing = call('GetHousing', hid)
    if type(housing) ~= 'table' then return 0, 'property not found' end
    local locationId = tonumber(housing.location_id)
    local stashes = { ('MAILBOX_%d'):format((locationId and locationId ~= -1) and locationId or hid) }
    local placed, hash = 0, joaat(model) & 0xFFFFFFFF
    local furniture = call('GetFurniture', hid)
    for _, f in ipairs(type(furniture) == 'table' and furniture or {}) do
        if f.id then stashes[#stashes + 1] = ('PROPERTY_FURNITURE_%s'):format(f.id) end
        local data = f.furniture_data
        if type(data) == 'string' then
            local ok, d = pcall(json.decode, data); data = ok and d or nil
        end
        local m = type(data) == 'table' and (data.originalModel or data.model) or f.model
        if m == model or (math.type(tonumber(m)) and (math.tointeger(tonumber(m)) or 0) & 0xFFFFFFFF == hash) then
            placed = placed + 1
        end
    end

    local unplaced = 0
    for _, stash in ipairs(stashes) do
        local ok, n = pcall(function()
            return exports.ox_inventory:Search(stash, 'count', 'placeable_furniture_item', { model = model })
        end)
        unplaced = unplaced + ((ok and tonumber(n)) or 0)
    end
    return unplaced + placed, nil
end

Debug('Adapter loaded')
