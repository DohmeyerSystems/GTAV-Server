-- ============================================================
-- client/chip_stacks.lua — Visual balance chip stacks
-- Spawns tiered chip stack props per seat reflecting chip count.
-- More stacks + higher denomination = wealthier player.
-- ============================================================

ChipStacks = ChipStacks or {}

local spawned = {} -- [seatIndex] = { entity, entity, ... }
local currentTier = {} -- [seatIndex] = tier count (to avoid redundant respawns)

local function chairLocalToWorld(origin, heading, lx, ly, lz)
    local h = math.rad(heading)
    local c, s = math.cos(h), math.sin(h)
    return vector3(
        origin.x + (lx * c - ly * s),
        origin.y + (lx * s + ly * c),
        origin.z + lz
    )
end

local function safeDelete(entity)
    if not entity then return end
    if not DoesEntityExist(entity) then return end
    SetEntityAsMissionEntity(entity, true, true)
    DeleteEntity(entity)
end

local function getChairForSeat(seatIndex)
    if not currentChairs then return nil end
    local chair = currentChairs[seatIndex]
    if not chair or not chair.coords then return nil end
    if chair.entity and DoesEntityExist(chair.entity) then
        return {
            coords  = GetEntityCoords(chair.entity),
            heading = GetEntityHeading(chair.entity),
        }
    end
    return { coords = chair.coords, heading = chair.heading or 0.0 }
end

local function getTierCount(chips)
    local cfg = Config.ChipStacks
    if not cfg or not cfg.tiers then return 0 end
    local count = 0
    for _, tier in ipairs(cfg.tiers) do
        if chips >= tier.threshold then
            count = count + 1
        end
    end
    return count
end

function ChipStacks.despawn(seatIndex)
    local ents = spawned[seatIndex]
    if not ents then return end
    for _, e in ipairs(ents) do
        safeDelete(e)
    end
    spawned[seatIndex] = nil
    currentTier[seatIndex] = nil
end

function ChipStacks.despawnAll()
    for seat in pairs(spawned) do
        ChipStacks.despawn(seat)
    end
    spawned = {}
    currentTier = {}
end

function ChipStacks.update(seatIndex, chips)
    local cfg = Config.ChipStacks
    if not cfg or not cfg.enabled then return end
    if type(seatIndex) ~= 'number' then return end

    local tierCount = getTierCount(chips or 0)

    if currentTier[seatIndex] == tierCount then return end

    ChipStacks.despawn(seatIndex)

    if tierCount == 0 then return end

    local chair = getChairForSeat(seatIndex)
    if not chair then return end

    local ents = {}
    for i = 1, tierCount do
        local tier = cfg.tiers[i]
        local pos  = cfg.positions[i]
        if not tier or not pos then break end

        local model = tier.model
        if lib and lib.requestModel then
            lib.requestModel(model)
        else
            RequestModel(model)
            local t = 0
            while not HasModelLoaded(model) and t < 1000 do Wait(20); t = t + 20 end
        end
        if not HasModelLoaded(model) then goto continue end

        local worldPos = chairLocalToWorld(
            chair.coords, chair.heading,
            pos.side or 0, pos.forward or 0, pos.up or 0
        )
        local yaw = (chair.heading + (cfg.yawOffset or 0)) % 360

        local ent = CreateObjectNoOffset(model, worldPos.x, worldPos.y, worldPos.z, false, true, false)
        Wait(0)
        if ent and ent ~= 0 and DoesEntityExist(ent) then
            SetEntityRotation(ent, cfg.pitch or 0, cfg.roll or 0, yaw, 2, true)
            FreezeEntityPosition(ent, true)
            SetEntityCollision(ent, false, false)
            SetEntityAsMissionEntity(ent, true, true)
            ents[#ents + 1] = ent
        end
        SetModelAsNoLongerNeeded(model)

        ::continue::
    end

    spawned[seatIndex] = ents
    currentTier[seatIndex] = tierCount

    if Config.Debug then
        print(('[prompt_poker:chipstacks] seat=%d chips=%d tier=%d stacks=%d'):format(
            seatIndex, chips or 0, tierCount, #ents))
    end
end

function ChipStacks.updateAll(seats)
    if not seats then return end
    local cfg = Config.ChipStacks
    if not cfg or not cfg.enabled then return end

    local activeSeatSet = {}
    for si, seat in pairs(seats) do
        if seat.state and seat.state ~= 'EMPTY' then
            activeSeatSet[si] = true
            ChipStacks.update(si, seat.chips or 0)
        end
    end
    for si in pairs(spawned) do
        if not activeSeatSet[si] then
            ChipStacks.despawn(si)
        end
    end
end

RegisterNetEvent('prompt_poker:client:seatCleared', function()
    ChipStacks.despawnAll()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    ChipStacks.despawnAll()
end)

-------------------------------------------------
-- Live tweak: /chipstacks <slot> <side> <forward> <up>
-- Slot 1-5. Respawns all active stacks instantly.
-------------------------------------------------
if not Config.Debug then return end
RegisterCommand('chipstacks', function(_, args)
    local cfg = Config.ChipStacks
    if not cfg then print('[chipstacks] Config.ChipStacks not found') return end

    if #args < 4 then
        print('[chipstacks] Usage: /chipstacks <slot 1-5> <side> <forward> <up>')
        for i, p in ipairs(cfg.positions) do
            print(('[chipstacks]  slot %d: side=%.6f forward=%.6f up=%.6f'):format(
                i, p.side or 0, p.forward or 0, p.up or 0))
        end
        return
    end

    local slot = tonumber(args[1])
    if not slot or slot < 1 or slot > #cfg.positions then
        print('[chipstacks] Slot must be 1-' .. #cfg.positions)
        return
    end

    cfg.positions[slot].side    = tonumber(args[2]) or cfg.positions[slot].side
    cfg.positions[slot].forward = tonumber(args[3]) or cfg.positions[slot].forward
    cfg.positions[slot].up      = tonumber(args[4]) or cfg.positions[slot].up

    -- Respawn all to reflect changes
    local snapshot = {}
    for si, tier in pairs(currentTier) do
        snapshot[si] = tier
    end
    ChipStacks.despawnAll()
    for si in pairs(snapshot) do
        local chair = getChairForSeat(si)
        if chair then
            local fakeChips = 99999
            ChipStacks.update(si, fakeChips)
        end
    end

    print(('[chipstacks] Slot %d updated: side=%.6f forward=%.6f up=%.6f'):format(
        slot, cfg.positions[slot].side, cfg.positions[slot].forward, cfg.positions[slot].up))
end, false)
