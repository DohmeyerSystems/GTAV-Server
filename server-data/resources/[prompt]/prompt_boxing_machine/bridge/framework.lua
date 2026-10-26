-- ════════════════════════════════════════════════════════════════════════════
--  FRAMEWORK BRIDGE (OPEN) — the only file that knows what a framework is.
--  Server detects once boot is quiet, publishes the verdict; clients obey.
--  To support another framework: fill CustomGetName here + CustomCharge in
--  bridge/money.lua, and set Config.framework = 'standalone'.
-- ════════════════════════════════════════════════════════════════════════════
Bridge = { framework = nil, target = nil, ready = false }

local readyCbs = {}
function Bridge.whenReady(fn)
    if Bridge.ready then fn(Bridge) else readyCbs[#readyCbs + 1] = fn end
end

local function fireReady()
    Bridge.ready = true
    for _, fn in ipairs(readyCbs) do pcall(fn, Bridge) end
    readyCbs = {}
end

if IsDuplicityVersion() then
    Framework = { name = nil }
    local dbg = Boxing.logger('framework')

    local function resolve()
        if Config.framework and Config.framework ~= 'auto' then
            Framework.name = Config.framework
        elseif GetResourceState('qbx_core') == 'started' then Framework.name = 'qbox'
        elseif GetResourceState('qb-core') == 'started' then Framework.name = 'qbcore'
        elseif GetResourceState('es_extended') == 'started' then Framework.name = 'esx'
        else Framework.name = 'standalone' end

        if Config.target and Config.target ~= 'auto' then
            Bridge.target = Config.target
        elseif GetResourceState('ox_target') == 'started' then Bridge.target = 'ox_target'
        elseif GetResourceState('qb-target') == 'started' then Bridge.target = 'qb-target'
        else Bridge.target = 'none' end

        Bridge.framework = Framework.name
        dbg('resolved: framework=%s target=%s', Framework.name, Bridge.target)
        TriggerClientEvent('pbx:bridge', -1, { framework = Bridge.framework, target = Bridge.target })
        TriggerEvent('pbx:bridgeResolved')
        fireReady()
    end

    -- Boot-quiet detection: resolve when nothing has been in state 'starting'
    -- for 3 consecutive seconds (i.e. server boot is over), 120 s hard cap.
    CreateThread(function()
        local quiet, waited = 0, 0
        while quiet < 3 and waited < 120 do
            Wait(1000)
            waited = waited + 1
            local starting = false
            for i = 0, GetNumResources() - 1 do
                if GetResourceState(GetResourceByFindIndex(i)) == 'starting' then starting = true break end
            end
            quiet = starting and 0 or (quiet + 1)
        end
        resolve()
    end)

    RegisterNetEvent('pbx:getBridge', function()
        if Bridge.ready then
            TriggerClientEvent('pbx:bridge', source, { framework = Bridge.framework, target = Bridge.target })
        end -- not ready yet: the resolve() broadcast will reach this client
    end)

    function Framework.GetPlayer(src)
        if Framework.name == 'qbox' then return exports.qbx_core:GetPlayer(src)
        elseif Framework.name == 'qbcore' then return exports['qb-core']:GetCoreObject().Functions.GetPlayer(src)
        elseif Framework.name == 'esx' then return exports.es_extended:getSharedObject().GetPlayerFromId(src)
        end
        return nil
    end

    -- Character name for the leaderboard. Never returns nil.
    function Framework.GetName(src)
        if CustomGetName then
            local ok, name = pcall(CustomGetName, src)
            if ok and type(name) == 'string' and name ~= '' then return name end
        end
        local ok, name = pcall(function()
            if Framework.name == 'qbox' or Framework.name == 'qbcore' then
                local p = Framework.GetPlayer(src)
                local ci = p and p.PlayerData and p.PlayerData.charinfo
                if ci then return ('%s %s'):format(ci.firstname, ci.lastname) end
            elseif Framework.name == 'esx' then
                local p = Framework.GetPlayer(src)
                if p then return p.getName() end
            end
        end)
        if ok and type(name) == 'string' and name ~= '' then return name end
        return GetPlayerName(src) or 'Unknown'
    end

    -- function CustomGetName(src)
    --     return exports.my_core:GetCharacterName(src)
    -- end
else
    RegisterNetEvent('pbx:bridge', function(verdict)
        Bridge.framework = verdict.framework
        Bridge.target = verdict.target
        if not Bridge.ready then fireReady() end
    end)
    CreateThread(function()
        Wait(1000)
        while not Bridge.ready do
            TriggerServerEvent('pbx:getBridge')
            Wait(2000)
        end
    end)
end
