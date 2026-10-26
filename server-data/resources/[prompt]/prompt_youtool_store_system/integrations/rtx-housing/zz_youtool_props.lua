--[[
    YouTool Store -> RTX Housing Auto-Patch
    
    Drop this file into rtx_housing/configs/ and it will automatically
    register all YouTool Store catalog props into Config.Furnitures on
    every server/client start. No existing RTX Housing files are modified.
    
    How it works:
    - Loads after furniture.lua (alphabetical: f < z)
    - Reads catalog.json from prompt_youtool_store_system via LoadResourceFile
    - Scans Config.Furnitures for already-registered objects
    - Injects any missing props into the appropriate category/subcategory
    - Also registers them in Config.FurnitureData
]]

-- Lets YouTool's setup check (/youtool_setup) see that this file is installed,
-- loaded and current. Keep this block at the top.
local YOUTOOL_INSTALL = { version = 1, items = 0 }
exports('youtoolInstall', function() return YOUTOOL_INSTALL end)

local RESOURCE_NAME = 'prompt_youtool_store_system'
local CATALOG_PATH  = 'data/catalog.json'

local CAT_MAP = {
    ["Bar & Entertainment"]     = "kitchen",
    ["Bathroom & Laundry"]      = "bathroom",
    ["Bedroom"]                 = "bedroom",
    ["Building & Doors"]        = "electronics",
    ["Commercial & Specialty"]  = "hobby",
    ["Decor & Accessories"]     = "livingroom",
    ["Dining Room"]             = "kitchen",
    ["Electronics"]             = "electronics",
    ["Garage & Workshop"]       = "hobby",
    ["Kitchen"]                 = "kitchen",
    ["Lighting"]                = "electronics",
    ["Living Room"]             = "livingroom",
    ["Miscellaneous"]           = "livingroom",
    ["Office"]                  = "office",
    ["Outdoor & Patio"]         = "outdoors",
    ["Storage"]                 = "bedroom",
}

local SUB_MAP = {
    ["Beds"]            = "beds",
    ["Sofas"]           = "sofas",
    ["Chairs"]          = "chairs",
    ["Tables"]          = "tables",
    ["Stools"]          = "stools",
    ["Sinks"]           = "sinks",
    ["Desks"]           = "desks",
    ["Rugs"]            = "rugs",
    ["Trees"]           = "trees",
    ["Audio"]           = "audio",
    ["Computers"]       = "computers",
    ["Monitors"]        = "monitors",
    ["Security"]        = "security",
    ["Fitness"]         = "fitness",

    ["Armoires & Wardrobes"]  = "wardrobes",
    ["Wardrobes"]             = "wardrobes",
    ["Clothing Storage"]      = "wardrobes",
    ["Dressers"]              = "drawers",
    ["Nightstands"]           = "drawers",
    ["Vanities"]              = "drawers",
    ["Bedding"]               = "beds",
    ["Mattresses"]            = "beds",
    ["Pillows"]               = "beds",
    ["Bedroom Chairs"]        = "stools",

    ["Bathroom Accessories"]  = "bathroomsupplies",
    ["Bathroom Storage"]      = "shelves",
    ["Towels"]                = "bathroomsupplies",
    ["Mirrors"]               = "bathroomsupplies",
    ["Laundry Baskets"]       = "laundry",
    ["Washers"]               = "laundry",
    ["Ironing"]               = "laundry",
    ["Fixtures"]              = "sinks",

    ["Appliances"]            = "kitchenappliances",
    ["Cookware"]              = "kitchenware",
    ["Utensils"]              = "kitchenware",
    ["Barware"]               = "kitchenware",
    ["Drinkware"]             = "kitchenware",
    ["Serveware"]             = "kitchenware",
    ["Tableware"]             = "kitchenware",
    ["Knives"]                = "kitchenware",
    ["Food"]                  = "kitchenware",
    ["Drinks"]                = "kitchenware",
    ["Refrigerators"]         = "refrigerators",
    ["Dining Chairs"]         = "diningchairs",
    ["Dining Tables"]         = "diningtables",
    ["Sideboards"]            = "diningtables",
    ["Scales"]                = "kitchenappliances",
    ["Bar Accessories"]       = "kitchenware",
    ["Bar Refrigeration"]     = "refrigerators",

    ["Coffee Tables"]         = "tables",
    ["Side Tables"]           = "sidetables",
    ["TV Stands"]             = "tvstands",
    ["TV Stands & Entertainment Centers"] = "tvstands",
    ["Cushions"]              = "accessories",
    ["Loungers"]              = "sunbeds",
    ["Chaises"]               = "sofas",
    ["Ottomans"]              = "chairs",
    ["Benches"]               = "chairs",
    ["Audio Equipment"]       = "audio",

    ["Filing Cabinets"]       = "shelves",
    ["Office Chairs"]         = "chairs",
    ["Supplies"]              = "officesupplies",
    ["Organization"]          = "officesupplies",
    ["Telephones"]            = "officesupplies",

    ["Outdoor Benches"]       = "outdoorseating",
    ["Outdoor Chairs"]        = "outdoorseating",
    ["Outdoor Loungers"]      = "sunbeds",
    ["Outdoor Sofas"]         = "outdoorseating",
    ["Sofas & Loveseats"]     = "outdoorseating",
    ["Umbrellas & Shades"]    = "pavilions",
    ["Grills"]                = "outdoortables",
    ["Garden Decor"]          = "flowepods",
    ["Gardening"]             = "flowepods",
    ["Gardening Tools"]       = "flowepods",
    ["Barriers"]              = "stones",
    ["Traffic Control"]       = "stones",
    ["Mailboxes"]             = "outdoorseating",
    ["Sporting Goods"]        = "beach",

    ["Cameras"]               = "security",
    ["Mice"]                  = "computers",
    ["Electronics"]           = "houseadditions",

    ["Ceiling Lights"]        = "ceilinglights",
    ["Floor Lamps"]           = "floorlights",
    ["Table Lamps"]           = "walllights",
    ["Outdoor Lights"]        = "floorlights",
    ["Night Lights"]          = "walllights",
    ["Pendant Lights"]        = "ceilinglights",
    ["Specialty Lighting"]    = "floorlights",
    ["Studio Lighting"]       = "floorlights",
    ["Lighting"]              = "ceilinglights",

    ["Art"]                   = "arts",
    ["Wall Art"]              = "arts",
    ["Sculptures"]            = "accessories",
    ["Figurines"]             = "accessories",
    ["Plants"]                = "flowepods",
    ["Flowers"]               = "flowepods",
    ["Vases"]                 = "accessories",
    ["Clocks"]                = "clocks",
    ["Trophies"]              = "accessories",
    ["Collectibles"]          = "accessories",
    ["Accessories"]           = "accessories",
    ["Decor"]                 = "accessories",
    ["Personal"]              = "accessories",
    ["Smoking"]               = "accessories",
    ["Novelty Items"]         = "accessories",
    ["Bags"]                  = "accessories",
    ["Trays"]                 = "accessories",

    ["Workbenches"]           = "mechanic",
    ["Tools"]                 = "mechanic",
    ["Hand Tools"]            = "mechanic",
    ["Tool Storage"]          = "mechanic",
    ["Tool Sets"]             = "mechanic",
    ["Automotive"]            = "mechanic",
    ["Equipment"]             = "mechanic",
    ["Electrical Tools"]      = "mechanic",
    ["Electrical"]            = "electricals",
    ["Air Tools"]             = "mechanic",
    ["Axes & Hatchets"]       = "mechanic",
    ["Fuel Containers"]       = "mechanic",
    ["Ladders"]               = "mechanic",
    ["Painting"]              = "mechanic",
    ["Painting Supplies"]     = "mechanic",
    ["Paints"]                = "mechanic",
    ["Saws"]                  = "mechanic",
    ["Shelving & Racks"]      = "mechanic",
    ["Tools & Equipment"]     = "mechanic",

    ["Weight Training"]       = "fitness",
    ["Weightlifting"]         = "fitness",
    ["Weight Racks"]          = "fitness",
    ["Exercise Equipment"]    = "fitness",
    ["Exercise Mats"]         = "fitness",
    ["Arcade Machines"]       = "customertables",
    ["Games"]                 = "customertables",
    ["Entertainment"]         = "customertables",
    ["Vending Machines"]      = "houseadditions",

    ["Boxes & Crates"]        = "drawers",
    ["Barrels"]               = "drawers",
    ["Lockers"]               = "drawers",
    ["Shelving"]              = "shelves",
    ["Storage"]               = "drawers",
    ["Bags & Baskets"]        = "drawers",
    ["Baskets"]               = "drawers",
    ["Bottles"]               = "drawers",
    ["Buckets & Bins"]        = "drawers",
    ["Jars"]                  = "drawers",
    ["Miscellaneous"]         = "accessories",
    ["Sacks"]                 = "drawers",
    ["Suitcases"]             = "drawers",
    ["Tins"]                  = "drawers",
    ["Tool Boxes"]            = "mechanic",
    ["Tubes"]                 = "drawers",
    ["Tubs"]                  = "drawers",

    ["Doors"]                 = "houseadditions",
    ["Walls"]                 = "houseadditions",
    ["Coat Racks"]            = "accessories",
    ["Building Materials"]    = "houseadditions",

    ["Cleaning"]              = "vacuumcleaners",
    ["Cleaning Supplies"]     = "vacuumcleaners",
    ["Dusting"]               = "vacuumcleaners",
    ["Trash & Recycling"]     = "trashcans",
    ["Trash Cans"]            = "trashcans",
    ["Waste Disposal"]        = "trashcans",
    ["Fire Safety"]           = "houseadditions",
    ["First Aid"]             = "officesupplies",
    ["Medical Supplies"]      = "officesupplies",
    ["Mobility Aids"]         = "accessories",
    ["Products"]              = "accessories",
    ["Sports Equipment"]      = "fitness",
    ["Golf Equipment"]        = "fitness",
    ["Balls"]                 = "fitness",
    ["Bats"]                  = "fitness",
    ["Bins"]                  = "trashcans",
    ["Carts"]                 = "mechanic",
    ["Counters"]              = "barcounters",
    ["Furniture"]             = "tables",
    ["Art Supplies"]          = "officesupplies",

    ["Ashtrays"]              = "accessories",
    ["Bongs"]                 = "accessories",
    ["Chemicals"]             = "accessories",
    ["Drugs"]                 = "accessories",
    ["Glassware"]             = "kitchenware",
    ["Misc"]                  = "accessories",
    ["Powders"]               = "accessories",
    ["Toys"]                  = "accessories",
    ["Training"]              = "fitness",

    ["Fans"]                  = "houseadditions",
    ["Dining"]                = "diningtables",
    ["Building Materials"]    = "houseadditions",
}

local DEFAULT_SUB = {
    bedroom     = "accessories",
    livingroom  = "accessories",
    kitchen     = "kitchenware",
    bathroom    = "bathroomsupplies",
    office      = "officesupplies",
    hobby       = "customertables",
    outdoors    = "outdoorseating",
    electronics = "houseadditions",
}

local STORAGE_SUBS = {
    ["Wardrobes"]         = true,
    ["Armoires & Wardrobes"] = true,
    ["Clothing Storage"]  = true,
    ["Drawers"]           = true,
    ["Dressers"]          = true,
    ["Nightstands"]       = true,
    ["Filing Cabinets"]   = true,
    ["Lockers"]           = true,
    ["Shelving"]          = true,
    ["Shelving & Racks"]  = true,
    ["Bathroom Storage"]  = true,
    ["Storage"]           = true,
    ["Boxes & Crates"]    = true,
    ["Tool Storage"]      = true,
    ["Tool Boxes"]        = true,
    ["Refrigerators"]     = true,
    ["Bar Refrigeration"] = true,
    ["Baskets"]           = true,
    ["Bags & Baskets"]    = true,
    ["Suitcases"]         = true,
    ["Barrels"]           = true,
    ["Tubs"]              = true,
    ["Organization"]      = true,
    ["Vanities"]          = true,
}

local function ensureSubcategory(catKey, subKey, subLabel)
    local cat = Config.Furnitures[catKey]
    if not cat then return end
    if not cat.subcategory then cat.subcategory = {} end
    if not cat.subcategory[subKey] then
        cat.subcategory[subKey] = {
            label   = subLabel or subKey,
            objects = {},
        }
    end
    if not cat.subcategory[subKey].objects then
        cat.subcategory[subKey].objects = {}
    end
end

local function collectExisting()
    local set = {}
    if not Config.Furnitures then return set end
    for _, cat in pairs(Config.Furnitures) do
        if cat.subcategory then
            for _, sub in pairs(cat.subcategory) do
                if sub.objects then
                    for _, obj in ipairs(sub.objects) do
                        if obj.object then
                            set[obj.object:lower()] = true
                        end
                    end
                end
            end
        end
    end
    return set
end

local function patchFurnitures()
    local raw = LoadResourceFile(RESOURCE_NAME, CATALOG_PATH)
    if not raw then
        print('[YouTool RTX Patch] catalog.json not found — is ' .. RESOURCE_NAME .. ' started?')
        YOUTOOL_INSTALL.error = 'catalog.json not found'
        return
    end

    local ok, catalog = pcall(json.decode, raw)
    if not ok or not catalog or not catalog.items then
        print('[YouTool RTX Patch] Failed to parse catalog.json')
        YOUTOOL_INSTALL.error = 'catalog.json failed to decode'
        return
    end

    if not Config.Furnitures then
        print('[YouTool RTX Patch] Config.Furnitures not loaded yet — make sure this file loads after furniture.lua')
        YOUTOOL_INSTALL.error = 'loaded before furniture.lua'
        return
    end

    local existing = collectExisting()
    local added = 0

    for _, item in ipairs(catalog.items) do
        local model = item.model or ''
        if model:sub(1, 14) == 'i45pt_youtool_' then
            model = model:sub(15)
        end

        if not existing[model:lower()] then
            local catKey = CAT_MAP[item.category] or 'livingroom'
            local subKey = SUB_MAP[item.subcategory] or DEFAULT_SUB[catKey] or 'accessories'

            ensureSubcategory(catKey, subKey, item.subcategory)

            local objects = Config.Furnitures[catKey].subcategory[subKey].objects
            objects[#objects + 1] = {object = model}
            existing[model:lower()] = true

            if Config.FurnitureData and not Config.FurnitureData[model] then
                local price = item.price or 100
                if STORAGE_SUBS[item.subcategory] then
                    Config.FurnitureData[model] = {
                        price        = price,
                        interactable     = true,
                        interactabletype = "storage",
                        interactabletext = "You can store items inside",
                    }
                else
                    Config.FurnitureData[model] = {
                        price        = price,
                        interactable = false,
                    }
                end
            end

            added = added + 1
        end
    end

    YOUTOOL_INSTALL.items, YOUTOOL_INSTALL.checked = added, #catalog.items
    print('[YouTool RTX Patch] Injected ' .. added .. ' props into Config.Furnitures (' .. #catalog.items .. ' catalog items checked)')
end

patchFurnitures()
