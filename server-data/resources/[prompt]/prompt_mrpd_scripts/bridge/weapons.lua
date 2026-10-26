-- ── Weapons provider bridge ──────────────────────────────────────────────────
-- Resolves Config.Weapons into the active training-weapon delivery provider and
-- ships a complete first-party ox_inventory adapter (flagged items, slot-sweep
-- removal, anti-dupe move block, disconnect cleanup). Open file (escrow_ignore):
-- read it, tweak it, or bypass it entirely with provider = 'custom'.
--
-- Config.Weapons.provider:
--   'auto'         → your custom give/remove if custom = true, else the built-in
--                    ox_inventory adapter if ox_inventory is running, else native loadout
--   'ox_inventory' → force the built-in adapter (falls back to loadout if ox is missing)
--   'custom'       → your Config.Weapons.give/remove callbacks
--   'loadout'      → native client weapons (no inventory items)
-- No provider key (pre-1.1.0 config): the legacy custom flag decides.

Weapons = Weapons or {}
Weapons.provider = nil      -- resolved: 'ox_inventory' | 'custom' | 'loadout'
Weapons.resolved = false

local FLAG = 'mrpd_training'

local function configuredProvider()
    local W = Config.Weapons
    if not W then return 'loadout' end
    if W.provider == nil then
        return (W.custom == true) and 'custom' or 'loadout'
    end
    return W.provider
end

-- Shared precedence. Explicit owner code (custom = true) outranks auto-detection.
local function decide(oxUp)
    local p = configuredProvider()
    if p == 'auto' then
        if Config.Weapons and Config.Weapons.custom == true and Config.Weapons.give then return 'custom' end
        if oxUp then return 'ox_inventory' end
        return 'loadout'
    end
    return p
end

local function oxStarted()
    return GetResourceState('ox_inventory') == 'started'
end

if not IsDuplicityVersion() then
    -- ── CLIENT ── decided at call time (players interact long after boot, so
    -- resource states are settled by then; no startup race to manage here)
    function Weapons.serverDelivered()
        local p = decide(oxStarted())
        return p == 'ox_inventory' or p == 'custom'
    end
    return
end

-- ── SERVER ───────────────────────────────────────────────────────────────────

local dbg = MRPD.logger('training')

-- ── ox_inventory adapter ─────────────────────────────────────────────────────

local Ox = {}

local function oxItems()
    return (Config.Weapons and Config.Weapons.items) or {}
end

-- Remove every training-flagged copy of the known items from the player's own
-- inventory. RemoveItem's default metadata matching is STRICT (exact table
-- equality, and ox adds serial/durability/components to every weapon), so match
-- the flag manually and remove by slot.
function Ox.sweep(src, context)
    local removed = 0
    for _, item in pairs(oxItems()) do
        local slots = exports.ox_inventory:Search(src, 'slots', item)
        if slots then
            for _, slotData in pairs(slots) do
                local meta = slotData.metadata
                if meta and meta[FLAG] == true then
                    local ok = exports.ox_inventory:RemoveItem(src, item, 1, nil, slotData.slot)
                    if ok then removed = removed + 1 end
                end
            end
        end
    end
    if removed > 0 then
        dbg('ox: swept %d training weapon(s) from src %s (ctx=%s)', removed, src, tostring(context))
    end
    return removed
end

function Ox.give(src, weaponHash, ammo, context)
    local item = oxItems()[weaponHash]
    if not item then
        MRPD.error('training', 'weapons: no Config.Weapons.items entry for hash %s — cannot give via ox_inventory', tostring(weaponHash))
        return
    end
    Ox.sweep(src, 'pre-give')   -- stale copies from a crashed/disconnected session
    local ok, resp = exports.ox_inventory:AddItem(src, item, 1, {
        ammo = ammo,
        [FLAG] = true,
        training_context = context or 'range',
    })
    if not ok then
        MRPD.error('training', 'weapons: ox AddItem %s failed for src %s (%s)', item, src, tostring(resp))
        TriggerClientEvent('mrpd_training:notify', src, 'range_weapon_inv_full', 'error')
        return
    end
    dbg('ox: gave %s to src %s (ctx=%s)', item, src, tostring(context))
end

local guardsRegistered = false
local function registerOxGuards()
    if guardsRegistered then return end
    guardsRegistered = true

    -- Best-effort disconnect cleanup: ox may already have unloaded this
    -- inventory, in which case the pre-give sweep catches it next session.
    AddEventHandler('playerDropped', function()
        local src = source
        pcall(Ox.sweep, src, 'dropped')
    end)

    -- Anti-dupe: a flagged training weapon may never leave the player's own
    -- inventory (ground drop, stash/trunk, container, give-to-player). Moving it
    -- around inside the same inventory stays allowed. On a cross-inventory swap
    -- the flagged copy can sit on either side, so check both slots. ox removes
    -- this hook automatically when our resource stops. pcall'd: older
    -- ox_inventory versions have no registerHook export — everything else still
    -- works, only the move block is unavailable there.
    local filter = {}
    for _, item in pairs(oxItems()) do filter[item] = true end
    local ok = pcall(function()
        exports.ox_inventory:registerHook('swapItems', function(payload)
            if tostring(payload.fromInventory) == tostring(payload.toInventory) then return end
            local fromMeta = type(payload.fromSlot) == 'table' and payload.fromSlot.metadata or nil
            local toMeta   = type(payload.toSlot)   == 'table' and payload.toSlot.metadata   or nil
            if (fromMeta and fromMeta[FLAG] == true) or (toMeta and toMeta[FLAG] == true) then
                dbg('ox: blocked training weapon leaving player inventory (src %s, action %s)',
                    tostring(payload.source), tostring(payload.action))
                return false
            end
        end, { itemFilter = filter })
    end)

    if ok then
        dbg('ox: guards registered (move block + disconnect sweep)')
    else
        MRPD.warn('weapons: this ox_inventory version has no registerHook export — anti-dupe move block disabled (weapon give/remove still works; update ox_inventory to enable it)')
    end
end

-- ── Resolution ───────────────────────────────────────────────────────────────

local function resolve()
    if Weapons.resolved then return end
    local p = decide(oxStarted())
    if p == 'ox_inventory' and not oxStarted() then
        MRPD.error('training', "weapons: provider = 'ox_inventory' but ox_inventory is not started — using native loadout")
        p = 'loadout'
    end
    Weapons.provider = p
    Weapons.resolved = true
    if p == 'ox_inventory' then registerOxGuards() end
    dbg('weapons provider resolved: %s (configured %s)', p, configuredProvider())
end

-- Resolve once the framework bridge settles (it owns the boot-completion
-- heuristics); a pre-1.0.1 open bridge has no `resolved` field — give it a
-- fixed grace instead.
CreateThread(function()
    if Framework and Framework.resolved == nil then
        Wait(3000)
    else
        while Framework.resolved == false do Wait(250) end
    end
    resolve()
end)

-- ox_inventory started after we settled (misordered server.cfg): adopt it.
AddEventHandler('onResourceStart', function(res)
    if res ~= 'ox_inventory' or not Weapons.resolved then return end
    local cfg = configuredProvider()
    if Weapons.provider ~= 'ox_inventory' and Weapons.provider ~= 'custom'
        and (cfg == 'auto' or cfg == 'ox_inventory') then
        MRPD.warn('weapons: ox_inventory started AFTER provider resolution — adopting the ox adapter')
        Weapons.resolved = false
        resolve()
    end
end)

-- ── Routing (called by the training module) ──────────────────────────────────

function Weapons.active()
    if not Weapons.resolved then resolve() end
    return Weapons.provider == 'ox_inventory' or Weapons.provider == 'custom'
end

function Weapons.give(src, weaponHash, ammo, context)
    if not Weapons.active() then return end
    if Weapons.provider == 'ox_inventory' then
        return Ox.give(src, weaponHash, ammo, context)
    end
    if Config.Weapons and Config.Weapons.give then
        return Config.Weapons.give(src, weaponHash, ammo, context)
    end
end

function Weapons.remove(src, context)
    if not Weapons.active() then return end
    if Weapons.provider == 'ox_inventory' then
        return Ox.sweep(src, context)
    end
    if Config.Weapons and Config.Weapons.remove then
        return Config.Weapons.remove(src, context)
    end
end
