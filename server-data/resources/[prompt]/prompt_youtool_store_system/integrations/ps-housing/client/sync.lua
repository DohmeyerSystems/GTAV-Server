--[[
    ps-housing Client Integration
    
    This file is intentionally minimal.
    
    YouTool furniture is NOT added to ps-housing's shop catalog.
    Instead:
    1. Player buys from YouTool Store (tablet)
    2. Server adapter adds items to property's furnitures in database
    3. Player enters property → opens Furniture Menu → sees purchased items
    4. Player places items using ps-housing's decorator
    
    The server adapter (integrations/ps-housing/server/adapter.lua) handles everything.
]]

-- Load config
local PSConfig = {}
local configFile = LoadResourceFile(GetCurrentResourceName(), 'integrations/ps-housing/client/config.lua')
if configFile then
    local fn = load(configFile)
    if fn then PSConfig = fn() or {} end
end

-- Check if enabled
if PSConfig.enabled == false then
    return
end

local function Debug(...)
    if PSConfig.debug then
        print('[YouTool PS-Housing]', ...)
    end
end

-- Just log that integration is active
CreateThread(function()
    if GetResourceState('ps-housing') == 'started' then
        print('[YouTool PS-Housing] Integration active - purchases go directly to property storage')
        Debug('ps-housing detected, server adapter will handle furniture delivery')
    else
        Debug('ps-housing not running')
    end
end)
