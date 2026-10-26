--[[
    YouTool Store -> RxHousing Catalog Injection

    Drop this file into RxHousing/config/furniture/.

    Reads catalog.json from prompt_youtool_store_system at runtime and
    registers all items as a single "YouTool Store" category in
    Config.Furniture so RxHousing can render and place them.

    Loaded as a shared_script (server + client) — see integration README
    for the one-line fxmanifest change required.

    ────────────────────────────────────────────────────────────────────
    Label disambiguation rule MUST stay in sync with the adapter at
    integrations/rxscripts/server/adapter.lua. Iterating catalog.items
    in array order, the first occurrence of name N keeps "N", the
    second becomes "N #2", the third "N #3", and so on.
    ────────────────────────────────────────────────────────────────────
]]

-- Lets YouTool's setup check (/youtool_setup) see that this file is installed,
-- loaded and current. Keep this block at the top.
local YOUTOOL_INSTALL = { version = 1, items = 0 }
exports('youtoolInstall', function() return YOUTOOL_INSTALL end)

local CATALOG_RESOURCE = 'prompt_youtool_store_system'
local CATALOG_PATH     = 'data/catalog.json'

local raw = LoadResourceFile(CATALOG_RESOURCE, CATALOG_PATH)
if not raw or raw == '' then
    print('[YouTool RxHousing] catalog.json not found at ' .. CATALOG_RESOURCE .. '/' .. CATALOG_PATH)
    YOUTOOL_INSTALL.error = 'catalog.json not found'
    return
end

local ok, catalog = pcall(json.decode, raw)
if not ok or type(catalog) ~= 'table' or type(catalog.items) ~= 'table' then
    print('[YouTool RxHousing] catalog.json failed to decode')
    YOUTOOL_INSTALL.error = 'catalog.json failed to decode'
    return
end

local items = {}
local seen  = {}
local count = 0

for _, item in ipairs(catalog.items) do
    if item.model and item.name then
        local base = item.name
        seen[base] = (seen[base] or 0) + 1
        local label = seen[base] == 1 and base or (base .. ' #' .. seen[base])
        local entry = {
            model        = item.model,
            price        = tonumber(item.price) or 0,
            deliveryTime = 0, -- instant — purchase already happened in YouTool
        }
        if item.image and item.image ~= '' then
            -- Cross-resource NUI URL — YouTool's fxmanifest exposes images/*.webp
            entry.image = 'nui://' .. CATALOG_RESOURCE .. '/' .. item.image
        end
        items[label] = entry
        count = count + 1
    end
end

Config = Config or {}
Config.Furniture = Config.Furniture or {}

Config.Furniture['YouTool Store'] = {
    label             = 'YouTool Store',
    icon              = 'pi-shopping-cart',
    exterior          = false,
    refundEnabled     = false, -- avoid bypassing YouTool's economy
    refundPercentage  = 0,
    items             = items,
}

YOUTOOL_INSTALL.items = count
print(('[YouTool RxHousing] registered %d items into Config.Furniture["YouTool Store"]'):format(count))
