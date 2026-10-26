--[[
    client/_target.lua
    Targeting adapter — supports ox_target AND qb-target.

    Every target call in the resource goes through Target.* so the script works
    with whichever system the server runs. Auto-detected, or forced via
    Config.Target ('auto' | 'ox' | 'qb'). qtarget / bt-target mirror the
    ox_target API, so use 'ox' for those.

    Option shape (ox_target style) used everywhere:
      { name=, label=, icon=, distance=, canInteract=fn(entity), onSelect=fn(data) }
    onSelect receives a table with .entity (qb's bare entity arg is wrapped to match).
]]

Target = {}

local resolved  -- 'ox' | 'qb' | false (cached after first use)

local function sys()
    if resolved ~= nil then return resolved end
    local want  = Config.Target or 'auto'
    local hasOx = GetResourceState('ox_target') == 'started'
    local hasQb = GetResourceState('qb-target') == 'started'

    if want == 'ox' and hasOx then resolved = 'ox'
    elseif want == 'qb' and hasQb then resolved = 'qb'
    elseif hasOx then resolved = 'ox'
    elseif hasQb then resolved = 'qb'
    else
        resolved = false
        print('[prompt_poker] ^1No target system running — install ox_target OR qb-target.^0')
    end
    return resolved
end

-- ox removes options by NAME, qb removes by LABEL. Remember the mapping at
-- add-time so removal behaves the same for both back-ends.
local labelByName = {}

local function toQb(options)
    local out = {}
    for i, o in ipairs(options) do
        labelByName[o.name] = o.label
        out[i] = {
            icon        = o.icon,
            label       = o.label,
            canInteract = o.canInteract,   -- (entity, dist, data) — entity is 1st arg in both
            action      = function(entity) o.onSelect({ entity = entity }) end,
        }
    end
    return out
end

--- Add options to all entities of the given model(s).
function Target.addModel(models, options)
    local s = sys(); if not s then return end
    if s == 'ox' then
        exports.ox_target:addModel(models, options)
    else
        exports['qb-target']:AddTargetModel(models, {
            distance = (options[1] and options[1].distance) or 2.5,
            options  = toQb(options),
        })
    end
end

--- Remove a previously added model option by its name.
function Target.removeModel(models, name)
    local s = sys(); if not s then return end
    if s == 'ox' then
        exports.ox_target:removeModel(models, name)
    else
        exports['qb-target']:RemoveTargetModel(models, labelByName[name] or name)
    end
end

--- Add options to a specific (local) entity.
function Target.addEntity(entity, options)
    local s = sys(); if not s then return end
    if s == 'ox' then
        exports.ox_target:addLocalEntity(entity, options)
    else
        exports['qb-target']:AddTargetEntity(entity, {
            distance = (options[1] and options[1].distance) or 2.5,
            options  = toQb(options),
        })
    end
end

--- Remove options (by a list of names) from a specific entity.
function Target.removeEntity(entity, names)
    local s = sys(); if not s then return end
    if s == 'ox' then
        exports.ox_target:removeLocalEntity(entity, names)
    else
        local labels = {}
        for _, n in ipairs(names or {}) do
            labels[#labels + 1] = labelByName[n] or n
        end
        exports['qb-target']:RemoveTargetEntity(entity, labels)
    end
end
