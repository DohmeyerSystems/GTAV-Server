local success, result = pcall(lib.load, ('custom.%s.server'):format(Config.Framework))

if not success then
    error(result, 0)
end

_G.sfr = result --[[@as ServerFramework]]
print('^2[INFO]^7 Successfully loaded the framework.', Config.Framework)

---@param src number
---@param msg string
---@param type 'info' | 'error' | 'success'
function Notification(src, msg, type)
    TriggerClientEvent('mlocreator:notification', src, msg, type)
end

---@param source number
---@return boolean
function IsPlayerAllowed(source)
    return sfr:playerIsAdmin(source)
end

lib.callback.register('mlocreator:hasPermission', function(source)
    return IsPlayerAllowed(source)
end)
