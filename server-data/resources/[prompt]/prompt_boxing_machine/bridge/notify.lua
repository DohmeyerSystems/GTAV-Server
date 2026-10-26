-- ════════════════════════════════════════════════════════════════════════════
--  NOTIFY BRIDGE (OPEN, client). 'auto' prefers ox_lib's style via its net
--  event (works without @ox_lib/init.lua), then qb, then esx, then native.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

local mode
local function resolve()
    if mode then return mode end
    local m = Config.notify or 'auto'
    if m ~= 'auto' then mode = m return mode end
    if GetResourceState('ox_lib') == 'started' then mode = 'ox_lib'
    elseif GetResourceState('qb-core') == 'started' then mode = 'qb'
    elseif GetResourceState('es_extended') == 'started' then mode = 'esx'
    else mode = 'native' end
    return mode
end

function Notify(msg, kind)
    kind = kind or 'inform'
    local m = resolve()
    if m == 'custom' and CustomNotify then
        local ok = pcall(CustomNotify, msg, kind)
        if ok then return end
    elseif m == 'ox_lib' then
        TriggerEvent('ox_lib:notify', { description = msg, type = kind })
        return
    elseif m == 'qb' then
        TriggerEvent('QBCore:Notify', msg, kind == 'inform' and 'primary' or kind)
        return
    elseif m == 'esx' then
        TriggerEvent('esx:showNotification', msg)
        return
    end
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false, true)
end

RegisterNetEvent('pbx:notify', function(msg, kind) Notify(msg, kind) end)

-- function CustomNotify(msg, kind) exports.my_hud:Notify(msg, kind) end
