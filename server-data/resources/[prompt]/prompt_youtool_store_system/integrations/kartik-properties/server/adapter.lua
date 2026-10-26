--[[
    kartik-properties Server Adapter

    Characters: kartik-properties keys properties by citizen id: QBCore/QBox
                citizenid, ESX identifier (not the license). That is what
                FrameworkAdapter.GetIdentifier returns.
    Ownership:  exports['kartik-properties']:GetCitizenProperties(cid)
                -> shaped records, owned deeds + active leases (tenant = true)
    Delivery:   exports['kartik-properties']:AddPropertyFurniture(propertyId, model, 1, meta)
                -> true, deliveryId | false, reason ('unknown_model', 'limit_reached', ...)
                Pieces land unplaced in the property; the owner places them from
                the modeler's "Delivered" tab. Nothing is saved on false.
    Catalogue:  a model kartik-properties doesn't know is registered with
                AddFurnitureItem (buyable = false: not for sale in kartik's own
                shop) and the delivery is retried. Registrations live in memory
                only, so every model registered here is remembered in
                data/kartik_models.json and registered again whenever either
                resource starts.
]]

KartikPropertiesAdapter = KartikPropertiesAdapter or {}

local RES = 'kartik-properties'
local MODELS_FILE = 'data/kartik_models.json'

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool kartik-properties]', ...)
    end
end

local function call(fn, ...)
    local args = { ... }
    local ok, a, b = pcall(function() return exports[RES][fn](exports[RES], table.unpack(args)) end)
    if not ok then
        Debug(fn .. ' failed:', tostring(a))
        return nil, tostring(a)
    end
    return a, b
end

-- ----------------------------------------------------------------
-- Catalogue registration for models kartik-properties doesn't list
-- ----------------------------------------------------------------
local SEATING = {
    ['Chairs'] = true, ['Sofas'] = true, ['Office Chairs'] = true, ['Dining Chairs'] = true,
    ['Stools'] = true, ['Outdoor Chairs'] = true, ['Outdoor Benches'] = true,
}

local function definition(model)
    local item = catalogById and catalogById[model]
    return {
        model    = model,
        label    = item and item.name or model,
        category = (item and SEATING[item.subcategory]) and 'seating' or 'decor',
        price    = (PriceAdmin and item and PriceAdmin.GetCorporateBase(item.id)) or (item and tonumber(item.price)) or 0,
        snap     = 'floor',
        buyable  = false,
        image    = item and item.image and ('https://cfx-nui-%s/%s'):format(GetCurrentResourceName(), item.image) or nil,
    }
end

local registered = nil   -- [model] = true for every model this adapter registered

local function loadRegistered()
    if registered then return registered end
    local raw = LoadResourceFile(GetCurrentResourceName(), MODELS_FILE)
    local ok, list = pcall(json.decode, raw or '')
    registered = {}
    if ok and type(list) == 'table' then
        for _, m in ipairs(list) do
            if type(m) == 'string' and catalogById and catalogById[m] then registered[m] = true end
        end
    end
    return registered
end

local function saveRegistered()
    local list = {}
    for m in pairs(registered or {}) do list[#list + 1] = m end
    table.sort(list)
    SaveResourceFile(GetCurrentResourceName(), MODELS_FILE, json.encode(list), -1)
end

local function register(model)
    local ok, reason = call('AddFurnitureItem', definition(model))
    if ok then
        loadRegistered()[model] = true
        return true
    end
    print(('^3[YouTool kartik-properties] could not add %s to the furniture catalogue: %s^7'):format(model, tostring(reason)))
    return false
end

-- kartik-properties forgets runtime catalogue entries when it restarts: put back
-- every model delivered before, so unplaced pieces stay placeable.
local function registerAll()
    if HousingAdapter.GetName() ~= RES then return end
    local n = 0
    for model in pairs(loadRegistered()) do
        local ok = call('AddFurnitureItem', definition(model))
        if ok then n = n + 1 end
    end
    if n > 0 then print(('[YouTool kartik-properties] %d YouTool model(s) added to the furniture catalogue'):format(n)) end
end

-- ----------------------------------------------------------------
-- Ownership (server-side only: nothing the client says is trusted)
-- ----------------------------------------------------------------
local function properties(source)
    local cid = FrameworkAdapter and FrameworkAdapter.GetIdentifier(source)
    if not cid then return {} end
    local list = call('GetCitizenProperties', cid)
    local out = {}
    for _, p in ipairs(type(list) == 'table' and list or {}) do
        local id = tonumber(p.id)
        if id then
            local name = tostring(p.label or ('Property #' .. id))
            if p.unitNo and p.unitNo ~= '' then name = ('%s #%s'):format(name, p.unitNo) end
            out[#out + 1] = { id = tostring(id), name = name, address = name }
        end
    end
    return out
end

local function canFurnish(source, houseId)
    local target = tostring(tonumber(houseId) or '')
    for _, h in ipairs(properties(source)) do
        if h.id == target then return true end
    end
    return false
end

-- ----------------------------------------------------------------
-- Adapter interface
-- ----------------------------------------------------------------
function KartikPropertiesAdapter.PlayerOwnsHouse(source)
    return #properties(source) > 0
end

function KartikPropertiesAdapter.GetPlayerHouses(source)
    local houses = properties(source)
    Debug('Found', #houses, 'properties for player', source)
    return houses
end

-- One call per unit (amount = 1): a call that fails saves nothing, so exactly the
-- units that didn't land are refunded.
function KartikPropertiesAdapter.AddMultipleFurniture(source, houseId, items)
    local pid = tonumber(houseId)
    if not pid then return false, 0, 'missing houseId' end
    if not canFurnish(source, pid) then
        return false, 0, loc('housing_not_your_property')
    end

    local delivered, refused, tried = {}, {}, {}
    local changed = false
    for i, unit in ipairs(items) do
        local model = type(unit) == 'table' and unit.model
        if type(model) == 'string' and model ~= '' and not refused[model] then
            local meta = { label = unit.name or model }
            local ok, res = call('AddPropertyFurniture', pid, model, 1, meta)
            if not ok and res == 'unknown_model' and not tried[model] then
                tried[model] = true
                if register(model) then
                    changed = true
                    ok, res = call('AddPropertyFurniture', pid, model, 1, meta)
                end
            end
            if ok then
                delivered[#delivered + 1] = i
            else
                refused[model] = true   -- the other units of this model fail the same way
                print(('^3[YouTool kartik-properties] %s refused for property %d: %s^7'):format(model, pid, tostring(res or 'no answer')))
            end
        end
    end
    if changed then saveRegistered() end
    Debug(('delivered %d/%d item(s) -> property %d'):format(#delivered, #items, pid))

    local err = (#delivered < #items) and loc('checkout_delivery_failed') or nil
    return #delivered > 0, #delivered, err, delivered
end

function KartikPropertiesAdapter.AddFurniture(source, houseId, furniture)
    local ok, count, err = KartikPropertiesAdapter.AddMultipleFurniture(source, houseId, { furniture })
    return ok and count == 1, err
end

-- Verification (setup check delivery test): placed + unplaced pieces of `model`.
function KartikPropertiesAdapter.VerifyFurniturePlaced(source, houseId, model)
    local pid = tonumber(houseId)
    if not pid or not model then return 0, 'missing property or model' end
    local list = call('GetPropertyFurniture', pid)
    if type(list) ~= 'table' then return 0, 'GetPropertyFurniture gave no list' end
    local hash, n = joaat(model) & 0xFFFFFFFF, 0
    for _, f in ipairs(list) do
        local m = type(f) == 'table' and f.model
        local num = math.tointeger(tonumber(m))
        if m == model or (num and num & 0xFFFFFFFF == hash) then
            n = n + math.max(1, math.floor(tonumber(f.amount or f.count) or 1))
        end
    end
    return n, nil
end

CreateThread(function()
    for _ = 1, 40 do                       -- adapter detection runs ~1 s after start
        if HousingAdapter.GetName() ~= 'none' then break end
        Wait(250)
    end
    registerAll()
end)

AddEventHandler('onResourceStart', function(name)
    if name ~= RES then return end
    CreateThread(function()
        Wait(3000)
        registerAll()
    end)
end)

Debug('Adapter loaded')
