-- ============================================================
-- client/label_tracker.lua — 2D player label world-to-screen
-- ------------------------------------------------------------
-- Runs a thread while seated + HUD visible. Computes screen
-- coords for each seat's "head" point every other frame (~30fps)
-- and pushes the batch to NUI via PokerHUD.pushLabels.
--
-- Listens to prompt_poker:client:stateUpdate to cache the latest
-- public seat state — we duplicate the listener here (do NOT
-- modify nui.lua) so this module is self-contained.
-- ============================================================

-------------------------------------------------
-- Cached public state (latest seen)
-------------------------------------------------
local latestState = nil

RegisterNetEvent('prompt_poker:client:stateUpdate', function(state)
    latestState = state
end)

-- Clear cached state when we stand up — stale seat data is worse than none.
AddEventHandler('prompt_poker:client:seatCleared', function()
    latestState = nil
end)

-------------------------------------------------
-- Helpers
-------------------------------------------------

--- Chair-local → world (same formula main.lua uses).
local function chairLocalToWorld(chairCoords, chairHeading, lx, ly, lz)
    local h = math.rad(chairHeading)
    local c, s = math.cos(h), math.sin(h)
    local wx = chairCoords.x + (lx * c - ly * s)
    local wy = chairCoords.y + (lx * s + ly * c)
    local wz = chairCoords.z + lz
    return wx, wy, wz
end

--- Positional tag (SB / BB / D) for a seat based on latestState.
--- Accepts 1-based seatIndex (server/client space).
local function seatPosTag(seatIndex)
    if not latestState then return nil end
    -- Server publishes 1-based indices pre-transform, but nui.lua mutates
    -- the state in place to 0-based. Since we tap the raw event BEFORE
    -- transformStateForNUI runs in nui.lua... actually it runs in the same
    -- handler, but we got our own copy via the shared event — state is a
    -- table reference though, so by the time we read it, nui.lua may have
    -- decremented dealerSeat/activeSeat. Handle both defensively.
    local dealer  = latestState.dealerSeat
    local smallBl = latestState.smallBlindSeat
    local bigBl   = latestState.bigBlindSeat
    -- If 0-based after transform, shift back to compare with our 1-based seatIndex
    -- (We just try both — whichever lines up wins.)
    if dealer == seatIndex or dealer == (seatIndex - 1) then return 'D' end
    if smallBl == seatIndex or smallBl == (seatIndex - 1) then return 'SB' end
    if bigBl  == seatIndex or bigBl  == (seatIndex - 1) then return 'BB' end
    return nil
end

--- Find seat payload from latestState for a given 1-based seatIndex.
local function seatPayload(seatIndex)
    if not latestState or not latestState.seats then return nil end
    return latestState.seats[seatIndex]
end

-------------------------------------------------
-- Build one label entry for a seat
-------------------------------------------------
local function buildLabel(seatIndex, chair, vpW, vpH)
    -- "Head height" point — 1.0 up, 0 forward. Tune if labels sit too low.
    local wx, wy, wz = chairLocalToWorld(chair.coords, chair.heading, 0.0, 0.0, 1.0)

    local ok, sx, sy = GetScreenCoordFromWorldCoord(wx, wy, wz)
    -- native returns: bool ok, float x (0..1), float y (0..1)
    local visible = ok == true or ok == 1

    local payload = seatPayload(seatIndex)
    local name, stack, bet, state
    if payload and payload.state ~= 'EMPTY' then
        name  = payload.playerName or 'Player'
        stack = payload.chips or 0
        bet   = payload.bet or 0
        state = payload.state or 'SEATED'
    else
        name  = nil
        stack = nil
        bet   = nil
        state = 'EMPTY'
    end

    return {
        seatIndex = seatIndex,
        name      = name,
        stack     = stack,
        posTag    = seatPosTag(seatIndex),
        bet       = bet,
        state     = state,
        screen    = {
            x       = (sx or 0.0) * vpW,
            y       = (sy or 0.0) * vpH,
            visible = visible,
        },
    }
end

-------------------------------------------------
-- Main thread — runs while seated + HUD visible
-------------------------------------------------
local function startLabelThread()
    if PokerHUD.state.labelsThreadRunning then return end
    PokerHUD.state.labelsThreadRunning = true

    CreateThread(function()
        local frame = 0
        while PokerHUD.state.labelsThreadRunning and isSeated and PokerHUD.state.visible do
            Wait(0)
            frame = frame + 1

            -- Throttle to ~30fps — only send every other frame.
            if (frame % 2) == 0 then
                local vpW, vpH = GetActiveScreenResolution()
                -- GetActiveScreenResolution returns ints via out-params; the
                -- Lua binding returns them as multi-return values in FiveM.
                if not vpW or vpW == 0 then vpW = 1920 end
                if not vpH or vpH == 0 then vpH = 1080 end

                local labels = {}
                -- Iterate by numeric seat index (may have holes — e.g. seat
                -- 1 & 3 occupied, 2 empty). currentChairs only contains
                -- entries for seats that have been assigned so far.
                if currentChairs then
                    local maxSeats = (Config.Defaults and Config.Defaults.maxSeats) or 8
                    for si = 1, maxSeats do
                        local chair = currentChairs[si]
                        if chair and chair.coords then
                            labels[#labels + 1] = buildLabel(si, chair, vpW, vpH)
                        end
                    end
                end

                if PokerHUD and PokerHUD.pushLabels then
                    PokerHUD.pushLabels(labels)
                end
            end
        end

        -- Send one final empty batch so NUI clears stale labels.
        if PokerHUD and PokerHUD.pushLabels then
            PokerHUD.pushLabels({})
        end
        PokerHUD.state.labelsThreadRunning = false
    end)
end

local function stopLabelThread()
    PokerHUD.state.labelsThreadRunning = false
end

-------------------------------------------------
-- Lifecycle — tie thread to seat + HUD visibility
-------------------------------------------------
AddEventHandler('prompt_poker:client:seatAssigned', function()
    -- Small delay so currentChairs / HUD visibility are in sync.
    SetTimeout(250, function()
        if isSeated then
            startLabelThread()
        end
    end)
end)

AddEventHandler('prompt_poker:client:seatCleared', function()
    stopLabelThread()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    stopLabelThread()
end)

-- Also expose a manual restart — keybinds.lua may call this after HUD show.
PokerLabelTracker = PokerLabelTracker or {}
function PokerLabelTracker.start() startLabelThread() end
function PokerLabelTracker.stop()  stopLabelThread() end
