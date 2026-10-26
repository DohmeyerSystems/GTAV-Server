local server = {}
local configServer = require 'config.config_s'
local framework

if GetResourceState('qbx_core') == 'started' then
    framework = 'qbx'
elseif GetResourceState('qb-core') == 'started' then
    framework = 'qb'
    QBCore = exports['qb-core']:GetCoreObject()
elseif GetResourceState('es_extended') == 'started' then
    framework = 'esx'
    ESX = exports.es_extended:getSharedObject()
end

-- Permission check for starting an exercise
-- Called before a player begins using gym equipment
---@param source number Player server ID
---@param data {machine: string, index: number, locationName: string, coords: vector4, isCustomEquipment: boolean}
---@return boolean?, string? -- true if can use, error message otherwise
server.canDoExercise = function(source, data)
    return true
end

-- Permission check for accessing a machine
-- Called when a player interacts with gym equipment
---@param source number Player server ID
---@param data {machine: string, index: number, locationName: string, coords: vector4, isCustomEquipment: boolean}
---@return boolean?, string? -- true if can use, error message otherwise
server.canUseMachine = function(source, data)
    -- Membership gate: checks global toggle, per-location requirement, and player membership
    -- CheckMembershipGate is an export from membership/server_membership.lua
    local ok, allowed, message = pcall(function()
        return exports[GetCurrentResourceName()]:CheckMembershipGate(source, data)
    end)
    if ok and not allowed then
        return false, message
    end

    return true
end

-- Get player's name for display purposes
-- Used in boxing ring to show fighter names
-- Returns formatted name with first initial of last name
---@param source number Player server ID
---@return string Player's display name
server.getPlayerName = function(source) -- used in boxing ring
    local response

    if framework == 'qbx' or framework == 'qb' then
        local Player = framework == 'qbx' and exports.qbx_core:GetPlayer(source) or QBCore.Functions.GetPlayer(source)
        if Player then
            response = Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname:sub(1, 1) .. '.'
        end
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if Player then
            response = Player.get('firstName') .. ' ' .. Player.get('lastName'):sub(1, 1) .. '.'
        end
    end

    if not response then
        response = GetPlayerName(source)
    end

    return response
end

-- The stat set is config_s.lua stats.definitions (1.7.0). A pre-1.7 config_s.lua
-- has no list, so fall back to the original four rather than to nothing.
local defaultStats = {}
for _, def in ipairs(configServer.stats.definitions or {}) do
    if type(def) == 'table' and type(def.name) == 'string' and def.name ~= '' then
        defaultStats[def.name] = 0
    end
end
if not next(defaultStats) then
    defaultStats = { speed = 0, stamina = 0, combat = 0, strength = 0 }
end

-- ═══ Third-party stat providers (config_s.lua -> stats.provider) ════════════
-- When a provider is set, per-rep gains are pushed into that resource's stat DB
-- (stat names mapped via stats.providerMap) and anim_core's own storage is
-- never written. The provider owns progression, decay, item boosters and
-- gameplay effects — anim_core's modifiers stay at baseline (see the join-time
-- pushes below, which deliberately send zeros).
local statsProvider = configServer.stats.provider or 'internal'
local providerMap = configServer.stats.providerMap and configServer.stats.providerMap[statsProvider]
if statsProvider ~= 'internal' and not providerMap then
    lib.print.error(("stats.provider '%s' has no providerMap entry — falling back to internal stats"):format(statsProvider))
    statsProvider = 'internal'
end

-- XP-based providers (OT_skills, devhub_skillTree) store XP, not a 0-100 stat,
-- and may floor a fractional push to 0. We bank each rep's fractional XP per
-- player+target and only flush whole XP, carrying the remainder. Bank cleared
-- on drop. Scale is per-provider (config_s.lua stats.xpScale) — each XP system
-- needs a different magnitude per level.
local xpScale = 1.0
if type(configServer.stats.xpScale) == 'table' then
    xpScale = configServer.stats.xpScale[statsProvider] or 1.0
end
local xpBank = {}
AddEventHandler('playerDropped', function()
    xpBank[source] = nil
end)

-- Bank a fractional XP delta for (player, target); return the whole amount to
-- flush now (0 while still under 1). Truncates toward zero, keeps the remainder.
local function bankXp(source, target, delta)
    local bank = xpBank[source]
    if not bank then bank = {}; xpBank[source] = bank end
    local acc = (bank[target] or 0) + delta * xpScale
    local whole = acc < 0 and math.ceil(acc) or math.floor(acc)
    bank[target] = acc - whole
    return whole
end

-- Push one mapped stat delta into the provider's DB.
local providerPush = {
    rtx_gym = function(source, stat, delta)
        if delta > 0 then
            exports['rtx_gym']:AddStats(source, stat, delta)
        else
            exports['rtx_gym']:RemoveStats(source, stat, -delta)
        end
    end,
    vms_gym = function(source, stat, delta)
        if delta > 0 then
            exports['vms_gym']:addSkill(source, stat, delta)
        else
            exports['vms_gym']:removeSkill(source, stat, -delta)
        end
    end,
    OT_skills = function(source, skill, delta)
        local whole = bankXp(source, skill, delta)
        if whole > 0 then
            exports['OT_skills']:addXP(source, skill, whole)
        elseif whole < 0 then
            exports['OT_skills']:removeXP(source, skill, -whole)
        end
    end,
    devhub_skillTree = function(source, category, delta)
        -- devhub's arg order is (category, amount, source); XP feeds the whole
        -- category (skills inside are unlocked with points, not per-stat).
        local whole = bankXp(source, category, delta)
        if whole > 0 then
            exports['devhub_skillTree']:addXp(category, whole, source)
        elseif whole < 0 then
            exports['devhub_skillTree']:removeXp(category, -whole, source)
        end
    end,
}

-- Read one mapped stat back (feeds /gymstats when the provider has no own UI).
local providerGet = {
    rtx_gym = function(source, stat)
        return exports['rtx_gym']:GetStats(source, stat)
    end,
    vms_gym = function(source, stat)
        return exports['vms_gym']:getSkill(source, stat)
    end,
    OT_skills = function(source, skill)
        -- getSkill returns a table { xp, level, statlevel }; feed the reverse
        -- view a single number (statlevel is the 0-100-ish "as a stat" value).
        local s = exports['OT_skills']:getSkill(source, skill)
        return s and (s.statlevel or s.level) or 0
    end,
    devhub_skillTree = function(source, category)
        return exports['devhub_skillTree']:getPlayerXp(category, source) or 0
    end,
}

local providerWarned = false
local function providerReady()
    if GetResourceState(statsProvider) == 'started' then return true end
    if not providerWarned then
        providerWarned = true
        lib.print.warn(("stats.provider '%s' is not started — stat gains are being dropped"):format(statsProvider))
    end
    return false
end

-- Booster seam: called with the rep's delta table right before it is pushed to
-- an external provider. Provider booster events (e.g. vms_gym's
-- runStrengthBooster steroid item) only multiply THEIR internal training loop,
-- not pushes from other resources — scale the deltas here if you want item
-- boosters to apply to anim_core reps too. Return nil to keep them unchanged.
---@param source number
---@param deltas table<string, number>
---@return table<string, number>?
server.statMultiplier = function(source, deltas)
    return nil
end

--- Is anim_core the owner of stat progression, or is a third-party provider?
--- Callers that display totals must check this: on a provider path we push
--- gains blind and never learn the player's real numbers.
---@return boolean
server.usesInternalStats = function()
    return statsProvider == 'internal'
end

local function mergeDefaults(saved)
    local result = {}
    for k, v in pairs(defaultStats) do
        result[k] = (saved and saved[k]) or v
    end
    return result
end

local function applyDeltas(current, deltas)
    local result = {}
    for k, v in pairs(defaultStats) do
        result[k] = math.min(100, math.max(0, (current[k] or 0) + (deltas[k] or 0)))
    end
    return result
end

-- What actually landed, after the 0-100 clamp: the configured rate and the
-- granted amount diverge once a stat maxes out. The training summary shows the
-- granted amount, so it never claims a gain the player did not receive.
local function diffStats(before, after)
    local applied = {}
    for k in pairs(defaultStats) do
        local d = (after[k] or 0) - (before[k] or 0)
        if d ~= 0 then applied[k] = d end
    end
    return applied
end

-- JSON file fallback for standalone (no framework) setups
local STATS_FILE = 'stats/player_stats.json'
local statsFileCache = nil

local function getPlayerLicense(source)
    local license = GetPlayerIdentifierByType(source, 'license')
    if not license then
        for _, id in ipairs(GetPlayerIdentifiers(source)) do
            if string.find(id, 'license:') then
                license = id
                break
            end
        end
    end
    return license
end

local function loadStatsFile()
    if statsFileCache then return statsFileCache end
    local raw = LoadResourceFile(GetCurrentResourceName(), STATS_FILE)
    if raw then
        local ok, data = pcall(json.decode, raw)
        if ok and data then
            statsFileCache = data
            return statsFileCache
        end
    end
    statsFileCache = {}
    return statsFileCache
end

local function saveStatsFile()
    local encoded = json.encode(statsFileCache or {}, { indent = true })
    if encoded then
        SaveResourceFile(GetCurrentResourceName(), STATS_FILE, encoded, -1)
    end
end

local saveQueued = false
local function queueSave()
    if saveQueued then return end
    saveQueued = true
    SetTimeout(5000, function()
        saveQueued = false
        saveStatsFile()
    end)
end

local function fileGetStats(source)
    local license = getPlayerLicense(source)
    if not license then return nil end
    local all = loadStatsFile()
    return all[license]
end

local function fileSetStats(source, stats)
    local license = getPlayerLicense(source)
    if not license then return end
    local all = loadStatsFile()
    all[license] = stats
    queueSave()
end

---@param source number Player server ID
---@return table stats The player's current gym_data
server.getPlayerStats = function(source)
    if statsProvider ~= 'internal' then
        -- Display view of the provider's DB, reverse-mapped onto our stat names
        -- (two of ours may map to one of theirs — the value just repeats).
        local stats = mergeDefaults(nil)
        if providerReady() then
            for stat in pairs(defaultStats) do
                local mapped = providerMap[stat]
                if mapped then
                    local ok, value = pcall(providerGet[statsProvider], source, mapped)
                    if ok and type(value) == 'number' then
                        stats[stat] = math.min(100, math.max(0, value))
                    end
                end
            end
        end
        return stats
    end

    if framework == 'qbx' then
        return mergeDefaults(exports.qbx_core:GetMetadata(source, 'gym_data'))
    elseif framework == 'qb' then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then
            return mergeDefaults(Player.Functions.GetMetaData('gym_data'))
        end
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if Player then
            return mergeDefaults(Player.getMeta('gym_data'))
        end
    end
    return mergeDefaults(fileGetStats(source))
end

---@param source number Player server ID
---@param data table Stat deltas to add (e.g. { combat = 1.2 } or { stamina = -0.02 })
---@return table<string, number>? applied The deltas actually written after the 0-100 clamp. `nil` means nothing was
--- attempted (a third-party provider owns progression, or a customised
--- config predating this return value); an empty table `{}` means an
--- internal-path write was attempted but the player lookup failed, so
--- nothing was written.
server.updateStats = function(source, data)
    if statsProvider ~= 'internal' then
        if not providerReady() then return end
        data = server.statMultiplier(source, data) or data
        for stat, delta in pairs(data) do
            local mapped = providerMap[stat]
            if mapped and delta ~= 0 then
                local ok, err = pcall(providerPush[statsProvider], source, mapped, delta)
                if not ok then
                    lib.print.warn(("stat push to %s failed: %s"):format(statsProvider, err))
                end
            end
        end
        -- No gym:updateGymData push: the provider owns gameplay effects and our
        -- client modifiers must stay at baseline.
        return
    end

    local current, newStats

    if framework == 'qbx' then
        -- No player found (e.g. dropped mid-callback): nothing was written,
        -- and that must read as "nothing applied", not as (a) old config /
        -- (b) provider path — mirrors the qb/esx branches below.
        if not exports.qbx_core:GetPlayer(source) then return {} end
        current = mergeDefaults(exports.qbx_core:GetMetadata(source, 'gym_data'))
        newStats = applyDeltas(current, data)
        exports.qbx_core:SetMetadata(source, 'gym_data', newStats)
    elseif framework == 'qb' then
        local Player = QBCore.Functions.GetPlayer(source)
        -- No player found (e.g. dropped mid-callback): nothing was written,
        -- and that must read as "nothing applied", not as (a) old config /
        -- (b) provider path — callers use the distinction to know whether a
        -- fallback like `or statGains` is safe to take.
        if not Player then return {} end
        current = mergeDefaults(Player.Functions.GetMetaData('gym_data'))
        newStats = applyDeltas(current, data)
        Player.Functions.SetMetaData('gym_data', newStats)
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if not Player then return {} end
        current = mergeDefaults(Player.getMeta('gym_data'))
        newStats = applyDeltas(current, data)
        Player.setMeta('gym_data', newStats)
    else
        -- fileSetStats silently no-ops when no license resolves for this
        -- source, so guard the same way the qbx/qb/esx branches above do —
        -- otherwise we'd return real-looking deltas for a write that never
        -- landed anywhere.
        if not getPlayerLicense(source) then return {} end
        current = mergeDefaults(fileGetStats(source))
        newStats = applyDeltas(current, data)
        fileSetStats(source, newStats)
    end

    if newStats then
        TriggerClientEvent('gym:updateGymData', source, newStats)
        return diffStats(current, newStats)
    end
end

server.boxingRing = {
    ---@param fighter1 table
    ---@param fighter2 table
    onFightStart = function(fighter1, fighter2)
        if framework == 'qbx' then
            exports['qbx_medical']:Revive(fighter1.source)
            exports['qbx_medical']:Revive(fighter2.source)
        elseif framework == 'qb' then
            TriggerClientEvent('hospital:client:Revive', fighter1.source)
            TriggerClientEvent('hospital:client:Revive', fighter2.source)
        elseif framework == 'esx' then
            TriggerClientEvent('esx_ambulancejob:revive', fighter1.source)
            TriggerClientEvent('esx_ambulancejob:revive', fighter2.source)
        end
        -- Custom logic when a boxing match starts
    end,

    ---@param fighter1 table
    ---@param fighter2 table
    ---@param reason string
    onFightEnd = function(fighter1, fighter2, reason)
        if framework == 'qbx' then
            exports['qbx_medical']:Revive(fighter1.source)
            exports['qbx_medical']:Revive(fighter2.source)
        elseif framework == 'qb' then
            TriggerClientEvent('hospital:client:Revive', fighter1.source)
            TriggerClientEvent('hospital:client:Revive', fighter2.source)
        elseif framework == 'esx' then
            TriggerClientEvent('esx_ambulancejob:revive', fighter1.source)
            TriggerClientEvent('esx_ambulancejob:revive', fighter2.source)
        end
        -- Custom logic when a boxing match ends
    end,
}

-- ═══ Supplements (1.8.0) ═══════════════════════════════════════════════════
-- Storage, inventory and money access for the supplements system. The engine
-- (server/supplements.lua) calls these and never touches a framework itself.
-- Buffs live in their OWN key, never inside gym_data: updateStats rebuilds
-- gym_data from the stat list on every write and would wipe anything else.

local SUPP_FILE = 'stats/player_supplements.json'
local suppFileCache = nil

local function loadSuppFile()
    if suppFileCache then return suppFileCache end
    local raw = LoadResourceFile(GetCurrentResourceName(), SUPP_FILE)
    if raw then
        local ok, data = pcall(json.decode, raw)
        if ok and type(data) == 'table' then
            suppFileCache = data
            return suppFileCache
        end
    end
    suppFileCache = {}
    return suppFileCache
end

local suppSaveQueued = false
local function queueSuppSave()
    if suppSaveQueued then return end
    suppSaveQueued = true
    SetTimeout(5000, function()
        suppSaveQueued = false
        local encoded = json.encode(suppFileCache or {}, { indent = true })
        if encoded then SaveResourceFile(GetCurrentResourceName(), SUPP_FILE, encoded, -1) end
    end)
end

--- Active buffs + cooldowns for a player. Shape is the engine's:
--- { active = { [item] = { expiresAt = unix } }, cooldowns = { [item] = unix } }
---@param source number
---@return table? record nil = nothing stored yet
server.getSupplements = function(source)
    if framework == 'qbx' then
        return exports.qbx_core:GetMetadata(source, 'gym_supplements')
    elseif framework == 'qb' then
        local Player = QBCore.Functions.GetPlayer(source)
        return Player and Player.Functions.GetMetaData('gym_supplements') or nil
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        return Player and Player.getMeta('gym_supplements') or nil
    end
    local license = getPlayerLicense(source)
    return license and loadSuppFile()[license] or nil
end

---@param source number
---@param record table
server.setSupplements = function(source, record)
    if framework == 'qbx' then
        if exports.qbx_core:GetPlayer(source) then exports.qbx_core:SetMetadata(source, 'gym_supplements', record) end
    elseif framework == 'qb' then
        local Player = QBCore.Functions.GetPlayer(source)
        if Player then Player.Functions.SetMetaData('gym_supplements', record) end
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if Player then Player.setMeta('gym_supplements', record) end
    else
        local license = getPlayerLicense(source)
        if not license then return end
        loadSuppFile()[license] = record
        queueSuppSave()
    end
end

--- Does the server's inventory know this item name? ox_inventory first (also
--- what QBX and the ox-fork-on-QB use), then qb-core's shared items.
---@param name string
---@return boolean
server.itemExists = function(name)
    if GetResourceState('ox_inventory') == 'started' then
        local ok, item = pcall(function() return exports.ox_inventory:Items(name) end)
        return ok and item ~= nil
    end
    if QBCore and QBCore.Shared and QBCore.Shared.Items then
        return QBCore.Shared.Items[name] ~= nil
    end
    return false
end

--- Display label for an item, from the inventory's own definition.
---@param name string
---@return string
server.itemLabel = function(name)
    if GetResourceState('ox_inventory') == 'started' then
        local ok, item = pcall(function() return exports.ox_inventory:Items(name) end)
        if ok and item and item.label then return item.label end
    end
    if QBCore and QBCore.Shared and QBCore.Shared.Items and QBCore.Shared.Items[name] then
        return QBCore.Shared.Items[name].label or name
    end
    return name
end

--- Take money. Reads the balance FIRST: QBCore's RemoveMoney only refuses when
--- the money type is in DontAllowMinus, otherwise it lets a player go negative.
---@param source number
---@param amount number
---@param reason string
---@return boolean paid
server.chargeMoney = function(source, amount, reason)
    if amount <= 0 then return true end
    local moneyType = (configServer.supplements and configServer.supplements.shop and configServer.supplements.shop.moneyType) or 'bank'

    if framework == 'qbx' or framework == 'qb' then
        local Player = framework == 'qbx' and exports.qbx_core:GetPlayer(source) or QBCore.Functions.GetPlayer(source)
        if not Player then return false end
        local balance = Player.PlayerData.money and Player.PlayerData.money[moneyType] or 0
        if balance < amount then return false end
        return Player.Functions.RemoveMoney(moneyType, amount, reason) ~= false
    elseif framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if not Player then return false end
        local account = moneyType == 'cash' and 'money' or 'bank'
        local acc = Player.getAccount(account)
        if not acc or (acc.money or 0) < amount then return false end
        Player.removeAccountMoney(account, amount)
        return true
    end
    -- Standalone: no money system. Return false here to make the shop refuse.
    return true
end

--- Put an item in the player's inventory. false = could not (no inventory, bag
--- full, unknown item) — the engine then consumes the purchase on the spot.
---@param source number
---@param name string
---@param count number
---@return boolean given
server.giveItem = function(source, name, count)
    if GetResourceState('ox_inventory') == 'started' then
        local ok, success = pcall(function() return exports.ox_inventory:AddItem(source, name, count) end)
        return ok and success == true
    end
    if framework == 'qb' or framework == 'qbx' then
        local Player = framework == 'qbx' and exports.qbx_core:GetPlayer(source) or QBCore.Functions.GetPlayer(source)
        if not Player or not (QBCore and QBCore.Shared and QBCore.Shared.Items and QBCore.Shared.Items[name]) then return false end
        local ok, added = pcall(function() return Player.Functions.AddItem(name, count) end)
        return ok and added == true
    end
    if framework == 'esx' then
        local Player = ESX.GetPlayerFromId(source)
        if not Player or not Player.canCarryItem(name, count) then return false end
        Player.addInventoryItem(name, count)
        return true
    end
    return false
end

-- Stats fed to the CLIENT EFFECT layer (sprint/melee/resist modifiers). With an
-- external provider these are deliberately zeros: the provider applies its own
-- modifiers, and pushing zeros also resets ours to baseline after restarts.
local function clientEffectStats(source)
    if statsProvider ~= 'internal' then return mergeDefaults(nil) end
    return server.getPlayerStats(source)
end

AddEventHandler('esx:playerLoaded', function(src, xPlayer)
    TriggerClientEvent('gym:updateGymData', src, clientEffectStats(src))
end)

RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
    local src = source --[[@as number]]
    TriggerClientEvent('gym:updateGymData', src, clientEffectStats(src))
end)

if not framework then
    AddEventHandler('playerJoining', function()
        local src = source --[[@as number]]
        SetTimeout(5000, function()
            TriggerClientEvent('gym:updateGymData', src, clientEffectStats(src))
        end)
    end)
end

-- Providers that ship their own statistics UI — open theirs instead of ours.
local providersWithUI = { vms_gym = true, OT_skills = true, devhub_skillTree = true }

lib.addCommand('gymstats', {
    help = 'View your gym training stats',
    params = {},
    restricted = false,
}, function(source)
    if providersWithUI[statsProvider] and GetResourceState(statsProvider) == 'started' then
        TriggerClientEvent('gym:openProviderStats', source, statsProvider)
        return
    end
    -- Active supplement buffs ride along as a second argument (1.8.0). pcall:
    -- an engine older than this config file has no such export.
    local ok, boosts = pcall(function() return exports[GetCurrentResourceName()]:GetActiveSupplements(source) end)
    TriggerClientEvent('gym:showStats', source, server.getPlayerStats(source), ok and boosts or nil)
end)

return server