--[[
    server/main.lua
    Table registry, queue, session lifecycle, event handlers
    Central orchestrator for the poker server
]]

---------------------------------------------------------------
-- Data structures (globals so other server files can access)
---------------------------------------------------------------
tables = {}           -- [tableId] = TableState
playerTable = {}      -- [src] = tableId
playerSeat = {}       -- [src] = seatIndex

-- Dynamic table registry
local tableKeyToId = {}   -- [coordKey] = tableId
local nextDynamicId = 1000 -- runtime tables start at 1000

-- Rate limiting
local lastAction = {} -- [src] = { [eventName] = timestamp }
local COOLDOWN_MS = 500 -- minimum ms between same event from same player

---------------------------------------------------------------
-- Rate limiter
---------------------------------------------------------------
local function rateLimited(src, eventName)
    local now = GetGameTimer()
    if not lastAction[src] then lastAction[src] = {} end
    local last = lastAction[src][eventName] or 0
    if (now - last) < COOLDOWN_MS then
        return true
    end
    lastAction[src][eventName] = now
    return false
end

---------------------------------------------------------------
-- Helper: get table-specific setting or default
---------------------------------------------------------------
---@param tableId integer
---@param key string
---@return any
function getTableSetting(tableId, key)
    local tblCfg = Config.Tables[tableId]
    if tblCfg and tblCfg[key] ~= nil then
        return tblCfg[key]
    end
    return Config.Defaults[key]
end


---------------------------------------------------------------
-- Helper: broadcast event to all seated players at a table
---------------------------------------------------------------
---@param tableId integer
---@param event string
---@param ... any
function broadcastToTable(tableId, event, ...)
    local ts = tables[tableId]
    if not ts then return end
    for _, seat in pairs(ts.seats) do
        if seat.state ~= 'EMPTY' and seat.playerId then
            TriggerClientEvent(event, seat.playerId, ...)
        end
    end
end

---------------------------------------------------------------
-- Helper: get public state (sanitized, no hole cards)
---------------------------------------------------------------
---@param tableId integer
---@return table
function getPublicState(tableId)
    local ts = tables[tableId]
    if not ts then return {} end

    local publicSeats = {}
    for si, seat in pairs(ts.seats) do
        publicSeats[si] = {
            playerId = seat.playerId,
            playerName = seat.playerName,
            state = seat.state,
            chips = seat.chips,
            bet = seat.bet,
            totalBet = seat.totalBet,
            ready = seat.ready or false,
            -- Per-seat chair pose (set when a player sat down on that chair).
            -- Other clients use this to render seat labels + ready chips over
            -- the correct world position without needing local enumeration.
            coords = seat.coords,
            heading = seat.heading,
            -- NO hand/cards sent here
        }
    end

    return {
        id = ts.id,
        phase = ts.phase,
        seats = publicSeats,
        totalSeats = #ts.seats,
        pot = ts.pot,
        communityCards = ts.communityCards or {},
        dealerSeat = ts.dealerSeat,
        activeSeat = ts.activeSeat,
        currentBet = ts.currentBet,
        actionStartTime = ts.actionStartTime,
        actionTimer = getTableSetting(tableId, 'actionTimer'),
    }
end

---------------------------------------------------------------
-- Helper: free a seat (cash out chips, clean up mappings)
---------------------------------------------------------------
---@param tableId integer
---@param seatIndex integer
function freeSeat(tableId, seatIndex)
    local ts = tables[tableId]
    if not ts then return end

    local seat = ts.seats[seatIndex]
    if not seat or seat.state == 'EMPTY' then return end

    local src = seat.playerId
    local chips = seat.chips or 0

    -- Record leave for profiles (before clearing seat)
    if src then
        Profile.recordLeave(src, chips)
    end

    -- Cash out chips to player money
    if src and chips > 0 then
        Framework.AddMoney(src, chips, tableId, 'poker_cashout')
        if Config.Debug then
            print(('[prompt_poker] Player %d cashed out %d chips from table %d'):format(src, chips, tableId))
        end
    end

    -- Notify the player
    if src then
        TriggerClientEvent('prompt_poker:client:seatCleared', src, tableId)
    end

    -- Clear seat
    seat.playerId = nil
    seat.playerName = nil
    seat.state = 'EMPTY'
    seat.chips = 0
    seat.bet = 0
    seat.totalBet = 0
    seat.hand = {}

    -- Clear player mappings
    if src then
        playerTable[src] = nil
        playerSeat[src] = nil
        lastAction[src] = nil
    end

    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
end

---------------------------------------------------------------
-- Helper: find first empty seat
---------------------------------------------------------------
---@param tableId integer
---@return integer|nil seatIndex
function findEmptySeat(tableId)
    local ts = tables[tableId]
    if not ts then return nil end
    for si, seat in pairs(ts.seats) do
        if seat.state == 'EMPTY' then
            return si
        end
    end
    return nil
end

---------------------------------------------------------------
-- Helper: count non-EMPTY seats
---------------------------------------------------------------
---@param tableId integer
---@return integer
function getSeatedCount(tableId)
    local ts = tables[tableId]
    if not ts then return 0 end
    local n = 0
    for _, seat in pairs(ts.seats) do
        if seat.state ~= 'EMPTY' then
            n = n + 1
        end
    end
    return n
end

---------------------------------------------------------------
-- Helper: count ACTIVE + ALL_IN seats
---------------------------------------------------------------
---@param tableId integer
---@return integer
function getActiveCount(tableId)
    local ts = tables[tableId]
    if not ts then return 0 end
    local n = 0
    for _, seat in pairs(ts.seats) do
        if seat.state == 'ACTIVE' or seat.state == 'ALL_IN' then
            n = n + 1
        end
    end
    return n
end

---------------------------------------------------------------
-- Initialize tables from config
---------------------------------------------------------------
local function initTables()
    for tableId, tblCfg in pairs(Config.Tables) do
        local seatCount = #tblCfg.seats
        -- If no seats defined, default to 6
        if seatCount == 0 then seatCount = 6 end

        local seats = {}
        for i = 1, seatCount do
            seats[i] = {
                playerId = nil,
                playerName = nil,
                state = 'EMPTY',
                chips = 0,
                bet = 0,
                hand = {},
                totalBet = 0,
            }
        end

        -- If config has fewer seat definitions, pad with empties (already done above)
        -- If config has seat definitions, use their count
        if #tblCfg.seats > 0 then
            seatCount = #tblCfg.seats
            seats = {}
            for i = 1, seatCount do
                seats[i] = {
                    playerId = nil,
                    playerName = nil,
                    state = 'EMPTY',
                    chips = 0,
                    bet = 0,
                    hand = {},
                    totalBet = 0,
                }
            end
        end

        tables[tableId] = {
            id = tableId,
            phase = 'IDLE',
            seats = seats,
            deck = nil,
            communityCards = {},
            pot = 0,
            sidePots = {},
            dealerSeat = 0,
            activeSeat = nil,
            actionStartTime = nil,
            currentBet = 0,
            lastRaiseSize = 0,
            }

        if Config.Debug then
            print(('[prompt_poker] Initialized table %d (%s) with %d seats'):format(
                tableId, tblCfg.label or 'Unnamed', seatCount
            ))
        end
    end
end

---------------------------------------------------------------
-- Event: Join queue / sit at table
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:joinQueue', function(tableId, buyInAmount, chairData)
    local src = source
    if rateLimited(src, 'joinQueue') then return end

    tableId = tonumber(tableId)
    buyInAmount = tonumber(buyInAmount) or 0
    dbg('EVENT', 'joinQueue — src=%d tableId=%s buyIn=%d', src, tostring(tableId), buyInAmount)

    if not tableId or not tables[tableId] then
        dbg('EVENT', 'joinQueue REJECTED — invalid table %s', tostring(tableId))
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Invalid table.' })
        return
    end

    -- Check if player is already at a table
    if playerTable[src] then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'You are already at a table.' })
        return
    end

    local ts = tables[tableId]

    -- Always find the first empty slot. Seat index is just a logical slot,
    -- not a physical chair mapping — any chair can be used for any seat.
    local seatIdx = findEmptySeat(tableId)
    if not seatIdx then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Table is full.' })
        return
    end

    -- Rebuild chair coords/heading from client payload (network-safe)
    local seatCoords, seatHeading
    if chairData and chairData.coords then
        local c = chairData.coords
        seatCoords = vector3(
            tonumber(c.x) or c[1] or 0.0,
            tonumber(c.y) or c[2] or 0.0,
            tonumber(c.z) or c[3] or 0.0
        )
        seatHeading = tonumber(chairData.heading) or 0.0
    else
        -- Fall back to table coords if no chair was supplied
        seatCoords  = Config.Tables[tableId].coords
        seatHeading = Config.Tables[tableId].heading or 0.0
    end

    -- Assign seat (player still needs to buy in)
    local pName = Framework.GetPlayerName(src)
    ts.seats[seatIdx] = {
        playerId = src,
        playerName = pName,
        state = 'QUEUED',
        chips = 0,
        bet = 0,
        hand = {},
        totalBet = 0,
        coords = seatCoords,
        heading = seatHeading,
    }

    playerTable[src] = tableId
    playerSeat[src] = seatIdx

    -- If buy-in amount was provided, process immediately (join + buyin combo)
    local chipAmount = 0
    local seatState = 'QUEUED'

    if buyInAmount > 0 then
        local minBuy = getTableSetting(tableId, 'buyInMin')
        local maxBuy = getTableSetting(tableId, 'buyInMax')
        buyInAmount = math.floor(buyInAmount)

        -- Snap buy-in to step
        local buyStep = getTableSetting(tableId, 'buyInStep') or 500
        buyInAmount = math.floor(buyInAmount / buyStep) * buyStep
        if buyInAmount < minBuy then buyInAmount = minBuy end
        dbg('EVENT', 'joinQueue — snapped buyIn=%d (step=%d min=%d max=%d)', buyInAmount, buyStep, minBuy, maxBuy)

        if buyInAmount >= minBuy and buyInAmount <= maxBuy then
            if Framework.HasMoney(src, buyInAmount, tableId) then
                if Framework.RemoveMoney(src, buyInAmount, tableId, 'poker_buyin') then
                    chipAmount = buyInAmount
                    seatState = 'SEATED'
                    ts.seats[seatIdx].chips = chipAmount
                    ts.seats[seatIdx].state = seatState

                    -- Record join for profiles
                    Profile.recordJoin(src, buyInAmount)

                    if Config.Debug then
                        print(('[prompt_poker] Player %d bought in for %d at table %d (mode=%s)'):format(
                            src, buyInAmount, tableId, Framework.ResolveTableCurrency(tableId)))
                    end
                end
            else
                TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Not enough money.' })
            end
        else
            TriggerClientEvent('ox_lib:notify', src, {
                type = 'error',
                description = ('Buy-in must be $%d - $%d'):format(minBuy, maxBuy)
            })
        end
    end

    dbg('EVENT', 'joinQueue — src=%d seated at T%d S%d, state=%s chips=%d', src, tableId, seatIdx, seatState, chipAmount)
    dbgSnapshot(tableId, 'after-join')

    -- Notify the joining player
    TriggerClientEvent('prompt_poker:client:seatAssigned', src, tableId, seatIdx, {
        playerName = pName,
        state = seatState,
        chips = chipAmount,
        coords = seatCoords,
        heading = seatHeading,
    })

    -- Broadcast updated state
    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))

    if Config.Debug then
        print(('[prompt_poker] %s (id:%d) joined table %d seat %d'):format(pName, src, tableId, seatIdx))
    end
end)

---------------------------------------------------------------
-- Event: Leave queue
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:leaveQueue', function(tableId)
    local src = source
    if rateLimited(src, 'leaveQueue') then return end

    tableId = tonumber(tableId)
    if not tableId or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat then return end

    -- Only allow leaving if QUEUED (haven't bought in yet)
    if seat.state == 'QUEUED' then
        freeSeat(tableId, seatIdx)
    end
end)

---------------------------------------------------------------
-- Event: Buy in
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:buyIn', function(tableId, amount)
    local src = source
    if rateLimited(src, 'buyIn') then return end

    tableId = tonumber(tableId)
    amount = tonumber(amount)
    dbg('EVENT', 'buyIn — src=%d tableId=%s amount=%s', src, tostring(tableId), tostring(amount))
    if not tableId or not amount or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end

    -- Only allow buy-in when QUEUED
    if seat.state ~= 'QUEUED' then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Cannot buy in right now.' })
        return
    end

    -- Validate and snap amount to step
    local minBuy  = getTableSetting(tableId, 'buyInMin')
    local maxBuy  = getTableSetting(tableId, 'buyInMax')
    local buyStep = getTableSetting(tableId, 'buyInStep') or 500
    amount = math.floor(amount / buyStep) * buyStep
    if amount < minBuy then amount = minBuy end
    dbg('EVENT', 'buyIn — src=%d T%d snapped=%d step=%d min=%d max=%d', src, tableId, amount, buyStep, minBuy, maxBuy)

    if amount < minBuy then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = ('Minimum buy-in is $%d'):format(minBuy) })
        return
    end
    if amount > maxBuy then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = ('Maximum buy-in is $%d'):format(maxBuy) })
        return
    end

    if not Framework.HasMoney(src, amount, tableId) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'You don\'t have enough money.' })
        return
    end

    if not Framework.RemoveMoney(src, amount, tableId, 'poker_buyin') then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Transaction failed.' })
        return
    end

    seat.chips = amount
    seat.state = 'SEATED'

    -- Record buy-in for profiles
    Profile.recordJoin(src, amount)

    dbg('EVENT', 'buyIn SUCCESS — src=%d T%d amount=%d', src, tableId, amount)
    dbgSnapshot(tableId, 'after-buyin')

    TriggerClientEvent('ox_lib:notify', src, { type = 'success', description = ('Bought in for $%d'):format(amount) })
    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
end)

---------------------------------------------------------------
-- Event: Rebuy
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:reBuy', function(tableId, amount)
    local src = source
    if rateLimited(src, 'reBuy') then return end

    tableId = tonumber(tableId)
    amount = tonumber(amount)
    dbg('EVENT', 'reBuy — src=%d tableId=%s amount=%s', src, tostring(tableId), tostring(amount))
    if not tableId or not amount or not tables[tableId] then return end

    local ts = tables[tableId]
    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end

    -- Can only rebuy when SITTING_OUT with 0 chips and not mid-hand
    if seat.state ~= 'SITTING_OUT' or seat.chips > 0 then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Cannot rebuy right now.' })
        return
    end

    if not getTableSetting(tableId, 'allowRebuy') then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Rebuys are not allowed at this table.' })
        return
    end

    local minBuy  = getTableSetting(tableId, 'buyInMin')
    local maxBuy  = getTableSetting(tableId, 'buyInMax')
    local buyStep = getTableSetting(tableId, 'buyInStep') or 500
    amount = math.floor(amount / buyStep) * buyStep
    if amount < minBuy then amount = minBuy end
    dbg('EVENT', 'reBuy — src=%d T%d snapped=%d step=%d', src, tableId, amount, buyStep)

    if amount < minBuy then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = ('Minimum rebuy is $%d'):format(minBuy) })
        return
    end
    if amount > maxBuy then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = ('Maximum rebuy is $%d'):format(maxBuy) })
        return
    end

    if not Framework.HasMoney(src, amount, tableId) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'You don\'t have enough money.' })
        return
    end

    if not Framework.RemoveMoney(src, amount, tableId, 'poker_rebuy') then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Transaction failed.' })
        return
    end

    seat.chips = amount
    seat.state = 'SEATED'

    -- Record rebuy for profiles
    Profile.recordJoin(src, amount)

    TriggerClientEvent('ox_lib:notify', src, { type = 'success', description = ('Rebought for $%d'):format(amount) })
    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))

    if Config.Debug then
        print(('[prompt_poker] Player %d rebought for %d at table %d'):format(src, amount, tableId))
    end
end)

---------------------------------------------------------------
-- Event: Stand up (leave table)
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:standUp', function(tableId)
    local src = source
    if rateLimited(src, 'standUp') then return end

    tableId = tonumber(tableId)
    dbg('EVENT', 'standUp — src=%d tableId=%s', src, tostring(tableId))
    if not tableId or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end
    dbg('EVENT', 'standUp — src=%d T%d S%d state=%s chips=%d phase=%s activeSeat=%s',
        src, tableId, seatIdx, seat.state, seat.chips, ts.phase, tostring(ts.activeSeat))

    -- If mid-hand (ACTIVE or ALL_IN), mark as LEAVING and auto-fold
    if seat.state == 'ACTIVE' then
        seat.state = 'LEAVING'
        -- If it's their turn, process a fold
        if ts.activeSeat == seatIdx then
            seat.state = 'FOLDED'
            -- Mark for removal after round
            seat.leavingAfterRound = true
            broadcastToTable(tableId, 'prompt_poker:client:playerActed', seatIdx, 'fold', 0)
            -- Check if only one left
            local inHand = 0
            local lastSeat = nil
            for si, s in pairs(ts.seats) do
                if s.state == 'ACTIVE' or s.state == 'ALL_IN' then
                    inHand = inHand + 1
                    lastSeat = si
                end
            end
            if inHand <= 1 and lastSeat then
                for _, s2 in pairs(ts.seats) do
                    if s2.state ~= 'EMPTY' then
                        ts.pot = ts.pot + s2.bet
                        s2.bet = 0
                    end
                end
                instantWin(tableId, lastSeat)
            else
                advanceToNextPlayer(tableId)
            end
        else
            -- Not their turn — fold silently and broadcast, then check if
            -- only one player remains in the hand (instant win).
            seat.state = 'FOLDED'
            seat.leavingAfterRound = true
            broadcastToTable(tableId, 'prompt_poker:client:playerActed', seatIdx, 'fold', 0)

            local inHand = 0
            local lastSeat = nil
            for si, s in pairs(ts.seats) do
                if s.state == 'ACTIVE' or s.state == 'ALL_IN' then
                    inHand = inHand + 1
                    lastSeat = si
                end
            end
            if inHand <= 1 and lastSeat then
                for _, s2 in pairs(ts.seats) do
                    if s2.state ~= 'EMPTY' then
                        ts.pot = ts.pot + s2.bet
                        s2.bet = 0
                    end
                end
                instantWin(tableId, lastSeat)
            else
                broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
            end
        end
    elseif seat.state == 'ALL_IN' then
        -- Can't fold an all-in, mark for leaving after round
        seat.leavingAfterRound = true
    elseif seat.state == 'FOLDED' then
        seat.leavingAfterRound = true
    else
        -- Not in a hand, free seat immediately
        freeSeat(tableId, seatIdx)
    end
end)

---------------------------------------------------------------
-- Event: Ready up / unready
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:readyUp', function(tableId)
    local src = source
    if rateLimited(src, 'readyUp') then return end

    tableId = tonumber(tableId)
    dbg('EVENT', 'readyUp — src=%d tableId=%s', src, tostring(tableId))
    if not tableId or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end

    -- Can only ready when SEATED with chips and table is IDLE
    if seat.state ~= 'SEATED' or seat.chips <= 0 then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Cannot ready up right now.' })
        return
    end
    if ts.phase ~= 'IDLE' then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Game is already in progress.' })
        return
    end

    seat.ready = true
    dbg('EVENT', 'readyUp — src=%d T%d S%d is READY', src, tableId, seatIdx)

    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
    broadcastToTable(tableId, 'prompt_poker:client:readyChanged', tableId, seatIdx, true)

    -- Check if all seated players with chips are ready
    checkAllReady(tableId)
end)

RegisterNetEvent('prompt_poker:server:unready', function(tableId)
    local src = source
    if rateLimited(src, 'unready') then return end

    tableId = tonumber(tableId)
    if not tableId or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end

    -- Can only unready if game hasn't started yet
    if ts.phase ~= 'IDLE' and ts.phase ~= 'STARTING' then return end

    seat.ready = false
    dbg('EVENT', 'unready — src=%d T%d S%d is NOT READY', src, tableId, seatIdx)

    -- If countdown was running, cancel it
    if ts.phase == 'STARTING' then
        ts.phase = 'IDLE'
        dbg('EVENT', 'unready — T%d countdown CANCELLED by S%d', tableId, seatIdx)
    end

    broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
    broadcastToTable(tableId, 'prompt_poker:client:readyChanged', tableId, seatIdx, false)
end)

---------------------------------------------------------------
-- Event: Toggle ready — convenience endpoint for HUD SPACE key.
-- Inlines the flip + broadcast logic so `source` stays intact
-- (calling TriggerEvent on server would drop source).
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:toggleReady', function(tableId)
    local src = source
    if rateLimited(src, 'toggleReady') then return end

    tableId = tonumber(tableId)
    if not tableId or not tables[tableId] then return end

    local seatIdx = playerSeat[src]
    if not seatIdx then return end

    local ts = tables[tableId]
    local seat = ts.seats[seatIdx]
    if not seat or seat.playerId ~= src then return end

    if seat.ready then
        -- unready path
        if ts.phase ~= 'IDLE' and ts.phase ~= 'STARTING' then return end
        seat.ready = false
        if ts.phase == 'STARTING' then
            ts.phase = 'IDLE'
            dbg('EVENT', 'toggleReady — T%d countdown CANCELLED by S%d', tableId, seatIdx)
        end
        broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
        broadcastToTable(tableId, 'prompt_poker:client:readyChanged', tableId, seatIdx, false)
    else
        -- ready path
        if seat.state ~= 'SEATED' or seat.chips <= 0 then
            TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Cannot ready up right now.' })
            return
        end
        if ts.phase ~= 'IDLE' then
            TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Game is already in progress.' })
            return
        end
        seat.ready = true
        broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))
        broadcastToTable(tableId, 'prompt_poker:client:readyChanged', tableId, seatIdx, true)
        checkAllReady(tableId)
    end
end)

---------------------------------------------------------------
-- Helper: check if all seated players are ready → start countdown
---------------------------------------------------------------
function checkAllReady(tableId)
    local ts = tables[tableId]
    if not ts then return end
    if ts.phase ~= 'IDLE' then return end

    local readyCount = 0
    local seatedCount = 0
    for _, seat in pairs(ts.seats) do
        if seat.state == 'SEATED' and seat.chips > 0 then
            seatedCount = seatedCount + 1
            if seat.ready then
                readyCount = readyCount + 1
            end
        end
    end

    local minPlayers = getTableSetting(tableId, 'minPlayers')
    dbg('READY', 'T%d ready=%d/%d seated (min=%d)', tableId, readyCount, seatedCount, minPlayers)

    if seatedCount >= minPlayers and readyCount == seatedCount then
        -- All ready — start countdown
        ts.phase = 'STARTING'
        dbg('READY', 'T%d ALL READY — starting countdown', tableId)
        broadcastToTable(tableId, 'prompt_poker:client:stateUpdate', getPublicState(tableId))

        local countdown = getTableSetting(tableId, 'startCountdown') * 1000
        SetTimeout(countdown, function()
            if ts.phase == 'STARTING' then
                -- Clear ready flags
                for _, seat in pairs(ts.seats) do
                    seat.ready = false
                end
                startNewRound(tableId)
            end
        end)
    end
end

---------------------------------------------------------------
-- Event: Player action
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:playerAction', function(tableId, action, amount)
    local src = source
    if rateLimited(src, 'playerAction') then return end

    tableId = tonumber(tableId)
    if not tableId or not tables[tableId] then return end
    if type(action) ~= 'string' then return end
    amount = tonumber(amount) or 0

    dbg('EVENT', 'playerAction — src=%d T%s action=%s amount=%d', src, tostring(tableId), action, amount)

    -- Validate the action string
    local validActions = { fold = true, check = true, call = true, raise = true, allin = true }
    if not validActions[action] then
        dbg('EVENT', 'playerAction REJECTED — invalid action "%s"', action)
        return
    end

    processAction(tableId, src, action, amount)
end)

---------------------------------------------------------------
-- Dynamic table creation helper
---------------------------------------------------------------
---@param tableKey string  coords-based key (e.g. "123.4_567.8_90.1")
---@param data table       { coords, heading }
---@return integer tableId
local function getOrCreateDynamicTable(tableKey, data)
    -- Check if already registered
    local existing = tableKeyToId[tableKey]
    if existing and tables[existing] then
        return existing
    end

    -- Create new table entry
    local tableId = nextDynamicId
    nextDynamicId = nextDynamicId + 1

    -- Rebuild table coords from network-serialized data
    local dc = data.coords or {}
    local tableCoords = vector3(tonumber(dc.x) or dc[1] or 0.0, tonumber(dc.y) or dc[2] or 0.0, tonumber(dc.z) or dc[3] or 0.0)

    -- Register in Config.Tables so getTableSetting() works
    -- Seat coords are NOT predefined — they're filled in per-seat when a
    -- player sits down on whichever chair they chose.
    Config.Tables[tableId] = {
        label   = 'Poker Table',
        coords  = tableCoords,
        heading = tonumber(data.heading) or 0.0,
        seats   = {},
    }

    -- Create the session with maxSeats empty slots. Physical chair count
    -- in the world is irrelevant — it's a player-count cap only.
    local seatCount = getTableSetting(tableId, 'maxSeats') or 8
    local seats = {}
    for i = 1, seatCount do
        seats[i] = {
            playerId = nil,
            playerName = nil,
            state = 'EMPTY',
            chips = 0,
            bet = 0,
            hand = {},
            totalBet = 0,
            coords = nil,   -- filled in when a player sits (from their chosen chair)
            heading = nil,
        }
    end

    tables[tableId] = {
        id = tableId,
        phase = 'IDLE',
        seats = seats,
        deck = nil,
        communityCards = {},
        pot = 0,
        sidePots = {},
        dealerSeat = 0,
        activeSeat = nil,
        actionStartTime = nil,
        currentBet = 0,
        lastRaiseSize = 0,
    }

    tableKeyToId[tableKey] = tableId

    if Config.Debug then
        print(('[prompt_poker] Dynamic table %d created at %s with %d seats (cap)'):format(
            tableId, tableKey, seatCount
        ))
    end

    return tableId
end

---------------------------------------------------------------
-- Event: Discover table (client found a table in the world)
-- Creates or finds the session, then sends table info + joins
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:discoverTable', function(data)
    local src = source
    if rateLimited(src, 'discoverTable') then return end

    dbg('EVENT', 'discoverTable — src=%d key=%s chairs=%s', src, tostring(data and data.tableKey), tostring(data and data.chairCount))

    if type(data) ~= 'table' or not data.tableKey then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Invalid table data.' })
        return
    end

    -- Check if player is already at a table
    if playerTable[src] then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'You are already at a table.' })
        return
    end

    local tableId = getOrCreateDynamicTable(data.tableKey, data)
    local ts = tables[tableId]

    -- Reject early if the table is full — no point opening the lobby
    if not findEmptySeat(tableId) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Table is full.' })
        return
    end

    -- Send table info to the client
    local currMode = Framework.ResolveTableCurrency(tableId)
    local info = {
        id = tableId,
        label = Config.Tables[tableId] and Config.Tables[tableId].label or ('Table ' .. tableId),
        phase = ts.phase,
        seatedCount = getSeatedCount(tableId),
        totalSeats = #ts.seats,
        smallBlind = getTableSetting(tableId, 'smallBlind'),
        bigBlind = getTableSetting(tableId, 'bigBlind'),
        buyInMin = getTableSetting(tableId, 'buyInMin'),
        buyInMax = getTableSetting(tableId, 'buyInMax'),
        buyInStep = getTableSetting(tableId, 'buyInStep'),
        betStep = getTableSetting(tableId, 'betStep'),
        allowRebuy = getTableSetting(tableId, 'allowRebuy'),
        currencyMode = currMode,
    }
    dbg('EVENT', 'tableInfo — T%d mode=%s buyStep=%d betStep=%d',
        tableId, currMode,
        info.buyInStep or 0, info.betStep or 0)

    TriggerClientEvent('prompt_poker:client:tableInfo', src, tableId, info)
end)

---------------------------------------------------------------
-- Event: Table info request (before joining)
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:requestTableInfo', function(tableId)
    local src = source
    if rateLimited(src, 'requestTableInfo') then return end

    tableId = tonumber(tableId)
    if not tableId or not tables[tableId] then return end

    local ts = tables[tableId]

    -- Reject early if the table is full
    if not findEmptySeat(tableId) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Table is full.' })
        return
    end

    local info = {
        id = tableId,
        label = Config.Tables[tableId] and Config.Tables[tableId].label or ('Table ' .. tableId),
        phase = ts.phase,
        seatedCount = getSeatedCount(tableId),
        totalSeats = #ts.seats,
        smallBlind = getTableSetting(tableId, 'smallBlind'),
        bigBlind = getTableSetting(tableId, 'bigBlind'),
        buyInMin = getTableSetting(tableId, 'buyInMin'),
        buyInMax = getTableSetting(tableId, 'buyInMax'),
        allowRebuy = getTableSetting(tableId, 'allowRebuy'),
    }

    TriggerClientEvent('prompt_poker:client:tableInfo', src, tableId, info)
end)

---------------------------------------------------------------
-- Player disconnect handler
---------------------------------------------------------------
AddEventHandler('playerDropped', function(reason)
    local src = source
    local tableId = playerTable[src]
    if not tableId then
        -- Clean up rate limit data
        lastAction[src] = nil
        return
    end

    local ts = tables[tableId]
    if not ts then
        playerTable[src] = nil
        playerSeat[src] = nil
        lastAction[src] = nil
        return
    end

    local seatIdx = playerSeat[src]
    if not seatIdx then
        playerTable[src] = nil
        lastAction[src] = nil
        return
    end

    local seat = ts.seats[seatIdx]
    if not seat then
        playerTable[src] = nil
        playerSeat[src] = nil
        lastAction[src] = nil
        return
    end

    if Config.Debug then
        print(('[prompt_poker] Player %d disconnected from table %d (reason: %s)'):format(src, tableId, reason or 'unknown'))
    end

    -- If in active hand and it's their turn, fold
    if seat.state == 'ACTIVE' and ts.activeSeat == seatIdx then
        seat.state = 'FOLDED'
        broadcastToTable(tableId, 'prompt_poker:client:playerActed', seatIdx, 'fold', 0)

        local inHand = 0
        local lastSeat = nil
        for si, s in pairs(ts.seats) do
            if s.state == 'ACTIVE' or s.state == 'ALL_IN' then
                inHand = inHand + 1
                lastSeat = si
            end
        end

        if inHand <= 1 and lastSeat then
            for _, s2 in pairs(ts.seats) do
                if s2.state ~= 'EMPTY' then
                    ts.pot = ts.pot + s2.bet
                    s2.bet = 0
                end
            end
            -- Chips from the disconnected player are lost (already folded)
            freeSeat(tableId, seatIdx)
            instantWin(tableId, lastSeat)
        else
            -- Free the seat (chips are forfeited since player disconnected)
            -- Note: seat chips were already 0 or will be cleaned
            seat.chips = 0 -- forfeited
            freeSeat(tableId, seatIdx)
            advanceToNextPlayer(tableId)
        end
    elseif seat.state == 'ACTIVE' or seat.state == 'ALL_IN' or seat.state == 'FOLDED' then
        -- In hand but not their turn — mark fold and free after round
        if seat.state == 'ACTIVE' then
            seat.state = 'FOLDED'
        end
        -- Record disconnect as leave for profiles (before clearing src)
        Profile.recordLeave(src, 0)
        -- Forfeit chips on disconnect
        seat.chips = 0
        seat.leavingAfterRound = true
        -- Clear mappings now
        playerTable[src] = nil
        playerSeat[src] = nil
        lastAction[src] = nil
        -- Seat will be freed in finishRound
        -- But clear the playerId so we don't try to send events
        seat.playerId = nil
    else
        -- Not in hand, just free the seat (will cash out any chips)
        freeSeat(tableId, seatIdx)
    end

    -- Clean up
    lastAction[src] = nil
end)

---------------------------------------------------------------
-- Watchdog thread: handle stuck turns
---------------------------------------------------------------
CreateThread(function()
    while true do
        Wait(15000) -- check every 15 seconds

        for tableId, ts in pairs(tables) do
            if ts.activeSeat and ts.actionStartTime then
                local elapsed = os.time() - ts.actionStartTime
                local timer = getTableSetting(tableId, 'actionTimer')
                local grace = timer + 5 -- 5 second grace period

                if elapsed >= grace then
                    local seat = ts.seats[ts.activeSeat]
                    if seat and seat.state == 'ACTIVE' and seat.playerId then
                        if Config.Debug then
                            print(('[prompt_poker] Watchdog: auto-action for player %d at table %d (elapsed %ds)'):format(
                                seat.playerId, tableId, elapsed
                            ))
                        end

                        -- Auto-check if possible, otherwise auto-fold
                        local toCall = ts.currentBet - seat.bet
                        if toCall <= 0 then
                            processAction(tableId, seat.playerId, 'check', 0)
                        else
                            processAction(tableId, seat.playerId, 'fold', 0)
                        end
                    elseif seat and seat.state == 'ACTIVE' and not seat.playerId then
                        -- Ghost seat, force fold
                        seat.state = 'FOLDED'
                        broadcastToTable(tableId, 'prompt_poker:client:playerActed', ts.activeSeat, 'fold', 0)
                        advanceToNextPlayer(tableId)
                    end
                end
            end

            -- Also handle leavingAfterRound flags outside of active hands
            if ts.phase == 'IDLE' or ts.phase == 'ROUND_END' then
                for si, seat in pairs(ts.seats) do
                    if seat.leavingAfterRound then
                        seat.leavingAfterRound = nil
                        freeSeat(tableId, si)
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------
-- Resource start
---------------------------------------------------------------
AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    initTables()
    print('[prompt_poker] ^2Texas Hold\'em poker server started^0')
end)

-- Also init if the script loads after resource start (hot reload)
CreateThread(function()
    Wait(200)
    if not next(tables) then
        initTables()
    end
end)

---------------------------------------------------------------
-- Chair animation sync — relay doer's phase to nearby viewers
---------------------------------------------------------------
RegisterNetEvent('prompt_poker:server:chairAnimPhase', function(phase, x, y, z, heading, netId)
    local src = source
    local radius = Config.ChairAnim and Config.ChairAnim.syncRadius or 80.0
    local players = GetPlayers()
    for _, pid in ipairs(players) do
        local target = tonumber(pid)
        if target ~= src then
            local ped = GetPlayerPed(target)
            if ped and ped ~= 0 then
                local c = GetEntityCoords(ped)
                if #(vector3(x, y, z) - c) <= radius then
                    TriggerClientEvent('prompt_poker:client:chairAnimSync', target, phase, x, y, z, heading, netId)
                end
            end
        end
    end
end)

---------------------------------------------------------------
-- Chair animation prop — SERVER-spawned networked entity. The doer
-- attaches their ped to it; an attachment only replicates to other
-- players when both entities are networked, and server-side creation
-- also works under sv_entityLockdown 'strict'. One prop per player.
---------------------------------------------------------------
local chairProps = {} -- [src] = entity

local function deletePlayerChair(src)
    local e = chairProps[src]
    if e and DoesEntityExist(e) then DeleteEntity(e) end
    chairProps[src] = nil
end

lib.callback.register('prompt_poker:spawnChairProp', function(source, model, x, y, z, heading)
    deletePlayerChair(source) -- never leave a previous one behind

    local hash = type(model) == 'number' and model or joaat(model)
    local entity = CreateObjectNoOffset(hash, x + 0.0, y + 0.0, z + 0.0, true, false, false)
    if not entity or entity == 0 then return 0 end

    -- Wait for the entity to be assigned a network id
    local netId = 0
    local attempts = 0
    while netId == 0 and attempts < 50 do
        netId = NetworkGetNetworkIdFromEntity(entity)
        if netId ~= 0 then break end
        Wait(20)
        attempts = attempts + 1
    end
    if netId == 0 then
        DeleteEntity(entity)
        return 0
    end

    SetEntityHeading(entity, heading + 0.0)
    FreezeEntityPosition(entity, true)
    chairProps[source] = entity
    return netId
end)

RegisterNetEvent('prompt_poker:deleteChairProp', function()
    deletePlayerChair(source)
end)

AddEventHandler('playerDropped', function()
    deletePlayerChair(source)
end)
