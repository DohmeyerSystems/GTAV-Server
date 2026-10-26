-- ════════════════════════════════════════════════════════════════════════════
--  TARGET BRIDGE   (OPEN FILE — client)
--  Unified wrappers over ox_target / qb-target. The SYSTEM IS DECIDED BY THE
--  SERVER (bridge/framework.lua resolves it and this file waits for that
--  verdict + for the resource to be started locally). Any Target.Add*/Remove*
--  call made before that is queued and flushed once ready — so modules can
--  register at load regardless of start order.
--  Pass options in ox_target shape: { name, label, icon, onSelect, canInteract, job }.
--  qb-target translation is automatic. Config.target = 'custom' -> Custom* hooks.
-- ════════════════════════════════════════════════════════════════════════════

Target = { system = 'none', ready = false }

local oxZones = {}   -- name -> ox_target zone id, so RemoveZone(name) works on both systems
local pending = {}   -- Add*/Remove* calls made before the bridge resolved
local readyCbs = {}  -- Target.whenReady callbacks

--- Run fn(system) once the target system is resolved and live (immediately if
--- it already is). Modules that BRANCH on the system (menus vs targets) use
--- this; plain registrations can just call Target.Add* — they queue.
function Target.whenReady(fn)
    if Target.ready then fn(Target.system) else readyCbs[#readyCbs + 1] = fn end
end

-- Queue a call made before resolution. Returns true when queued (caller bails).
local function gate(fnName, ...)
    if Target.ready then return false end
    pending[#pending + 1] = { fn = fnName, n = select('#', ...), args = { ... } }
    return true
end

-- ox_target uses onSelect; qb-target uses action. Translate from the ox_target shape.
-- PCALL ISOLATION: qb-target runs canInteract/action BARE inside its targeting
-- thread (CheckOptions has no pcall) — one faulting handler kills its ENTIRE
-- targeting pass ("half the props stop working"). ox_target sandboxes these, so
-- callers were written to that safety net; restore it here. A canInteract fault
-- reads as "option hidden" (+ one debug line), never a dead eye.
local function toQb(options)
    local out = {}
    for i, o in ipairs(options or {}) do
        out[i] = {
            name = o.name, label = o.label, icon = o.icon, item = o.item,
            job = o.job, distance = o.distance,
            canInteract = o.canInteract and function(entity, distance, data)
                local ok, res = pcall(o.canInteract, entity, distance, data)
                if not ok then
                    PILLBOX.dbg('target: canInteract fault isolated (%s): %s', tostring(o.name), tostring(res))
                    return false
                end
                return res
            end or nil,
            -- Normalize the select signature: ox_target's onSelect gets a data table
            -- ({ entity = ... }); qb-target's action gets the entity directly. Wrap so module
            -- code can always write onSelect(data) and read data.entity on either system.
            action = o.onSelect and function(entity)
                local ok, err = pcall(o.onSelect, { entity = entity })
                if not ok then PILLBOX.error('target', ('onSelect fault (%s): %s'):format(tostring(o.name), tostring(err))) end
            end or nil,
        }
    end
    return out
end

-- qb-target zone reach: honour the largest per-option distance callers set in
-- ox_target shape (e.g. custody's 1.5m wall-cap), else 2.5m. NEVER the zone
-- radius — tiny zones like the 0.045m elevator cabin buttons would be unreachable.
local function qbZoneDistance(data)
    local d = data.distance
    for _, o in ipairs(data.options or {}) do
        if o.distance and (not d or o.distance > d) then d = o.distance end
    end
    return d or 2.5
end

-- qb-target keys every zone by name and throws "table index is nil" on a nil key.
-- Callers should set data.name; if one didn't, fall back to the first option's name
-- so the zone still registers and stays removable. nil only if there is truly no name.
local function qbZoneName(data, fnName)
    local name = data.name or (data.options and data.options[1] and data.options[1].name)
    if not name then
        PILLBOX.error('target', ('%s on qb-target requires a name (data.name or options[1].name) — zone skipped'):format(fnName))
    end
    return name
end

function Target.AddBoxZone(data)
    if gate('AddBoxZone', data) then return end
    if Target.system == 'ox_target' then
        local id = exports.ox_target:addBoxZone(data)
        if data.name then oxZones[data.name] = id end
        return id
    elseif Target.system == 'qb-target' then
        local name = qbZoneName(data, 'AddBoxZone')
        if not name then return end
        local sz = data.size or vec3(2.0, 2.0, 2.0)
        exports['qb-target']:AddBoxZone(name, data.coords, sz.x, sz.y, {
            name = name, heading = data.rotation or 0.0,
            minZ = data.coords.z - sz.z / 2, maxZ = data.coords.z + sz.z / 2,
        }, { options = toQb(data.options), distance = qbZoneDistance(data) })
    elseif Target.system == 'custom' and CustomTargetAddBoxZone then
        return CustomTargetAddBoxZone(data)
    end
end

function Target.AddSphereZone(data)
    if gate('AddSphereZone', data) then return end
    if Target.system == 'ox_target' then
        local id = exports.ox_target:addSphereZone(data)
        if data.name then oxZones[data.name] = id end
        return id
    elseif Target.system == 'qb-target' then
        local name = qbZoneName(data, 'AddSphereZone')
        if not name then return end
        exports['qb-target']:AddCircleZone(name, data.coords, data.radius or 1.0,
            { name = name, useZ = true },
            { options = toQb(data.options), distance = qbZoneDistance(data) })
    elseif Target.system == 'custom' and CustomTargetAddSphereZone then
        return CustomTargetAddSphereZone(data)
    end
end

function Target.AddModel(models, options)
    if gate('AddModel', models, options) then return end
    if Target.system == 'ox_target' then
        exports.ox_target:addModel(models, options)
    elseif Target.system == 'qb-target' then
        exports['qb-target']:AddTargetModel(models, { options = toQb(options), distance = 2.5 })
    elseif Target.system == 'custom' and CustomTargetAddModel then
        CustomTargetAddModel(models, options)
    end
end

function Target.AddGlobalPlayer(options)
    if gate('AddGlobalPlayer', options) then return end
    if Target.system == 'ox_target' then
        exports.ox_target:addGlobalPlayer(options)
    elseif Target.system == 'qb-target' then
        exports['qb-target']:AddGlobalPlayer({ options = toQb(options), distance = 2.5 })
    elseif Target.system == 'custom' and CustomTargetAddGlobalPlayer then
        CustomTargetAddGlobalPlayer(options)
    end
end

function Target.AddLocalEntity(entity, options)
    if gate('AddLocalEntity', entity, options) then return end
    if Target.system == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, options)
    elseif Target.system == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, { options = toQb(options), distance = 2.5 })
    elseif Target.system == 'custom' and CustomTargetAddLocalEntity then
        CustomTargetAddLocalEntity(entity, options)
    end
end

function Target.RemoveZone(name)
    if gate('RemoveZone', name) then return end
    if Target.system == 'ox_target' then
        exports.ox_target:removeZone(oxZones[name] or name)
        oxZones[name] = nil
    elseif Target.system == 'qb-target' then
        exports['qb-target']:RemoveZone(name)
    elseif Target.system == 'custom' and CustomTargetRemoveZone then
        CustomTargetRemoveZone(name)
    end
end

function Target.RemoveModel(models, names)
    if gate('RemoveModel', models, names) then return end
    if Target.system == 'ox_target' then exports.ox_target:removeModel(models, names)
    elseif Target.system == 'qb-target' then exports['qb-target']:RemoveTargetModel(models, names)
    elseif Target.system == 'custom' and CustomTargetRemoveModel then CustomTargetRemoveModel(models, names) end
end

function Target.RemoveLocalEntity(entity, names)
    if gate('RemoveLocalEntity', entity, names) then return end
    if Target.system == 'ox_target' then exports.ox_target:removeLocalEntity(entity, names)
    elseif Target.system == 'qb-target' then exports['qb-target']:RemoveTargetEntity(entity, names)
    elseif Target.system == 'custom' and CustomTargetRemoveLocalEntity then CustomTargetRemoveLocalEntity(entity, names) end
end

-- ── Resolution ────────────────────────────────────────────────────────────────
-- Take the server verdict (bridge/framework.lua), wait for the resource to be
-- started on THIS client, then flush the queue and fire whenReady callbacks.
CreateThread(function()
    -- Outdated open bridge/framework.lua never publishes a verdict — detectable
    -- immediately: the new bridge initializes Framework.target to 'none' at load,
    -- the old one leaves it nil. Old bridge -> detect locally (its own behavior);
    -- new bridge -> wait for the verdict however long boot takes (the server
    -- guarantees resolution once the server has finished starting).
    if Framework.target == nil then
        PILLBOX.warn('target: outdated bridge/framework.lua (no verdict field) — falling back to local detection; update your open bridge files')
        local m = (Config and Config.target) or 'auto'
        if m ~= 'auto' then Framework.target = m
        elseif GetResourceState('ox_target') == 'started' then Framework.target = 'ox_target'
        elseif GetResourceState('qb-target') == 'started' then Framework.target = 'qb-target'
        else Framework.target = 'none' end
    else
        while not Framework.resolved do Wait(50) end
    end

    local sys = Framework.target
    local t0 = GetGameTimer()
    if sys ~= 'none' and sys ~= 'custom' then
        while GetResourceState(sys) ~= 'started' do
            if GetGameTimer() - t0 > 15000 then
                PILLBOX.error('target', ("'%s' never reached 'started' on this client after 15s — target interactions disabled. Run /pillbox and send us the output."):format(sys))
                sys = 'none'
                break
            end
            Wait(100)
        end
    end

    Target.system = sys
    Target.ready = true

    -- pcall each replay: callers wrapped their Target calls in pcall at the
    -- original call site, but queueing moved execution here — one bad entry
    -- (stale entity handle, unknown zone) must not drop the rest of the queue.
    local queued = #pending
    for i = 1, queued do
        local c = pending[i]
        local ok, err = pcall(function() Target[c.fn](table.unpack(c.args, 1, c.n)) end)
        if not ok then PILLBOX.error('target', ('queued %s failed: %s'):format(c.fn, tostring(err))) end
    end
    pending = {}

    PILLBOX.dbg('target: ready — system=%s (waited %dms locally), flushed %d queued call(s)',
        sys, GetGameTimer() - t0, queued)

    for i = 1, #readyCbs do
        local ok, err = pcall(readyCbs[i], sys)
        if not ok then PILLBOX.error('target', 'whenReady callback failed: ' .. tostring(err)) end
    end
    readyCbs = {}
end)

-- ── CUSTOM TARGET HOOKS ───────────────────────────────────────────────────────
-- Used when Config.target = 'custom'. Mirror the functions above:
--   function CustomTargetAddBoxZone(data) ... end
--   function CustomTargetAddSphereZone(data) ... end
--   function CustomTargetAddModel(models, options) ... end
--   function CustomTargetAddGlobalPlayer(options) ... end
--   function CustomTargetAddLocalEntity(entity, options) ... end
--   function CustomTargetRemoveZone(name) ... end   (+ RemoveModel / RemoveLocalEntity)
