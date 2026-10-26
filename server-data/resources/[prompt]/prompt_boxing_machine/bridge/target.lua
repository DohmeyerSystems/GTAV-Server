-- ════════════════════════════════════════════════════════════════════════════
--  TARGET BRIDGE (OPEN, client) — ox_target / qb-target / none.
--  Options are written in ox_target shape everywhere; qb-target gets a
--  translation that RESTORES the pcall isolation ox_target provides and
--  qb-target lacks (one faulting canInteract kills qb's whole targeting pass).
--  Calls made before the server verdict arrives are queued and replayed.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

Target = { system = nil, ready = false }

local pending, readyCbs = {}, {}

function Target.whenReady(fn)
    if Target.ready then fn(Target.system) else readyCbs[#readyCbs + 1] = fn end
end

local function maxDistance(options)
    local d = 0.0
    for _, o in ipairs(options) do d = math.max(d, o.distance or 2.0) end
    return d
end

local function toQb(options)
    local out = {}
    for i, o in ipairs(options) do
        out[i] = {
            num = i,
            icon = o.icon,
            label = o.label,
            action = o.onSelect and function(entity)
                local ok, err = pcall(o.onSelect, { entity = entity })
                if not ok then Boxing.error('target', ('onSelect fault (%s): %s'):format(tostring(o.name), tostring(err))) end
            end or nil,
            canInteract = o.canInteract and function(entity, distance, data)
                local ok, res = pcall(o.canInteract, entity, distance, data)
                if not ok then return false end
                return res
            end or nil,
        }
    end
    return out
end

local function doAdd(entity, options)
    if Target.system == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, options)
    elseif Target.system == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, { options = toQb(options), distance = maxDistance(options) })
    end
end

local function doRemove(entity, name, label)
    if Target.system == 'ox_target' then
        pcall(function() exports.ox_target:removeLocalEntity(entity, name) end)
    elseif Target.system == 'qb-target' then
        pcall(function() exports['qb-target']:RemoveTargetEntity(entity, label) end)  -- qb removes by LABEL
    end
end

function Target.AddLocalEntity(entity, options)
    if not Target.ready then pending[#pending + 1] = { 'add', entity, options } return end
    doAdd(entity, options)
end

function Target.RemoveLocalEntity(entity, name, label)
    if not Target.ready then pending[#pending + 1] = { 'remove', entity, name, label } return end
    doRemove(entity, name, label)
end

Bridge.whenReady(function(b)
    Target.system = b.target
    Target.ready = true
    for _, q in ipairs(pending) do
        if q[1] == 'add' then pcall(doAdd, q[2], q[3]) else pcall(doRemove, q[2], q[3], q[4]) end
    end
    pending = {}
    for _, fn in ipairs(readyCbs) do pcall(fn, Target.system) end
    readyCbs = {}
end)
