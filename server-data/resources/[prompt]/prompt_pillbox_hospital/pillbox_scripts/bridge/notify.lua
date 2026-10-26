-- ════════════════════════════════════════════════════════════════════════════
--  NOTIFY BRIDGE   (OPEN FILE)
--  Client:  Notify(msg, type)        or  Notify({ title?, description, type?, duration? })
--  Server:  Notify(src, msg, type)   or  Notify(src, { … })
--  type = 'inform' | 'success' | 'error'
--  'auto': qb / esx on those frameworks, else ox_lib if running, else the native GTA feed.
--  Config.notify = 'custom'  ->  fill CustomNotify (client side).
-- ════════════════════════════════════════════════════════════════════════════

local function normalize(opts, kind)
    if type(opts) ~= 'table' then opts = { description = tostring(opts) } end
    opts.type = opts.type or kind or 'inform'
    return opts
end

if IsDuplicityVersion() then
    ------------------------------------------------------------------ SERVER ----
    function Notify(src, opts, kind)
        TriggerClientEvent('pillbox:notify', src, normalize(opts, kind))
    end
else
    ------------------------------------------------------------------ CLIENT ----
    local function backend()
        local m = (Config and Config.notify) or 'auto'
        if m ~= 'auto' then return m end
        local fw = Framework and Framework.name
        if fw == 'qbcore' or fw == 'qbox' then return 'qb' end
        if fw == 'esx' then return 'esx' end
        if PILLBOX.hasOxLib() then return 'ox_lib' end
        return 'native'
    end

    local function show(opts)
        local b = backend()
        if b == 'custom' and CustomNotify then return CustomNotify(opts) end
        if b == 'qb' then
            TriggerEvent('QBCore:Notify', opts.description, opts.type == 'inform' and 'primary' or opts.type, opts.duration or 5000)
        elseif b == 'esx' then
            TriggerEvent('esx:showNotification', opts.description)
        elseif b == 'ox_lib' then
            -- ox_lib's own net event: works without importing @ox_lib/init.lua
            TriggerEvent('ox_lib:notify', {
                title = opts.title, description = opts.description,
                type = opts.type, duration = opts.duration or 5000,
            })
        else
            BeginTextCommandThefeedPost('STRING')
            AddTextComponentSubstringPlayerName(opts.title and (opts.title .. ': ' .. opts.description) or opts.description)
            EndTextCommandThefeedPostTicker(false, true)
        end
    end

    function Notify(opts, kind) show(normalize(opts, kind)) end
    RegisterNetEvent('pillbox:notify', function(opts) show(normalize(opts)) end)
end

-- ── CUSTOM NOTIFY HOOK ────────────────────────────────────────────────────────
-- Used when Config.notify = 'custom' (client):
--   function CustomNotify(opts)  exports['my_hud']:Notify(opts.description, opts.type) end
