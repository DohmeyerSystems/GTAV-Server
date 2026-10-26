-- ============================================================
-- client/profile.lua — Player profile display
-- /pokerprofile opens your own profile card
-- Also supports viewing other players' profiles at the table
-- Gated behind Config.Profile.enabled
-- ============================================================

if not Config.Profile or not Config.Profile.enabled then return end

local profileOpen = false

-------------------------------------------------
-- Open / Close
-------------------------------------------------
local function showProfile()
    TriggerServerEvent('prompt_poker:server:getProfile')
end

local function closeProfile()
    if not profileOpen then return end
    profileOpen = false
    SendNUIMessage({ action = 'profile:hide' })
    SetNuiFocus(false, false)
end

-------------------------------------------------
-- Commands
-------------------------------------------------
RegisterCommand('pokerprofile', function()
    if profileOpen then
        closeProfile()
    else
        showProfile()
    end
end, false)

-------------------------------------------------
-- View another player's profile (called from game NUI)
-------------------------------------------------
RegisterNUICallback('profile:viewPlayer', function(data, cb)
    local targetSrc = tonumber(data.serverId)
    if not targetSrc then
        cb({ ok = false })
        return
    end
    TriggerServerEvent('prompt_poker:server:getPlayerProfile', targetSrc)
    cb({ ok = true })
end)

RegisterNUICallback('profile:closed', function(_, cb)
    profileOpen = false
    SetNuiFocus(false, false)
    cb({ ok = true })
end)

-------------------------------------------------
-- Server sends profile data → show NUI
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:showProfile', function(data, isOwn)
    if not data then return end
    profileOpen = true
    SendNUIMessage({
        action = 'profile:show',
        data   = data,
        isOwn  = isOwn,
    })
    SetNuiFocus(true, true)
end)

-------------------------------------------------
-- Cleanup
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    closeProfile()
end)
