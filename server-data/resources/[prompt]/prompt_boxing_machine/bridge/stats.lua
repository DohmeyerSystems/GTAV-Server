-- ════════════════════════════════════════════════════════════════════════════
--  STATS BRIDGE (OPEN, server) — pushes stat gains to the configured gym
--  script. Missing/stopped provider: gains are DROPPED with one warning
--  (never stored locally — the gym script owns the stat).
-- ════════════════════════════════════════════════════════════════════════════
if not IsDuplicityVersion() then return end

Stats = {}
local dbg = Boxing.logger('stats')
local warned = false
local xpBank = {}
AddEventHandler('playerDropped', function() xpBank[source] = nil end)

local function bankXp(src, target, delta, scale)
    local bank = xpBank[src]
    if not bank then bank = {} xpBank[src] = bank end
    local acc = (bank[target] or 0) + delta * (scale or 1.0)
    local whole = acc < 0 and math.ceil(acc) or math.floor(acc)
    bank[target] = acc - whole
    return whole
end

local push = {
    rtx_gym = function(src, stat, delta)
        exports['rtx_gym']:AddStats(src, stat, delta)
    end,
    vms_gym = function(src, stat, delta)
        exports['vms_gym']:addSkill(src, stat, delta)
    end,
    OT_skills = function(src, skill, delta)
        local whole = bankXp(src, skill, delta, (Config.Stats.xpScale or {}).OT_skills)
        if whole > 0 then exports['OT_skills']:addXP(src, skill, whole) end
    end,
    devhub_skillTree = function(src, category, delta)
        local whole = bankXp(src, category, delta, (Config.Stats.xpScale or {}).devhub_skillTree)
        -- devhub's arg order is (category, amount, source)
        if whole > 0 then exports['devhub_skillTree']:addXp(category, whole, src) end
    end,
}

local function ready(provider)
    if GetResourceState(provider) == 'started' then return true end
    if not warned then
        warned = true
        Boxing.error('stats', ("provider '%s' is not started — stat gains are being dropped"):format(provider))
    end
    return false
end

function Stats.Award(src, deltas)
    if not Config.Stats.enable or type(deltas) ~= 'table' then return end
    local provider = Config.Stats.provider
    if not provider or provider == 'none' then return end
    if provider == 'custom' then
        if CustomStatAward then pcall(CustomStatAward, src, deltas) end
        return
    end
    local map = (Config.Stats.providerMap or {})[provider]
    local fn = push[provider]
    if not map or not fn then
        Boxing.error('stats', ("provider '%s' has no providerMap/adapter — check config/stats.lua"):format(provider))
        return
    end
    if not ready(provider) then return end
    for stat, delta in pairs(deltas) do
        local target = map[stat]
        if target then
            local ok, err = pcall(fn, src, target, delta)
            if not ok then Boxing.error('stats', ('push failed (%s.%s): %s'):format(provider, target, tostring(err)))
            else dbg('%s +%.2f → %s.%s (src %d)', stat, delta, provider, target, src) end
        end
    end
end

-- function CustomStatAward(src, deltas) exports.my_gym:Add(src, 'strength', deltas.strength) end
