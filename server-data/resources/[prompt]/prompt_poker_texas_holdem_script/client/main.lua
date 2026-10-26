-- ============================================================
-- client/main.lua — Runtime table detection, seating, controls
-- ============================================================

-------------------------------------------------
-- Shared state (globals so nui.lua can read them)
-------------------------------------------------
myTableId        = nil
mySeatIndex      = nil
isSeated         = false
currentTableEntity = nil  -- the table entity we're seated at
currentChairs    = {}     -- [seatIndex] = { coords, heading } built from server state (other players' seat poses)
pendingChair     = nil    -- { coords, heading, entity } — clicked chair pending a buy-in

-- Best-effort cache of table occupancy, keyed by tableKey (coords string).
-- Populated by tableInfo + stateUpdate so ox_target canInteract can hide the
-- "Join Poker" chair prompt when the table is known to be full. Stale entries
-- just mean an outdated prompt for a moment — not a correctness concern.
tableFullCache   = {}

-------------------------------------------------
-- Local state
-------------------------------------------------
local controlLockActive = false
local overviewCam = nil
local focusCam    = nil
local camFocused  = false
local flyActive   = false  -- free-fly tuning mode

-------------------------------------------------
-- Seated camera — chair-relative positioning
--
-- Offsets live in Config.Camera and are LOCAL to the chair entity:
--   +Y = forward (toward the table), +X = right, +Z = up.
-- The same offsets are rotated into world space by the chair's heading,
-- which means every chair gets the same relative camera position.
--
-- Focus mode changes distance + pitch only (same horizontal direction as
-- overview), so it's a zoom + downward tilt — no horizontal rotation.
-------------------------------------------------

--- Convert a chair-local offset (lx, ly, lz) into world coords.
local function chairLocalToWorld(chairCoords, chairHeading, lx, ly, lz)
    local h = math.rad(chairHeading)
    local c, s = math.cos(h), math.sin(h)
    local wx = chairCoords.x + (lx * c - ly * s)
    local wy = chairCoords.y + (lx * s + ly * c)
    local wz = chairCoords.z + lz
    return vector3(wx, wy, wz)
end

--- Get the chair entity we're seated at (falls back to ped pos if missing).
local function getSeatChair()
    if mySeatIndex and currentChairs and currentChairs[mySeatIndex] then
        return currentChairs[mySeatIndex]
    end
    return nil
end

--- Pull the cam toward `lookPos` if the desired `camPos` sits behind a wall.
--- Uses a synchronous LOS probe so we can do it at cam-build time without
--- polling. Off if Config.Camera.collide is false.
local function resolveCamCollision(camPos, lookPos)
    if not Config.Camera or Config.Camera.collide == false then return camPos end
    local buffer = Config.Camera.collideBuffer or 0.18
    local flags  = Config.Camera.collideFlags  or (1 + 16)
    local ignore = PlayerPedId()
    local handle = StartExpensiveSynchronousShapeTestLosProbe(
        lookPos.x, lookPos.y, lookPos.z,
        camPos.x,  camPos.y,  camPos.z,
        flags, ignore, 7
    )
    local _, hit, hitPos = GetShapeTestResult(handle)
    if hit ~= 1 then return camPos end
    local dx = camPos.x - lookPos.x
    local dy = camPos.y - lookPos.y
    local dz = camPos.z - lookPos.z
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len < 0.001 then return camPos end
    local scale = buffer / len
    return vector3(
        hitPos.x - dx * scale,
        hitPos.y - dy * scale,
        hitPos.z - dz * scale
    )
end

--- Build one scripted cam from a preset and chair.
local function buildCamFromPreset(preset, chairCoords, chairHeading)
    local look
    if preset.aimAtCommunityCards and currentTableEntity and DoesEntityExist(currentTableEntity)
       and Config.PropOffsets and Config.PropOffsets.communityCards then
        -- Point at the exact middle card of the community row. The cards live
        -- at table-local (x, yStart + yStep*i, z) — index 2 (0-based) is the
        -- 3rd card, i.e. the center of the 5-card row.
        local cc      = Config.PropOffsets.communityCards
        local origin  = GetEntityCoords(currentTableEntity)
        local heading = GetEntityHeading(currentTableEntity)
        local midY    = cc.yStart + cc.yStep * 2
        look = chairLocalToWorld(origin, heading, cc.x, midY, cc.z)
    else
        look = chairLocalToWorld(chairCoords, chairHeading,
            preset.lookSide or 0.0, preset.lookForward, preset.lookUp)
    end

    local camPos
    if preset.overheadCam and look then
        -- Directly above the look target, aiming straight down.
        camPos = vector3(look.x, look.y, look.z + (preset.overheadHeight or 0.6))
    else
        camPos = chairLocalToWorld(chairCoords, chairHeading, preset.side, -preset.back, preset.up)
    end
    -- Pull cam in if it would sit behind a wall/prop.
    camPos = resolveCamCollision(camPos, look)

    if Config.Debug then
        print(('[poker:cam] BUILD preset: side=%.3f back=%.3f up=%.3f fov=%.1f | look: side=%.3f fwd=%.3f up=%.3f'):format(
            preset.side or 0, preset.back or 0, preset.up or 0, preset.fov or 0,
            preset.lookSide or 0, preset.lookForward or 0, preset.lookUp or 0
        ))
        print(('[poker:cam] BUILD chair: (%.3f, %.3f, %.3f) heading=%.1f'):format(
            chairCoords.x, chairCoords.y, chairCoords.z, chairHeading
        ))
        print(('[poker:cam] BUILD world: campos=(%.3f, %.3f, %.3f) look=(%.3f, %.3f, %.3f)'):format(
            camPos.x, camPos.y, camPos.z, look.x, look.y, look.z
        ))
    end

    local cam = CreateCamWithParams(
        'DEFAULT_SCRIPTED_CAMERA',
        camPos.x, camPos.y, camPos.z,
        0.0, 0.0, 0.0,
        preset.fov, false, 2
    )
    PointCamAtCoord(cam, look.x, look.y, look.z)
    return cam
end

--- Create both scripted cams for the seated player.
local function createTableCam()
    local chair = getSeatChair()
    if not chair then return end
    local chairCoords  = chair.coords
    local chairHeading = chair.heading

    if overviewCam then DestroyCam(overviewCam, false); overviewCam = nil end
    if focusCam    then DestroyCam(focusCam, false);    focusCam    = nil end

    overviewCam = buildCamFromPreset(Config.Camera.overview, chairCoords, chairHeading)
    focusCam    = buildCamFromPreset(Config.Camera.focus,    chairCoords, chairHeading)

    camFocused = false
    SetCamActive(overviewCam, true)
    SetCamActive(focusCam, false)
    RenderScriptCams(true, true, 500, true, false)
end

local function destroyTableCam()
    if flyActive then flyActive = false end
    if overviewCam or focusCam then
        RenderScriptCams(false, true, 400, true, false)
    end
    if overviewCam then DestroyCam(overviewCam, false); overviewCam = nil end
    if focusCam    then DestroyCam(focusCam, false);    focusCam    = nil end
    camFocused = false
end

--- Smoothly zoom between overview and focus — no horizontal rotation change.
local function toggleTableCam()
    if not overviewCam or not focusCam then return end
    if camFocused then
        SetCamActiveWithInterp(overviewCam, focusCam, Config.Camera.interpMs or 450, 0, 0)
    else
        SetCamActiveWithInterp(focusCam, overviewCam, Config.Camera.interpMs or 450, 0, 0)
    end
    camFocused = not camFocused
end

--- Explicitly set focus cam on/off (for hold-to-focus keybinds).
--- Exported as a global so keybinds.lua can call it.
function PokerSetCamFocus(on)
    if not overviewCam or not focusCam then return end
    on = on and true or false
    if on == camFocused then return end
    if on then
        SetCamActiveWithInterp(focusCam, overviewCam, Config.Camera.interpMs or 450, 0, 0)
    else
        SetCamActiveWithInterp(overviewCam, focusCam, Config.Camera.interpMs or 450, 0, 0)
    end
    camFocused = on
end

RegisterNUICallback('toggleCamFocus', function(_, cb)
    toggleTableCam()
    cb({ ok = true, focused = camFocused })
end)

-------------------------------------------------
-- Fly mode — tune the camera position by hand.
-- /pokercamfly toggles. While active:
--   WASD  = move in camera forward/right plane
--   Space = up, Ctrl = down
--   Mouse = look
--   Shift = faster, Alt = slower
--   G     = print current chair-local offset to F8
--   ENTER = apply offset to overview preset + exit fly mode
--   ESC / /pokercamfly again = exit without applying
-------------------------------------------------

--- World → chair-local offset (inverse of chairLocalToWorld).
local function worldToChairLocal(chairCoords, chairHeading, worldPos)
    local h = math.rad(chairHeading)
    local c, s = math.cos(h), math.sin(h)
    local dx = worldPos.x - chairCoords.x
    local dy = worldPos.y - chairCoords.y
    local dz = worldPos.z - chairCoords.z
    local lx =  dx * c + dy * s
    local ly = -dx * s + dy * c
    return lx, ly, dz
end

local function drawFlyHud(text)
    SetTextFont(4)
    SetTextScale(0.35, 0.35)
    SetTextColour(255, 255, 255, 255)
    SetTextOutline()
    SetTextEntry('STRING')
    AddTextComponentString(text)
    DrawText(0.01, 0.80)
end

local function startFlyMode()
    local chair = getSeatChair()
    if not chair then
        lib.notify({ type = 'error', description = 'Not seated at a chair.' })
        return
    end
    if not overviewCam then return end

    flyActive = true
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'poker:hide' })

    -- Make sure the overview cam is the one we fly (focus is hidden)
    SetCamActive(focusCam, false)
    SetCamActive(overviewCam, true)

    local chairCoords  = chair.coords
    local chairHeading = chair.heading

    -- Aim at the table CENTER (where community cards spawn) rather than
    -- whatever the overview preset's lookForward anchored to. The table
    -- entity coord is roughly the base; add Z for table-surface height.
    if currentTableEntity and DoesEntityExist(currentTableEntity) then
        local tPos = GetEntityCoords(currentTableEntity)
        PointCamAtCoord(overviewCam, tPos.x, tPos.y, tPos.z + 0.95)
    end

    CreateThread(function()
        while flyActive do
            DisableAllControlActions(0)
            EnableControlAction(0, 1, true)  -- look LR
            EnableControlAction(0, 2, true)  -- look UD

            local speed = 0.04
            if IsDisabledControlPressed(0, 21) then speed = 0.12 end -- Shift fast
            if IsDisabledControlPressed(0, 19) then speed = 0.012 end -- Alt slow

            local moveX = 0.0
            local moveY = 0.0
            local moveZ = 0.0
            if IsDisabledControlPressed(0, 32) then moveY = moveY + 1.0 end -- W
            if IsDisabledControlPressed(0, 33) then moveY = moveY - 1.0 end -- S
            if IsDisabledControlPressed(0, 34) then moveX = moveX - 1.0 end -- A
            if IsDisabledControlPressed(0, 35) then moveX = moveX + 1.0 end -- D
            if IsDisabledControlPressed(0, 22) then moveZ = moveZ + 1.0 end -- Space
            if IsDisabledControlPressed(0, 36) then moveZ = moveZ - 1.0 end -- LCtrl
            -- Arrow keys as alternatives: Up/Down = vertical, Left/Right = strafe
            if IsDisabledControlPressed(0, 172) then moveZ = moveZ + 1.0 end -- Arrow Up    (up)
            if IsDisabledControlPressed(0, 173) then moveZ = moveZ - 1.0 end -- Arrow Down  (down)
            if IsDisabledControlPressed(0, 174) then moveX = moveX - 1.0 end -- Arrow Left  (strafe left)
            if IsDisabledControlPressed(0, 175) then moveX = moveX + 1.0 end -- Arrow Right (strafe right)

            -- Hold RMB (control 25) to pan the camera with the mouse instead of rotating.
            -- Useful when you're already close to the right angle and just need to nudge position.
            local panMode = IsDisabledControlPressed(0, 25)

            local rot  = GetCamRot(overviewCam, 2)
            local mouseX = GetDisabledControlNormal(0, 1)
            local mouseY = GetDisabledControlNormal(0, 2)

            local newPitch, newYaw
            if panMode then
                -- Freeze rotation while panning
                newPitch, newYaw = rot.x, rot.z
            else
                newPitch = math.max(-89.0, math.min(89.0, rot.x - mouseY * 4.0))
                newYaw   = rot.z - mouseX * 4.0
                SetCamRot(overviewCam, newPitch, 0.0, newYaw, 2)
            end

            -- Camera-relative basis
            local rz = math.rad(newYaw)
            local rx = math.rad(newPitch)
            local fwdX = -math.sin(rz) * math.cos(rx)
            local fwdY =  math.cos(rz) * math.cos(rx)
            local fwdZ =  math.sin(rx)
            local rightX = math.cos(rz)
            local rightY = math.sin(rz)
            -- Camera-local up (cross of forward and right, kept simple)
            local upX = -math.sin(rz) * -math.sin(rx)
            local upY =  math.cos(rz) * -math.sin(rx)
            local upZ =  math.cos(rx)

            local pos = GetCamCoord(overviewCam)
            local nx = pos.x + (fwdX * moveY + rightX * moveX) * speed
            local ny = pos.y + (fwdY * moveY + rightY * moveX) * speed
            local nz = pos.z + (fwdZ * moveY + moveZ) * speed

            -- Pan: translate along camera-local right / up based on mouse delta
            if panMode then
                local panSpeed = speed * 25.0 -- mouse deltas are small, amplify
                nx = nx + (-rightX * mouseX + upX * mouseY) * panSpeed
                ny = ny + (-rightY * mouseX + upY * mouseY) * panSpeed
                nz = nz + ( upZ * mouseY) * panSpeed
            end

            SetCamCoord(overviewCam, nx, ny, nz)

            -- Live chair-local HUD
            local lx, ly, lz = worldToChairLocal(chairCoords, chairHeading, vector3(nx, ny, nz))
            drawFlyHud(string.format(
                '~y~FLY MODE~w~  chair-local offset:  ~g~side=%.3f  back=%.3f  up=%.3f~w~  %s\n' ..
                'pitch=%.1f  yaw-delta=%.1f  fov=%.1f\n' ..
                '~y~WASD~w~ move  ~y~Space/Ctrl~w~ up/down  ~y~Shift/Alt~w~ speed  ~y~RMB~w~ pan  ~y~G~w~ print  ~y~ENTER~w~ save+exit',
                lx, -ly, lz,
                panMode and '~r~[PAN]~w~' or '',
                newPitch, (newYaw - chairHeading + 540) % 360 - 180,
                GetCamFov(overviewCam)
            ))

            -- G — print offset
            if IsDisabledControlJustPressed(0, 47) then
                print(('[poker:cam] chair-local offset  side=%.3f  back=%.3f  up=%.3f  pitch=%.2f  fov=%.1f'):format(
                    lx, -ly, lz, newPitch, GetCamFov(overviewCam)
                ))
                lib.notify({ type = 'info', description = 'Offset printed to F8 console.' })
            end

            -- ENTER — apply offset to overview preset in memory + exit
            if IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 201) then
                -- Compute the world point the camera is currently aimed at by
                -- projecting the cam forward vector 3m out. This keeps the
                -- look target stable even if camera position shifts later.
                local camPos = GetCamCoord(overviewCam)
                local rr     = GetCamRot(overviewCam, 2)
                local rrx, rrz = math.rad(rr.x), math.rad(rr.z)
                local fwdX   = -math.sin(rrz) * math.cos(rrx)
                local fwdY   =  math.cos(rrz) * math.cos(rrx)
                local fwdZ   =  math.sin(rrx)
                local LOOK_DIST = 3.0
                local lookWx = camPos.x + fwdX * LOOK_DIST
                local lookWy = camPos.y + fwdY * LOOK_DIST
                local lookWz = camPos.z + fwdZ * LOOK_DIST
                local llx, lly, llz = worldToChairLocal(
                    chairCoords, chairHeading, vector3(lookWx, lookWy, lookWz)
                )

                Config.Camera.overview.side        = lx
                Config.Camera.overview.back        = -ly
                Config.Camera.overview.up          = lz
                Config.Camera.overview.fov         = GetCamFov(overviewCam)
                Config.Camera.overview.lookSide    = llx
                Config.Camera.overview.lookForward = lly
                Config.Camera.overview.lookUp      = llz

                print(('[poker:cam] APPLIED overview  pos(side=%.3f back=%.3f up=%.3f)  look(side=%.3f fwd=%.3f up=%.3f)  fov=%.1f'):format(
                    lx, -ly, lz, llx, lly, llz, Config.Camera.overview.fov
                ))
                print('[poker:cam] Copy into config.lua Config.Camera.overview:')
                print(('    side        = %.3f,'):format(lx))
                print(('    back        = %.3f,'):format(-ly))
                print(('    up          = %.3f,'):format(lz))
                print(('    lookSide    = %.3f,'):format(llx))
                print(('    lookForward = %.3f,'):format(lly))
                print(('    lookUp      = %.3f,'):format(llz))
                print(('    fov         = %.1f,'):format(Config.Camera.overview.fov))
                lib.notify({ type = 'success', description = 'Overview cam preset updated. Copy values from F8 into config.lua.' })
                flyActive = false
                break
            end

            Wait(0)
        end

        -- Restore game-view NUI + rebuild the cam pair from the new preset.
        -- Keep-input lets chat/voice/map pass through while UI stays clickable.
        SendNUIMessage({ action = 'poker:show' })
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(true)
        createTableCam()
    end)
end

if Config.Debug then
    RegisterCommand('pokercamfly', function()
        if not isSeated then
            lib.notify({ type = 'error', description = 'Sit at a table first.' })
            return
        end
        if flyActive then
            flyActive = false
            return
        end
        startFlyMode()
    end, false)
end

RegisterNUICallback('camFly', function(_, cb)
    if flyActive then flyActive = false else startFlyMode() end
    cb({ ok = true })
end)

--- NUI requests full keyboard focus (e.g. clicking into the raise amount input)
--- so the player can type a number. NUI calls setKeyboardFocus { on = false } on blur.
--- While an input is focused we disable keep-input (so typing goes into the field).
--- On blur we restore cursor + keep-input so chat/voice/map work again.
RegisterNUICallback('setKeyboardFocus', function(data, cb)
    if not isSeated then cb({ ok = false }); return end
    local inputFocused = data and data.on == true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(not inputFocused)
    cb({ ok = true })
end)

-------------------------------------------------
-- Helpers
-------------------------------------------------

--- Forward-declared reference to props cleanup (defined in props.lua)
local function cleanupAllProps()
    if deleteAllProps then deleteAllProps() end
end

--- Full cleanup — called on stand-up AND resource stop.
--- @param instant boolean  skip exit animation (resource stop, disconnect)
local function fullCleanup(instant)
    local ped = PlayerPedId()

    if ChairAnim and ChairAnim.isActive() then
        if not instant then
            -- Graceful: hide NUI/cam so player sees exit anim in 3rd person
            SendNUIMessage({ action = 'poker:hide' })
            SetNuiFocus(false, false)
            destroyTableCam()

            local exitMs = ChairAnim.doerStand()
            if exitMs > 0 then
                Wait(exitMs + 200)
            end
        else
            ChairAnim.forceCleanup()
        end
    else
        ClearPedTasks(ped)
    end
    FreezeEntityPosition(ped, false)

    -- NUI (idempotent — safe if already hidden by graceful path)
    SendNUIMessage({ action = 'poker:hide' })
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)

    -- Control lock
    controlLockActive = false

    -- Scripted camera
    destroyTableCam()

    -- State
    myTableId        = nil
    mySeatIndex      = nil
    isSeated         = false
    currentTableEntity = nil
    currentChairs    = {}

    -- Props
    cleanupAllProps()
end

-------------------------------------------------
-- Control lock thread
-------------------------------------------------
local ALLOWED_CONTROLS = {
    [1]   = true, -- LookLR
    [2]   = true, -- LookUD
    [245] = true, -- Chat / T
    [249] = true, -- Push-to-talk
    [24]  = true, -- Left mouse (NUI click)
    [25]  = true, -- Right mouse (NUI click)
}

local function startControlLock()
    controlLockActive = true

    CreateThread(function()
        while controlLockActive do
            DisableAllControlActions(0)
            for ctrl in pairs(ALLOWED_CONTROLS) do
                EnableControlAction(0, ctrl, true)
            end
            Wait(0)
        end
    end)
end

-------------------------------------------------
-- Chair detection — find chairs around a table entity
-------------------------------------------------

--- Scan for chair entities near a table, sorted by angle (clockwise)
---@param tableEntity number   the table entity handle
---@return table   array of { entity, coords (vec3), heading (float) }
-- Build chair model hash set for fast lookup
local chairModelSet = {}
for _, hash in ipairs(Config.Models.chairs) do
    chairModelSet[hash] = true
end

-- NOTE: Seat-assignment no longer enumerates chairs — players click the exact
-- chair they want and the server picks the next free logical slot. This helper
-- is kept for any legacy callers that still want a list of chairs around a
-- table (e.g. debug tooling); it is not used in the normal sit/join path.
local function findChairsAroundTable(tableEntity)
    local tableCoords = GetEntityCoords(tableEntity)
    local searchRadius = Config.Models.chairSearchRadius
    local chairs = {}
    local foundSet = {}

    local searchPoints = { tableCoords }
    for angle = 0, 315, 45 do
        local rad = math.rad(angle)
        searchPoints[#searchPoints + 1] = vector3(
            tableCoords.x + searchRadius * math.cos(rad),
            tableCoords.y + searchRadius * math.sin(rad),
            tableCoords.z
        )
    end

    for _, chairHash in ipairs(Config.Models.chairs) do
        for _, point in ipairs(searchPoints) do
            local obj = GetClosestObjectOfType(
                point.x, point.y, point.z,
                searchRadius, chairHash,
                false, false, false
            )
            if obj and obj ~= 0 and DoesEntityExist(obj) and not foundSet[obj] then
                foundSet[obj] = true
                local objCoords = GetEntityCoords(obj)
                if #(tableCoords - objCoords) <= searchRadius then
                    chairs[#chairs + 1] = {
                        entity  = obj,
                        coords  = objCoords,
                        heading = GetEntityHeading(obj),
                    }
                end
            end
        end
    end

    table.sort(chairs, function(a, b)
        local angleA = math.atan(a.coords.y - tableCoords.y, a.coords.x - tableCoords.x)
        local angleB = math.atan(b.coords.y - tableCoords.y, b.coords.x - tableCoords.x)
        return angleA < angleB
    end)

    return chairs
end

--- Generate a deterministic table key from world coords
--- Same table position = same key on all clients
---@param coords vector3
---@return string
-- Resolve which logical table a position belongs to.
--   refCoords  : position to classify (the chair the player clicked, ideally)
--   propCoords : the table prop coords, used only for the fallback key
-- The casino's built-in tables sit only a few metres apart, so matching a chair
-- to a table by nearest PROP is unreliable (and streamed-prop clustering merges
-- them). Instead we assign to the NEAREST known table center (Config.FixedTables)
-- within fixedTableMaxDist — deterministic on every client, one key per table.
-- Anything not near a listed table (custom map tables) falls back to a shared
-- prop-coords key so its own chairs still group together.
local function coordsToTableKey(refCoords, propCoords)
    if Config.FixedTables then
        local bestKey, bestDist
        for _, ft in ipairs(Config.FixedTables) do
            if ft.center then
                local d = #(refCoords - ft.center)
                if not bestDist or d < bestDist then bestDist = d; bestKey = ft.key end
            end
        end
        local maxDist = (Config.Models and Config.Models.fixedTableMaxDist) or 6.0
        if bestKey and bestDist <= maxDist then
            return bestKey
        end
    end
    local c = propCoords or refCoords
    return string.format('%.1f_%.1f_%.1f', c.x, c.y, c.z)
end

-- For a built-in fixed table, return the SAME table prop for every client (the
-- one nearest the table's configured center) so the board (cards/dealer/deck)
-- and the cameras share ONE anchor regardless of which chair each player clicked.
-- Returns nil for non-fixed tables, so the caller keeps the clicked prop.
local function resolveFixedTableProp(refCoords)
    if not Config.FixedTables then return nil end
    local bestFt, bestDist
    for _, ft in ipairs(Config.FixedTables) do
        if ft.center then
            local d = #(refCoords - ft.center)
            if not bestDist or d < bestDist then bestDist = d; bestFt = ft end
        end
    end
    local maxDist = (Config.Models and Config.Models.fixedTableMaxDist) or 6.0
    if not bestFt or bestDist > maxDist then return nil end

    local best, bestD
    for _, hash in ipairs(Config.Models.tables) do
        local te = GetClosestObjectOfType(bestFt.center.x, bestFt.center.y, bestFt.center.z,
            maxDist, hash, false, false, false)
        if te and te ~= 0 and DoesEntityExist(te) then
            local d = #(GetEntityCoords(te) - bestFt.center)
            if not bestD or d < bestD then bestD = d; best = te end
        end
    end
    return best
end

-------------------------------------------------
-- ox_target — model-based targeting (zero scanning)
-- addModel is registered once; the engine handles proximity.
-- Chairs use canInteract to only show near poker tables.
-------------------------------------------------

--- Find the nearest poker table entity from a chair's position
local function findPokerTableNearChair(chairCoords)
    for _, tableHash in ipairs(Config.Models.tables) do
        local te = GetClosestObjectOfType(
            chairCoords.x, chairCoords.y, chairCoords.z,
            Config.Models.chairSearchRadius, tableHash,
            false, false, false
        )
        if te and te ~= 0 and DoesEntityExist(te) then
            return te
        end
    end
    return nil
end

local function registerTargets()
    -- "View Poker Table" on table models (unchanged, cheap)
    Target.addModel(Config.Models.tables, {
        {
            name     = 'poker_view_table',
            label    = 'View Poker Table',
            icon     = 'fas fa-eye',
            distance = 2.5,
            canInteract = function(entity)
                if isSeated then return false end
                -- Skip tables managed by saved-tables system (tables.lua handles those)
                if _pokerSavedTableKeys and next(_pokerSavedTableKeys) then
                    local tc = GetEntityCoords(entity)
                    local key = string.format('%.1f_%.1f_%.1f', tc.x, tc.y, tc.z)
                    if _pokerSavedTableKeys[key] then return false end
                end
                return true
            end,
            onSelect = function(data)
                local tableEntity = data.entity
                local tableCoords = GetEntityCoords(tableEntity)
                local tableHeading = GetEntityHeading(tableEntity)

                currentTableEntity = resolveFixedTableProp(tableCoords) or tableEntity
                -- No chair pre-picked: player will still need to click a chair
                -- after confirming the buy-in (see chair onSelect below).
                pendingChair = nil

                TriggerServerEvent('prompt_poker:server:discoverTable', {
                    tableKey = coordsToTableKey(tableCoords, tableCoords),
                    coords   = tableCoords,
                    heading  = tableHeading,
                })
            end,
        },
    })

    -- "Sit Here" on all chair models — canInteract checks for nearby poker table
    Target.addModel(Config.Models.chairs, {
        {
            name     = 'poker_sit_chair',
            label    = 'Join Poker',
            icon     = 'fas fa-chair',
            distance = 2.0,
            canInteract = function(entity)
                if isSeated then return false end
                -- Only show if a poker table model is within search radius
                local chairCoords = GetEntityCoords(entity)
                local tableEnt = findPokerTableNearChair(chairCoords)
                if not tableEnt then return false end
                local tc = GetEntityCoords(tableEnt)
                local key = string.format('%.1f_%.1f_%.1f', tc.x, tc.y, tc.z)
                -- Skip chairs already managed by saved-tables system (tables.lua)
                if _pokerSavedTableKeys and next(_pokerSavedTableKeys) then
                    if _pokerSavedTableKeys[key] then return false end
                end
                -- Hide the chair prompt when we know this table is full.
                -- The table-view prompt stays so the player can re-check state.
                if tableFullCache[key] then return false end
                return true
            end,
            onSelect = function(data)
                ClearPedTasksImmediately(PlayerPedId())
                local chairEntity = data.entity
                local chairCoords = GetEntityCoords(chairEntity)

                -- Find the poker table this chair belongs to
                local tableEntity = findPokerTableNearChair(chairCoords)
                if not tableEntity then return end

                currentTableEntity = resolveFixedTableProp(chairCoords) or tableEntity
                -- Remember which specific chair the player clicked. The server
                -- doesn't care which "seat index" this is — it just takes the
                -- next free slot and stores the chair pose we send.
                pendingChair = {
                    coords  = chairCoords,
                    heading = GetEntityHeading(chairEntity),
                    entity  = chairEntity,
                }

                local tableCoords = GetEntityCoords(tableEntity)
                TriggerServerEvent('prompt_poker:server:discoverTable', {
                    tableKey = coordsToTableKey(chairCoords, tableCoords),
                    coords   = tableCoords,
                    heading  = GetEntityHeading(tableEntity),
                })
            end,
        },
    })
end

local function removeTargets()
    for _, modelHash in ipairs(Config.Models.tables) do
        Target.removeModel(modelHash, 'poker_view_table')
    end
    for _, modelHash in ipairs(Config.Models.chairs) do
        Target.removeModel(modelHash, 'poker_sit_chair')
    end
end

-------------------------------------------------
-- Seat assigned — server tells us where to sit
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:seatAssigned', function(tableId, seatIndex, seatData)
    myTableId   = tableId
    mySeatIndex = seatIndex
    isSeated    = true

    local ped = PlayerPedId()

    -- Seat pose comes from the server. For a dynamic table, the server stored
    -- the exact chair the player clicked, so these coords are authoritative.
    local seatCoords = seatData.coords
    local seatHeading = seatData.heading

    -- Prefer a live entity pose if we still have it — handles the edge case
    -- where the chair entity moved slightly between click and server ack.
    if pendingChair and pendingChair.entity and DoesEntityExist(pendingChair.entity) then
        seatCoords  = GetEntityCoords(pendingChair.entity)
        seatHeading = GetEntityHeading(pendingChair.entity)
    end

    -- Pre-seed our own slot in currentChairs so the camera build (getSeatChair)
    -- works immediately — stateUpdate arrives on the next tick and will
    -- overwrite this with the same pose.
    currentChairs[seatIndex] = {
        coords  = seatCoords,
        heading = seatHeading,
        entity  = pendingChair and pendingChair.entity or nil,
    }

    -- Force third-person so the scripted cam has a sensible fallback if it fails
    SetFollowPedCamViewMode(1)

    -- Synced chair animation (enter → idle loop)
    local chairEntity = pendingChair and pendingChair.entity or nil
    pendingChair = nil
    local enterMs = 0
    if Config.Debug then
        print(('[poker:seat] chairEntity=%s ChairAnim=%s enabled=%s'):format(
            tostring(chairEntity),
            tostring(Config.ChairAnim ~= nil),
            tostring(Config.ChairAnim and Config.ChairAnim.enabled)))
    end
    if chairEntity and Config.ChairAnim and Config.ChairAnim.enabled then
        enterMs = ChairAnim.doerSit(chairEntity)
    else
        -- Fallback: old static sit (no animated chair available)
        SetEntityCoords(ped, seatCoords.x, seatCoords.y, seatCoords.z, false, false, false, false)
        Wait(0)
        SetEntityHeading(ped, seatHeading)
        Wait(0)
        FreezeEntityPosition(ped, true)
        lib.requestAnimDict(Config.Anims.sitDict)
        TaskPlayAnim(ped, Config.Anims.sitDict, Config.Anims.sitName, 8.0, -8.0, -1, 1, 0, false, false, false)
    end

    -- Lock controls immediately (during enter anim, player shouldn't move)
    startControlLock()

    -- Wait for enter animation to finish before showing cam/NUI
    if enterMs > 0 then
        Wait(enterMs)
    end

    -- Scripted table camera
    createTableCam()

    -- Show NUI
    SendNUIMessage({ action = 'poker:show' })
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)

    if Config.Debug then
        print(('[prompt_poker] Seated at table %d, seat %d (%.1f, %.1f, %.1f)'):format(
            tableId, seatIndex, seatCoords.x, seatCoords.y, seatCoords.z
        ))
    end
end)

-------------------------------------------------
-- Seat cleared — server tells us to stand
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:seatCleared', function(tableId)
    if Config.Debug then
        print(('[prompt_poker] Clearing seat at table %d'):format(tableId or -1))
    end
    fullCleanup()
end)

-------------------------------------------------
-- Keep currentChairs in sync with server-provided seat poses.
-- Since seat↔chair mapping is player-driven, other clients learn each
-- seated player's chair position via stateUpdate and use it to draw
-- labels, spawn ready chips, etc.
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:stateUpdate', function(state)
    if not state or not state.seats then return end
    local next = {}
    for si, seat in pairs(state.seats) do
        if seat and seat.coords and seat.state ~= 'EMPTY' then
            -- vector3 arrives as a plain table over the network — normalize.
            local c = seat.coords
            local cx = tonumber(c.x) or c[1]
            local cy = tonumber(c.y) or c[2]
            local cz = tonumber(c.z) or c[3]
            if cx and cy and cz then
                next[si] = {
                    coords  = vector3(cx, cy, cz),
                    heading = tonumber(seat.heading) or 0.0,
                    entity  = nil,  -- physical chair entity is not tracked here
                }
            end
        end
    end
    currentChairs = next
end)

-------------------------------------------------
-- Debug: identify unknown props — /pokerident
-- Aim at any object and run this to print its model hash
-------------------------------------------------
if Config.Debug then
    RegisterCommand('pokerident', function()
        local ped = PlayerPedId()
        local camCoords = GetGameplayCamCoord()
        local camRot    = GetGameplayCamRot(2)
        local radX = math.rad(camRot.x)
        local radZ = math.rad(camRot.z)
        local dir = vector3(
            -math.sin(radZ) * math.abs(math.cos(radX)),
             math.cos(radZ) * math.abs(math.cos(radX)),
             math.sin(radX)
        )
        local endCoords = camCoords + dir * 10.0
        local handle = StartShapeTestRay(
            camCoords.x, camCoords.y, camCoords.z,
            endCoords.x, endCoords.y, endCoords.z,
            16, ped, 0
        )
        Wait(0)
        local _, hit, hitCoords, _, hitEntity = GetShapeTestResult(handle)
        if hit == 1 and hitEntity and hitEntity ~= 0 and DoesEntityExist(hitEntity) then
            local model = GetEntityModel(hitEntity)
            local coords = GetEntityCoords(hitEntity)
            local isKnownChair = chairModelSet[model] or false
            local isKnownTable = false
            for _, h in ipairs(Config.Models.tables) do
                if h == model then isKnownTable = true break end
            end
            print(('[prompt_poker] === PROP IDENTIFIED ==='):format())
            print(('[prompt_poker]   Model hash: %s'):format(model))
            print(('[prompt_poker]   Coords: %.2f, %.2f, %.2f'):format(coords.x, coords.y, coords.z))
            print(('[prompt_poker]   Known chair: %s | Known table: %s'):format(tostring(isKnownChair), tostring(isKnownTable)))
            lib.notify({ type = 'info', description = ('Model: %s | Chair: %s | Table: %s'):format(model, tostring(isKnownChair), tostring(isKnownTable)) })
        else
            lib.notify({ type = 'error', description = 'No object found — aim at a prop.' })
        end
    end, false)

    -- Scan all objects near you and report unique model hashes
    -- Stand near the poker table and run /pokerscan to find unrecognized chairs
    RegisterCommand('pokerscan', function()
        local myCoords = GetEntityCoords(PlayerPedId())
        -- Also test chair detection from nearest table
        local nearestTable = nil
        for _, tableHash in ipairs(Config.Models.tables) do
            local te = GetClosestObjectOfType(myCoords.x, myCoords.y, myCoords.z, 10.0, tableHash, false, false, false)
            if te and te ~= 0 and DoesEntityExist(te) then
                nearestTable = te
                break
            end
        end
        if nearestTable then
            local chairs = findChairsAroundTable(nearestTable)
            print(('[prompt_poker] === CHAIR DETECTION: found %d chairs around table ==='):format(#chairs))
            for i, c in ipairs(chairs) do
                print(('[prompt_poker]   Seat %d: entity=%d coords=(%.2f, %.2f, %.2f) heading=%.1f'):format(
                    i, c.entity, c.coords.x, c.coords.y, c.coords.z, c.heading
                ))
            end
            lib.notify({ type = 'info', description = ('Found %d chairs around nearest table — check F8'):format(#chairs) })
        else
            -- Fallback: scan game pool
            local pool = GetGamePool('CObject')
            local seen = {}
            local count = 0
            print('[prompt_poker] === NO TABLE NEARBY — SCANNING ALL OBJECTS (10m) ===')
            for _, obj in ipairs(pool) do
                local objCoords = GetEntityCoords(obj)
                local dist = #(myCoords - objCoords)
                if dist <= 10.0 then
                    local model = GetEntityModel(obj)
                    if not seen[model] then
                        seen[model] = { count = 0, dist = dist, coords = objCoords }
                    end
                    seen[model].count = seen[model].count + 1
                    if dist < seen[model].dist then
                        seen[model].dist = dist
                        seen[model].coords = objCoords
                    end
                    count = count + 1
                end
            end
            print(('[prompt_poker]   Total objects within 10m: %d'):format(count))
            for model, info in pairs(seen) do
                local isKnownChair = chairModelSet[model] and 'YES' or 'no'
                print(('[prompt_poker]   hash: %s | x%d | closest: %.1fm | known_chair: %s'):format(
                    model, info.count, info.dist, isKnownChair
                ))
            end
            lib.notify({ type = 'info', description = ('No table nearby. Scanned %d objects — check F8'):format(count) })
        end
    end, false)
end

-------------------------------------------------
-- Debug: spawn all 52 card models in a grid — /pokertestcards
-- Lets you verify every model exists and looks correct.
-- /pokertestcards clear  → remove the test grid.
-------------------------------------------------
if Config.Debug then
    local testGridSpawned = {}

    local function clearTestGrid()
        for _, e in ipairs(testGridSpawned) do
            if DoesEntityExist(e) then
                SetEntityAsMissionEntity(e, true, true)
                DeleteEntity(e)
            end
        end
        testGridSpawned = {}
    end

    RegisterCommand('pokertestcards', function(_, args)
        if args[1] == 'clear' then
            clearTestGrid()
            lib.notify({ type = 'info', description = 'Test card grid cleared.' })
            return
        end

        clearTestGrid()

        local ped = PlayerPedId()
        local pedCoords = GetEntityCoords(ped)
        local pedHeading = GetEntityHeading(ped)
        local h = math.rad(pedHeading)
        local forwardX, forwardY = -math.sin(h), math.cos(h)
        local rightX, rightY = math.cos(h), math.sin(h)

        local originX = pedCoords.x + forwardX * 2.0
        local originY = pedCoords.y + forwardY * 2.0
        local originZ = pedCoords.z + 0.1

        local rowSpacing  = 0.15    -- along right axis (suits rows)
        local colSpacing  = 0.12    -- along forward axis (values columns)
        local totalOk, totalFail = 0, 0

        for si, suit in ipairs(Config.Suits) do
            for vi, value in ipairs(Config.Values) do
                local model = Config.CardModels[suit][value]
                local name  = Config.CardModelNames[suit][value]

                local rowOff = (si - 2.5) * rowSpacing
                local colOff = (vi - 7.0) * colSpacing
                local x = originX + rightX * rowOff + forwardX * colOff
                local y = originY + rightY * rowOff + forwardY * colOff
                local z = originZ

                if IsModelValid(model) and IsModelInCdimage(model) then
                    lib.requestModel(model)
                    local ent = CreateObjectNoOffset(model, x, y, z, false, true, false)
                    if ent and ent ~= 0 and DoesEntityExist(ent) then
                        SetEntityRotation(ent, 0.0, 0.0, pedHeading, 2, true)
                        FreezeEntityPosition(ent, true)
                        SetEntityCollision(ent, false, false)
                        SetEntityAsMissionEntity(ent, true, true)
                        testGridSpawned[#testGridSpawned + 1] = ent
                        totalOk = totalOk + 1
                    else
                        totalFail = totalFail + 1
                        print(('[prompt_poker:testcards] FAILED spawn %s (%s)'):format(name, suit .. value))
                    end
                    SetModelAsNoLongerNeeded(model)
                else
                    totalFail = totalFail + 1
                    print(('[prompt_poker:testcards] MISSING MODEL %s (%s)'):format(name, suit .. value))
                end
            end
        end

        -- Also spawn the deck pile for visual confirmation
        local d = Config.PropOffsets.deck
        if d and d.model and IsModelValid(d.model) and IsModelInCdimage(d.model) then
            lib.requestModel(d.model)
            local deckX = originX + rightX * (3.5 * rowSpacing)
            local deckY = originY + rightY * (3.5 * rowSpacing)
            local ent = CreateObjectNoOffset(d.model, deckX, deckY, originZ, false, true, false)
            if ent and ent ~= 0 and DoesEntityExist(ent) then
                SetEntityRotation(ent, d.pitch or 0.0, d.roll or 0.0, pedHeading, 2, true)
                FreezeEntityPosition(ent, true)
                SetEntityCollision(ent, false, false)
                SetEntityAsMissionEntity(ent, true, true)
                testGridSpawned[#testGridSpawned + 1] = ent
                print('[prompt_poker:testcards] Deck pile spawned OK')
            end
            SetModelAsNoLongerNeeded(d.model)
        else
            print('[prompt_poker:testcards] MISSING DECK MODEL vw_prop_vw_casino_cards_01')
        end

        print(('[prompt_poker:testcards] Spawned %d/52 cards (%d failed). Use /pokertestcards clear to remove.'):format(totalOk, totalFail))
        lib.notify({
            type = totalFail == 0 and 'success' or 'warning',
            description = ('Spawned %d/52 cards (%d failed). /pokertestcards clear to remove.'):format(totalOk, totalFail),
        })
    end, false)

    AddEventHandler('onResourceStop', function(resourceName)
        if resourceName ~= Config.ResourceName then return end
        clearTestGrid()
    end)
end

-------------------------------------------------
-- Resource lifecycle
-------------------------------------------------
CreateThread(function()
    registerTargets()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    fullCleanup(true)
    removeTargets()
end)
