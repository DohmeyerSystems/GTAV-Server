-- ============================================================
-- client/hud.lua — Immersive HUD controller (new stack)
-- ------------------------------------------------------------
-- This file is the single entry point for driving the new HUD
-- (#hud-root) from game state. Phase B agents fill in the
-- feature-specific logic. The event contract below is the
-- shared spec all three agents work against.
-- ============================================================

-- ╔══════════════════════════════════════════════════════════╗
-- ║  NUI MESSAGE CONTRACT (Lua → browser)                    ║
-- ╠══════════════════════════════════════════════════════════╣
-- ║                                                          ║
-- ║  Boot (sent once from client/nui.lua):                   ║
-- ║    poker:setLocale  { strings }                          ║
-- ║    poker:config     { profileEnabled, keys }             ║
-- ║                                                          ║
-- ║  HUD visibility:                                         ║
-- ║    poker:hudShow                                         ║
-- ║    poker:hudHide                                         ║
-- ║                                                          ║
-- ║  Phase & legend state:                                   ║
-- ║    poker:hudPhase { phase = 'lobby'|'waiting'|'turn'     ║
-- ║                            |'idle',                      ║
-- ║                     activeActions = { 'fold','call',...} ║
-- ║                   }                                      ║
-- ║                                                          ║
-- ║  Lobby card:                                             ║
-- ║    poker:hudLobby { show=true, ready, playerCount,       ║
-- ║                    minPlayers, startingIn }              ║
-- ║    poker:hudLobby { show=false }                         ║
-- ║                                                          ║
-- ║  Pot strip (top-center):                                 ║
-- ║    poker:hudPot { pot, round, activeSeatIndex }          ║
-- ║                                                          ║
-- ║  2D player labels (world-tracked):                       ║
-- ║    poker:hudLabels { labels = {                          ║
-- ║        { seatIndex, name, stack, posTag='SB'|'BB'|'D'    ║
-- ║          |nil, bet, state='ACTIVE'|'FOLDED'|'ALL_IN'     ║
-- ║          |'SEATED'|'EMPTY', screen = { x, y, visible }   ║
-- ║          }, ... } }                                      ║
-- ║    (pushed every frame while seated; screen coords       ║
-- ║     precomputed in Lua from GetScreenCoordFromWorldCoord)║
-- ║                                                          ║
-- ║  Hole cards:                                             ║
-- ║    poker:hudHoleCards { cards = { {suit,value}, ... } }  ║
-- ║    poker:hudPeek      { on = true|false }                ║
-- ║                                                          ║
-- ║  Action strip (your turn only):                          ║
-- ║    poker:hudTurn { yourTurn=true, canCheck, toCall,      ║
-- ║                    minRaise, maxRaise, timerSec }        ║
-- ║    poker:hudTurn { yourTurn=false }                      ║
-- ║                                                          ║
-- ║  Raise bar:                                              ║
-- ║    poker:hudRaiseOpen  { min, max, step }                ║
-- ║    poker:hudRaiseClose                                   ║
-- ║    poker:hudRaiseNudge { delta }  (scroll wheel)         ║
-- ║                                                          ║
-- ║  Timer progress line:                                    ║
-- ║    poker:hudProgressStart { seconds }                    ║
-- ║    poker:hudProgressStop                                 ║
-- ║                                                          ║
-- ║  Transient floats over seats:                            ║
-- ║    poker:hudFloat { seatIndex, text, color, ms }         ║
-- ║                                                          ║
-- ╠══════════════════════════════════════════════════════════╣
-- ║  NUI CALLBACK CONTRACT (browser → Lua)                   ║
-- ╠══════════════════════════════════════════════════════════╣
-- ║    hudAction    { action='fold'|'call'|'check'           ║
-- ║                          |'raise'|'allin', amount? }     ║
-- ║    hudReady     { ready = true|false }                   ║
-- ║    hudLeave     {}                                       ║
-- ║    hudEmote     { id = 'fistPump'|'facePalm'|... }       ║
-- ║    hudAnim      { id = 'smoke'|'drink'|'phone'|'stop' }  ║
-- ║    hudPeek      { on = true|false }                      ║
-- ║    hudCursor    { on = true|false }                      ║
-- ║    hudRaiseSet  { amount }  (NUI confirmed the value)    ║
-- ╚══════════════════════════════════════════════════════════╝

-------------------------------------------------
-- Shared module-level state
-- (Phase B agents add their own state in their files)
-------------------------------------------------
PokerHUD = PokerHUD or {}

PokerHUD.state = {
    visible      = false,
    phase        = 'idle',      -- lobby | waiting | turn | idle
    seatIndex    = nil,
    tableId      = nil,
    cursorOn     = false,
    peekActive   = false,
    raiseOpen    = false,
    raiseAmount  = 0,
    raiseMin     = 0,
    raiseMax     = 0,
    -- Client-side action lock. True only between yourTurn → we act /
    -- turn ends. Action keys / hudAction callback refuse to fire while
    -- false so a spammed key cannot produce duplicate server events.
    myTurn       = false,
    labelsThreadRunning = false,
}

-------------------------------------------------
-- Thin wrappers — every other module pushes NUI
-- messages through these so the contract stays
-- in one place.
-------------------------------------------------
function PokerHUD.show()
    PokerHUD.state.visible = true
    SendNUIMessage({ action = 'poker:hudShow' })
end

function PokerHUD.hide()
    PokerHUD.state.visible = false
    SendNUIMessage({ action = 'poker:hudHide' })
end

function PokerHUD.setPhase(phase, activeActions)
    PokerHUD.state.phase = phase
    SendNUIMessage({
        action = 'poker:hudPhase',
        phase = phase,
        activeActions = activeActions or {},
    })
end

function PokerHUD.showLobby(data)
    SendNUIMessage({
        action = 'poker:hudLobby',
        show = true,
        ready       = data.ready,
        playerCount = data.playerCount,
        minPlayers  = data.minPlayers,
        startingIn  = data.startingIn,
    })
end

function PokerHUD.hideLobby()
    SendNUIMessage({ action = 'poker:hudLobby', show = false })
end

function PokerHUD.setPot(pot, round, activeSeatIndex)
    SendNUIMessage({
        action = 'poker:hudPot',
        pot = pot, round = round, activeSeatIndex = activeSeatIndex,
    })
end

function PokerHUD.setHoleCards(cards)
    SendNUIMessage({ action = 'poker:hudHoleCards', cards = cards or {} })
end

function PokerHUD.setPeek(on)
    PokerHUD.state.peekActive = on and true or false
    SendNUIMessage({ action = 'poker:hudPeek', on = PokerHUD.state.peekActive })
end

function PokerHUD.showTurn(turnData)
    SendNUIMessage({
        action = 'poker:hudTurn',
        yourTurn = true,
        canCheck  = turnData.canCheck,
        toCall    = turnData.toCall,
        minRaise  = turnData.minRaise,
        maxRaise  = turnData.maxRaise,
        timerSec  = turnData.timerSec,
    })
end

function PokerHUD.hideTurn()
    SendNUIMessage({ action = 'poker:hudTurn', yourTurn = false })
end

function PokerHUD.openRaise(min, max, step)
    PokerHUD.state.raiseOpen = true
    PokerHUD.state.raiseMin  = min
    PokerHUD.state.raiseMax  = max
    PokerHUD.state.raiseAmount = min
    SendNUIMessage({ action = 'poker:hudRaiseOpen', min = min, max = max, step = step or 1 })
    -- Auto-enable cursor so the player can drag the rail + type a custom amount.
    -- Keep game input alive so F/C/R keybinds still work while the bar is open.
    PokerHUD.state._raiseCursorOwned = not PokerHUD.state.cursorOn
    if PokerHUD.state._raiseCursorOwned then
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(true)
        PokerHUD.state.cursorOn = true
    end
end

function PokerHUD.closeRaise()
    PokerHUD.state.raiseOpen = false
    SendNUIMessage({ action = 'poker:hudRaiseClose' })
    -- Release cursor mode only if we were the one who turned it on.
    if PokerHUD.state._raiseCursorOwned then
        PokerHUD.state._raiseCursorOwned = false
        PokerHUD.state.cursorOn = false
        SetNuiFocus(false, false)
    end
end

function PokerHUD.nudgeRaise(delta)
    if not PokerHUD.state.raiseOpen then return end
    SendNUIMessage({ action = 'poker:hudRaiseNudge', delta = delta })
end

function PokerHUD.startProgress(seconds)
    SendNUIMessage({ action = 'poker:hudProgressStart', seconds = seconds or 30 })
end

function PokerHUD.stopProgress()
    SendNUIMessage({ action = 'poker:hudProgressStop' })
end

function PokerHUD.pushFloat(seatIndex, text, color, ms)
    SendNUIMessage({
        action = 'poker:hudFloat',
        seatIndex = seatIndex, text = text, color = color, ms = ms or 6000,
    })
end

function PokerHUD.pushLabels(labels)
    SendNUIMessage({ action = 'poker:hudLabels', labels = labels })
end

-------------------------------------------------
-- NUI callbacks — wire cursor-mode clicks from the HUD layers
-- back to server/client state. Keybinds.lua overrides hudRaiseSet
-- with its own handler to sync amount state.
-------------------------------------------------
RegisterNUICallback('hudAction', function(data, cb)
    -- data: { action='fold'|'check'|'call'|'raise'|'allin', amount? }
    -- Gate on myTurn so a double-click / spammed key can't produce
    -- duplicate events. Server still validates — this is belt + braces.
    if not PokerHUD.state.visible then
        cb({ ok = false, reason = 'notVisible' }); return
    end
    if not PokerHUD.state.myTurn then
        cb({ ok = false, reason = 'notYourTurn' }); return
    end
    local tableId = PokerHUD.state.tableId or myTableId
    if not tableId then cb({ ok = false, reason = 'noTable' }); return end

    local action = data and data.action
    local valid = (action == 'fold' or action == 'check' or action == 'call'
                   or action == 'allin' or action == 'raise')
    if not valid then cb({ ok = false, reason = 'badAction' }); return end

    -- Optimistic lock: clear turn + hide action strip + stop timer BEFORE
    -- firing so the UI responds instantly and subsequent presses no-op.
    PokerHUD.state.myTurn = false
    PokerHUD.hideTurn()
    PokerHUD.stopProgress()
    if PokerHUD.state.raiseOpen then PokerHUD.closeRaise() end

    if action == 'raise' then
        local amt = tonumber(data and data.amount) or PokerHUD.state.raiseAmount or 0
        TriggerServerEvent('prompt_poker:server:playerAction', tableId, 'raise', amt)
    else
        TriggerServerEvent('prompt_poker:server:playerAction', tableId, action, 0)
    end
    cb({ ok = true })
end)

RegisterNUICallback('hudReady', function(data, cb)
    if not PokerHUD.state.tableId then cb({ ok = false }); return end
    TriggerServerEvent('prompt_poker:server:toggleReady', PokerHUD.state.tableId)
    cb({ ok = true })
end)

RegisterNUICallback('hudLeave', function(_, cb)
    TriggerServerEvent('prompt_poker:server:standUp')
    cb({ ok = true })
end)

RegisterNUICallback('hudEmote', function(data, cb)
    if PokerAnims and PokerAnims.playEmote and data and data.id then
        PokerAnims.playEmote(data.id)
    end
    cb({ ok = true })
end)

RegisterNUICallback('hudAnim', function(data, cb)
    if not PokerAnims or not data or not data.id then cb({ ok = false }); return end
    if data.id == 'stop' then
        PokerAnims.stopIdle()
    else
        PokerAnims.startIdle(data.id)
    end
    cb({ ok = true })
end)

RegisterNUICallback('hudPeek', function(data, cb)
    PokerHUD.setPeek(data and data.on == true)
    cb({ ok = true })
end)

RegisterNUICallback('hudCursor', function(data, cb)
    PokerHUD.setCursor(data and data.on == true)
    cb({ ok = true })
end)

-- Stub — keybinds.lua overrides this to sync raise amount state
RegisterNUICallback('hudRaiseSet', function(_, cb) cb({ ok = true }) end)

-------------------------------------------------
-- Appended helper — cursor-mode toggle wrapper.
-- Keeps SetNuiFocus / SetNuiFocusKeepInput semantics in one place so
-- keybinds.lua and any future module toggle cursor identically.
-------------------------------------------------
function PokerHUD.setCursor(on)
    PokerHUD.state.cursorOn = on and true or false
    if PokerHUD.state.cursorOn then
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(true)
    else
        SetNuiFocus(false, false)
    end
end

-------------------------------------------------
-- HUD lifecycle — map server state into the new HUD.
-- Listens to existing client events (seatAssigned/seatCleared,
-- stateUpdate, yourTurn) and drives PokerHUD.* accordingly.
-------------------------------------------------

-- Cache of most recent public state (phase + seats + active seat).
-- Used to derive HUD phase + pot/round updates without re-hitting server.
local _cachedState = nil

--- Map server-side table phase → HUD phase.
--- @param serverPhase string  'IDLE' | 'STARTING' | 'DEALING' | 'PREFLOP'
---                           | 'FLOP' | 'TURN' | 'RIVER' | 'SHOWDOWN'
---                           | 'ROUND_END'
--- @param yourTurn boolean
--- @return string  'lobby' | 'waiting' | 'turn' | 'idle'
local function mapPhase(serverPhase, yourTurn)
    if serverPhase == 'IDLE' or serverPhase == 'STARTING' then
        return 'lobby'
    end
    if yourTurn then return 'turn' end
    return 'waiting'
end

--- Map server round phase → locale-friendly round key for pot strip.
local function mapRound(serverPhase)
    if serverPhase == 'PREFLOP'  then return 'preflop'  end
    if serverPhase == 'FLOP'     then return 'flop'     end
    if serverPhase == 'TURN'     then return 'turn'     end
    if serverPhase == 'RIVER'    then return 'river'    end
    if serverPhase == 'SHOWDOWN' then return 'showdown' end
    return ''
end

--- Find our seat in the public state (returns mySeat, seatedCount, totalSeats).
--- Server sends `seats` as a sparse index-keyed table (not an array), so we
--- can't use `#state.seats` — we have to walk it and count populated slots.
local function findMySeat(state)
    if not state or not state.seats then return nil, 0, 0 end
    local total  = state.totalSeats or 0
    local seated = 0
    local mine   = nil
    for si, seat in pairs(state.seats) do
        if seat.playerId then seated = seated + 1 end
        if si == PokerHUD.state.seatIndex then mine = seat end
    end
    return mine, seated, total
end

RegisterNetEvent('prompt_poker:client:seatAssigned', function(tableId, seatIndex)
    PokerHUD.state.tableId   = tableId
    PokerHUD.state.seatIndex = seatIndex
    PokerHUD.show()
    PokerHUD.setPhase('lobby', {})
    PokerHUD.showLobby({
        ready       = false,
        playerCount = 1,
        minPlayers  = (Config.Defaults and Config.Defaults.minPlayers) or 2,
        startingIn  = nil,
    })
end)

RegisterNetEvent('prompt_poker:client:seatCleared', function()
    PokerHUD.state.tableId   = nil
    PokerHUD.state.seatIndex = nil
    PokerHUD.state.myTurn    = false
    PokerHUD.hideLobby()
    PokerHUD.hideTurn()
    PokerHUD.stopProgress()
    PokerHUD.hide()
    _cachedState = nil
end)

RegisterNetEvent('prompt_poker:client:stateUpdate', function(state)
    _cachedState = state
    if not PokerHUD.state.visible then return end

    local mySeat, seated, total = findMySeat(state)
    local phase = state.phase or 'IDLE'

    -- If the active seat is no longer ours, the turn has moved on —
    -- drop the myTurn lock + hide action strip + stop timer. Covers the
    -- case where we didn't act (timed out, auto-folded) and never got
    -- an explicit turnEnded.
    if PokerHUD.state.myTurn
       and state.activeSeat ~= PokerHUD.state.seatIndex then
        PokerHUD.state.myTurn = false
        PokerHUD.hideTurn()
        PokerHUD.stopProgress()
    end

    -- Safety net: if it IS our seat but myTurn is false (lost the yourTurn
    -- event), re-show the action strip from cached turn data. Without this,
    -- a dropped NUI message leaves the player unable to act until timeout.
    if not PokerHUD.state.myTurn
       and state.activeSeat == PokerHUD.state.seatIndex
       and PokerHUD.state.seatIndex ~= nil
       and (PokerHUD.state.toCall ~= nil or PokerHUD.state.raiseMin ~= nil) then
        PokerHUD.state.myTurn = true
        PokerHUD.showTurn({
            canCheck = PokerHUD.state.canCheck,
            toCall   = PokerHUD.state.toCall or 0,
            minRaise = PokerHUD.state.raiseMin or 0,
            maxRaise = PokerHUD.state.raiseMax or 0,
            timerSec = (Config.Defaults and Config.Defaults.turnSeconds) or 30,
        })
    end

    -- Drive HUD phase. yourTurn=false here; the dedicated yourTurn event
    -- flips us into 'turn' when our action is needed.
    local hudPhase = mapPhase(phase, false)
    if hudPhase ~= PokerHUD.state.phase then
        PokerHUD.setPhase(hudPhase, {})
    end

    -- Lobby data refresh
    if hudPhase == 'lobby' then
        PokerHUD.showLobby({
            ready       = mySeat and mySeat.ready or false,
            playerCount = seated,
            minPlayers  = (Config.Defaults and Config.Defaults.minPlayers) or 2,
            startingIn  = state.startingIn,
        })
    else
        PokerHUD.hideLobby()
    end

    -- Pot / round strip
    PokerHUD.setPot(state.pot or 0, mapRound(phase), state.activeSeatIndex)
end)

RegisterNetEvent('prompt_poker:client:yourTurn', function(turnData)
    if not PokerHUD.state.visible then return end

    -- Server sends { tableId, seatIndex, actions={'fold','call','raise',...},
    --                callAmount, minRaise, maxRaise, timeLimit }.
    -- Normalize to HUD-friendly shape.
    local actionSet = {}
    for _, a in ipairs(turnData.actions or {}) do actionSet[a] = true end
    local canCheck = actionSet.check == true

    local active = {}
    if actionSet.fold  then active[#active+1] = 'fold'  end
    if actionSet.call or actionSet.check then active[#active+1] = 'call' end
    if actionSet.raise or actionSet.allin then active[#active+1] = 'raise' end

    PokerHUD.setPhase('turn', active)
    -- Cache raise bounds so the R keybind can seed the raise bar without
    -- waiting for a separate message. Keybinds.lua reads state.raiseMin/Max.
    PokerHUD.state.raiseMin = turnData.minRaise or 0
    PokerHUD.state.raiseMax = turnData.maxRaise or 0
    PokerHUD.state.canCheck = canCheck
    PokerHUD.state.toCall   = turnData.callAmount or 0
    PokerHUD.state.myTurn   = true
    PokerHUD.showTurn({
        canCheck = canCheck,
        toCall   = turnData.callAmount or 0,
        minRaise = turnData.minRaise or 0,
        maxRaise = turnData.maxRaise or 0,
        timerSec = turnData.timeLimit or 30,
    })
    if turnData.timeLimit and turnData.timeLimit > 0 then
        PokerHUD.startProgress(turnData.timeLimit)
    end
end)

RegisterNetEvent('prompt_poker:client:turnEnded', function()
    PokerHUD.state.myTurn = false
    PokerHUD.hideTurn()
    PokerHUD.stopProgress()
    if PokerHUD.state.phase == 'turn' then
        PokerHUD.setPhase('waiting', {})
    end
end)

-- Float a "+$N" label over the raiser's stack when a raise happens.
RegisterNetEvent('prompt_poker:client:playerActed', function(seatIndex, action, amount)
    if not PokerHUD.state.visible then return end
    if action == 'raise' or action == 'allin' then
        PokerHUD.pushFloat(seatIndex, string.format('+$%d', amount or 0), 'gold', 6000)
    end
end)
