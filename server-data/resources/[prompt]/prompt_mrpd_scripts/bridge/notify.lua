-- ════════════════════════════════════════════════════════════════════════════
--  NOTIFY BRIDGE   (OPEN FILE)
--  Client:  Notify(opts)            Server:  Notify(src, opts)
--  opts = { title?, description, type? = 'inform'|'success'|'error', duration? }
--  Config.notify = 'custom'  ->  fill CustomNotify (client side).
-- ════════════════════════════════════════════════════════════════════════════

local function backend()
    local m = (Config and Config.notify) or 'auto'
    if m ~= 'auto' then return m end
    local fw = Framework and Framework.name
    if fw == 'qbcore' or fw == 'qbox' then return 'qb' end
    if fw == 'esx' then return 'esx' end
    return 'ox_lib'
end

if IsDuplicityVersion() then
    ------------------------------------------------------------------ SERVER ----
    function Notify(src, opts)
        TriggerClientEvent('prompt_mrpd:notify', src, opts)
    end
else
    ------------------------------------------------------------------ CLIENT ----
    local function show(opts)
        if type(opts) == 'string' then opts = { description = opts } end
        local b = backend()
        if b == 'custom' and CustomNotify then return CustomNotify(opts) end
        if b == 'qb' then
            TriggerEvent('QBCore:Notify', opts.description, opts.type or 'primary', opts.duration or 5000)
        elseif b == 'esx' then
            TriggerEvent('esx:showNotification', opts.description)
        else
            lib.notify({
                title = opts.title, description = opts.description,
                type = opts.type or 'inform', duration = opts.duration or 5000,
            })
        end
    end

    function Notify(opts) show(opts) end
    RegisterNetEvent('prompt_mrpd:notify', function(opts) show(opts) end)
end

-- ── CUSTOM NOTIFY HOOK ────────────────────────────────────────────────────────
-- Used when Config.notify = 'custom' (client):
--   function CustomNotify(opts)  exports['my_hud']:Notify(opts.description, opts.type) end
