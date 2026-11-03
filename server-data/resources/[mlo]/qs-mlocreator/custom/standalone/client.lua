--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}

function framework:getPlayerData()
    return {}
end

function framework:getIdentifier()
    return nil
end

function framework:getJobName()
    return 'unemployed'
end

function framework:getJobGrade()
    return 0
end

return framework
