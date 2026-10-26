-- ============================================================
-- client/props.lua — Card & chip prop management
-- Uses specific GTA5 casino card models per card (52 unique)
-- ============================================================

-------------------------------------------------
-- Local state
-------------------------------------------------
local spawnedProps = {} -- [slotKey] = entity handle

-------------------------------------------------
-- Internal helpers
-------------------------------------------------

--- Safely delete a single prop entity
---@param entity number
local function safeDeleteEntity(entity)
    if not entity or not DoesEntityExist(entity) then return end
    SetEntityAsMissionEntity(entity, true, true)
    DeleteEntity(entity)
end

--- Get the correct model hash for a specific card
--- Falls back to a default model if the specific one isn't found
---@param card table  { suit = "S", value = "A" }
---@return number modelHash
local function getCardModel(card)
    if card and card.suit and card.value then
        local suitModels = Config.CardModels[card.suit]
        if suitModels then
            local model = suitModels[card.value]
            if model then return model end
        end
    end
    -- Fallback: use ace of spades for unknown cards or face-down
    return Config.CardModels['S']['A']
end

--- Rotate a local-space (lx, ly) offset by a heading and add to a world origin.
--- GTA heading: 0° = local +Y aligned to world +Y; heading rotates clockwise looking down.
---@param origin vector3
---@param heading number  degrees
---@param lx number  local X (right in world terms when heading=0)
---@param ly number  local Y (forward in world terms when heading=0)
---@param lz number  local Z (up)
---@return vector3
local function localToWorld(origin, heading, lx, ly, lz)
    local h = math.rad(heading)
    local c, s = math.cos(h), math.sin(h)
    local wx = origin.x + (lx * c - ly * s)
    local wy = origin.y + (lx * s + ly * c)
    local wz = origin.z + lz
    return vector3(wx, wy, wz)
end

-------------------------------------------------
-- Public API (global, accessible from main.lua)
-------------------------------------------------

--- Despawn a single prop by slot key
---@param slotKey string
function despawnProp(slotKey)
    local entity = spawnedProps[slotKey]
    if not entity then return end
    safeDeleteEntity(entity)
    spawnedProps[slotKey] = nil
end

--- Spawn a card prop at the given world position
--- Uses the specific GTA5 card model matching the card's suit/value
---@param slotKey string    unique key (e.g. "community_3" or "hand_1")
---@param coords vector3    world position
---@param rotation vector3  base rotation (pitch, roll, yaw)
---@param faceUp boolean    true = face visible, false = face-down
---@param card table|nil    { suit = "H", value = "K" } — required for face-up
function spawnCardProp(slotKey, coords, rotation, faceUp, card)
    -- Remove existing prop in this slot
    despawnProp(slotKey)

    local modelHash = getCardModel(card)
    lib.requestModel(modelHash)

    local entity = CreateObjectNoOffset(modelHash, coords.x, coords.y, coords.z, false, true, false)
    Wait(0)

    if faceUp then
        SetEntityRotation(entity, rotation.x, rotation.y, rotation.z, 2, true)
    else
        -- Flipped 180 on X axis so the face points down (shows card back)
        SetEntityRotation(entity, rotation.x + 180.0, rotation.y, rotation.z, 2, true)
    end

    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityAsMissionEntity(entity, true, true)
    SetModelAsNoLongerNeeded(modelHash)

    spawnedProps[slotKey] = entity

    if Config.Debug then
        local cardStr = card and (card.suit .. card.value) or 'back'
        print(('[prompt_poker:props] Spawned card "%s" (%s) entity=%d faceUp=%s'):format(
            slotKey, cardStr, entity, tostring(faceUp)
        ))
    end
end

--- Spawn a chip prop at the given world position
---@param slotKey string
---@param coords vector3
---@param rotation vector3
---@param amount number|nil   chip value for model selection (default: stack)
function spawnChipProp(slotKey, coords, rotation, amount)
    despawnProp(slotKey)

    -- Pick best chip model for the amount
    local modelHash
    if amount then
        -- Try single chip first, then stack
        modelHash = Config.ChipModels.single[amount]
        if not modelHash then
            -- Find the largest stack denomination that fits
            local bestDenom = 100
            for denom in pairs(Config.ChipModels.stack) do
                if denom <= amount and denom > bestDenom then
                    bestDenom = denom
                end
            end
            modelHash = Config.ChipModels.stack[bestDenom]
        end
    end
    -- Default fallback
    if not modelHash then
        modelHash = Config.ChipModels.stack[100]
    end

    lib.requestModel(modelHash)

    local entity = CreateObject(modelHash, coords.x, coords.y, coords.z, false, true, false)
    Wait(0)

    SetEntityRotation(entity, rotation.x, rotation.y, rotation.z, 2, true)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityAsMissionEntity(entity, true, true)
    SetModelAsNoLongerNeeded(modelHash)

    spawnedProps[slotKey] = entity

    if Config.Debug then
        print(('[prompt_poker:props] Spawned chip "%s" entity=%d amount=%s'):format(
            slotKey, entity, tostring(amount)
        ))
    end
end

--- Delete every tracked prop
function deleteAllProps()
    for slotKey in pairs(spawnedProps) do
        despawnProp(slotKey)
    end
    spawnedProps = {}

    if Config.Debug then
        print('[prompt_poker:props] All props deleted')
    end
end

--- Return the spawnedProps table (read-only use from main.lua cleanup)
---@return table
function getSpawnedProps()
    return spawnedProps
end

-------------------------------------------------
-- Table-anchored spawns (use live table entity + heading)
-------------------------------------------------

--- Slot key helpers so main.lua / nui.lua can despawn consistently
local function communitySlot(i) return 'community_' .. i end
local DECK_SLOT = 'deck_pile'

--- Spawn one community card on the live table
---@param tableEntity number
---@param index integer     1..5 (flop1, flop2, flop3, turn, river)
---@param card table|nil    { suit, value }; nil = face-down back
function spawnCommunityCardAtTable(tableEntity, index, card)
    if not tableEntity or not DoesEntityExist(tableEntity) then return end
    local cc = Config.PropOffsets.communityCards
    if not cc then return end

    local origin  = GetEntityCoords(tableEntity)
    local heading = GetEntityHeading(tableEntity)
    local ly      = cc.yStart + cc.yStep * (index - 1)
    local coords  = localToWorld(origin, heading, cc.x, ly, cc.z)
    local yaw     = (heading + (cc.cardYawOffset or 0.0)) % 360.0

    spawnCardProp(communitySlot(index), coords, vector3(0.0, 0.0, yaw), card ~= nil, card)
end

--- Spawn the dealer deck pile on the live table
---@param tableEntity number
function spawnDeckPileAtTable(tableEntity)
    if not tableEntity or not DoesEntityExist(tableEntity) then return end
    local d = Config.PropOffsets.deck
    if not d or not d.model then return end

    despawnProp(DECK_SLOT)

    local origin  = GetEntityCoords(tableEntity)
    local heading = GetEntityHeading(tableEntity)
    local coords  = localToWorld(origin, heading, d.x, d.y, d.z)
    local yaw     = (heading + (d.yawOffset or 0.0)) % 360.0

    lib.requestModel(d.model)
    local entity = CreateObjectNoOffset(d.model, coords.x, coords.y, coords.z, false, true, false)
    Wait(0)
    SetEntityRotation(entity, d.pitch or 0.0, d.roll or 0.0, yaw, 2, true)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityAsMissionEntity(entity, true, true)
    SetModelAsNoLongerNeeded(d.model)

    spawnedProps[DECK_SLOT] = entity

    if Config.Debug then
        print(('[prompt_poker:props] Deck pile spawned at (%.2f, %.2f, %.2f) yaw=%.1f'):format(
            coords.x, coords.y, coords.z, yaw
        ))
    end
end

--- Despawn community cards 1..5 and the deck pile
function despawnCommunityAndDeck()
    for i = 1, 5 do despawnProp(communitySlot(i)) end
    despawnProp(DECK_SLOT)
end

-------------------------------------------------
-- Server → client prop commands
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:propCommand', function(command, data)
    if command == 'spawnCards' then
        -- data.cards = array of { slotKey, coords (vec3), rotation (vec3), faceUp (bool), card (table|nil) }
        if data and data.cards then
            for _, c in ipairs(data.cards) do
                spawnCardProp(
                    c.slotKey,
                    c.coords,
                    c.rotation or vector3(0.0, 0.0, 0.0),
                    c.faceUp,
                    c.card  -- { suit, value } for face-up cards
                )
            end
        end

    elseif command == 'spawnChips' then
        -- data.chips = array of { slotKey, coords (vec3), rotation (vec3), amount (number|nil) }
        if data and data.chips then
            for _, chip in ipairs(data.chips) do
                spawnChipProp(
                    chip.slotKey,
                    chip.coords,
                    chip.rotation or vector3(0.0, 0.0, 0.0),
                    chip.amount
                )
            end
        end

    elseif command == 'flipCards' then
        -- data.cards = array of { slotKey, coords (vec3), rotation (vec3), card (table) }
        if data and data.cards then
            for _, c in ipairs(data.cards) do
                spawnCardProp(
                    c.slotKey,
                    c.coords,
                    c.rotation or vector3(0.0, 0.0, 0.0),
                    true,   -- face up
                    c.card  -- specific card to show
                )
            end
        end

    elseif command == 'despawn' then
        if data and data.slotKey then
            despawnProp(data.slotKey)
        end

    elseif command == 'deleteAll' then
        deleteAllProps()
    end
end)

-------------------------------------------------
-- Resource stop cleanup
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    deleteAllProps()
end)
