--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}
local ESX = exports['es_extended']:getSharedObject()

RegisterNetEvent('esx:playerLoaded', function(playerData)
    PlayerData = playerData
end)

RegisterNetEvent('esx:setJob', function(jobData)
    if PlayerData then
        PlayerData.job = jobData
    end
end)

CreateThread(function()
    PlayerData = framework:getPlayerData()
end)

function framework:getPlayerData()
    return ESX.GetPlayerData()
end

function framework:getObject()
    return ESX
end

function framework:getIdentifier()
    return PlayerData?.identifier
end

function framework:getJobName()
    return PlayerData?.job?.name or 'unemployed'
end

function framework:getJobGrade()
    return PlayerData?.job?.grade or 0
end

--- The streaming flush that makes a rebuilt MLO appear also wipes the ped, so
--- without this the player is left on a blank default one. Config.Appearance
--- is detected in config/main.lua; edit this function for anything else.
function framework:reloadSkin()
    local appearance = Config.Appearance

    if appearance == 'qs-appearance' then
        TriggerEvent('qs-appearance:client:reloadSkin', true)
    elseif appearance == 'illenium-appearance' then
        TriggerEvent('illenium-appearance:client:reloadSkin')
    elseif appearance == 'fivem-appearance' then
        TriggerEvent('fivem-appearance:reloadSkin')
    elseif appearance == 'esx_skin' then
        ESX.TriggerServerCallback('esx_skin:getPlayerSkin', function(skin)
            exports['skinchanger']:LoadSkin(skin or { sex = 0 })
        end)
    else
        Warning('No appearance resource detected - the ped stays default after a build')
    end
end

return framework
