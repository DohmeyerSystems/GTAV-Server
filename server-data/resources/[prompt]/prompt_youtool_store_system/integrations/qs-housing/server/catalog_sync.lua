--[[
    qs-housing Catalog Sync (server-side)

    qs-housing v5.3.19+ moved its `AddFurniture(category, item)` registration
    export from client to server. Calling from the client throws:
        ^1HOUSING ERROR:^0 AddFurniture ::: This export is moved to server side.

    The items still register (qs falls back), but the warning fires once per
    catalog item — 2112 spammed lines at boot. Migrating to server-side here.

    Older qs-housing builds (< v5.3.19) accepted client-side calls; if you're
    on those, this server export call simply errors out (handled by pcall) and
    you can put the old client/sync.lua back. We require v5.3.19+ in the
    integration README.
]]

-- Load integration config
local Config = {}
local configFile = LoadResourceFile(GetCurrentResourceName(), 'integrations/qs-housing/client/config.lua')
if configFile then
    local fn = load(configFile)
    if fn then Config = fn() or {} end
end
if Config.enabled == false then return end

local function Debug(...)
    if Config.debug then
        print('[YouTool QS-Housing]', ...)
    end
end

local function Log(...)
    print('[YouTool QS-Housing]', ...)
end

-- Category mapping: YouTool catalog category → qs-housing furniture category
local CategoryMap = {
    ['chair'] = 'chair', ['seat'] = 'chair',
    ['sofa'] = 'sofa', ['couch'] = 'couch',
    ['desk'] = 'pc-table', ['pc'] = 'pc-table', ['computer'] = 'pc-table',
    ['coffee'] = 'couchtable',
    ['table'] = 'table',
    ['bedside'] = 'bedsidetable', ['nightstand'] = 'bedsidetable',
    ['bed'] = 'bed',
    ['wardrobe'] = 'wardrobe', ['closet'] = 'wardrobe',
    ['carpet'] = 'carpet', ['rug'] = 'carpet',
    ['fridge'] = 'fridge', ['refrigerator'] = 'fridge',
    ['oven'] = 'oven', ['stove'] = 'oven',
    ['microwave'] = 'microwave',
    ['sink'] = 'sink',
    ['cabinet'] = 'hangingcabinets', ['shelf'] = 'hangingcabinets',
    ['toilet'] = 'toilet',
    ['shower'] = 'shower', ['bath'] = 'shower',
    ['mirror'] = 'mirror',
    ['wash'] = 'washingmachine',
    ['tv'] = 'tv', ['television'] = 'tv', ['screen'] = 'tv', ['monitor'] = 'tv',
    ['laptop'] = 'laptop',
    ['camera'] = 'camera',
    ['lamp'] = 'lamp', ['light'] = 'lamp',
    ['plant'] = 'plant', ['flower'] = 'plant',
    ['painting'] = 'painting', ['picture'] = 'painting', ['art'] = 'painting', ['poster'] = 'painting',
    ['tree'] = 'tree',
    ['bush'] = 'bushes',
}

local function GetQSCategory(youToolCategory)
    if not youToolCategory then return Config.defaultCategory or 'decals' end
    local cat = string.lower(youToolCategory)
    for keyword, qsCategory in pairs(CategoryMap) do
        if cat:find(keyword) then return qsCategory end
    end
    return Config.defaultCategory or 'decals'
end

local function GetImageUrl(imagePath)
    if not Config.imagesEnabled then return '' end
    if not imagePath or imagePath == '' then return '' end
    local filename = imagePath:match("([^/]+)$")
    if not filename then return '' end
    return (Config.imagePath or '') .. filename
end

CreateThread(function()
    Wait(Config.syncDelay or 5000)

    if GetResourceState('qs-housing') ~= 'started' then
        Debug('qs-housing not running, skipping sync')
        return
    end

    local catalogData = LoadResourceFile(GetCurrentResourceName(), 'data/catalog.json')
    if not catalogData then
        Log('ERROR: Could not load catalog.json')
        return
    end

    local catalog = json.decode(catalogData)
    if not catalog or not catalog.items then
        Log('ERROR: Invalid catalog format')
        return
    end

    Log('Syncing', #catalog.items, 'items to qs-housing (server-side)...')

    local addedCount, errorCount = 0, 0
    for _, item in ipairs(catalog.items) do
        local category = GetQSCategory(item.category)
        local itemData = {
            ['img']         = GetImageUrl(item.image),
            ['object']      = item.model,
            ['price']       = item.price or 100,
            ['label']       = item.name or item.model,
            ['description'] = item.description or loc('housing_qs_item_desc', item.name or item.model),
            ['colorlabel']  = loc('housing_qs_color_default'),
            ['colors']      = {},
        }

        local ok, err = pcall(function()
            exports['qs-housing']:AddFurniture(category, itemData)
        end)
        if ok then
            addedCount = addedCount + 1
        else
            errorCount = errorCount + 1
            if errorCount <= 3 then Log('Failed:', item.model, '-', tostring(err)) end
        end
    end

    Log(('Sync complete: %d items registered, %d failed'):format(addedCount, errorCount))
end)
