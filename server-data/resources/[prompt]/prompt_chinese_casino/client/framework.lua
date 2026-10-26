-- Client-side framework detection
-- Mirrors server detection for any client-side needs

ClientFW = nil
local hasOxLib = GetResourceState('ox_lib') == 'started'

CreateThread(function()
    Wait(500)

    if Config.framework ~= 'auto' then
        ClientFW = Config.framework
    elseif GetResourceState('qbx_core') == 'started' then
        ClientFW = 'qbox'
    elseif GetResourceState('qb-core') == 'started' then
        ClientFW = 'qbcore'
    elseif GetResourceState('es_extended') == 'started' then
        ClientFW = 'esx'
    else
        ClientFW = 'standalone'
    end

    if Config.debug then
        print(('[chinese_casino] Client framework: %s'):format(ClientFW))
    end
end)

-- ============================================
-- Server access check wrapper
-- ============================================

local accessResultHandler = nil

if not hasOxLib then
    RegisterNetEvent('chinese_casino:accessResult', function(allowed, reason)
        if accessResultHandler then
            accessResultHandler(allowed, reason)
            accessResultHandler = nil
        end
    end)
end

---@param cb fun(allowed: boolean, reason: string?)
function CheckElevatorAccess(cb)
    if hasOxLib then
        lib.callback('chinese_casino:canUse', false, function(allowed, reason)
            cb(allowed, reason)
        end)
    else
        accessResultHandler = cb
        TriggerServerEvent('chinese_casino:checkAccess')
    end
end
