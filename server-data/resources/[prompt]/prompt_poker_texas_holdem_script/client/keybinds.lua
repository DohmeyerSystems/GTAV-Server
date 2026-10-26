-- ============================================================
-- client/keybinds.lua — Player-facing keybinds for the poker HUD
-- ------------------------------------------------------------
-- All keys come from Config.Keys and are registered via
-- RegisterKeyMapping so they show up in FiveM's key-mapping UI
-- and players can remap them.
--
-- Every interaction early-returns if the player isn't seated
-- or the HUD isn't visible — keys are inert outside a session.
-- ============================================================

-------------------------------------------------
-- Guards — shared across every handler
-------------------------------------------------
local function sessionActive()
    return isSeated == true and PokerHUD and PokerHUD.state and PokerHUD.state.visible == true
end

-------------------------------------------------
-- 1. READY (SPACE)  — +pokerReady / -pokerReady
-------------------------------------------------
-- SPACE is a toggle tap — we fire the server event on press only.
-- SPACE is also bound to focus-cam (hold-to-peek). Ready only fires in
-- pre-hand phases so mid-hand SPACE taps don't spam toggleReady.
local READY_PHASES = { idle = true, lobby = true, waiting = true }
RegisterCommand('+pokerReady', function()
    if not sessionActive() then return end
    local phase = PokerHUD.state.phase or 'idle'
    if not READY_PHASES[phase] then return end
    local tableId = PokerHUD.state.tableId or myTableId
    if not tableId then return end
    TriggerServerEvent('prompt_poker:server:toggleReady', tableId)
end, false)
RegisterCommand('-pokerReady', function() end, false)
RegisterKeyMapping('+pokerReady', 'Poker — Toggle ready', 'keyboard', Config.Keys.ready or 'SPACE')

-------------------------------------------------
-- 2. PEEK (V)  — +pokerPeek / -pokerPeek
-------------------------------------------------
-- Hold to reveal hole cards. Press = show, release = hide.
RegisterCommand('+pokerPeek', function()
    if not sessionActive() then return end
    -- Only peek while a hand is in progress (hole cards exist).
    -- NUI ignores if no cards, so a light guard here is fine.
    PokerHUD.setPeek(true)
end, false)
RegisterCommand('-pokerPeek', function()
    if not PokerHUD or not PokerHUD.state then return end
    if not PokerHUD.state.peekActive then return end
    PokerHUD.setPeek(false)
end, false)
RegisterKeyMapping('+pokerPeek', 'Poker — Peek hole cards (hold)', 'keyboard', Config.Keys.peek or 'V')

-------------------------------------------------
-- 3. FOCUS CAM (B)  — +pokerFocusCam / -pokerFocusCam
-------------------------------------------------
-- Hold to zoom overhead onto the community cards AND reveal hole cards.
-- The overviewCam/focusCam objects are file-local in main.lua; we call
-- the exported PokerSetCamFocus(on) helper.
local focusCamHeld = false
RegisterCommand('+pokerFocusCam', function()
    if not sessionActive() then return end
    if focusCamHeld then return end
    focusCamHeld = true
    if PokerSetCamFocus then PokerSetCamFocus(true) end
    if PokerHUD and PokerHUD.setPeek then PokerHUD.setPeek(true) end
end, false)
RegisterCommand('-pokerFocusCam', function()
    if not focusCamHeld then return end
    focusCamHeld = false
    if PokerSetCamFocus then PokerSetCamFocus(false) end
    if PokerHUD and PokerHUD.setPeek then PokerHUD.setPeek(false) end
end, false)
RegisterKeyMapping('+pokerFocusCam', 'Poker — Focus board + peek cards (hold)', 'keyboard', Config.Keys.focusCam or 'SPACE')

-------------------------------------------------
-- 4. CURSOR (GRAVE / ~)  — +pokerCursor / -pokerCursor
-------------------------------------------------
-- Tap to toggle cursor mode. On  = cursor visible + NUI clickable + game input passes.
-- Off = cursor hidden (NUI stays displayed via CSS).
local function setCursorMode(on)
    PokerHUD.state.cursorOn = on and true or false
    if on then
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(true)
    else
        SetNuiFocus(false, false)
    end
end

RegisterCommand('+pokerCursor', function()
    if not sessionActive() then return end
    setCursorMode(not PokerHUD.state.cursorOn)
end, false)
RegisterCommand('-pokerCursor', function() end, false)
RegisterKeyMapping('+pokerCursor', 'Poker — Toggle cursor', 'keyboard', Config.Keys.cursor or 'GRAVE')

-------------------------------------------------
-- 5. LEGEND (H)  — pokerLegend
-------------------------------------------------
-- Tap to toggle legend visibility. NUI keeps its own state.
RegisterCommand('pokerLegend', function()
    if not sessionActive() then return end
    SendNUIMessage({ action = 'poker:hudLegendToggle' })
end, false)
RegisterKeyMapping('pokerLegend', 'Poker — Toggle legend', 'keyboard', Config.Keys.legend or 'H')

-------------------------------------------------
-- 5b. TABLE PANEL TOGGLE (TAB) — pokerToggleTable
-- Hides / shows the full legacy table UI while seated. Hidden by default
-- once the hand starts (immersive hole cards + quick-action strip are
-- always on screen). Pressing TAB brings the detailed lobby/table panel
-- back up so the player can inspect stacks, bets, community cards etc.
-------------------------------------------------
RegisterCommand('pokerToggleTable', function()
    if not sessionActive() then return end
    SendNUIMessage({ action = 'poker:legacyToggle' })
end, false)
RegisterKeyMapping('pokerToggleTable', 'Poker — Toggle table panel', 'keyboard', Config.Keys.toggleTable or 'TAB')

-------------------------------------------------
-- 6. ACTIONS — fold / call / raise
-- All three share the same optimistic-lock pattern:
--   1. Bail if sessionActive / myTurn is false.
--   2. Clear myTurn + hide the action strip + stop the timer bar
--      BEFORE firing so the UI reacts instantly and a second keypress
--      can't produce a duplicate server event.
--   3. Fire TriggerServerEvent. Server still validates and is the
--      source of truth; this is belt + braces.
-------------------------------------------------
local function lockTurn()
    PokerHUD.state.myTurn = false
    PokerHUD.hideTurn()
    PokerHUD.stopProgress()
    if PokerHUD.state.raiseOpen then PokerHUD.closeRaise() end
end

RegisterCommand('pokerFold', function()
    if not sessionActive() then return end
    if not PokerHUD.state.myTurn then return end
    local tableId = PokerHUD.state.tableId or myTableId
    if not tableId then return end
    lockTurn()
    TriggerServerEvent('prompt_poker:server:playerAction', tableId, 'fold', 0)
end, false)
RegisterKeyMapping('pokerFold', 'Poker — Fold', 'keyboard', Config.Keys.fold or 'F')

-- Call / Check (C) — send the action the server actually expects based on
-- toCall. Server is lenient and coerces either way, but sending the right
-- verb keeps logs accurate and avoids a round-trip of ambiguity.
RegisterCommand('pokerCall', function()
    if not sessionActive() then return end
    if not PokerHUD.state.myTurn then return end
    local tableId = PokerHUD.state.tableId or myTableId
    if not tableId then return end
    local verb = PokerHUD.state.canCheck and 'check' or 'call'
    lockTurn()
    TriggerServerEvent('prompt_poker:server:playerAction', tableId, verb, 0)
end, false)
RegisterKeyMapping('pokerCall', 'Poker — Call / Check', 'keyboard', Config.Keys.call or 'C')

-------------------------------------------------
-- Raise (R) — first press opens bar, second press confirms.
-- While the bar is open, a scoped scroll-wheel thread nudges
-- the amount in big-blind increments.
-------------------------------------------------
local function getBigBlind()
    return (Config.Defaults and Config.Defaults.bigBlind) or 50
end

local function startRaiseScrollThread()
    CreateThread(function()
        local bb = getBigBlind()
        while PokerHUD.state.raiseOpen and sessionActive() do
            -- 14 = INPUT_CURSOR_SCROLL_UP, 15 = INPUT_CURSOR_SCROLL_DOWN
            if IsControlJustPressed(0, 14) then
                local newAmt = math.min(PokerHUD.state.raiseMax,
                    (PokerHUD.state.raiseAmount or PokerHUD.state.raiseMin) + bb)
                PokerHUD.state.raiseAmount = newAmt
                PokerHUD.nudgeRaise(bb)
            elseif IsControlJustPressed(0, 15) then
                local newAmt = math.max(PokerHUD.state.raiseMin,
                    (PokerHUD.state.raiseAmount or PokerHUD.state.raiseMin) - bb)
                PokerHUD.state.raiseAmount = newAmt
                PokerHUD.nudgeRaise(-bb)
            end
            Wait(0)
        end
    end)
end

local function confirmRaise()
    if not PokerHUD.state.raiseOpen then return end
    if not PokerHUD.state.myTurn then return end
    local tableId = PokerHUD.state.tableId or myTableId
    if not tableId then return end
    local amount = PokerHUD.state.raiseAmount or PokerHUD.state.raiseMin or 0
    lockTurn()
    TriggerServerEvent('prompt_poker:server:playerAction', tableId, 'raise', amount)
end

RegisterCommand('pokerRaise', function()
    if not sessionActive() then return end
    if not PokerHUD.state.myTurn then return end

    if PokerHUD.state.raiseOpen then
        -- Second press → confirm at current amount
        confirmRaise()
        return
    end

    -- First press → open the raise bar. Min/max come from the last
    -- yourTurn event we cached in hud.lua.
    local min = PokerHUD.state.raiseMin
    local max = PokerHUD.state.raiseMax
    if not min or min <= 0 then min = getBigBlind() end
    if not max or max <= 0 then max = min * 100 end
    PokerHUD.openRaise(min, max, getBigBlind())
    startRaiseScrollThread()
end, false)
RegisterKeyMapping('pokerRaise', 'Poker — Raise', 'keyboard', Config.Keys.raise or 'R')

-------------------------------------------------
-- 7. EMOTES (NUMPAD1..5)
-------------------------------------------------
local EMOTE_MAP = {
    emote1 = 'fistPump',
    emote2 = 'facePalm',
    emote3 = 'slowClap',
    emote4 = 'noWay',
    emote5 = 'mock',
}

local function registerEmote(cmdKey, emoteId, defaultKey, label)
    RegisterCommand('poker' .. cmdKey, function()
        if not sessionActive() then return end
        if PokerAnims and PokerAnims.playEmote then
            PokerAnims.playEmote(emoteId)
        end
    end, false)
    RegisterKeyMapping('poker' .. cmdKey, label, 'keyboard', Config.Keys[cmdKey] or defaultKey)
end

registerEmote('emote1', EMOTE_MAP.emote1, 'NUMPAD1', 'Poker — Emote: Fist Pump')
registerEmote('emote2', EMOTE_MAP.emote2, 'NUMPAD2', 'Poker — Emote: Face Palm')
registerEmote('emote3', EMOTE_MAP.emote3, 'NUMPAD3', 'Poker — Emote: Slow Clap')
registerEmote('emote4', EMOTE_MAP.emote4, 'NUMPAD4', 'Poker — Emote: No Way')
registerEmote('emote5', EMOTE_MAP.emote5, 'NUMPAD5', 'Poker — Emote: Mock')

-------------------------------------------------
-- 8. IDLE ANIMS (NUMPAD7-9 start, NUMPAD0 stop)
-------------------------------------------------
local function registerIdle(cmdKey, idleId, defaultKey, label)
    RegisterCommand('poker' .. cmdKey, function()
        if not sessionActive() then return end
        if PokerAnims and PokerAnims.startIdle then
            PokerAnims.startIdle(idleId)
        end
    end, false)
    RegisterKeyMapping('poker' .. cmdKey, label, 'keyboard', Config.Keys[cmdKey] or defaultKey)
end

registerIdle('animSmoke', 'smoke', 'NUMPAD7', 'Poker — Smoke')
registerIdle('animDrink', 'drink', 'NUMPAD8', 'Poker — Drink')
registerIdle('animPhone', 'phone', 'NUMPAD9', 'Poker — Phone')

RegisterCommand('pokerAnimStop', function()
    if not sessionActive() then return end
    if PokerAnims and PokerAnims.stopIdle then
        PokerAnims.stopIdle()
    end
end, false)
RegisterKeyMapping('pokerAnimStop', 'Poker — Stop idle anim', 'keyboard', Config.Keys.animStop or 'NUMPAD0')

-------------------------------------------------
-- NUI → Lua: browser confirmed a raise amount (e.g. quick-bet click)
-- We sync PokerHUD.state.raiseAmount so the next confirm uses it.
-- The existing stub in hud.lua is overridden by this registration.
-------------------------------------------------
RegisterNUICallback('hudRaiseSet', function(data, cb)
    if data and type(data.amount) == 'number' then
        PokerHUD.state.raiseAmount = data.amount
    end
    cb({ ok = true })
end)

-------------------------------------------------
-- First-sit legend auto-show hook
-- Fire lobby phase once seated so the legend JS can display itself.
-- Only fires the first time per session.
-------------------------------------------------
local _firstSitDone = false
AddEventHandler('prompt_poker:client:seatAssigned', function()
    if _firstSitDone then return end
    _firstSitDone = true
    SetTimeout(1000, function()
        if isSeated and PokerHUD and PokerHUD.setPhase then
            PokerHUD.setPhase('lobby', {})
        end
    end)
end)

AddEventHandler('prompt_poker:client:seatCleared', function()
    _firstSitDone = false
    -- Close the raise bar so its scoped thread exits cleanly on stand-up.
    if PokerHUD and PokerHUD.state and PokerHUD.state.raiseOpen then
        PokerHUD.closeRaise()
    end
    focusCamHeld = false
end)
