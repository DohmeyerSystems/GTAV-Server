---------------------------------------------------------------------
-- PROMPT LOGISTICS — Target System Wrapper
-- Centralized wrapper supporting ox_target and qb-target.
-- All call sites use these globals; the wrapper translates internally.
---------------------------------------------------------------------

-- Detected target system: 'ox_target' | 'qb-target' | 'none'
-- MUST be synchronous (no CreateThread) — downstream files read this at load time.
TargetSystem = 'none'

do
    local mode = Config.interactionMode or 'auto'

    if mode == 'ox_lib' then
        -- user explicitly wants lib.zones + E-key only
    elseif mode == 'ox_target' then
        TargetSystem = 'ox_target'
    elseif mode == 'qb-target' then
        TargetSystem = 'qb-target'
    else -- 'auto'
        if GetResourceState('ox_target') == 'started' then
            TargetSystem = 'ox_target'
        elseif GetResourceState('qb-target') == 'started' then
            TargetSystem = 'qb-target'
        end
    end

    if TargetSystem ~= 'none' and Config.debug then
        print('[Logistics Target] Using ' .. TargetSystem)
    end
end

-- ── Helpers ──────────────────────────────────────────────────────────

-- Translate ox_target option format → qb-target option format
local function TranslateOption(opt)
    return {
        name     = opt.name,
        label    = opt.label,
        icon     = opt.icon,
        action   = opt.onSelect,
        canInteract = opt.canInteract,
    }
end

local function TranslateOptions(options)
    local out = {}
    for _, opt in ipairs(options) do
        out[#out + 1] = TranslateOption(opt)
    end
    return out
end

-- ── Wrapper Functions ────────────────────────────────────────────────

-- Add target options to a specific entity (NPC, desk, etc.)
-- options: array of { name, label, icon, onSelect, canInteract }
function TargetAddLocalEntity(entity, options)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, options)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, {
            options = TranslateOptions(options),
            distance = 2.5,
        })
    end
end

-- Remove target options from a specific entity
-- nameOrLabel: option name to remove (ox_target only).
-- NOTE: qb-target's RemoveTargetEntity removes ALL options from the entity,
-- not just one by name. This is a qb-target API limitation.
function TargetRemoveLocalEntity(entity, nameOrLabel)
    if TargetSystem == 'ox_target' then
        exports.ox_target:removeLocalEntity(entity, nameOrLabel)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:RemoveTargetEntity(entity)
    end
end

-- Add a sphere/circle zone
-- data: { name, coords, radius, options }
function TargetAddSphereZone(data)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addSphereZone(data)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddCircleZone(data.name, data.coords, data.radius, {
            name = data.name,
            useZ = true,
        }, {
            options = TranslateOptions(data.options),
            distance = data.radius,
        })
    end
end

-- Add a box zone
-- data: { name, coords, size (vec3), rotation, options }
function TargetAddBoxZone(data)
    if TargetSystem == 'ox_target' then
        exports.ox_target:addBoxZone(data)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:AddBoxZone(data.name, data.coords, data.size.x, data.size.y, {
            name = data.name,
            heading = data.rotation or 0.0,
            minZ = data.coords.z - (data.size.z or 2.0),
            maxZ = data.coords.z + (data.size.z or 2.0),
        }, {
            options = TranslateOptions(data.options),
            distance = 2.5,
        })
    end
end

-- Remove a zone by name
function TargetRemoveZone(name)
    if TargetSystem == 'ox_target' then
        exports.ox_target:removeZone(name)
    elseif TargetSystem == 'qb-target' then
        exports['qb-target']:RemoveZone(name)
    end
end
