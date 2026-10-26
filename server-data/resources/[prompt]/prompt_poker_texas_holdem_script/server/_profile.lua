-- ============================================================
-- server/profile.lua — Player profile & stats system
-- Tracks hands played, wins, streaks, session stats
-- Persists to profiles.json in resource root
-- Gated behind Config.Profile.enabled
-- ============================================================

-------------------------------------------------
-- Stub if disabled — all hooks become no-ops
-------------------------------------------------
Profile = {}

if not Config.Profile or not Config.Profile.enabled then
    Profile.recordHandDealt  = function() end
    Profile.recordShowdown   = function() end
    Profile.recordInstantWin = function() end
    Profile.recordJoin       = function() end
    Profile.recordLeave      = function() end
    print('[prompt_poker] ^3Profiles: disabled^0')
    return
end

-------------------------------------------------
-- Storage
-------------------------------------------------
local SAVE_FILE = 'profiles.json'
local profiles = {}         -- [identifier] = profileData
local sessionTracker = {}   -- [src] = { joinTime, buyIn, handsPlayed }
local saveDirty = false     -- debounce flag
local SAVE_INTERVAL = 5000  -- ms between saves

--- Load profiles from JSON
local function loadProfiles()
    local raw = LoadResourceFile(GetCurrentResourceName(), SAVE_FILE)
    if not raw or raw == '' then
        profiles = {}
        return
    end

    local ok, data = pcall(json.decode, raw)
    if not ok or not data then
        print('[prompt_poker] ^1ERROR: Failed to parse profiles.json — starting fresh^0')
        profiles = {}
        return
    end

    profiles = data
end

--- Save profiles to JSON (only if dirty)
local function saveProfiles()
    saveDirty = true
end

--- Actual disk write (called by debounce thread)
local function flushProfiles()
    if not saveDirty then return end
    saveDirty = false

    local ok, encoded = pcall(json.encode, profiles, { indent = true })
    if not ok or not encoded then
        print('[prompt_poker] ^1ERROR: Failed to encode profiles.json^0')
        return
    end
    SaveResourceFile(GetCurrentResourceName(), SAVE_FILE, encoded, -1)
end

--- Debounce thread: writes to disk at most every SAVE_INTERVAL ms
CreateThread(function()
    while true do
        Wait(SAVE_INTERVAL)
        flushProfiles()
    end
end)

-------------------------------------------------
-- Profile helpers
-------------------------------------------------

--- Count profiles (# doesn't work on dict tables)
local function countProfiles()
    local n = 0
    for _ in pairs(profiles) do n = n + 1 end
    return n
end

--- Get or create a profile for a player
---@param identifier string
---@param name string|nil
---@return table profile
local function getProfile(identifier, name)
    if not profiles[identifier] then
        profiles[identifier] = {
            identifier       = identifier,
            name             = name or 'Unknown',
            handsPlayed      = 0,
            showdownsReached = 0,
            showdownWins     = 0,
            uncontestedWins  = 0,
            biggestPot       = 0,
            currentStreak    = 0,
            bestStreak       = 0,
            sessionsPlayed   = 0,
            totalBuyIns      = 0,
            totalCashOuts    = 0,
            firstPlayed      = os.time(),
            lastPlayed       = os.time(),
            -- Ranking (phase 2)
            rating           = 1000,
            ratingDeviation  = 350,
            -- Cosmetics (future)
            title            = nil,
            cardBack         = 'default',
        }
    end

    if name then profiles[identifier].name = name end
    return profiles[identifier]
end

--- Derive play style label from stats
---@param p table profile
---@return string
local function getPlayStyle(p)
    if p.handsPlayed < 20 then return 'Unknown' end

    local showdownRate    = p.showdownsReached / p.handsPlayed
    local showdownWinRate = p.showdownsReached > 0
        and (p.showdownWins / p.showdownsReached) or 0
    local uncontestedRate = p.uncontestedWins / p.handsPlayed

    if showdownRate > 0.35 and showdownWinRate > 0.45 then
        return 'Tight-Aggressive'
    elseif showdownRate < 0.25 and uncontestedRate > 0.15 then
        return 'Loose-Aggressive'
    elseif showdownRate > 0.35 and showdownWinRate < 0.35 then
        return 'Calling Station'
    elseif showdownRate < 0.20 then
        return 'The Rock'
    else
        return 'Balanced'
    end
end

--- Get rank tier from config tiers list
---@param rating number
---@return table { name, color }
local function getRankTier(rating)
    local tiers = Config.Profile.tiers
    if not tiers or #tiers == 0 then
        return { name = 'Unranked', color = '#888888' }
    end

    -- Find highest tier the player qualifies for
    local best = tiers[1]
    for _, tier in ipairs(tiers) do
        if rating >= tier.minRating and tier.minRating >= best.minRating then
            best = tier
        end
    end
    return best
end

--- Build public profile data for NUI
---@param identifier string
---@return table|nil
local function buildProfileData(identifier)
    local p = profiles[identifier]
    if not p then return nil end

    local tier = getRankTier(p.rating)
    local totalWins = p.showdownWins + p.uncontestedWins
    local winRate = p.handsPlayed > 0
        and math.floor(totalWins / p.handsPlayed * 1000) / 10 or 0
    local showdownWinRate = p.showdownsReached > 0
        and math.floor(p.showdownWins / p.showdownsReached * 1000) / 10 or 0
    local netProfit = p.totalCashOuts - p.totalBuyIns

    return {
        name             = p.name,
        handsPlayed      = p.handsPlayed,
        showdownsReached = p.showdownsReached,
        showdownWins     = p.showdownWins,
        uncontestedWins  = p.uncontestedWins,
        totalWins        = totalWins,
        winRate          = winRate,
        showdownWinRate  = showdownWinRate,
        biggestPot       = p.biggestPot,
        currentStreak    = p.currentStreak,
        bestStreak       = p.bestStreak,
        sessionsPlayed   = p.sessionsPlayed,
        netProfit        = netProfit,
        playStyle        = getPlayStyle(p),
        -- Ranking
        rating           = p.rating,
        rankTier         = tier.name,
        rankColor        = tier.color,
        -- Cosmetics
        title            = p.title,
        cardBack         = p.cardBack or 'default',
        -- Meta
        firstPlayed      = p.firstPlayed,
        lastPlayed       = p.lastPlayed,
    }
end

-------------------------------------------------
-- Hook functions (called from betting.lua / main.lua)
-------------------------------------------------

--- Called after cards are dealt in startNewRound
---@param tableId integer
---@param tableState table
function Profile.recordHandDealt(tableId, tableState)
    if not Config.Profile.trackStats then return end

    for _, seat in pairs(tableState.seats) do
        if (seat.state == 'ACTIVE' or seat.state == 'ALL_IN') and seat.playerId then
            local id = Framework.GetPlayerIdentifier(seat.playerId)
            if id then
                local p = getProfile(id, seat.playerName)
                p.handsPlayed = p.handsPlayed + 1
                p.lastPlayed  = os.time()

                -- Track in session
                local s = sessionTracker[seat.playerId]
                if s then
                    s.handsPlayed = (s.handsPlayed or 0) + 1
                end
            end
        end
    end
    saveProfiles()
end

--- Called after showdown is resolved
---@param tableId integer
---@param tableState table
---@param winners table[] from determineWinners()
function Profile.recordShowdown(tableId, tableState, winners)
    if not Config.Profile.trackStats then return end

    -- Mark showdown reached for all who made it
    local showdownIds = {} -- seatIndex -> identifier
    for si, seat in pairs(tableState.seats) do
        if (seat.state == 'ACTIVE' or seat.state == 'ALL_IN') and seat.playerId then
            local id = Framework.GetPlayerIdentifier(seat.playerId)
            if id then
                local p = getProfile(id, seat.playerName)
                p.showdownsReached = p.showdownsReached + 1
                showdownIds[si] = id
            end
        end
    end

    -- Record wins
    local winnerSeats = {}
    for _, w in ipairs(winners) do
        if w.winAmount > 0 then
            winnerSeats[w.seatIndex] = true
            local seat = tableState.seats[w.seatIndex]
            if seat and seat.playerId then
                local id = Framework.GetPlayerIdentifier(seat.playerId)
                if id then
                    local p = getProfile(id, seat.playerName)
                    p.showdownWins = p.showdownWins + 1
                    if w.winAmount > p.biggestPot then
                        p.biggestPot = w.winAmount
                    end
                    p.currentStreak = p.currentStreak + 1
                    if p.currentStreak > p.bestStreak then
                        p.bestStreak = p.currentStreak
                    end
                end
            end
        end
    end

    -- Reset streak for showdown losers
    for si, id in pairs(showdownIds) do
        if not winnerSeats[si] then
            local p = profiles[id]
            if p then p.currentStreak = 0 end
        end
    end

    saveProfiles()
end

--- Called when everyone folds and one player wins uncontested
---@param tableId integer
---@param tableState table
---@param winnerSeat integer
---@param potAmount integer
function Profile.recordInstantWin(tableId, tableState, winnerSeat, potAmount)
    if not Config.Profile.trackStats then return end

    local seat = tableState.seats[winnerSeat]
    if not seat or not seat.playerId then return end

    local id = Framework.GetPlayerIdentifier(seat.playerId)
    if not id then return end

    local p = getProfile(id, seat.playerName)
    p.uncontestedWins = p.uncontestedWins + 1
    if potAmount > p.biggestPot then
        p.biggestPot = potAmount
    end
    p.currentStreak = p.currentStreak + 1
    if p.currentStreak > p.bestStreak then
        p.bestStreak = p.currentStreak
    end

    -- Reset streak for others who were in the hand (folded)
    for si, s in pairs(tableState.seats) do
        if si ~= winnerSeat and s.playerId
            and (s.state == 'ACTIVE' or s.state == 'ALL_IN' or s.state == 'FOLDED')
        then
            local otherId = Framework.GetPlayerIdentifier(s.playerId)
            if otherId and profiles[otherId] then
                profiles[otherId].currentStreak = 0
            end
        end
    end

    saveProfiles()
end

--- Called when a player sits down and buys in
---@param src integer server id
---@param buyInAmount integer
function Profile.recordJoin(src, buyInAmount)
    if not Config.Profile.trackStats then return end

    local id = Framework.GetPlayerIdentifier(src)
    if not id then return end

    local name = Framework.GetPlayerName(src)
    local p = getProfile(id, name)
    p.totalBuyIns = p.totalBuyIns + (buyInAmount or 0)
    p.lastPlayed  = os.time()

    sessionTracker[src] = {
        joinTime    = os.time(),
        buyIn       = buyInAmount or 0,
        handsPlayed = 0,
    }

    saveProfiles()
end

--- Called when a player leaves (freeSeat with chip cash-out)
---@param src integer server id
---@param cashOutAmount integer
function Profile.recordLeave(src, cashOutAmount)
    if not Config.Profile.trackStats then return end

    -- Only count if player had an active session (actually bought in)
    if not sessionTracker[src] then return end

    local id = Framework.GetPlayerIdentifier(src)
    if not id then return end

    local p = profiles[id]
    if not p then return end

    p.totalCashOuts    = p.totalCashOuts + (cashOutAmount or 0)
    p.sessionsPlayed   = p.sessionsPlayed + 1

    sessionTracker[src] = nil
    saveProfiles()
end

-------------------------------------------------
-- Events
-------------------------------------------------

--- Player requests their own profile
RegisterNetEvent('prompt_poker:server:getProfile', function()
    local src = source
    local id = Framework.GetPlayerIdentifier(src)
    if not id then return end

    local data = buildProfileData(id)
    if data then
        TriggerClientEvent('prompt_poker:client:showProfile', src, data, true)
    else
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'info', description = 'No poker stats recorded yet.'
        })
    end
end)

--- Player requests another player's profile (by server id)
RegisterNetEvent('prompt_poker:server:getPlayerProfile', function(targetSrc)
    local src = source
    targetSrc = tonumber(targetSrc)
    if not targetSrc then return end

    local id = Framework.GetPlayerIdentifier(targetSrc)
    if not id then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error', description = 'Player not found.'
        })
        return
    end

    local data = buildProfileData(id)
    if data then
        TriggerClientEvent('prompt_poker:client:showProfile', src, data, false)
    else
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'info', description = 'This player has no poker stats.'
        })
    end
end)

-------------------------------------------------
-- Init
-------------------------------------------------
loadProfiles()
print(('[prompt_poker] ^2Profiles loaded: %d players^0'):format(countProfiles()))

--- Flush on resource stop
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    flushProfiles()
end)
