--[[
    YouTool Store -> brutal_housing Catalog Injection

    Drop this file into brutal_housing/configs/.

    Reads catalog.json from prompt_youtool_store_system at runtime and
    appends a single 'YouTool Store' category to brutal's Config.Furnitures
    so brutal_housing's client+server validators accept all YouTool models.

    brutal silently drops models not in Config.Furnitures, which is why
    bulk YouTool purchases were vanishing without this file.

    fxmanifest.lua of brutal_housing must load this AFTER `configs/furnitures.lua`
    in BOTH the client_scripts AND server_scripts blocks. See integration README.
]]

-- Lets YouTool's setup check (/youtool_setup) see that this file is installed,
-- loaded and current. Keep this block at the top.
local YOUTOOL_INSTALL = { version = 2, items = 0 }
exports('youtoolInstall', function() return YOUTOOL_INSTALL end)

local CATALOG_RESOURCE = 'prompt_youtool_store_system'
local CATALOG_PATH     = 'data/catalog.json'
local CATEGORY_NAME    = 'YouTool Store'

local raw = LoadResourceFile(CATALOG_RESOURCE, CATALOG_PATH)
if not raw or raw == '' then
    print('[YouTool brutal_housing] catalog.json not found at ' .. CATALOG_RESOURCE .. '/' .. CATALOG_PATH)
    YOUTOOL_INSTALL.error = 'catalog.json not found'
    return
end

local ok, catalog = pcall(json.decode, raw)
if not ok or type(catalog) ~= 'table' or type(catalog.items) ~= 'table' then
    print('[YouTool brutal_housing] catalog.json failed to decode')
    YOUTOOL_INSTALL.error = 'catalog.json failed to decode'
    return
end

Config = Config or {}
Config.Furnitures = Config.Furnitures or {}

-- brutal's addFurniture stores one entry per listing of the model, so a model
-- listed twice is delivered twice. Only register models brutal does not already
-- ship, and each of those once. brutal's variants (`options` of an object) are
-- listings too: v1 missed them, and those models arrived twice.
local seen = {}
for _, cat in ipairs(Config.Furnitures) do
    for _, obj in ipairs(cat.objects or {}) do
        if obj.model then seen[obj.model] = true end
        for _, opt in ipairs(obj.options or {}) do
            if opt.model then seen[opt.model] = true end
        end
    end
end

local objects = {}
local count, skipped = 0, 0
for _, item in ipairs(catalog.items) do
    if item.model then
        if seen[item.model] then
            skipped = skipped + 1
        else
            seen[item.model] = true
            objects[#objects + 1] = {
                model = item.model,
                price = tonumber(item.price) or 0,
            }
            count = count + 1
        end
    end
end

table.insert(Config.Furnitures, {
    category = CATEGORY_NAME,
    objects = objects,
})

YOUTOOL_INSTALL.items, YOUTOOL_INSTALL.skipped = count, skipped
print(('[YouTool brutal_housing] registered %d items into Config.Furnitures["%s"] (%d already in brutal or duplicated, skipped)'):format(count, CATEGORY_NAME, skipped))
