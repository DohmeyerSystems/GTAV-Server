--[[
    Hi dear customer or developer, here you can fully configure your server's
    framework or you could even duplicate this file to create your own framework.

    If you do not have much experience, we recommend you download the base version
    of the framework that you use in its latest version and it will work perfectly.
]]

local framework = {}

function framework:getIdentifier(source)
    for _, v in pairs(GetPlayerIdentifiers(source)) do
        if string.match(v, 'license:') then
            local identifier = string.gsub(v, 'license:', '')
            return identifier
        end
    end
    return nil
end

function framework:playerIsAdmin(source)
    return IsPlayerAceAllowed(source, 'command')
end

return framework
