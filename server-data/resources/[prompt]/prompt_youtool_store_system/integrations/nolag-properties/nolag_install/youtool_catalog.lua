--[[
    YouTool Store - Furniture Catalog Registration
    
    This file registers all YouTool catalog items into nolag_properties' FurnitureConfig
    so that AddStoredFurniture can validate and accept them.
    
    It reads catalog.json from prompt_youtool_store_system and inserts items
    using InsertFurnitureCategory + InsertFurniture.
    
    INSTALLATION: Copy this file to nolag_properties/custom/furniture/
    It will be auto-loaded by nolag's fxmanifest (custom/furniture/*.lua pattern).
]]

-- Lets YouTool's setup check (/youtool_setup) see that this file is installed,
-- loaded and current. Keep this block at the top.
local YOUTOOL_INSTALL = { version = 1, items = 0 }
exports('youtoolInstall', function() return YOUTOOL_INSTALL end)

CreateThread(function()
    -- Wait until YouTool resource is started (handles boot-order race
    -- where nolag_properties loads before prompt_youtool_store_system).
    -- Cap at 60s so a typo'd resource name doesn't poll forever.
    local waited = 0
    while GetResourceState('prompt_youtool_store_system') ~= 'started' do
        if waited >= 60000 then
            print('[YouTool x NoLag] prompt_youtool_store_system not started after 60s — registration skipped')
            YOUTOOL_INSTALL.error = 'YouTool not started within 60 s'
            return
        end
        Wait(500)
        waited = waited + 500
    end

    -- Give nolag itself a moment to finish initializing FurnitureConfig
    Wait(1000)

    -- Create YouTool category
    InsertFurnitureCategory("youtool", "YouTool Store", "")
    Wait(500)
    
    -- Load catalog from YouTool resource
    local catalogData = LoadResourceFile('prompt_youtool_store_system', 'data/catalog.json')
    if not catalogData then
        print('[YouTool x NoLag] ERROR: Could not load catalog.json from prompt_youtool_store_system')
        YOUTOOL_INSTALL.error = 'catalog.json not found'
        return
    end
    
    local catalog = json.decode(catalogData)
    if not catalog or not catalog.items then
        print('[YouTool x NoLag] ERROR: Invalid catalog format')
        YOUTOOL_INSTALL.error = 'catalog.json failed to decode'
        return
    end
    
    -- Category mapping: YouTool category → nolag FurnitureConfig key
    local categoryMap = {
        ['sofas'] = 'sofas',
        ['sofa'] = 'sofas',
        ['chairs'] = 'chairs',
        ['chair'] = 'chairs',
        ['office chairs'] = 'chairs',
        ['coffee tables'] = 'tables',
        ['dining tables'] = 'tables',
        ['tables'] = 'tables',
        ['desks'] = 'tables',
        ['beds'] = 'beds',
        ['bed'] = 'beds',
        ['living room'] = 'sofas',
        ['shelving'] = 'storage',
        ['storage'] = 'storage',
        ['sideboards'] = 'storage',
        ['wardrobes'] = 'wardrobes',
        ['kitchen'] = 'kitchen',
        ['appliances'] = 'kitchen',
        ['tableware'] = 'kitchen',
        ['drinks'] = 'kitchen',
        ['bathroom & laundry'] = 'bathroom',
        ['bathroom accessories'] = 'bathroom',
        ['bathroom storage'] = 'bathroom',
        ['sinks'] = 'sinks',
        ['electronics'] = 'electronics',
        ['computers'] = 'electronics',
        ['lighting'] = 'lightning',
        ['floor lamps'] = 'lightning',
        ['table lamps'] = 'lightning',
        ['decor & accessories'] = 'decals',
        ['plants'] = 'plants',
        ['vases'] = 'decals',
        ['sculptures'] = 'decals',
        ['wall art'] = 'decals',
        ['paintings'] = 'decals',
        ['garage & workshop'] = 'misc',
        ['tools'] = 'misc',
        ['bar & entertainment'] = 'misc',
        ['office'] = 'misc',
    }
    
    local function getNolagCategory(category, subcategory)
        if subcategory then
            local sub = string.lower(subcategory)
            if categoryMap[sub] then return categoryMap[sub] end
        end
        if category then
            local cat = string.lower(category)
            if categoryMap[cat] then return categoryMap[cat] end
        end
        return nil -- will go to youtool category
    end
    
    -- Group items by target category
    local grouped = {}
    local youtoolItems = {}
    
    for _, item in ipairs(catalog.items) do
        local nolagCat = getNolagCategory(item.category, item.subcategory)
        local price = tonumber(item.price) or 100
        local label = item.name or item.model
        local bg    = 'rgba(59, 130, 246, 0.15)'

        -- nolag's `GetFurnitureDataFromObject` looks up the model inside each
        -- entry's `group_items` array — NOT at the top level. Items without
        -- `group_items` are silently skipped by the validator (this is why
        -- our earlier injection only got ~66% of items accepted).
        -- For single-variant items we mirror the entry as a 1-element group.
        local furnitureItem = {
            ['object']     = item.model,
            ['price']      = price,
            ['label']      = label,
            ['background'] = bg,
            ['group_items'] = {
                { ['object'] = item.model, ['price'] = price, ['label'] = label, ['background'] = bg },
            },
        }

        -- Always add to YouTool category
        youtoolItems[#youtoolItems + 1] = furnitureItem

        -- Also add to matching nolag category if it exists
        if nolagCat and FurnitureConfig.Furniture[nolagCat] then
            if not grouped[nolagCat] then
                grouped[nolagCat] = {}
            end
            grouped[nolagCat][#grouped[nolagCat] + 1] = furnitureItem
        end
    end
    
    -- Insert into YouTool category
    if FurnitureConfig.Furniture.youtool and #youtoolItems > 0 then
        InsertFurniture(FurnitureConfig.Furniture.youtool, youtoolItems)
    end
    
    -- Insert into existing nolag categories
    local existingCount = 0
    for cat, items in pairs(grouped) do
        local ok = pcall(function()
            InsertFurniture(FurnitureConfig.Furniture[cat], items)
        end)
        if ok then
            existingCount = existingCount + #items
        end
    end
    
    YOUTOOL_INSTALL.items = #youtoolItems + existingCount
    print(('[YouTool x NoLag] Registered %d items in YouTool category, %d in existing categories'):format(#youtoolItems, existingCount))
end)
