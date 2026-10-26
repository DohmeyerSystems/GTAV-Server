--[[
    Target system wrapper — supports ox_target AND qb-target.

    Every call site uses these globals; the wrapper translates to whichever
    system the server actually runs. Detection is SYNCHRONOUS (no CreateThread)
    because downstream client files read TargetSystem at load time.

    Option format used everywhere is ox_target's:
      { name, label, icon, distance, canInteract(entity, dist, coords, name, bone), onSelect(data) }
    ...where onSelect receives a table with `.entity`. qb-target instead hands
    the entity directly to `action`, so we bridge it — do NOT pass onSelect
    straight through or `data.entity` is nil.
]]

-- 'ox_target' | 'qb-target' | 'none'
TargetSystem = 'none'

do
    local mode = (Config and Config.interactionMode) or 'auto'

    if mode == 'ox_target' or mode == 'qb-target' then
        TargetSystem = mode
    elseif mode ~= 'none' then   -- 'auto'
        if GetResourceState('ox_target') == 'started' then
            TargetSystem = 'ox_target'
        elseif GetResourceState('qb-target') == 'started' then
            TargetSystem = 'qb-target'
        end
    end
end

function TargetAvailable()
    return TargetSystem ~= 'none'
end

-- ── ox_target option → qb-target option ────────────────────────────────────
local function translate(opt)
    return {
        name  = opt.name,
        label = opt.label,
        icon  = opt.icon,
        -- qb-target passes the entity itself; ox passes { entity = ... }
        action = opt.onSelect and function(entity)
            return opt.onSelect({ entity = entity })
        end or nil,
        canInteract = opt.canInteract,
    }
end

local function translateAll(options)
    local out = {}
    for i = 1, #options do out[i] = translate(options[i]) end
    return out
end

-- Longest distance requested by any option (qb-target takes one per group).
local function maxDistance(options, fallback)
    local d = 0
    for i = 1, #options do
        local od = tonumber(options[i].distance) or 0
        if od > d then d = od end
    end
    if d <= 0 then d = tonumber(fallback) or 2.5 end
    return d
end

-- ── Wrappers ───────────────────────────────────────────────────────────────

function TargetAddGlobalObject(options)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addGlobalObject(options)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddGlobalObject({
            options  = translateAll(options),
            distance = maxDistance(options),
        })
    end
end

function TargetRemoveGlobalObject(names)
    if TargetSystem == 'ox_target' then
        exports.ox_target:removeGlobalObject(names)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:RemoveGlobalObject(names)
    end
end

function TargetAddModel(models, options)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addModel(models, options)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddTargetModel(models, {
            options  = translateAll(options),
            distance = maxDistance(options),
        })
    end
end

function TargetAddLocalEntity(entity, options)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, options)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, {
            options  = translateAll(options),
            distance = maxDistance(options),
        })
    end
end

-- NOTE: qb-target's RemoveTargetEntity drops ALL options on the entity, not
-- just `names`. That's a qb-target API limitation, not a bug here.
function TargetRemoveLocalEntity(entity, names)
    if TargetSystem == 'ox_target' then
        exports.ox_target:removeLocalEntity(entity, names)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:RemoveTargetEntity(entity)
    end
end
