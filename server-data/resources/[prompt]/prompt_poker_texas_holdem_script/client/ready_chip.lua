-- ============================================================
-- client/ready_chip.lua — Physical "ready" chip tell
-- ------------------------------------------------------------
-- When a seated player marks themselves ready, a chip stack prop
-- spawns in front of their chair. Unready / leave despawns it.
--
-- Offsets live in Config.ReadyChip and are CHAIR-LOCAL:
--   +side (X)    — chair's right
--   +forward (Y) — toward the table
--   +up (Z)      — vertical
-- Same local→world math as client/props.lua → spawnCardProp.
-- ============================================================

ReadyChip = ReadyChip or {}

-------------------------------------------------
-- Private state: [seatIndex] = entity handle
-------------------------------------------------
local spawned = {}

-------------------------------------------------
-- Helpers
-------------------------------------------------

--- Rotate a chair-local offset (lx, ly, lz) into world space using the
--- chair's heading. Matches client/props.lua::localToWorld.
---@param origin vector3
---@param heading number   degrees
---@param lx number
---@param ly number
---@param lz number
---@return vector3
local function chairLocalToWorld(origin, heading, lx, ly, lz)
    local h = math.rad(heading)
    local c, s = math.cos(h), math.sin(h)
    local wx = origin.x + (lx * c - ly * s)
    local wy = origin.y + (lx * s + ly * c)
    local wz = origin.z + lz
    return vector3(wx, wy, wz)
end

--- Safely delete a prop entity (guards against null / already-deleted).
---@param entity number|nil
local function safeDeleteEntity(entity)
    if not entity then return end
    if not DoesEntityExist(entity) then return end
    SetEntityAsMissionEntity(entity, true, true)
    DeleteEntity(entity)
end

--- Resolve the chair pose for a given seat. Since seat↔chair mapping is
--- player-driven, coords/heading come from the server-populated currentChairs
--- (see client/main.lua stateUpdate handler). The physical chair entity is
--- not required — we just need the world pose to place the chip.
---@param seatIndex integer
---@return table|nil   { coords, heading }
local function getChairForSeat(seatIndex)
    if not currentChairs then return nil end
    local chair = currentChairs[seatIndex]
    if not chair or not chair.coords then return nil end
    -- If we have a live entity handle, prefer its live pose (it may have
    -- streamed back in after a reload). Otherwise use the cached server pose.
    if chair.entity and DoesEntityExist(chair.entity) then
        return {
            coords  = GetEntityCoords(chair.entity),
            heading = GetEntityHeading(chair.entity),
        }
    end
    return {
        coords  = chair.coords,
        heading = chair.heading or 0.0,
    }
end

-------------------------------------------------
-- Public API
-------------------------------------------------

--- Spawn (or replace) the ready-chip prop for a given seat.
---@param seatIndex integer
function ReadyChip.spawn(seatIndex)
    if not Config.ReadyChip or Config.ReadyChip.enabled == false then return end
    if type(seatIndex) ~= 'number' then return end

    -- Replace any stale prop first
    ReadyChip.despawn(seatIndex)

    local chair = getChairForSeat(seatIndex)
    if not chair then
        if Config.Debug then
            print(('[prompt_poker:readychip] No chair for seat %d — skipping spawn'):format(seatIndex))
        end
        return
    end

    local cfg     = Config.ReadyChip
    local model   = cfg.model
    if not model then return end

    local coords = chairLocalToWorld(
        chair.coords, chair.heading,
        cfg.side or 0.0,
        cfg.forward or 0.0,
        cfg.up or 0.0
    )
    local yaw = (chair.heading + (cfg.yawOffset or 0.0)) % 360.0

    -- ox_lib requestModel with a short timeout
    if lib and lib.requestModel then
        lib.requestModel(model)
    else
        RequestModel(model)
        local tries = 0
        while not HasModelLoaded(model) and tries < 50 do
            Wait(20); tries = tries + 1
        end
    end
    if not HasModelLoaded(model) then
        if Config.Debug then
            print(('[prompt_poker:readychip] Model failed to load for seat %d'):format(seatIndex))
        end
        return
    end

    local entity = CreateObjectNoOffset(model, coords.x, coords.y, coords.z, false, true, false)
    Wait(0)
    if not entity or entity == 0 or not DoesEntityExist(entity) then
        SetModelAsNoLongerNeeded(model)
        return
    end

    SetEntityRotation(entity, cfg.pitch or 0.0, cfg.roll or 0.0, yaw, 2, true)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityAsMissionEntity(entity, true, true)
    SetModelAsNoLongerNeeded(model)

    spawned[seatIndex] = entity

    if Config.Debug then
        print(('[prompt_poker:readychip] Spawned chip seat=%d entity=%d at (%.2f, %.2f, %.2f) yaw=%.1f'):format(
            seatIndex, entity, coords.x, coords.y, coords.z, yaw
        ))
    end
end

--- Despawn the ready-chip prop for a given seat (no-op if none).
---@param seatIndex integer
function ReadyChip.despawn(seatIndex)
    if type(seatIndex) ~= 'number' then return end
    local entity = spawned[seatIndex]
    if not entity then return end
    safeDeleteEntity(entity)
    spawned[seatIndex] = nil
    if Config.Debug then
        print(('[prompt_poker:readychip] Despawned chip seat=%d'):format(seatIndex))
    end
end

--- Despawn every tracked ready chip (used on table leave / resource stop).
function ReadyChip.despawnAll()
    for seat, _ in pairs(spawned) do
        ReadyChip.despawn(seat)
    end
    spawned = {}
end

-------------------------------------------------
-- Server event: readiness changed for some seat
-- Signature: prompt_poker:client:readyChanged(tableId, seatIndex, ready)
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:readyChanged', function(tableId, seatIndex, ready)
    -- MVP: we only care about the table we're currently seated at.
    -- (Future-proof hook point: allow spectating another table here.)
    if not isSeated or not myTableId then return end
    if tableId ~= myTableId then return end
    if type(seatIndex) ~= 'number' then return end

    if ready then
        ReadyChip.spawn(seatIndex)
    else
        ReadyChip.despawn(seatIndex)
    end
end)

-------------------------------------------------
-- Local table teardown — clean up when we stand.
-- client/main.lua also fires prompt_poker:client:seatCleared.
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:seatCleared', function()
    ReadyChip.despawnAll()
end)

-------------------------------------------------
-- Resource stop cleanup
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    ReadyChip.despawnAll()
end)

-------------------------------------------------
-- Live tweak command: /chipoffset <side> <forward> <up>
-- Respawns all active chips instantly with new offsets.
-- Final values printed so you can paste them into config.
-------------------------------------------------
if not Config.Debug then return end
RegisterCommand('chipoffset', function(_, args)
    if #args < 3 then
        print('[chipoffset] Usage: /chipoffset <side> <forward> <up>')
        print(('[chipoffset] Current: side=%.3f forward=%.3f up=%.3f'):format(
            Config.ReadyChip.side or 0, Config.ReadyChip.forward or 0, Config.ReadyChip.up or 0))
        return
    end
    Config.ReadyChip.side    = tonumber(args[1]) or Config.ReadyChip.side
    Config.ReadyChip.forward = tonumber(args[2]) or Config.ReadyChip.forward
    Config.ReadyChip.up      = tonumber(args[3]) or Config.ReadyChip.up
    for seat in pairs(spawned) do
        ReadyChip.despawn(seat)
        ReadyChip.spawn(seat)
    end
    print(('[chipoffset] Applied: side=%.3f forward=%.3f up=%.3f'):format(
        Config.ReadyChip.side, Config.ReadyChip.forward, Config.ReadyChip.up))
end, false)
