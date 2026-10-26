-- ============================================================
-- client/nui.lua — NUI bridge (server ↔ browser UI)
-- Transforms server data formats to match NUI expectations
-- ============================================================

-------------------------------------------------
-- Local state
-------------------------------------------------
local myHand          = nil   -- { card1, card2 } or nil
local isMyTurn        = false
local pendingTableId  = nil   -- tableId from tableInfo, before we join
local spawnedCommunityCount = 0  -- physical cards currently on the table

-------------------------------------------------
-- Sound effects — native AWC with NUI mp3 fallback
-------------------------------------------------

local nativeAudioReady = false

-- Send static config flags + locale strings to NUI on boot.
-- NUI caches strings into window.L so every render goes through the same source.
CreateThread(function()
    -- Small delay so NUI script.js has mounted its message listener
    Wait(250)
    SendNUIMessage({
        action = 'poker:setLocale',
        strings = Config.Locale,
    })
    SendNUIMessage({
        action = 'poker:config',
        profileEnabled = (Config.Profile and Config.Profile.enabled) == true,
        keys = Config.Keys,
    })
end)

-- Load audio banks (custom poker AWC + Casino DLC)
CreateThread(function()
    -- Custom poker sounds
    local attempts = 0
    while not RequestScriptAudioBank('audiodirectory/prompt_poker', false) do
        Wait(10)
        attempts = attempts + 1
        if attempts > 300 then break end -- 3s timeout
    end
    if attempts <= 300 then
        nativeAudioReady = true
    else
        print('[prompt_poker] ^3WARNING: Custom audio bank failed to load — using NUI mp3 fallback^0')
    end
    -- Casino DLC sounds
    local dlcAttempts = 0
    while not RequestScriptAudioBank('DLC_VINEWOOD/CASINO_GENERAL', false) do
        Wait(10)
        dlcAttempts = dlcAttempts + 1
        if dlcAttempts > 300 then break end
    end
end)

-- Custom sounds: native name + mp3 fallback
-- Native sounds: GTA frontend sounds (no fallback needed)
local SOUND_MAP = {
    deal         = { native = 'card_dealing',         mp3 = 'card_dealing' },
    dealLight    = { native = 'card_dealing_lighter',  mp3 = 'card_dealing_lighter' },
    chip         = { native = 'chips_drop',            mp3 = 'chips_drop' },
    shuffle      = { native = 'lotofcardsstock',       mp3 = 'lotofcardsstock' },
    fold         = { frontend = 'NAV_LEFT_RIGHT',      ref = 'HUD_FRONTEND_DEFAULT_SOUNDSET' },
    check        = { frontend = 'DLC_VW_CONTINUE',     ref = 'dlc_vw_table_games_frontend_sounds' },
    win          = { frontend = 'DLC_VW_WIN_CHIPS',    ref = 'dlc_vw_table_games_frontend_sounds' },
    betMax       = { frontend = 'DLC_VW_BET_MAX',      ref = 'dlc_vw_table_games_frontend_sounds' },
    error        = { frontend = 'DLC_VW_ERROR_MAX',    ref = 'dlc_vw_table_games_frontend_sounds' },
    timerWarning = { frontend = '5_SEC_WARNING',        ref = 'HUD_MINI_GAME_SOUNDSET' },
}

--- Play a poker sound effect by type
--- @param soundType string  key from SOUND_MAP
local function playPokerSound(soundType)
    local entry = SOUND_MAP[soundType]
    if not entry then return end

    if entry.native then
        if nativeAudioReady then
            -- Positional audio from player ped
            local soundId = GetSoundId()
            PlaySoundFromEntity(soundId, entry.native, PlayerPedId(), 'prompt_poker_soundset', false, 0)
            ReleaseSoundId(soundId)
        else
            -- Fallback: play mp3 through NUI
            SendNUIMessage({ action = 'poker:playSound', file = entry.mp3 })
        end
    elseif entry.frontend then
        PlaySoundFrontend(-1, entry.frontend, entry.ref, false)
    end
end

-------------------------------------------------
-- Helpers: transform server state to NUI format
-------------------------------------------------

--- Convert server seats table (1-indexed) to NUI players array (0-indexed)
--- @param state table server public state
--- @return table transformed state with players array
local function transformStateForNUI(state)
    if not state then return state end

    local players = {}
    if state.seats then
        for si, seat in pairs(state.seats) do
            if seat.state ~= 'EMPTY' then
                players[#players + 1] = {
                    name = seat.playerName or 'Player',
                    chips = seat.chips or 0,
                    bet = seat.bet or 0,
                    state = seat.state,
                    seatIndex = si - 1, -- Convert to 0-indexed for JS
                    totalBet = seat.totalBet,
                    ready = seat.ready or false,
                    playerId = seat.playerId, -- server src for profile lookup
                }
            end
        end
    end

    state.players = players
    -- Convert seat indices from 1-based (Lua) to 0-based (JS)
    -- dealerSeat=0 is a sentinel for "no dealer" — must stay nil, not become -1
    state.dealerSeat = (state.dealerSeat and state.dealerSeat > 0) and (state.dealerSeat - 1) or nil
    state.activeSeat = (state.activeSeat and state.activeSeat > 0) and (state.activeSeat - 1) or nil
    state.mySeatIndex = (mySeatIndex and mySeatIndex > 0) and (mySeatIndex - 1) or nil

    return state
end

-------------------------------------------------
-- Server → NUI event bridges
-------------------------------------------------

--- Receive hole cards
RegisterNetEvent('prompt_poker:client:receiveCards', function(card1, card2)
    myHand = { card1, card2 }
    SendNUIMessage({
        action = 'poker:setHand',
        cards  = { card1, card2 },
    })
    -- Also drive the always-on immersive hole cards (bottom-right).
    if PokerHUD and PokerHUD.setHoleCards then
        PokerHUD.setHoleCards({ card1, card2 })
    end
    playPokerSound('deal')
end)

--- Community cards dealt (flop=3, turn/river=1)
RegisterNetEvent('prompt_poker:client:dealCommunity', function(count)
    if Config.Debug then print(('[prompt_poker] dealCommunity received — count=%s native=%s'):format(tostring(count), tostring(nativeAudioReady))) end
    if count == 3 then
        playPokerSound('deal')
        SetTimeout(200, function() playPokerSound('dealLight') end)
        SetTimeout(400, function() playPokerSound('dealLight') end)
    else
        playPokerSound('dealLight')
    end
end)

--- Full state update (pot, community cards, seat stacks, etc.)
RegisterNetEvent('prompt_poker:client:stateUpdate', function(state)
    -- Refresh the "table full" cache so ox_target canInteract matches reality
    if state and state.seats and currentTableEntity and DoesEntityExist(currentTableEntity) then
        local occupied, total = 0, 0
        for _, seat in pairs(state.seats) do
            total = total + 1
            if seat.state and seat.state ~= 'EMPTY' then
                occupied = occupied + 1
            end
        end
        local tc = GetEntityCoords(currentTableEntity)
        local key = string.format('%.1f_%.1f_%.1f', tc.x, tc.y, tc.z)
        tableFullCache[key] = total > 0 and occupied >= total
    end

    local transformed = transformStateForNUI(state)
    SendNUIMessage({
        action = 'poker:stateUpdate',
        state  = transformed,
    })

    -- Spawn physical cards for any newly revealed community cards
    if state and state.communityCards and currentTableEntity and DoesEntityExist(currentTableEntity) then
        local newCount = #state.communityCards
        if newCount < spawnedCommunityCount then
            -- Board shrunk (new hand start) — clear and resync
            for i = 1, 5 do despawnProp('community_' .. i) end
            spawnedCommunityCount = 0
        end
        for i = spawnedCommunityCount + 1, newCount do
            spawnCommunityCardAtTable(currentTableEntity, i, state.communityCards[i])
        end
        spawnedCommunityCount = newCount
    end

    -- Update visual chip stacks per seat
    if state and state.seats and ChipStacks then
        ChipStacks.updateAll(state.seats)
    end
end)

--- It is our turn to act
--- Server sends: { tableId, seatIndex, actions, callAmount, minRaise, maxRaise, timeLimit }
--- NUI expects: { validActions, callAmount, minRaise, maxRaise, timer }
RegisterNetEvent('prompt_poker:client:yourTurn', function(data)
    isMyTurn = true
    SendNUIMessage({
        action       = 'poker:yourTurn',
        validActions = data.actions,      -- server field: actions
        callAmount   = data.callAmount,
        minRaise     = data.minRaise,
        maxRaise     = data.maxRaise,
        betStep      = data.betStep,
        timer        = data.timeLimit,    -- server field: timeLimit
    })
end)

--- Round ended — show results
--- Server sends winners with: playerName, winAmount, handName, bestCards, holeCards
--- NUI expects: name, amount, hand, cards
RegisterNetEvent('prompt_poker:client:roundEnd', function(winnerData)
    isMyTurn = false
    myHand   = nil

    -- Transform field names for NUI
    local nuiWinners = {}
    if winnerData then
        for _, w in ipairs(winnerData) do
            nuiWinners[#nuiWinners + 1] = {
                name = w.playerName or 'Unknown',
                hand = w.handName,
                amount = w.winAmount or 0,
                cards = w.bestCards,
                holeCards = w.holeCards,
                seatIndex = w.seatIndex and (w.seatIndex - 1) or nil,
            }
        end
    end

    -- Clear hole cards from display
    SendNUIMessage({ action = 'poker:clearHand' })
    if PokerHUD and PokerHUD.setHoleCards then
        PokerHUD.setHoleCards({})
    end

    SendNUIMessage({
        action  = 'poker:roundEnd',
        winners = nuiWinners,
    })
    playPokerSound('win')
end)

--- A new game/hand starts
--- Server broadcasts: publicState (single arg via broadcastToTable)
RegisterNetEvent('prompt_poker:client:gameStart', function(publicState)
    local transformed = transformStateForNUI(publicState)
    SendNUIMessage({
        action = 'poker:gameStart',
        state  = transformed,
    })
    playPokerSound('shuffle')

    -- Reset physical cards for the new hand
    if currentTableEntity and DoesEntityExist(currentTableEntity) then
        despawnCommunityAndDeck()
        spawnedCommunityCount = 0
        spawnDeckPileAtTable(currentTableEntity)
    end
end)

-- Counter reset piggybacks on seatCleared (main.lua already deletes props)
AddEventHandler('prompt_poker:client:seatCleared', function()
    spawnedCommunityCount = 0
end)

--- Another player acted (broadcast)
--- Server sends: seatIndex, action, amount
RegisterNetEvent('prompt_poker:client:playerActed', function(seatIndex, action, amount)
    SendNUIMessage({
        action       = 'poker:playerActed',
        seatIndex    = seatIndex and (seatIndex - 1) or nil,
        playerAction = action,
        amount       = amount,
    })

    -- Pick sound based on action type
    if action == 'fold' then
        playPokerSound('fold')
    elseif action == 'check' then
        playPokerSound('check')
    elseif action == 'call' or action == 'raise' or action == 'allin' then
        playPokerSound('chip')
    end
end)

--- Table info response (for "View Table" option)
--- Server sends: tableId, info with { label, seatedCount, totalSeats, smallBlind, bigBlind, buyInMin, buyInMax, allowRebuy }
--- NUI expects flat fields: tableName, playerCount, maxPlayers, minBuyin, maxBuyin
RegisterNetEvent('prompt_poker:client:tableInfo', function(tableId, info)
    -- Store for later — user hasn't joined yet
    pendingTableId = tableId

    -- Update table-full cache so the chair prompt can hide next frame
    if currentTableEntity and DoesEntityExist(currentTableEntity) then
        local tc = GetEntityCoords(currentTableEntity)
        local key = string.format('%.1f_%.1f_%.1f', tc.x, tc.y, tc.z)
        tableFullCache[key] = (info.seatedCount or 0) >= (info.totalSeats or 0)
    end

    -- Show NUI + enable cursor so the lobby is interactive
    SendNUIMessage({ action = 'poker:show' })
    SetNuiFocus(true, true)

    SendNUIMessage({
        action       = 'poker:tableInfo',
        tableName    = info.label or ('Table ' .. tableId),
        smallBlind   = info.smallBlind,
        bigBlind     = info.bigBlind,
        minBuyin     = info.buyInMin,
        maxBuyin     = info.buyInMax,
        buyInStep    = info.buyInStep,
        playerCount  = info.seatedCount,
        maxPlayers   = info.totalSeats,
        allowRebuy   = info.allowRebuy,
        currencyMode = info.currencyMode,
    })
end)

-------------------------------------------------
-- NUI Callbacks (browser → server)
-------------------------------------------------

--- Player submits an action (fold, check, call, raise, allIn)
RegisterNUICallback('playerAction', function(data, cb)
    if not myTableId or not isMyTurn then
        cb({ ok = false, reason = 'Not your turn' })
        return
    end

    isMyTurn = false
    TriggerServerEvent('prompt_poker:server:playerAction', myTableId, data.action, data.amount or 0)
    cb({ ok = true })
end)

--- Player requests to leave the table
RegisterNUICallback('leaveTable', function(data, cb)
    if myTableId then
        TriggerServerEvent('prompt_poker:server:standUp', myTableId)
    elseif pendingTableId then
        -- Was viewing lobby but not seated — just close NUI
        pendingTableId = nil
        pendingChair   = nil
        SendNUIMessage({ action = 'poker:hide' })
        SetNuiFocus(false, false)
    end
    cb({ ok = true })
end)

--- Player readies up
RegisterNUICallback('readyUp', function(data, cb)
    if not myTableId then
        cb({ ok = false, reason = 'Not at a table' })
        return
    end

    TriggerServerEvent('prompt_poker:server:readyUp', myTableId)
    cb({ ok = true })
end)

--- Player unreadies
RegisterNUICallback('unready', function(data, cb)
    if not myTableId then
        cb({ ok = false, reason = 'Not at a table' })
        return
    end

    TriggerServerEvent('prompt_poker:server:unready', myTableId)
    cb({ ok = true })
end)

--- Player buys in (initial join+buyin, or rebuy at existing table)
RegisterNUICallback('buyIn', function(data, cb)
    ClearPedTasksImmediately(PlayerPedId())
    if myTableId then
        -- Already at table — regular buy-in
        TriggerServerEvent('prompt_poker:server:buyIn', myTableId, data.amount)
        cb({ ok = true })
        return
    end

    if pendingTableId then
        -- Not seated yet — join the table AND buy in together.
        -- If the player clicked a chair, ship its pose so the server can bind
        -- the assigned seat to that world position. If they clicked the table
        -- (no pendingChair), server falls back to the table's own coords.
        local chairPayload = nil
        if pendingChair and pendingChair.coords then
            chairPayload = {
                coords  = pendingChair.coords,
                heading = pendingChair.heading,
            }
        end
        TriggerServerEvent('prompt_poker:server:joinQueue', pendingTableId, data.amount, chairPayload)
        cb({ ok = true })
        return
    end

    cb({ ok = false, reason = 'No table selected' })
end)

--- Player rebuys after busting
RegisterNUICallback('reBuy', function(data, cb)
    if not myTableId then
        cb({ ok = false, reason = 'Not at a table' })
        return
    end

    TriggerServerEvent('prompt_poker:server:reBuy', myTableId, data.amount)
    cb({ ok = true })
end)

--- ESC key pressed in NUI
-- The JS side already hid the NUI before firing this callback, so we
-- can't just "do nothing" when seated — that leaves the player stuck
-- with anim + cam + seat but no visible UI. Route through standUp
-- instead, which fires seatCleared → fullCleanup (anim, cam, controls,
-- props, NUI focus all reset).
RegisterNUICallback('closeUI', function(data, cb)
    if myTableId then
        -- Seated — full leave (same as the Leave button)
        TriggerServerEvent('prompt_poker:server:standUp', myTableId)
    elseif pendingTableId then
        -- Viewing lobby but not seated — close it
        pendingTableId = nil
        pendingChair   = nil
        SendNUIMessage({ action = 'poker:hide' })
        SetNuiFocus(false, false)
    end
    cb({ ok = true })
end)

-------------------------------------------------
-- Seat assigned — clear pending lobby state.
-- Only clear pendingTableId here; pendingChair is consumed by
-- main.lua's seatAssigned handler (which captures the entity
-- before any yield). Clearing it here would race with main.lua.
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:seatAssigned', function()
    pendingTableId = nil
end)

-------------------------------------------------
-- Resource stop — reset NUI state
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    myHand   = nil
    isMyTurn = false
end)
