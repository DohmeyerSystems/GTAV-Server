--[[
    vms_housing Server Adapter — framework-agnostic, exports-only

    Exports used (contract agreed with vames; verified live 2026-07-30 on
    vms_housing v1.4.5 via the test harness — deviations from the original
    Discord sketch are noted inline):
      GetPlayerProperties(identifier)             -> ARRAY of owned+rented properties
      GetProperty(propertyId)                     -> property table | nil
      CheckFurnitureModelLimit(furniture, m, n)   -> reached:boolean
      AddMultipleFurniture(id, models, opts)      -> success:boolean, data:table
        opts = { checkEnvironment = true, checkUpdatingStatus = true }
        data.reason ∈ environment | already_updating | wrong_delivery_time |
                      model_is_not_available | reached_furniture_limit |
                      reached_furniture_model_limit | property_not_found

    Verified property shape (probe 2026-07-30): furniture is a TOP-LEVEL
    field (prop.furniture), not prop.metadata.furniture. GetFurnitureLimit
    was NOT shipped, so the global-limit trim works off the failure
    response instead: reached_furniture_limit returns data.limit, we
    compute the allowance, trim, and retry once.

    Furniture lands in the property STASH (houses_furniture.stored = 1);
    the player places it with vms_housing's own gizmo. One row per item —
    no blob-size ceiling (unlike brutal_housing).

    Catalog models must exist in houses_furniture_list or the add fails
    with model_is_not_available — the runtime registration below inserts
    every missing catalog model at startup (INSERT IGNORE, marker-tagged,
    premium-priced; rows vms ships are never touched).

    The new exports cannot be verified statically (escrow), so activation
    is gated on a runtime probe. On an old build the adapter refuses to
    activate and prints a loud upgrade message instead of half-working.
]]

VMSHousingAdapter = VMSHousingAdapter or {}

local RESOURCE = 'vms_housing'
local exportsReady = false

local function Debug(...)
    if Config and Config.Debug then
        print('[YouTool VMS]', ...)
    end
end

-- ----------------------------------------------------------------
-- Contract probe — AddMultipleFurniture only exists on updated builds
-- ----------------------------------------------------------------
local function probeContract()
    local ok, err = pcall(function()
        return exports[RESOURCE]:AddMultipleFurniture(-1, {}, {
            checkEnvironment = true, checkUpdatingStatus = true,
        })
    end)
    if not ok and tostring(err):lower():find('no such export') then
        return false
    end
    -- Any real response (false + property_not_found on the bogus id, or
    -- even an internal error) proves the export exists.
    return true
end

-- ----------------------------------------------------------------
-- Ownership (owner OR renter — vames's access rule)
-- ----------------------------------------------------------------
local function getIdentifier(source)
    return FrameworkAdapter.GetIdentifier(source)
end

local function propsFor(identifier)
    if not identifier then return {} end
    local ok, props = pcall(function()
        return exports[RESOURCE]:GetPlayerProperties(identifier)
    end)
    if not ok or type(props) ~= 'table' then
        Debug('GetPlayerProperties failed:', tostring(props))
        return {}
    end
    return props
end

local function countProps(props)
    local n = 0
    for _ in pairs(props) do n = n + 1 end
    return n
end

function VMSHousingAdapter.PlayerOwnsHouse(source)
    return countProps(propsFor(getIdentifier(source))) > 0
end

function VMSHousingAdapter.GetPlayerHouses(source)
    local houses = {}
    for _, prop in pairs(propsFor(getIdentifier(source))) do
        if type(prop) == 'table' then
            local id = prop.id or prop.propertyId or prop.property_id
            if id then
                local label = prop.name
                if label == nil or label == '' then label = prop.address end
                if label == nil or label == '' then label = loc('housing_property_n', tostring(id)) end
                houses[#houses + 1] = {
                    id      = id,
                    name    = tostring(label),
                    address = tostring(prop.address or ''),
                }
            end
        end
    end
    Debug('Found', #houses, 'properties')
    return houses
end

-- Resolve + authorize a property for this identifier. Server-side check —
-- never trust the client-supplied houseId.
local function getAuthorizedProperty(identifier, houseId)
    if not identifier then return nil, loc('housing_player_unknown') end
    local ok, prop = pcall(function()
        return exports[RESOURCE]:GetProperty(tonumber(houseId) or houseId)
    end)
    if not ok or type(prop) ~= 'table' then
        return nil, loc('housing_property_not_found')
    end
    if prop.owner ~= identifier and prop.renter ~= identifier then
        return nil, loc('housing_not_your_property')
    end
    return prop, nil
end

-- ----------------------------------------------------------------
-- Runtime catalog registration into houses_furniture_list
-- INSERT IGNORE = rows vms (or the server owner) ships are never touched.
-- Rows we create carry metadata {"source":"youtool"} and get re-priced on
-- boot when EconomyScale / priceMultiplier changed.
-- ----------------------------------------------------------------
local REG_METADATA = '{"source":"youtool"}'
local REG_MARKER   = '"source":"youtool"'

local TAG_BY_CATEGORY = {
    ['Outdoor & Patio']     = 'outdoor',
    ['Lighting']            = 'light',
    ['Electronics']         = 'electronic',
    ['Kitchen']             = 'kitchen',
    ['Bathroom & Laundry']  = 'bathroom',
    ['Bedroom']             = 'bed',
    ['Building & Doors']    = 'door',
    ['Storage']             = 'storage',
    ['Bar & Entertainment'] = 'recreation',
    ['Dining Room']         = 'table',
    ['Decor & Accessories'] = 'decorations',
}
local TAG_BY_CLASS = {
    seating = 'chair', soft = 'sofa', surfaces = 'table',
    lighting = 'light', storage = 'storage', electronics = 'electronic',
}
-- deliverySize from stock-class weight: light 1, medium 2, heavy 3
local SIZE_BY_CLASS = {
    clutter = 1, lighting = 1, soft = 1,
    electronics = 2, surfaces = 2, seating = 2,
    storage = 3, fixtures = 3, bulky = 3,
}

local function computePrice(base)
    local mult  = (Config.VmsHousing and Config.VmsHousing.priceMultiplier) or 1.5
    local scale = Config.EconomyScale or 1.0
    return math.max(1, math.floor((tonumber(base) or 0) * scale * mult))
end

local function registerCatalog()
    local raw = LoadResourceFile(GetCurrentResourceName(), 'data/catalog.json')
    if not raw or raw == '' then
        print('[YouTool VMS] data/catalog.json unreadable — registration skipped')
        return nil
    end
    local okDec, catalog = pcall(json.decode, raw)
    if not okDec or type(catalog) ~= 'table' or type(catalog.items) ~= 'table' then
        print('[YouTool VMS] catalog.json decode failed — registration skipped')
        return nil
    end

    local okQ, rows = pcall(MySQL.query.await,
        'SELECT model, price, metadata FROM houses_furniture_list', {})
    if not okQ or type(rows) ~= 'table' then
        print('[YouTool VMS] houses_furniture_list unreadable — registration skipped (is the vms SQL imported?)')
        return nil
    end
    local existing = {}
    for _, row in ipairs(rows) do existing[row.model] = row end

    local toInsert, toReprice, present = {}, {}, 0
    for _, item in ipairs(catalog.items) do
        local row = existing[item.model]
        local price = computePrice(item.price)
        if not row then
            local tag = TAG_BY_CATEGORY[item.category]
                or TAG_BY_CLASS[item.stockClass] or 'decorations'
            toInsert[#toInsert + 1] = {
                item.model, item.name or item.model, price,
                SIZE_BY_CLASS[item.stockClass] or 2, tag, REG_METADATA,
            }
        else
            present = present + 1
            if type(row.metadata) == 'string' and row.metadata:find(REG_MARKER, 1, true)
                and tonumber(row.price) ~= price then
                toReprice[#toReprice + 1] = { price, item.model }
            end
        end
    end

    local CHUNK = 200
    for i = 1, #toInsert, CHUNK do
        local values, params = {}, {}
        for j = i, math.min(i + CHUNK - 1, #toInsert) do
            local e = toInsert[j]
            values[#values + 1] = '(?, ?, ?, ?, ?, 1, 1, NULL, ?)'
            for k = 1, 6 do params[#params + 1] = e[k] end
        end
        local okIns, err = pcall(MySQL.query.await,
            'INSERT IGNORE INTO houses_furniture_list (model, label, price, deliverySize, tag, isOutdoor, isIndoor, interactableName, metadata) VALUES '
            .. table.concat(values, ','), params)
        if not okIns then
            print('[YouTool VMS] registration chunk failed: ' .. tostring(err))
            return nil
        end
    end
    for _, rp in ipairs(toReprice) do
        pcall(MySQL.query.await,
            'UPDATE houses_furniture_list SET price = ? WHERE model = ?', rp)
    end

    print(('[YouTool VMS] catalog: +%d registered, %d repriced (%d already present)')
        :format(#toInsert, #toReprice, present))
    return { inserted = #toInsert, repriced = #toReprice, present = present }
end

-- ----------------------------------------------------------------
-- Add flow: per-model pre-trim (friendly), one bulk call, reason-mapped
-- backstop, retry once on already_updating, trim+retry once on
-- reached_furniture_limit (no GetFurnitureLimit export — the failure
-- response carries data.limit, which is all we need).
-- ----------------------------------------------------------------
local REASON_MSG = {
    environment                   = 'housing_vms_environment',
    already_updating              = 'housing_vms_busy',
    wrong_delivery_time           = 'housing_vms_delivery_time',
    model_is_not_available        = 'housing_vms_model_unavailable',
    reached_furniture_limit       = 'housing_vms_limit',
    reached_furniture_model_limit = 'housing_vms_model_limit',
    property_not_found            = 'housing_property_not_found',
}

local function msgFor(reason, data)
    local msg = REASON_MSG[reason] and loc(REASON_MSG[reason])
        or loc('housing_vms_refused', tostring(reason))
    if reason == 'reached_furniture_limit' and type(data) == 'table' and data.limit then
        msg = loc('housing_vms_limit_n', tostring(data.limit))
    end
    return msg
end

-- Authoritative furniture count = DB rows. GetProperty's furniture field
-- lags behind stash inserts, and vms's add can partially insert on BOTH
-- success and failure paths (observed live 2026-07-30) — so row deltas are
-- the only truthful accounting for refund math.
local function countRows(houseId)
    local ok, n = pcall(MySQL.scalar.await,
        'SELECT COUNT(*) FROM houses_furniture WHERE house_id = ?',
        { tonumber(houseId) or houseId })
    if not ok then return nil end
    return tonumber(n) or 0
end

-- Rows per model in the property, so the caller can be told WHICH items landed
-- (billing must follow the delivered items, not just how many). nil on SQL error.
local function countByModel(houseId)
    local ok, rows = pcall(MySQL.query.await,
        'SELECT model, COUNT(*) AS n FROM houses_furniture WHERE house_id = ? GROUP BY model',
        { tonumber(houseId) or houseId })
    if not ok or type(rows) ~= 'table' then return nil end
    local out = {}
    for _, r in ipairs(rows) do out[r.model] = tonumber(r.n) or 0 end
    return out
end

-- Max deliverable count for a model given per-model limits. The check export
-- only answers reached/not-reached, so count down from the wanted amount
-- (cart quantities are small — bounded work).
local function maxForModel(furniture, model, want)
    local allowed = want
    while allowed > 0 do
        local ok, reached = pcall(function()
            return exports[RESOURCE]:CheckFurnitureModelLimit(furniture, model, allowed)
        end)
        if not ok then return want end -- export unavailable/crashed: don't pre-trim on it
        if reached ~= true then return allowed end
        allowed = allowed - 1
    end
    return 0
end

local function callAddRaw(houseId, models)
    return exports[RESOURCE]:AddMultipleFurniture(tonumber(houseId) or houseId, models, {
        checkEnvironment = true, checkUpdatingStatus = true,
    })
end

local function addInternal(identifier, houseId, items)
    if not exportsReady then
        return false, 0, loc('housing_vms_outdated')
    end
    local prop, authErr = getAuthorizedProperty(identifier, houseId)
    if not prop then
        return false, 0, authErr
    end

    local furniture = prop.furniture or {}

    -- per-model pre-trim (keeps the error message specific + avoids a doomed call)
    local wantByModel, modelOrder = {}, {}
    for _, it in ipairs(items) do
        local m = it and it.model
        if m then
            if not wantByModel[m] then
                wantByModel[m] = 0
                modelOrder[#modelOrder + 1] = m
            end
            wantByModel[m] = wantByModel[m] + 1
        end
    end
    local maxByModel = {}
    for _, m in ipairs(modelOrder) do
        maxByModel[m] = maxForModel(furniture, m, wantByModel[m])
    end

    -- build the send list in cart order
    local models, usedByModel = {}, {}
    for _, it in ipairs(items) do
        local m = it and it.model
        if m then
            local used = usedByModel[m] or 0
            if used < (maxByModel[m] or 0) then
                usedByModel[m] = used + 1
                models[#models + 1] = m
            end
        end
    end

    if #models == 0 then
        return false, 0, loc(REASON_MSG.reached_furniture_model_limit)
    end

    local requested = 0
    for _, it in ipairs(items) do
        if it and it.model then requested = requested + 1 end
    end

    local rowsBefore = countRows(houseId)
    local byModelBefore = countByModel(houseId)

    -- Run the call loop; delivered is settled AFTERWARDS from the DB delta,
    -- never from vms's return values (partial inserts happen on both paths).
    local failMsg = nil
    local trimmedForLimit = false
    local retriedBusy = false
    for _ = 1, 4 do -- bounded: initial + busy retry + limit-trim retry (+1 safety)
        local ok, success, data = pcall(callAddRaw, houseId, models)
        if not ok then
            failMsg = loc('housing_vms_error', tostring(success))
            break
        end
        if success == true then
            break
        end

        local reason = (type(data) == 'table' and data.reason) or 'unknown'
        if reason == 'already_updating' and not retriedBusy then
            retriedBusy = true
            Wait(1500)
        elseif reason == 'reached_furniture_limit' and not trimmedForLimit
            and type(data) == 'table' and tonumber(data.limit) and rowsBefore then
            local allowance = math.max(0, tonumber(data.limit) - rowsBefore)
            if allowance == 0 or allowance >= #models then
                failMsg = msgFor(reason, data)
                break
            end
            for i = #models, allowance + 1, -1 do
                models[i] = nil
            end
            trimmedForLimit = true
        else
            if reason == 'model_is_not_available' then
                print(('[YouTool VMS] WARNING: model "%s" missing from houses_furniture_list — registration gap')
                    :format(tostring(type(data) == 'table' and data.model or '?')))
            end
            failMsg = msgFor(reason, data)
            break
        end
    end

    -- vms commits its inserts asynchronously — give them a moment to land
    -- before reading the delta (observed lag ~100-300ms on bulk adds).
    Wait(400)
    local rowsAfter = countRows(houseId)
    local delivered
    if rowsBefore and rowsAfter then
        delivered = math.max(0, rowsAfter - rowsBefore)
        if delivered > requested then delivered = requested end
    else
        -- DB unreadable (should not happen — registration already used it):
        -- fall back to the send-list size only on an explicit success.
        delivered = failMsg and 0 or #models
    end

    -- Which items landed: per-model row gains mapped back onto the item list.
    local deliveredIdx
    local byModelAfter = byModelBefore and countByModel(houseId)
    if byModelAfter then
        local gain = {}
        for m, n in pairs(byModelAfter) do
            gain[m] = math.max(0, n - (byModelBefore[m] or 0))
        end
        deliveredIdx = {}
        for i, it in ipairs(items) do
            local m = it and it.model
            if m and (gain[m] or 0) > 0 then
                gain[m] = gain[m] - 1
                deliveredIdx[#deliveredIdx + 1] = i
            end
        end
        delivered = #deliveredIdx
    end

    Debug(('delivered %d/%d to property %s'):format(delivered, requested, tostring(houseId)))
    if delivered == 0 then
        return false, 0, failMsg or loc(REASON_MSG.reached_furniture_limit)
    end
    local note = nil
    if delivered < requested then
        note = failMsg or loc('housing_vms_partial')
    end
    return delivered == requested, delivered, note, deliveredIdx
end

function VMSHousingAdapter.AddMultipleFurniture(source, houseId, items)
    return addInternal(getIdentifier(source), houseId, items)
end

function VMSHousingAdapter.AddFurniture(source, houseId, furniture)
    local ok, count, err = addInternal(getIdentifier(source), houseId, { furniture })
    return ok and count == 1, err
end

-- ----------------------------------------------------------------
-- Verification (test harness support) — one row per item, stored or placed
-- ----------------------------------------------------------------
function VMSHousingAdapter.VerifyFurniturePlaced(source, houseId, model)
    if not houseId or not model then
        return 0, 'missing houseId or model'
    end
    local ok, count = pcall(MySQL.scalar.await,
        'SELECT COUNT(*) FROM houses_furniture WHERE house_id = ? AND model = ?',
        { tonumber(houseId) or houseId, model })
    if not ok then
        return nil, 'sql error: ' .. tostring(count)
    end
    return tonumber(count) or 0, nil
end

-- ----------------------------------------------------------------
-- Startup: probe the contract, then register the catalog
-- ----------------------------------------------------------------
CreateThread(function()
    Wait(2000) -- after adapters/init.lua detection
    -- Tolerate start-order races: if vms_housing starts after us (cfg order,
    -- manual restarts), keep watching for up to 60s instead of bailing.
    local waited = 0
    while GetResourceState(RESOURCE) ~= 'started' do
        if waited >= 60000 then return end
        Wait(1000)
        waited = waited + 1000
    end
    exportsReady = probeContract()
    if not exportsReady then
        print('^1[YouTool VMS] vms_housing build lacks the YouTool exports (AddMultipleFurniture) — update vms_housing. Furniture delivery is disabled.^7')
        return
    end
    Debug('contract probe OK')
    VMSHousingAdapter.catalogStatus = registerCatalog()   -- read by server/setup_check.lua
end)

-- ----------------------------------------------------------------
-- Battery backdoor (server-side only; used by youtool_vms_test)
-- ----------------------------------------------------------------
VMSHousingAdapter._test = {
    ready                 = function() return exportsReady end,
    propsFor              = propsFor,
    getAuthorizedProperty = getAuthorizedProperty,
    registerCatalog       = registerCatalog,
    computePrice          = computePrice,
    addForIdentifier      = addInternal,
}

Debug('Adapter loaded (exports-only, probe-gated)')
