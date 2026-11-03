local success, result = pcall(lib.load, ('custom.%s.client'):format(Config.Framework))

if not success then
    error(result, 0)
end

_G.cfr = result --[[@as ClientFramework]]

---@param msg string
---@param type 'info' | 'error' | 'success'
function Notification(msg, type)
    SendReactMessage('notification', {
        msg = msg,
        type = type
    })
end

RegisterNetEvent('mlocreator:notification', Notification)

-- Fallback only. Declaring this unconditionally would replace the adapter's own
-- implementation, since the adapter is loaded above — which is how a framework
-- that does define reloadSkin ended up doing nothing at all.
if not cfr.reloadSkin then
    ---@diagnostic disable-next-line: duplicate-set-field
    function cfr:reloadSkin()
        -- Standalone, or a framework whose adapter does not implement it.
    end
end

print('^2[INFO]^7 Successfully loaded the framework.', Config.Framework)
