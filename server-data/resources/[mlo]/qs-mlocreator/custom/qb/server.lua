--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}
local QBCore = exports['qb-core']:GetCoreObject()

function framework:getPlayerFromId(source)
    return QBCore.Functions.GetPlayer(source)
end

function framework:getIdentifier(source)
    local player = self:getPlayerFromId(source)
    if not player then return end
    return player.PlayerData.citizenid
end

function framework:playerIsAdmin(source)
    return QBCore.Functions.HasPermission(source, 'god')
        or IsPlayerAceAllowed(source, 'command')
        or QBCore.Functions.HasPermission(source, 'admin')
end

return framework
