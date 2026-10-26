local client = {}

---@param title string The title of the notification
---@param message string The message content
---@param type? 'info' | 'success' | 'error' | 'warning' The type of notification
client.notify = function(title, message, type)
    lib.notify({
        title = title,
        description = message,
        type = type,
    })
end

---@param machine string The machine/equipment type being used
---@return boolean Returns true if the minigame was successful
client.minigame = function(machine)
    local success = lib.skillCheck({
        'easy',
        'easy',
    }, {'1', '2', '3', '4'})
    return success --[[@as boolean]]
end

---@param machine string The machine/equipment type
---@param repeatCount number Number of repetitions
---@param animSpeed number Animation playback speed
client.onExerciseStart = function(machine, repeatCount, animSpeed)
    LocalPlayer.state:set('invBusy', true, false)
    if GetResourceState('ox_target') == 'started' then
        exports.ox_target:disableTargeting(true)
    elseif GetResourceState('qb-target') == 'started' then
        exports['qb-target']:DisableTarget(true)
    end
end

---@param machine string The machine/equipment type
client.onExerciseEnd = function(machine)
    LocalPlayer.state:set('invBusy', false, false)
    if GetResourceState('ox_target') == 'started' then
        exports.ox_target:disableTargeting(false)
    elseif GetResourceState('qb-target') == 'started' then
        exports['qb-target']:DisableTarget(false)
    end
end

client.boxingRing = {
    -- Called when a boxing match starts
    onFightStart = function()
        LocalPlayer.state:set('invBusy', true, false)
    end,

    -- Called when a boxing match ends
    ---@param result string 'winner' | 'loser' | 'draw' The result of the match
    onFightEnd = function(result)
        LocalPlayer.state:set('invBusy', false, false)
    end
}

-- The stat list (config_s.lua stats.definitions) as replicated by the server:
-- every stat in display order with its /gymstats icon and colours. Falls back
-- to the original four for the frames before GlobalState has replicated.
local FALLBACK_DEFINITIONS = {
    { name = 'speed',    icon = 'person-running', iconColor = '#3b82f6', colorScheme = 'blue'   },
    { name = 'stamina',  icon = 'heart-pulse',    iconColor = '#22c55e', colorScheme = 'green'  },
    { name = 'combat',   icon = 'hand-fist',      iconColor = '#ef4444', colorScheme = 'red'    },
    { name = 'strength', icon = 'shield-halved',  iconColor = '#f59e0b', colorScheme = 'yellow' },
}

local function statDefinitions()
    local defs = GlobalState['gym:stats']
    if type(defs) == 'table' and #defs > 0 then return defs end
    return FALLBACK_DEFINITIONS
end

local cachedStats = {}

-- Gameplay effects. Every stat the server tracks arrives in `stats`; add a
-- line here for a stat you add in config_s.lua stats.definitions.
local function applyGymStats(stats)
    local speed    = stats.speed         or 0
    local stamina  = stats.stamina       or 0
    local combat   = stats.combat        or 0
    local strength = stats.strength      or 0
    local lung     = stats.lung_capacity or 0

    local sprintBonus = 1.0 + (speed / 100) * 0.25 + (stamina / 100) * 0.15
    SetRunSprintMultiplierForPlayer(cache.playerId, sprintBonus)
    SetSwimMultiplierForPlayer(cache.playerId, 1.0 + (stamina / 100) * 0.3)

    SetPlayerMeleeWeaponDamageModifier(cache.playerId, 1.0 + (combat / 100) * 0.5)

    SetPlayerMeleeWeaponDefenseModifier(cache.playerId, 1.0 + (strength / 100) * 0.3)
    SetPlayerHealthRechargeMultiplier(cache.playerId, 1.0 + (strength / 100) * 0.5)

    -- Underwater breath: 10 s at 0 (the stock value) up to 50 s at 100, which
    -- is the engine's hard cap for this native. This one is a PED property
    -- (the modifiers above are per player), hence the lib.onCache re-apply below.
    SetPedMaxTimeUnderwater(cache.ped, 10.0 + (lung / 100) * 40.0)
end

RegisterNetEvent('gym:updateGymData', function(data)
    if type(data) ~= 'table' then return end
    -- Copy every stat the server sent, not a fixed list: a stat added in
    -- config_s.lua stats.definitions would be dropped here otherwise.
    local updated = {}
    for stat, value in pairs(data) do
        if type(value) == 'number' then updated[stat] = value end
    end
    cachedStats = updated
    lib.print.debug('Gym stats updated: ' .. json.encode(cachedStats))
    applyGymStats(cachedStats)
end)

-- A respawn or model change comes with a fresh ped at the stock underwater
-- time. Re-apply the whole effect set on every ped swap.
lib.onCache('ped', function()
    if next(cachedStats) then applyGymStats(cachedStats) end
end)

CreateThread(function()
    while true do
        Wait(1000)
        local stamina = cachedStats.stamina or 0
        if stamina > 0 then
            RestorePlayerStamina(cache.playerId, stamina * 0.0003)
        end
    end
end)

-- Stat providers that ship their own statistics UI (config_s.lua stats.provider)
RegisterNetEvent('gym:openProviderStats', function(provider)
    if provider == 'vms_gym' and GetResourceState('vms_gym') == 'started' then
        pcall(function() exports['vms_gym']:openStatisticsMenu() end)
    elseif provider == 'OT_skills' and GetResourceState('OT_skills') == 'started' then
        pcall(function() exports['OT_skills']:openMenu() end)
    elseif provider == 'devhub_skillTree' and GetResourceState('devhub_skillTree') == 'started' then
        pcall(function() TriggerEvent('devhub_skillTree:client:openSkillTree') end)
    end
end)

RegisterNetEvent('gym:showStats', function(stats, boosts)
    if type(stats) ~= 'table' then return end
    local options = {}
    for _, def in ipairs(statDefinitions()) do
        local value = stats[def.name] or 0
        options[#options + 1] = {
            title = string.format('%s  —  %.1f / 100', locale('stats_' .. def.name .. '_title'), value),
            icon = def.icon,
            iconColor = def.iconColor,
            progress = math.floor(value),
            colorScheme = def.colorScheme,
            description = locale('stats_' .. def.name .. '_desc'),
            readOnly = true,
        }
    end

    -- Active supplement buffs (1.8.0): one row each with the time left; the
    -- description lists what it multiplies.
    if type(boosts) == 'table' then
        for _, b in pairs(boosts) do
            local parts = {}
            for stat, m in pairs(b.gains or {}) do parts[#parts + 1] = string.format('%s ×%.2f', locale('stats_' .. stat .. '_title'), m) end
            for stat, m in pairs(b.decay or {}) do parts[#parts + 1] = string.format('%s decay ×%.2f', locale('stats_' .. stat .. '_title'), m) end
            options[#options + 1] = {
                title = string.format(locale('boost_row'), b.label or '?', b.minutesLeft or 0),
                description = table.concat(parts, ' · '),
                icon = 'bolt',
                iconColor = '#f59e0b',
                readOnly = true,
            }
        end
    end

    lib.registerContext({
        id = 'gym_stats',
        title = locale('stats_title'),
        options = options,
    })
    lib.showContext('gym_stats')
end)


--- Post-session training summary. Fired once when the player leaves a machine,
--- and only when anim_core owns stat progression (config_s.lua stats.provider
--- = 'internal') — under a third-party provider we never learn the real totals,
--- so nothing is sent at all.
---
--- Replace this function body to draw your own card. `data` is the contract:
---   data.machine  string              equipType, e.g. 'benchpress'
---   data.muscles  string[]|nil        locale suffixes, e.g. { 'chest', 'triceps' }
---   data.reps     number              completed reps this session
---   data.gains    table<string,number> stats granted this session
---   data.totals   table<string,number> new totals, same keys as gains
---   data.boosts   table<string,number>|nil supplement multipliers applied this session
---@param data table
client.trainingSummary = function(data)
    local lines = {}

    if data.muscles and #data.muscles > 0 then
        local names = {}
        for i = 1, #data.muscles do
            names[i] = locale('muscle_' .. data.muscles[i])
        end
        lines[#lines + 1] = table.concat(names, ' · ')
    end

    -- One line per registered stat this session moved, in the configured order.
    -- A stat that was multiplied by a supplement shows the factor.
    for _, def in ipairs(statDefinitions()) do
        local gain = data.gains[def.name]
        if gain and gain ~= 0 then
            local line = string.format(
                locale('summary_stat'),
                locale('stats_' .. def.name .. '_title'),
                gain,
                data.totals[def.name] or 0
            )
            local mult = data.boosts and data.boosts[def.name]
            if mult and mult ~= 1 then
                line = line .. string.format(locale('summary_boosted'), mult)
            end
            lines[#lines + 1] = line
        end
    end

    client.notify(
        string.format(locale('summary_title'), locale('machine_' .. data.machine), data.reps),
        -- ox_lib renders the description as markdown: a bare \n collapses, two
        -- trailing spaces force the line break.
        table.concat(lines, '  \n'),
        'success'
    )
end

return client