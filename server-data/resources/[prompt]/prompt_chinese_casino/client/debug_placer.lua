-- ============================================
-- DEBUG DANCER PLACEMENT TOOL
-- !!! Config.testCommands must be TRUE to use !!!
-- !!! SET Config.testCommands = false BEFORE RELEASE !!!
--
-- Usage: /dancer — opens placement UI
-- ============================================

if not Config.testCommands then return end

-- Pole dance rooms with confirmed coords
local ROOMS = {
    {
        id = 'room1',
        label = 'Pole Room 1',
        coords = vector4(380.0469, 261.9004, 93.0587, 214.548),
        dict = 'mini@strip_club@pole_dance@pole_dance1',
        anim = 'pd_dance_01',
    },
    {
        id = 'room2',
        label = 'Pole Room 2',
        coords = vector4(377.0603, 254.1331, 93.0587, 200.807),
        dict = 'mini@strip_club@pole_dance@pole_dance1',
        anim = 'pd_dance_01',
    },
    {
        id = 'room3',
        label = 'Pole Room 3',
        coords = vector4(373.2346, 247.1407, 93.2434, 234.340),
        dict = 'mini@strip_club@pole_dance@pole_dance2',
        anim = 'pd_dance_02',
    },
}

-- Private dance tables (room 4) — coords TBD via placement tool
-- ox_target points for interaction:
-- Table 1: 370.5806, 240.9002, 91.7645
-- Table 2: 369.4657, 237.9309, 91.7645
-- Table 3: 368.3612, 234.9893, 91.7645
local PRIVATE_TABLES = {
    {
        id = 'private1',
        label = 'Private Table 1',
        targetCoords = vector3(370.5806, 240.9002, 91.7645),
        coords = vector4(369.5048, 241.3776, 92.7641, 238.000),
        dict = 'mini@strip_club@private_dance@part1',
        anim = 'priv_dance_p1',
    },
    {
        id = 'private2',
        label = 'Private Table 2',
        targetCoords = vector3(369.4657, 237.9309, 91.7645),
        coords = vector4(368.3899, 238.4083, 92.7641, 238.000),
        dict = 'mini@strip_club@private_dance@part1',
        anim = 'priv_dance_p1',
    },
    {
        id = 'private3',
        label = 'Private Table 3',
        targetCoords = vector3(368.3612, 234.9893, 91.7645),
        coords = vector4(367.2854, 235.4667, 92.7641, 238.000),
        dict = 'mini@strip_club@private_dance@part1',
        anim = 'priv_dance_p1',
    },
}

-- Active peds/scenes per room
local roomPeds = {}   -- roomPeds[i] = ped handle
local roomScenes = {} -- roomScenes[i] = scene handle

-- Active peds/scenes per private table
local privatePeds = {}
local privateScenes = {}

-- Placement mode state
local placedPed = nil
local currentScene = nil
local spawnCoords = nil
local editMode = false
local currentModel = 's_f_y_stripper_01'
local currentDict = 'mini@strip_club@pole_dance@pole_dance1'
local currentAnim = 'pd_dance_01'
local moveSpeed = 0.005
local animOffset = vector3(0, 0, 0)
local headingOffset = 0.0
local offsetCaptured = false

local MODEL_PRESETS = {
    { value = 's_f_y_stripper_01',   label = 'Stripper 01' },
    { value = 's_f_y_stripper_02',   label = 'Stripper 02' },
    { value = 's_f_y_stripperlite',  label = 'Stripper Lite' },
    { value = 'csb_stripper_01',     label = 'CSB Stripper 01' },
    { value = 'csb_stripper_02',     label = 'CSB Stripper 02' },
}

local ANIM_PRESETS = {
    { value = 'pole_dance@pole_dance1|pd_dance_01', label = 'Pole Dance 1' },
    { value = 'pole_dance@pole_dance2|pd_dance_02', label = 'Pole Dance 2' },
    { value = 'pole_dance@pole_dance3|pd_dance_03', label = 'Pole Dance 3' },
    { value = 'private_dance@part1|priv_dance_p1', label = 'Private Dance 1' },
    { value = 'private_dance@part2|priv_dance_p2', label = 'Private Dance 2' },
    { value = 'private_dance@part3|priv_dance_p3', label = 'Private Dance 3' },
    { value = 'idles@stripper|idle_01', label = 'Stripper Idle' },
}

local function ParseAnimPreset(value)
    local suffix, anim = value:match('^(.+)|(.+)$')
    local dict = 'mini@strip_club@' .. suffix
    return dict, anim
end

-- ============================================
-- Spawn a dancer at coords with synced scene (full root motion)
-- Returns ped, scene handles
-- ============================================
local function SpawnDancerAtCoords(coords, model, dict, anim)
    local hash = joaat(model)
    RequestModel(hash)
    local timeout = 50
    while not HasModelLoaded(hash) and timeout > 0 do Wait(100) timeout = timeout - 1 end
    if not HasModelLoaded(hash) then return nil, nil end

    local ped = CreatePed(0, hash, coords.x, coords.y, coords.z, coords.w, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanBeTargetted(ped, false)
    SetEntityCollision(ped, true, true)

    RequestAnimDict(dict)
    timeout = 50
    while not HasAnimDictLoaded(dict) and timeout > 0 do Wait(100) timeout = timeout - 1 end

    local scene = CreateSynchronizedScene(coords.x, coords.y, coords.z, 0.0, 0.0, coords.w, 2)
    SetSynchronizedSceneLooped(scene, true)
    TaskSynchronizedScene(ped, scene, dict, anim, 1.0, -4.0, 261, 0, 0.0, 0)

    return ped, scene
end

-- ============================================
-- Spawn/despawn a room dancer
-- ============================================
local function ToggleRoom(i)
    local room = ROOMS[i]
    -- If already spawned, remove
    if roomPeds[i] and DoesEntityExist(roomPeds[i]) then
        if roomScenes[i] then
            SetSynchronizedScenePhase(roomScenes[i], 1.0)
            roomScenes[i] = nil
        end
        DeleteEntity(roomPeds[i])
        roomPeds[i] = nil
        lib.notify({ title = room.label, description = 'Dancer removed', type = 'inform' })
        return
    end
    -- Spawn
    local ped, scene = SpawnDancerAtCoords(room.coords, currentModel, room.dict, room.anim)
    if ped then
        roomPeds[i] = ped
        roomScenes[i] = scene
        lib.notify({ title = room.label, description = 'Dancer spawned', type = 'success' })
    end
end

-- ============================================
-- Change animation for a specific room
-- ============================================
local function ChangeRoomAnim(i)
    local room = ROOMS[i]
    local input = lib.inputDialog(room.label .. ' — Animation', {
        { type = 'select', label = 'Animation Preset', options = ANIM_PRESETS, default = 'pole_dance1|pd_dance_01' },
    })
    if not input then return end

    local dict, anim = ParseAnimPreset(input[1])
    room.dict = dict
    room.anim = anim

    -- Respawn if active
    if roomPeds[i] and DoesEntityExist(roomPeds[i]) then
        if roomScenes[i] then
            SetSynchronizedScenePhase(roomScenes[i], 1.0)
            roomScenes[i] = nil
        end
        DeleteEntity(roomPeds[i])
        roomPeds[i] = nil

        local ped, scene = SpawnDancerAtCoords(room.coords, currentModel, dict, anim)
        if ped then
            roomPeds[i] = ped
            roomScenes[i] = scene
        end
    end

    lib.notify({ title = room.label, description = 'Animation: ' .. anim, type = 'success' })
end

-- ============================================
-- Spawn/despawn ALL rooms
-- ============================================
local function SpawnAll()
    for i = 1, #ROOMS do
        if not roomPeds[i] or not DoesEntityExist(roomPeds[i]) then
            local room = ROOMS[i]
            local ped, scene = SpawnDancerAtCoords(room.coords, currentModel, room.dict, room.anim)
            if ped then
                roomPeds[i] = ped
                roomScenes[i] = scene
            end
        end
    end
    lib.notify({ title = 'All Rooms', description = 'Dancers spawned', type = 'success' })
end

local function RemoveAll()
    for i = 1, #ROOMS do
        if roomScenes[i] then
            SetSynchronizedScenePhase(roomScenes[i], 1.0)
            roomScenes[i] = nil
        end
        if roomPeds[i] and DoesEntityExist(roomPeds[i]) then
            DeleteEntity(roomPeds[i])
            roomPeds[i] = nil
        end
    end
    lib.notify({ title = 'All Rooms', description = 'Dancers removed', type = 'inform' })
end

-- ============================================
-- PLACEMENT MODE: Spawn, capture offset, freeze in pose
-- ============================================
local function SpawnAndCaptureOffset(coords)
    if currentScene then
        SetSynchronizedScenePhase(currentScene, 1.0)
        currentScene = nil
    end
    if placedPed and DoesEntityExist(placedPed) then
        DeleteEntity(placedPed)
        placedPed = nil
    end

    local useCoords = coords
    if not useCoords then
        local pp = GetEntityCoords(PlayerPedId())
        local ph = GetEntityHeading(PlayerPedId())
        useCoords = vector4(pp.x, pp.y + 1.0, pp.z, ph)
    end

    local hash = joaat(currentModel)
    RequestModel(hash)
    local timeout = 50
    while not HasModelLoaded(hash) and timeout > 0 do Wait(100) timeout = timeout - 1 end
    if not HasModelLoaded(hash) then
        lib.notify({ title = 'Error', description = 'Failed to load model', type = 'error' })
        return false
    end

    placedPed = CreatePed(0, hash, useCoords.x, useCoords.y, useCoords.z, useCoords.w, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(placedPed, true)
    SetPedCanRagdoll(placedPed, false)
    SetBlockingOfNonTemporaryEvents(placedPed, true)
    SetPedCanBeTargetted(placedPed, false)
    SetEntityCollision(placedPed, true, true)

    local origPos = vector3(useCoords.x, useCoords.y, useCoords.z)
    local origHeading = useCoords.w
    spawnCoords = useCoords

    RequestAnimDict(currentDict)
    timeout = 50
    while not HasAnimDictLoaded(currentDict) and timeout > 0 do Wait(100) timeout = timeout - 1 end
    if not HasAnimDictLoaded(currentDict) then
        lib.notify({ title = 'Error', description = 'Failed to load anim dict', type = 'error' })
        return false
    end

    currentScene = CreateSynchronizedScene(useCoords.x, useCoords.y, useCoords.z, 0.0, 0.0, useCoords.w, 2)
    SetSynchronizedSceneLooped(currentScene, true)
    TaskSynchronizedScene(placedPed, currentScene, currentDict, currentAnim, 1.0, -4.0, 261, 0, 0.0, 0)

    Wait(0)

    local movedPos = GetEntityCoords(placedPed)
    local movedHeading = GetEntityHeading(placedPed)
    animOffset = movedPos - origPos
    headingOffset = movedHeading - origHeading

    SetSynchronizedScenePhase(currentScene, 1.0)
    currentScene = nil

    FreezeEntityPosition(placedPed, true)

    TaskPlayAnim(placedPed, currentDict, currentAnim, 8.0, -8.0, -1, 1, 0, false, false, false)
    Wait(0)
    SetEntityAnimSpeed(placedPed, currentDict, currentAnim, 0.0)

    offsetCaptured = true

    lib.notify({
        title = 'Ready to place!',
        description = 'Use Edit Mode to position her',
        type = 'success',
        duration = 5000,
    })
    return true
end

-- ============================================
-- Private table: toggle spawn at table's target coords
-- ============================================
local function TogglePrivateTable(i)
    local tbl = PRIVATE_TABLES[i]
    if privatePeds[i] and DoesEntityExist(privatePeds[i]) then
        if privateScenes[i] then
            SetSynchronizedScenePhase(privateScenes[i], 1.0)
            privateScenes[i] = nil
        end
        DeleteEntity(privatePeds[i])
        privatePeds[i] = nil
        lib.notify({ title = tbl.label, description = 'Dancer removed', type = 'inform' })
        return
    end
    if tbl.coords then
        local ped, scene = SpawnDancerAtCoords(tbl.coords, currentModel, tbl.dict, tbl.anim)
        if ped then
            privatePeds[i] = ped
            privateScenes[i] = scene
            lib.notify({ title = tbl.label, description = 'Dancer spawned', type = 'success' })
        end
        return
    end
    -- No coords yet — spawn at target point for placement
    local tc = tbl.targetCoords
    local coords = vector4(tc.x, tc.y, tc.z, 0.0)
    currentDict = tbl.dict
    currentAnim = tbl.anim
    SpawnAndCaptureOffset(coords)
    lib.notify({ title = tbl.label, description = 'Spawned for placement — use Edit Mode', type = 'inform', duration = 4000 })
end

local function ChangePrivateAnim(i)
    local tbl = PRIVATE_TABLES[i]
    local privateAnims = {
        { value = 'private_dance@part1|priv_dance_p1', label = 'Private Dance 1' },
        { value = 'private_dance@part2|priv_dance_p2', label = 'Private Dance 2' },
        { value = 'private_dance@part3|priv_dance_p3', label = 'Private Dance 3' },
    }
    local input = lib.inputDialog(tbl.label .. ' — Animation', {
        { type = 'select', label = 'Private Dance', options = privateAnims, default = 'private_dance@part1|priv_dance_p1' },
    })
    if not input then return end

    local dict, anim = ParseAnimPreset(input[1])
    tbl.dict = dict
    tbl.anim = anim

    if privatePeds[i] and DoesEntityExist(privatePeds[i]) then
        if privateScenes[i] then
            SetSynchronizedScenePhase(privateScenes[i], 1.0)
            privateScenes[i] = nil
        end
        DeleteEntity(privatePeds[i])
        privatePeds[i] = nil

        if tbl.coords then
            local ped, scene = SpawnDancerAtCoords(tbl.coords, currentModel, dict, anim)
            if ped then
                privatePeds[i] = ped
                privateScenes[i] = scene
            end
        end
    end

    lib.notify({ title = tbl.label, description = 'Animation: ' .. anim, type = 'success' })
end

-- ============================================
-- Get camera-relative directions
-- ============================================
local function GetCameraDirections()
    local camRot = GetGameplayCamRot(2)
    local rZ = math.rad(camRot.z)
    local forward = vector3(-math.sin(rZ), math.cos(rZ), 0.0)
    local right = vector3(math.cos(rZ), math.sin(rZ), 0.0)
    return forward, right
end

-- ============================================
-- EDIT MODE THREAD
-- ============================================
CreateThread(function()
    while true do
        if editMode and placedPed and DoesEntityExist(placedPed) then
            local pos = GetEntityCoords(placedPed)
            local heading = GetEntityHeading(placedPed)
            local forward, right = GetCameraDirections()

            local speed = moveSpeed
            if IsControlPressed(0, 21) then speed = speed * 0.2 end

            if IsControlJustPressed(0, 15) then moveSpeed = math.min(moveSpeed * 1.5, 0.1) end
            if IsControlJustPressed(0, 14) then moveSpeed = math.max(moveSpeed / 1.5, 0.0005) end

            local dx, dy, dz = 0.0, 0.0, 0.0
            if IsDisabledControlPressed(0, 32) then dx = dx + forward.x * speed; dy = dy + forward.y * speed end
            if IsDisabledControlPressed(0, 33) then dx = dx - forward.x * speed; dy = dy - forward.y * speed end
            if IsDisabledControlPressed(0, 34) then dx = dx - right.x * speed; dy = dy - right.y * speed end
            if IsDisabledControlPressed(0, 35) then dx = dx + right.x * speed; dy = dy + right.y * speed end
            if IsDisabledControlPressed(0, 44) then dz = dz + speed end
            if IsDisabledControlPressed(0, 20) then dz = dz - speed end

            if dx ~= 0.0 or dy ~= 0.0 or dz ~= 0.0 then
                SetEntityCoordsNoOffset(placedPed, pos.x + dx, pos.y + dy, pos.z + dz, false, false, false)
            end

            local headingSpeed = IsControlPressed(0, 21) and 0.2 or 1.0
            if IsControlPressed(0, 174) then SetEntityHeading(placedPed, (heading + headingSpeed) % 360.0) end
            if IsControlPressed(0, 175) then SetEntityHeading(placedPed, (heading - headingSpeed) % 360.0) end

            if IsControlJustPressed(0, 18) then
                editMode = false
                lib.notify({ title = 'Edit Mode OFF', type = 'success' })
            end
            if IsControlJustPressed(0, 200) then editMode = false end

            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 32, true)
            DisableControlAction(0, 33, true)
            DisableControlAction(0, 34, true)
            DisableControlAction(0, 35, true)
            DisableControlAction(0, 44, true)
            DisableControlAction(0, 20, true)
            DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true)
            DisableControlAction(0, 142, true)

            local newPos = GetEntityCoords(placedPed)
            local h = GetEntityHeading(placedPed)
            local modeStr = IsControlPressed(0, 21) and '~o~FINE' or '~g~NORMAL'
            local computedSpawn = vector4(newPos.x - animOffset.x, newPos.y - animOffset.y, newPos.z - animOffset.z, h - headingOffset)

            DrawTxt(0.5, 0.85, string.format('~y~EDIT MODE~w~ | %s ~w~| Speed: %.4f', modeStr, moveSpeed))
            DrawTxt(0.5, 0.88, string.format('~b~PED POS~w~ X:%.3f Y:%.3f Z:%.3f H:%.1f', newPos.x, newPos.y, newPos.z, h))
            DrawTxt(0.5, 0.91, string.format('~g~SPAWN~w~ X:%.3f Y:%.3f Z:%.3f H:%.1f', computedSpawn.x, computedSpawn.y, computedSpawn.z, computedSpawn.w))
            DrawTxt(0.5, 0.94, '~y~WASD~w~=Move ~y~Q/Z~w~=Up/Down ~y~Arrows~w~=Rotate ~y~Shift~w~=Fine')
            DrawTxt(0.5, 0.97, '~y~Scroll~w~=Speed ~y~Enter~w~=Confirm ~y~ESC~w~=Cancel')

            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- ============================================
-- OPEN MAIN MENU
-- ============================================
local function OpenMenu()
    local hasPed = placedPed and DoesEntityExist(placedPed)
    local anyRoomActive = false
    for i = 1, #ROOMS do
        if roomPeds[i] and DoesEntityExist(roomPeds[i]) then anyRoomActive = true break end
    end

    local options = {}

    -- Room buttons
    for i, room in ipairs(ROOMS) do
        local active = roomPeds[i] and DoesEntityExist(roomPeds[i])
        options[#options + 1] = {
            title = (active and '⏹ ' or '▶ ') .. room.label,
            description = active
                and string.format('Active — %s | Click to remove', room.anim)
                or string.format('%.1f, %.1f, %.1f — Click to spawn', room.coords.x, room.coords.y, room.coords.z),
            icon = active and 'fa-solid fa-stop' or 'fa-solid fa-play',
            iconColor = active and '#F44336' or '#4CAF50',
            onSelect = function()
                ToggleRoom(i)
                Wait(200)
                OpenMenu()
            end,
        }
        -- Change anim button for each room
        options[#options + 1] = {
            title = '   ↳ Change ' .. room.label .. ' Dance',
            description = room.dict:gsub('mini@strip_club@', '') .. ' / ' .. room.anim,
            icon = 'fa-solid fa-music',
            iconColor = '#E91E63',
            onSelect = function()
                ChangeRoomAnim(i)
                Wait(200)
                OpenMenu()
            end,
        }
    end

    -- Spawn/Remove all
    options[#options + 1] = {
        title = 'Spawn All Rooms',
        description = 'Spawn dancers in all 3 rooms',
        icon = 'fa-solid fa-users',
        iconColor = '#2196F3',
        onSelect = function()
            SpawnAll()
            Wait(300)
            OpenMenu()
        end,
    }
    options[#options + 1] = {
        title = 'Remove All',
        description = 'Remove all room dancers',
        icon = 'fa-solid fa-trash',
        iconColor = '#F44336',
        disabled = not anyRoomActive,
        onSelect = function()
            RemoveAll()
            Wait(200)
            OpenMenu()
        end,
    }

    -- Private dance tables
    options[#options + 1] = {
        title = '── Private Dances (Room 4) ──',
        description = '3 tables — spawn for placement',
        icon = 'fa-solid fa-couch',
        iconColor = '#FF6F00',
        disabled = true,
    }
    for i, tbl in ipairs(PRIVATE_TABLES) do
        local active = privatePeds[i] and DoesEntityExist(privatePeds[i])
        local hasCoords = tbl.coords ~= nil
        options[#options + 1] = {
            title = (active and '⏹ ' or '▶ ') .. tbl.label,
            description = active
                and string.format('Active — %s | Click to remove', tbl.anim)
                or (hasCoords
                    and string.format('%.1f, %.1f — Click to spawn', tbl.coords.x, tbl.coords.y)
                    or 'No coords — spawns at target point for placement'),
            icon = active and 'fa-solid fa-stop' or 'fa-solid fa-play',
            iconColor = active and '#F44336' or '#FF9800',
            onSelect = function()
                TogglePrivateTable(i)
                Wait(200)
                OpenMenu()
            end,
        }
        options[#options + 1] = {
            title = '   ↳ Change ' .. tbl.label .. ' Dance',
            description = tbl.dict:gsub('mini@strip_club@', '') .. ' / ' .. tbl.anim,
            icon = 'fa-solid fa-music',
            iconColor = '#E91E63',
            onSelect = function()
                ChangePrivateAnim(i)
                Wait(200)
                OpenMenu()
            end,
        }
    end

    -- Divider — placement tools
    options[#options + 1] = {
        title = '── Placement Tools ──',
        description = 'For finding new coords',
        icon = 'fa-solid fa-ruler',
        iconColor = '#607D8B',
        disabled = true,
    }
    options[#options + 1] = {
        title = 'Spawn & Capture Offset',
        description = 'Spawn at your pos, capture offset, freeze for placement',
        icon = 'fa-solid fa-person',
        iconColor = '#4CAF50',
        onSelect = function()
            SpawnAndCaptureOffset()
            Wait(300)
            OpenMenu()
        end,
    }
    options[#options + 1] = {
        title = editMode and 'Stop Edit Mode' or 'Edit Mode (Move Her)',
        description = editMode and 'Click to stop' or 'WASD move, arrows rotate, shift = fine',
        icon = 'fa-solid fa-arrows-up-down-left-right',
        iconColor = editMode and '#F44336' or '#FF9800',
        disabled = not hasPed,
        onSelect = function()
            editMode = not editMode
            if editMode then
                lib.notify({ title = 'Edit Mode ON', description = 'WASD=Move Q/Z=Up/Down Arrows=Rotate Shift=Fine Enter=Done', type = 'inform', duration = 5000 })
            end
        end,
    }
    options[#options + 1] = {
        title = 'Copy Spawn Coords',
        icon = 'fa-solid fa-clipboard',
        iconColor = '#8BC34A',
        disabled = not hasPed,
        onSelect = function()
            if not placedPed or not DoesEntityExist(placedPed) then return end
            local pos = GetEntityCoords(placedPed)
            local heading = GetEntityHeading(placedPed)
            local groundZ = GetEntityCoords(PlayerPedId()).z
            local sx = pos.x - animOffset.x
            local sy = pos.y - animOffset.y
            local sz = groundZ
            local sh = heading - headingOffset
            spawnCoords = vector4(sx, sy, sz, sh)
            local coordStr = string.format('vector4(%.4f, %.4f, %.4f, %.3f)', sx, sy, sz, sh)
            TriggerEvent('chat:addMessage', { args = { '^2SPAWN COORDS', coordStr } })
            print('========== DANCER SPAWN COORDS ==========')
            print(coordStr)
            print('Model: ' .. currentModel)
            print('AnimDict: ' .. currentDict)
            print('AnimName: ' .. currentAnim)
            print(string.format('Offset: %.4f, %.4f, %.4f, h:%.3f', animOffset.x, animOffset.y, animOffset.z, headingOffset))
            print('==========================================')
            lib.notify({ title = 'Coords Copied', description = 'Check F8', type = 'success', duration = 4000 })
            Wait(300)
            OpenMenu()
        end,
    }
    options[#options + 1] = {
        title = 'Change Model',
        description = 'Current: ' .. currentModel,
        icon = 'fa-solid fa-user',
        iconColor = '#9C27B0',
        onSelect = function()
            local input = lib.inputDialog('Select Dancer Model', {
                { type = 'select', label = 'Model Preset', options = MODEL_PRESETS, default = currentModel },
                { type = 'input',  label = 'Or Custom Model', placeholder = 'e.g. a_f_y_beach_01', default = '' },
            })
            if input then
                currentModel = (input[2] and input[2] ~= '') and input[2] or input[1]
            end
            Wait(200)
            OpenMenu()
        end,
    }
    options[#options + 1] = {
        title = 'Remove Placement Ped',
        icon = 'fa-solid fa-xmark',
        iconColor = '#F44336',
        disabled = not hasPed,
        onSelect = function()
            if currentScene then
                SetSynchronizedScenePhase(currentScene, 1.0)
                currentScene = nil
            end
            if placedPed and DoesEntityExist(placedPed) then
                DeleteEntity(placedPed)
                placedPed = nil
                editMode = false
            end
            lib.notify({ title = 'Removed', type = 'success' })
            Wait(200)
            OpenMenu()
        end,
    }

    lib.registerContext({
        id = 'chcasino_dancer_placer',
        title = 'Dancer Placement Tool',
        options = options,
    })

    lib.showContext('chcasino_dancer_placer')
end

-- ============================================
-- HELPERS
-- ============================================
function DrawTxt(x, y, text)
    SetTextFont(4)
    SetTextScale(0.35, 0.35)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    SetTextEntry('STRING')
    AddTextComponentString(text)
    DrawText(x, y)
end

-- ============================================
-- SINGLE COMMAND: /dancer
-- ============================================
RegisterCommand('dancer', function()
    if not lib or not lib.registerContext then
        TriggerEvent('chat:addMessage', { args = { '^1ERROR', 'ox_lib required' } })
        return
    end
    OpenMenu()
end, false)

-- Cleanup on resource stop
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for i = 1, #ROOMS do
        if roomScenes[i] then SetSynchronizedScenePhase(roomScenes[i], 1.0) end
        if roomPeds[i] and DoesEntityExist(roomPeds[i]) then DeleteEntity(roomPeds[i]) end
    end
    for i = 1, #PRIVATE_TABLES do
        if privateScenes[i] then SetSynchronizedScenePhase(privateScenes[i], 1.0) end
        if privatePeds[i] and DoesEntityExist(privatePeds[i]) then DeleteEntity(privatePeds[i]) end
    end
    if currentScene then SetSynchronizedScenePhase(currentScene, 1.0) end
    if placedPed and DoesEntityExist(placedPed) then DeleteEntity(placedPed) end
end)
