--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}
local QBCore = exports['qb-core']:GetCoreObject()

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = framework:getPlayerData()
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(jobData)
    if PlayerData then
        PlayerData.job = jobData
    end
end)

CreateThread(function()
    PlayerData = framework:getPlayerData()
end)

function framework:getPlayerData()
    return QBCore.Functions.GetPlayerData()
end

function framework:getObject()
    return QBCore
end

function framework:getIdentifier()
    return PlayerData?.citizenid
end

function framework:getJobName()
    return PlayerData?.job?.name or 'unemployed'
end

function framework:getJobGrade()
    return PlayerData?.job?.grade?.level or 0
end

function framework:reloadSkin()
    local appearance = Config.Appearance

    if appearance == 'qs-appearance' then
        TriggerEvent('qs-appearance:client:reloadSkin', true)
    elseif appearance == 'illenium-appearance' then
        TriggerEvent('illenium-appearance:client:reloadSkin')
    elseif appearance == 'fivem-appearance' then
        TriggerEvent('fivem-appearance:reloadSkin')
    elseif appearance == 'qb-clothing' then
        TriggerServerEvent('qb-clothing:loadPlayerSkin')
    elseif appearance == 'qb-clothes' then
        TriggerServerEvent('qb-clothes:loadPlayerSkin')
    else
        Warning('No appearance resource detected - the ped stays default after a build')
    end
end

return framework
