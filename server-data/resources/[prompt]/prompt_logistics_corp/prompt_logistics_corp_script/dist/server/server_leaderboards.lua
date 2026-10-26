---------------------------------------------------------------------
-- PROMPT LOGISTICS — Leaderboards
-- Tracks boxes packed, pallets moved and trucks delivered per player.
-- Saves to logistics_leaderboards.json every 5 minutes.
-- Toggle with Config.leaderboard.enabled in config.lua.
-- Auto-reset: set Config.leaderboard.resetDays = N to wipe every N days.
--
-- Export (callable from any server-side resource):
--   exports['prompt_logistics_corp']:getLeaderboard()           -- all categories
--   exports['prompt_logistics_corp']:getLeaderboard('boxesPacked')
--   exports['prompt_logistics_corp']:getLeaderboard('palletsMoved')
--   exports['prompt_logistics_corp']:getLeaderboard('trucksDelivered')
--
-- Each entry: { rank = N, identifier = "license:...", name = "...", count = N }
---------------------------------------------------------------------

if not Config.leaderboard or not Config.leaderboard.enabled then return end

local LB_FILE       = 'logistics_leaderboards.json'
local SAVE_INTERVAL = 5 * 60 * 1000  -- 5 minutes in ms

-- ── Data ──────────────────────────────────────────────────────────
local lb = { boxesPacked = {}, palletsMoved = {}, trucksDelivered = {} }
local sortedCache = {}
local sortedDirty = { boxesPacked = true, palletsMoved = true, trucksDelivered = true }
local lastReset = os.time()

-- ── Reset ─────────────────────────────────────────────────────────
local function ResetLeaderboards()
    lb.boxesPacked     = {}
    lb.palletsMoved    = {}
    lb.trucksDelivered = {}
    lastReset          = os.time()
    sortedCache = {}
    sortedDirty = { boxesPacked = true, palletsMoved = true, trucksDelivered = true }
    print('[Leaderboards] Auto-reset triggered.')
end

local function CheckAutoReset()
    if not Config.leaderboard.resetDays then return end
    local days = tonumber(Config.leaderboard.resetDays)
    if not days or days <= 0 then return end
    if os.time() - lastReset >= days * 86400 then
        ResetLeaderboards()
        SaveLeaderboards()
    end
end

-- ── Persistence ───────────────────────────────────────────────────

-- json.decode('[]') returns a sequential table, not a keyed table.
-- Detect this and return an empty keyed table instead so Increment() works.
local function EnsureKeyedTable(t)
    if type(t) ~= 'table' then return {} end
    -- If the table has a numeric key [1] but no string keys, it came from '[]'
    if next(t) == nil then return {} end  -- empty is fine either way
    if t[1] ~= nil then
        -- Check if ANY string key exists; if not, it's a pure array → discard
        for k in pairs(t) do
            if type(k) == 'string' then return t end
        end
        return {}
    end
    return t
end

local function LoadLeaderboards()
    local raw = LoadResourceFile(GetCurrentResourceName(), LB_FILE)
    if not raw then return end
    local ok, data = pcall(json.decode, raw)
    if ok and data then
        lb.boxesPacked     = EnsureKeyedTable(data.boxesPacked)
        lb.palletsMoved    = EnsureKeyedTable(data.palletsMoved)
        lb.trucksDelivered = EnsureKeyedTable(data.trucksDelivered)
        lastReset          = data.lastReset or os.time()
    end
end

function SaveLeaderboards()
    -- json.encode({}) may produce '[]' in some Lua JSON libs (FiveM msgpack).
    -- Build the JSON string manually for empty categories to guarantee '{}'.
    local function encodeCategory(t)
        if next(t) == nil then return '{}' end
        return json.encode(t)
    end
    local out = ('{"lastReset":%d,"boxesPacked":%s,"palletsMoved":%s,"trucksDelivered":%s}'):format(
        lastReset,
        encodeCategory(lb.boxesPacked),
        encodeCategory(lb.palletsMoved),
        encodeCategory(lb.trucksDelivered)
    )
    SaveResourceFile(GetCurrentResourceName(), LB_FILE, out, -1)
end

LoadLeaderboards()
CheckAutoReset()  -- check on startup in case server was down during reset window

CreateThread(function()
    while true do
        Wait(SAVE_INTERVAL)
        CheckAutoReset()
        SaveLeaderboards()
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        SaveLeaderboards()
    end
end)

-- ── Admin command: force save ────────────────────────────────────
RegisterCommand('logisticslbsave', function(source, args)
    SaveLeaderboards()
    print('[Leaderboards] Force-saved by ' .. (source == 0 and 'console' or ('player ' .. source)))
end, Config.requireAcePerms)

-- ── Helpers ───────────────────────────────────────────────────────
local function GetIdentifier(src)
    return GetPlayerIdentifierByType(src, 'license')
        or GetPlayerIdentifierByType(src, 'steam')
        or tostring(src)
end

local function Increment(category, src)
    local id   = GetIdentifier(src)
    local name = GetFrameworkPlayerName(src)
    if not lb[category][id] then
        lb[category][id] = { name = name, count = 0 }
    end
    lb[category][id].name  = name
    lb[category][id].count = lb[category][id].count + 1
    sortedDirty[category] = true
end

-- Returns sorted array for a category: { rank, identifier, name, count }
-- Only includes entries with count >= 1
local function GetSortedLeaderboard(category)
    if not sortedDirty[category] and sortedCache[category] then
        return sortedCache[category]
    end
    local raw = lb[category]
    if not raw then return {} end
    local sorted = {}
    for id, entry in pairs(raw) do
        if entry.count >= 1 then
            table.insert(sorted, { identifier = id, name = entry.name, count = entry.count })
        end
    end
    table.sort(sorted, function(a, b) return a.count > b.count end)
    for i, entry in ipairs(sorted) do entry.rank = i end
    sortedCache[category] = sorted
    sortedDirty[category] = false
    return sorted
end

-- ── Export ────────────────────────────────────────────────────────
exports('getLeaderboard', function(category)
    if category then
        return GetSortedLeaderboard(category)
    end
    return {
        boxesPacked     = GetSortedLeaderboard('boxesPacked'),
        palletsMoved    = GetSortedLeaderboard('palletsMoved'),
        trucksDelivered = GetSortedLeaderboard('trucksDelivered'),
    }
end)

-- ── Client request (full — opens menu/console) ────────────────────
RegisterNetEvent('prompt_logistics:requestLeaderboard', function()
    local src        = source
    local identifier = GetIdentifier(src)
    local data = {
        playerIdentifier = identifier,
        topCount         = Config.leaderboard.topCount or 10,
        boxesPacked      = GetSortedLeaderboard('boxesPacked'),
        palletsMoved     = GetSortedLeaderboard('palletsMoved'),
        trucksDelivered  = GetSortedLeaderboard('trucksDelivered'),
    }
    TriggerClientEvent('prompt_logistics:receiveLeaderboard', src, data)
end)

-- ── Silent DUI request (board init/refresh — no menu, no console) ─
RegisterNetEvent('prompt_logistics:requestLeaderboardDui', function()
    local src = source
    TriggerClientEvent('prompt_logistics:receiveLeaderboardDui', src, {
        playerIdentifier = GetIdentifier(src),
        boxesPacked      = GetSortedLeaderboard('boxesPacked'),
        palletsMoved     = GetSortedLeaderboard('palletsMoved'),
        trucksDelivered  = GetSortedLeaderboard('trucksDelivered'),
    })
end)

-- ── Event listeners ───────────────────────────────────────────────
AddEventHandler('prompt_logistics:boxPacked', function(src)
    Increment('boxesPacked', src)
end)

AddEventHandler('prompt_logistics:palletMoved', function(src)
    Increment('palletsMoved', src)
end)

AddEventHandler('prompt_logistics:deliveryCompleted', function(src)
    Increment('trucksDelivered', src)
end)
