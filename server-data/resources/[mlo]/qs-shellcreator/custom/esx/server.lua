--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}
local ESX = exports['es_extended']:getSharedObject()

function framework:playerIsAdmin(source)
    local player = ESX.GetPlayerFromId(source)
    if not player then return false end
    return player.getGroup() == 'admin' or player.getGroup() == 'superadmin'
end

function framework:getIdentifier(source)
    local player = ESX.GetPlayerFromId(source)
    if not player then return end
    return player?.identifier
end

return framework
