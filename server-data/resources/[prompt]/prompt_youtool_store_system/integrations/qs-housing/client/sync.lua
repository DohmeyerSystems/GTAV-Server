--[[
    qs-housing client sync

    Catalog registration moved to server-side (see integrations/qs-housing/server/catalog_sync.lua)
    because qs-housing v5.3.19+ requires AddFurniture to be called from the
    server. This file now only handles the post-purchase decorations refresh,
    which has to run on the client.
]]

-- Load config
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

-- Refresh qs-housing decorations cache after purchase
RegisterNetEvent('youtool:client:refreshQSHousing', function()
    if GetResourceState('qs-housing') == 'started' then
        Debug('Refreshing qs-housing decorations...')
        local ok, err = pcall(function()
            exports['qs-housing']:refreshCurrentDecorations()
        end)
        if ok then
            Debug('Decorations refreshed')
        else
            Debug('Refresh failed:', tostring(err))
        end
    end
end)
