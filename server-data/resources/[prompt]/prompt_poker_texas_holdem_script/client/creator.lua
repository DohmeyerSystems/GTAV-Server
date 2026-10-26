-- ============================================================
-- client/creator.lua — Poker Table Creator (admin tool)
-- /pokercreator opens NUI side panel for placing tables+chairs
-- Two modes:
--   existing: aim at world props and press E to mark positions
--   spawn: ghost preview prop follows ground, E to confirm placement
-- ============================================================

-------------------------------------------------
-- State
-------------------------------------------------
local creatorActive  = false
local creatorMode    = 'existing'  -- 'existing' | 'spawn'
local markMode       = nil   -- nil | 'table' | 'chair'
local markedTable    = nil   -- { coords={x,y,z}, heading, model }
local markedChairs   = {}    -- array of { coords={x,y,z}, heading, model }
local editingTableId = nil   -- nil = new, number = editing existing
local ghostEntity    = nil   -- translucent preview prop in spawn mode
local placedProps    = {}    -- array of entity handles for placed props (spawn mode visuals)
local selectedTableModel = nil -- override from style selection
local selectedChairModel = nil -- override from style selection

-------------------------------------------------
-- Raycast: get the object the player is aiming at
-- Uses cached handle from previous frame to avoid
-- reading a pending (not-yet-resolved) shape test
-------------------------------------------------
local cachedRayHandle = nil
local lastAimedEntity = nil
local lastAimedCoords = nil

local function updateRaycast(maxDist)
    maxDist = maxDist or 10.0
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

    -- Read previous frame's result
    lastAimedEntity = nil
    lastAimedCoords = nil
    if cachedRayHandle then
        local _, hit, hitCoords, _, hitEntity = GetShapeTestResult(cachedRayHandle)
        if hit == 1 and hitEntity and hitEntity ~= 0 and DoesEntityExist(hitEntity) then
            lastAimedEntity = hitEntity
            lastAimedCoords = hitCoords
        end
    end

    -- Cast new ray for next frame
    local endCoords = camCoords + dir * maxDist
    cachedRayHandle = StartShapeTestRay(
        camCoords.x, camCoords.y, camCoords.z,
        endCoords.x, endCoords.y, endCoords.z,
        16, -- flag: objects only
        ped, 0
    )
end

-------------------------------------------------
-- Draw helpers
-------------------------------------------------

--- Draw small text centered on screen at given Y position
local function drawInstructionText(text, y)
    SetTextFont(4)
    SetTextScale(0.0, 0.32)
    SetTextColour(255, 255, 255, 220)
    SetTextCentre(true)
    SetTextDropshadow(1, 0, 0, 0, 200)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.5, y or 0.92)
end

--- Draw a floating number label at a world position
local function drawWorldLabel(text, x, y, z)
    local onScreen, sX, sY = GetScreenCoordFromWorldCoord(x, y, z)
    if not onScreen then return end
    SetTextFont(4)
    SetTextScale(0.0, 0.28)
    SetTextColour(255, 255, 255, 240)
    SetTextCentre(true)
    SetTextDropshadow(1, 0, 0, 0, 255)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(sX, sY)
end

-------------------------------------------------
-- Ghost prop helpers (spawn mode)
-------------------------------------------------

--- Ground raycast: returns hit coords or nil
local function getGroundAimCoords(maxDist)
    maxDist = maxDist or 20.0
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
    local endCoords = camCoords + dir * maxDist
    local handle = StartShapeTestRay(
        camCoords.x, camCoords.y, camCoords.z,
        endCoords.x, endCoords.y, endCoords.z,
        1 + 16, -- 1=world, 16=objects
        ped, 0
    )
    local _, hit, hitCoords = GetShapeTestResult(handle)
    if hit == 1 then
        return hitCoords
    end
    return nil
end

--- Delete ghost entity if it exists
local function deleteGhost()
    if ghostEntity and DoesEntityExist(ghostEntity) then
        DeleteEntity(ghostEntity)
    end
    ghostEntity = nil
end

--- Model ground-offset cache: distance from model origin down to its base.
--- Raycast returns the floor surface; entity origins are rarely at the base,
--- so we lift by this amount so the model sits ON the ground, not inside it.
local modelGroundOffsetCache = {}
local function getModelGroundOffset(modelHash)
    if modelGroundOffsetCache[modelHash] ~= nil then
        return modelGroundOffsetCache[modelHash]
    end
    if not HasModelLoaded(modelHash) then
        lib.requestModel(modelHash)
    end
    local minV, maxV = GetModelDimensions(modelHash)
    -- minV.z is typically negative (model extends below origin); offset is -minV.z
    local offset = minV and -minV.z or 0.0
    if offset < 0 then offset = 0.0 end
    modelGroundOffsetCache[modelHash] = offset
    if Config.Debug then
        print(('[PLACE_OFFSET] model=%s minZ=%.3f offset=%.3f'):format(tostring(modelHash), minV and minV.z or 0, offset))
    end
    return offset
end

--- Spawn a permanent placed prop (stays visible until creator closes)
--- Model must already be loaded (ghost was using it).
--- Coords are trusted as-is — ghost was already lifted by ground-offset.
--- Uses CreateObjectNoOffset so the entity origin lands at exactly (cx,cy,cz),
--- matching the ghost's SetEntityCoords behavior (no bounding-box offset).
local function createPlacedProp(modelHash, coords, heading)
    local cx = coords.x or coords[1]
    local cy = coords.y or coords[2]
    local cz = coords.z or coords[3]
    local ent = CreateObjectNoOffset(modelHash, cx, cy, cz, false, false, false)
    SetEntityCollision(ent, false, false)
    SetEntityHeading(ent, heading or 0.0)
    FreezeEntityPosition(ent, true)
    placedProps[#placedProps + 1] = ent
    return ent
end

--- Delete all placed props (called on close/cancel)
local function deleteAllPlacedProps()
    for _, ent in ipairs(placedProps) do
        if DoesEntityExist(ent) then
            DeleteEntity(ent)
        end
    end
    placedProps = {}
end

--- Delete the last placed prop (for undo/remove chair)
local function deleteLastPlacedProp()
    local ent = placedProps[#placedProps]
    if ent and DoesEntityExist(ent) then
        DeleteEntity(ent)
    end
    placedProps[#placedProps] = nil
end

--- Create a ghost (translucent) preview prop
--- If a ghost already exists with the same model, reposition it instead of recreating.
--- Coords come from a ground raycast (floor surface); we lift by the model's
--- ground-offset so the base of the prop rests on the floor.
local function createGhost(modelHash, coords)
    local cx = coords.x or coords[1]
    local cy = coords.y or coords[2]
    local cz = coords.z or coords[3]
    if ghostEntity and DoesEntityExist(ghostEntity) and GetEntityModel(ghostEntity) == modelHash then
        -- Same model — just reposition instantly (apply ground offset)
        local zOff = getModelGroundOffset(modelHash)
        SetEntityCoords(ghostEntity, cx, cy, cz + zOff, false, false, false, false)
    else
        -- Different model or no ghost — full create
        deleteGhost()
        lib.requestModel(modelHash)
        local zOff = getModelGroundOffset(modelHash)
        ghostEntity = CreateObjectNoOffset(modelHash, cx, cy, cz + zOff, false, false, false)
        SetEntityAlpha(ghostEntity, 178, false)  -- 70% opaque
        SetEntityCollision(ghostEntity, false, false)
        FreezeEntityPosition(ghostEntity, true)
        SetModelAsNoLongerNeeded(modelHash)
    end
end

-------------------------------------------------
-- Creator open / close
-------------------------------------------------
local function openCreator()
    if creatorActive then return end
    if isSeated then
        lib.notify({ type = 'error', description = 'Cannot open creator while seated at a table.' })
        return
    end

    -- Check permission server-side before opening
    TriggerServerEvent('prompt_poker:server:creator:checkAccess')
end

--- Server confirms access — now open the NUI
RegisterNetEvent('prompt_poker:client:creator:accessGranted', function()
    if creatorActive then return end
    creatorActive = true

    -- Request saved tables from server
    TriggerServerEvent('prompt_poker:server:creator:getAll')

    -- Send table styles to NUI for the style carousel
    local styles = {}
    if Config.TableStyles then
        for i, s in ipairs(Config.TableStyles) do
            styles[i] = {
                id    = s.id,
                name  = s.name,
                desc  = s.desc or '',
                image = s.image or '',
            }
        end
    end
    SendNUIMessage({ action = 'creator:tableStyles', styles = styles })

    -- Show NUI creator panel
    SendNUIMessage({ action = 'creator:show' })
    SetNuiFocus(true, true)
end)

local function closeCreator()
    if not creatorActive then return end
    creatorActive  = false
    creatorMode    = 'existing'
    markMode       = nil
    markedTable    = nil
    markedChairs   = {}
    editingTableId = nil
    selectedTableModel = nil
    selectedChairModel = nil
    deleteGhost()
    deleteAllPlacedProps()

    SendNUIMessage({ action = 'creator:hide' })
    SetNuiFocus(false, false)
end

-------------------------------------------------
-- Mark mode — two behaviors depending on creatorMode:
--   existing: aim at world props, press E to mark positions
--   spawn: ghost preview prop follows ground aim, E to confirm
-------------------------------------------------

--- "Existing" mark mode — original behavior
local function enterMarkModeExisting(mode)
    markMode = mode
    SetNuiFocus(false, false)

    CreateThread(function()
        while markMode do
            Wait(0)

            -- Crosshair
            DrawRect(0.5, 0.5, 0.002, 0.012, 212, 175, 55, 220)
            DrawRect(0.5, 0.5, 0.012, 0.002, 212, 175, 55, 220)

            -- Instructions
            if markMode == 'table' then
                drawInstructionText('~y~AIM~s~ at table prop + ~y~E~s~ to mark   |   ~r~BACKSPACE~s~ cancel', 0.92)
            elseif markMode == 'chair' then
                drawInstructionText('~y~AIM~s~ at chair + ~y~E~s~ to mark   |   ~g~ENTER~s~ finish   |   ~r~BACKSPACE~s~ cancel', 0.92)
                drawInstructionText('Chairs marked: ~y~' .. #markedChairs .. '~s~  (min 2)', 0.89)
            end

            -- Update raycast (reads previous frame, casts new)
            updateRaycast(10.0)
            local entity = lastAimedEntity
            if entity and IsEntityAnObject(entity) then
                local eCoords = GetEntityCoords(entity)
                DrawMarker(2, eCoords.x, eCoords.y, eCoords.z + 1.5,
                    0.0, 0.0, 0.0, 0.0, 180.0, 0.0,
                    0.2, 0.2, 0.2,
                    212, 175, 55, 180,
                    true, true, 2, false, nil, nil, false)
            end

            -- Draw marked table
            if markedTable then
                local tc = markedTable.coords
                DrawMarker(1, tc[1], tc[2], tc[3] + 1.2,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    0.4, 0.4, 0.15,
                    212, 175, 55, 100,
                    false, true, 2, false, nil, nil, false)
                drawWorldLabel('TABLE', tc[1], tc[2], tc[3] + 1.5)
            end

            -- Draw marked chairs
            for i, chair in ipairs(markedChairs) do
                local cc = chair.coords
                DrawMarker(1, cc[1], cc[2], cc[3] + 1.0,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    0.2, 0.2, 0.1,
                    74, 158, 255, 140,
                    false, true, 2, false, nil, nil, false)
                drawWorldLabel(tostring(i), cc[1], cc[2], cc[3] + 1.3)
            end

            -- E = mark
            if IsControlJustPressed(0, 38) then
                if entity and IsEntityAnObject(entity) then
                    local coords  = GetEntityCoords(entity)
                    local heading = GetEntityHeading(entity)
                    local model   = GetEntityModel(entity)

                    if markMode == 'table' then
                        markedTable = {
                            coords  = { coords.x, coords.y, coords.z },
                            heading = heading,
                            model   = model,
                        }
                        markMode = nil
                        SetNuiFocus(true, true)
                        SendNUIMessage({
                            action  = 'creator:tableMarked',
                            coords  = { x = coords.x, y = coords.y, z = coords.z },
                            heading = heading,
                            model   = model,
                        })
                        PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)

                    elseif markMode == 'chair' then
                        if #markedChairs >= 8 then
                            lib.notify({ type = 'error', description = 'Maximum 8 chairs allowed.' })
                            PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                        else
                            local isDupe = false
                            for _, c in ipairs(markedChairs) do
                                if #(vector3(c.coords[1], c.coords[2], c.coords[3]) - coords) < 0.5 then
                                    isDupe = true
                                    break
                                end
                            end
                            if isDupe then
                                lib.notify({ type = 'error', description = 'This chair is already marked.' })
                                PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                            else
                                markedChairs[#markedChairs + 1] = {
                                    coords  = { coords.x, coords.y, coords.z },
                                    heading = heading,
                                    model   = model,
                                }
                                SendNUIMessage({
                                    action = 'creator:chairMarked',
                                    index  = #markedChairs,
                                    coords = { x = coords.x, y = coords.y, z = coords.z },
                                    heading = heading,
                                    model  = model,
                                    total  = #markedChairs,
                                })
                                PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                            end
                        end
                    end
                else
                    lib.notify({ type = 'error', description = 'Aim at a prop to mark it.' })
                    PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                end
            end

            -- Backspace = cancel
            if IsControlJustPressed(0, 177) then
                markMode = nil
                SetNuiFocus(true, true)
                SendNUIMessage({ action = 'creator:markCancelled' })
                PlaySoundFrontend(-1, 'BACK', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
            end

            -- Enter = finish chair marking
            if markMode == 'chair' and IsControlJustPressed(0, 191) then
                if #markedChairs >= 2 then
                    markMode = nil
                    SetNuiFocus(true, true)
                    SendNUIMessage({ action = 'creator:chairsDone', total = #markedChairs })
                    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                else
                    lib.notify({ type = 'error', description = 'Mark at least 2 chairs first.' })
                    PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                end
            end
        end
    end)
end

--- "Spawn" mark mode — ghost prop follows ground, E to confirm
local function enterMarkModeSpawn(mode)
    markMode = mode
    SetNuiFocus(false, false)

    -- Model hashes: use style selection if available, else defaults
    local tableModel = selectedTableModel or Config.Models.tables[1]
    local chairModel = selectedChairModel or Config.Models.chairs[1]

    -- Create ghost preview for table placement
    if mode == 'table' then
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        createGhost(tableModel, pos)
    elseif mode == 'chair' then
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        createGhost(chairModel, pos)
    end

    CreateThread(function()
        while markMode do
            Wait(0)

            -- Crosshair
            DrawRect(0.5, 0.5, 0.002, 0.012, 40, 167, 69, 220)
            DrawRect(0.5, 0.5, 0.012, 0.002, 40, 167, 69, 220)

            -- Instructions
            if markMode == 'table' then
                drawInstructionText('~g~AIM~s~ at ground + ~g~E~s~ to place table   |   ~y~SCROLL~s~ rotate   |   ~r~BACKSPACE~s~ cancel', 0.92)
            elseif markMode == 'chair' then
                drawInstructionText('~g~AIM~s~ at ground + ~g~E~s~ to place chair   |   ~y~SCROLL~s~ rotate   |   ~g~ENTER~s~ finish   |   ~r~BACKSPACE~s~ cancel', 0.92)
                drawInstructionText('Chairs placed: ~g~' .. #markedChairs .. '~s~  (min 2)', 0.89)
            end

            -- Update ghost position to aim point (always follows aim — no lock)
            local aimCoords = getGroundAimCoords(20.0)
            if aimCoords and ghostEntity and DoesEntityExist(ghostEntity) then
                local ghostModel = GetEntityModel(ghostEntity)
                local zOff = getModelGroundOffset(ghostModel)
                SetEntityCoords(ghostEntity, aimCoords.x, aimCoords.y, aimCoords.z + zOff, false, false, false, false)

                -- Scroll to rotate ghost
                if IsControlPressed(0, 241) then -- scroll up
                    local h = GetEntityHeading(ghostEntity)
                    SetEntityHeading(ghostEntity, h + 3.0)
                elseif IsControlPressed(0, 242) then -- scroll down
                    local h = GetEntityHeading(ghostEntity)
                    SetEntityHeading(ghostEntity, h - 3.0)
                end
            end

            -- Draw marked table
            if markedTable then
                local tc = markedTable.coords
                DrawMarker(1, tc[1], tc[2], tc[3] + 1.2,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    0.4, 0.4, 0.15,
                    40, 167, 69, 100,
                    false, true, 2, false, nil, nil, false)
                drawWorldLabel('TABLE', tc[1], tc[2], tc[3] + 1.5)
            end

            -- Draw marked chairs
            for i, chair in ipairs(markedChairs) do
                local cc = chair.coords
                DrawMarker(1, cc[1], cc[2], cc[3] + 1.0,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    0.2, 0.2, 0.1,
                    74, 158, 255, 140,
                    false, true, 2, false, nil, nil, false)
                drawWorldLabel(tostring(i), cc[1], cc[2], cc[3] + 1.3)
            end

            -- E = place
            if IsControlJustPressed(0, 38) then
                if aimCoords and ghostEntity and DoesEntityExist(ghostEntity) then
                    local coords  = GetEntityCoords(ghostEntity)
                    local heading = GetEntityHeading(ghostEntity)

                    if markMode == 'table' then
                        local model = GetEntityModel(ghostEntity)
                        markedTable = {
                            coords  = { coords.x, coords.y, coords.z },
                            heading = heading,
                            model   = model,
                        }
                        deleteGhost()
                        -- Spawn a permanent visible prop so the table stays in the world
                        createPlacedProp(model, coords, heading)
                        markMode = nil
                        SetNuiFocus(true, true)
                        SendNUIMessage({
                            action  = 'creator:tableMarked',
                            coords  = { x = coords.x, y = coords.y, z = coords.z },
                            heading = heading,
                            model   = model,
                        })
                        PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)

                    elseif markMode == 'chair' then
                        if #markedChairs >= 8 then
                            lib.notify({ type = 'error', description = 'Maximum 8 chairs allowed.' })
                            PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                        else
                            local tPlace = GetGameTimer()
                            local model = GetEntityModel(ghostEntity)

                            -- Trust the ghost's heading — user has scrolled it to exactly what they want
                            local chairHeading = heading

                            -- Debug: log heading + auto-face calculation for comparison
                            if Config.Debug and markedTable then
                                local tc = markedTable.coords
                                local autoH = (90.0 - math.deg(math.atan(tc[2] - coords.y, tc[1] - coords.x))) % 360.0
                                print(('[CHAIR_DEBUG] ghostH=%.2f autoH=%.2f tc=(%.2f,%.2f) cc=(%.2f,%.2f) final=%.2f'):format(
                                    heading, autoH, tc[1], tc[2], coords.x, coords.y, chairHeading))
                            end

                            markedChairs[#markedChairs + 1] = {
                                coords  = { coords.x, coords.y, coords.z },
                                heading = chairHeading,
                                model   = model,
                            }

                            local t1 = GetGameTimer()
                            -- Spawn a permanent visible prop so the chair stays in the world
                            createPlacedProp(model, coords, chairHeading)
                            if Config.Debug then print(('[TIMING] createPlacedProp: %dms'):format(GetGameTimer() - t1)) end

                            SendNUIMessage({
                                action  = 'creator:chairMarked',
                                index   = #markedChairs,
                                coords  = { x = coords.x, y = coords.y, z = coords.z },
                                heading = chairHeading,
                                model   = model,
                                total   = #markedChairs,
                            })
                            PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)

                            -- Recreate ghost for next chair — follows aim immediately
                            if #markedChairs < 8 then
                                local t2 = GetGameTimer()
                                createGhost(chairModel, aimCoords or coords)
                                if Config.Debug then print(('[TIMING] createGhost: %dms'):format(GetGameTimer() - t2)) end
                            else
                                deleteGhost()
                            end

                            if Config.Debug then print(('[TIMING] total E-press: %dms'):format(GetGameTimer() - tPlace)) end
                        end
                    end
                else
                    lib.notify({ type = 'error', description = 'Aim at the ground to place.' })
                    PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                end
            end

            -- Backspace = cancel
            if IsControlJustPressed(0, 177) then
                deleteGhost()
                markMode = nil
                SetNuiFocus(true, true)
                SendNUIMessage({ action = 'creator:markCancelled' })
                PlaySoundFrontend(-1, 'BACK', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
            end

            -- Enter = finish chair placing
            if markMode == 'chair' and IsControlJustPressed(0, 191) then
                if #markedChairs >= 2 then
                    deleteGhost()
                    markMode = nil
                    SetNuiFocus(true, true)
                    SendNUIMessage({ action = 'creator:chairsDone', total = #markedChairs })
                    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                else
                    lib.notify({ type = 'error', description = 'Place at least 2 chairs first.' })
                    PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                end
            end
        end
    end)
end

--- Route to correct mark mode based on creatorMode
local function enterMarkMode(mode)
    if creatorMode == 'spawn' then
        enterMarkModeSpawn(mode)
    else
        enterMarkModeExisting(mode)
    end
end

-------------------------------------------------
-- /pokercreator command
-------------------------------------------------
RegisterCommand('pokercreator', function()
    openCreator()
end, false)

-------------------------------------------------
-- NUI Callbacks
-------------------------------------------------

RegisterNUICallback('creator:close', function(_, cb)
    closeCreator()
    cb({ ok = true })
end)

RegisterNUICallback('creator:startMarkTable', function(data, cb)
    if data.mode then creatorMode = data.mode end
    markedTable = nil
    enterMarkMode('table')
    cb({ ok = true })
end)

RegisterNUICallback('creator:startMarkChairs', function(data, cb)
    if data.mode then creatorMode = data.mode end
    markedChairs = {}
    enterMarkMode('chair')
    cb({ ok = true })
end)

RegisterNUICallback('creator:removeChair', function(data, cb)
    local idx = tonumber(data.index)
    if idx and idx >= 1 and idx <= #markedChairs then
        table.remove(markedChairs, idx)
        -- Remove the corresponding placed prop (idx+1 because first prop is the table)
        -- Props: [1]=table, [2]=chair1, [3]=chair2, etc.
        local propIdx = idx + (markedTable and 1 or 0)
        if placedProps[propIdx] and DoesEntityExist(placedProps[propIdx]) then
            DeleteEntity(placedProps[propIdx])
        end
        table.remove(placedProps, propIdx)
        -- Update NUI with new indices
        local chairList = {}
        for i, c in ipairs(markedChairs) do
            chairList[i] = {
                index   = i,
                coords  = { x = c.coords[1], y = c.coords[2], z = c.coords[3] },
                heading = c.heading,
                model   = c.model,
            }
        end
        SendNUIMessage({ action = 'creator:chairListUpdate', chairs = chairList, total = #markedChairs })
        cb({ ok = true })
    else
        cb({ ok = false })
    end
end)

RegisterNUICallback('creator:save', function(data, cb)
    if not markedTable then
        cb({ ok = false, reason = 'No table position marked.' })
        return
    end
    if #markedChairs < 2 then
        cb({ ok = false, reason = 'Mark at least 2 chairs.' })
        return
    end

    local tableData = {
        id           = editingTableId or 0,
        label        = data.label or 'Poker Table',
        tableCoords  = markedTable.coords,
        tableHeading = markedTable.heading,
        tableModel   = markedTable.model,
        chairs       = markedChairs,
        spawned      = data.spawned == true or creatorMode == 'spawn',
        settings     = {
            smallBlind   = tonumber(data.smallBlind) or Config.Defaults.smallBlind,
            bigBlind     = tonumber(data.bigBlind)   or Config.Defaults.bigBlind,
            buyInMin     = tonumber(data.buyInMin)    or Config.Defaults.buyInMin,
            buyInMax     = tonumber(data.buyInMax)    or Config.Defaults.buyInMax,
            buyInStep    = tonumber(data.buyInStep)   or Config.Defaults.buyInStep,
            betStep      = tonumber(data.betStep)     or Config.Defaults.betStep,
            allowRebuy   = data.allowRebuy ~= false,
            currencyMode = data.currencyMode or 'auto',
        },
    }

    TriggerServerEvent('prompt_poker:server:creator:save', tableData)
    cb({ ok = true })
end)

RegisterNUICallback('creator:delete', function(data, cb)
    local id = tonumber(data.id)
    if not id then
        cb({ ok = false })
        return
    end
    TriggerServerEvent('prompt_poker:server:creator:delete', id)
    cb({ ok = true })
end)

RegisterNUICallback('creator:editTable', function(data, cb)
    local id = tonumber(data.id)
    if not id then
        cb({ ok = false })
        return
    end

    editingTableId = id

    -- Populate marks from existing data passed by NUI
    if data.tableCoords then
        markedTable = {
            coords  = { data.tableCoords[1] or data.tableCoords.x or 0, data.tableCoords[2] or data.tableCoords.y or 0, data.tableCoords[3] or data.tableCoords.z or 0 },
            heading = data.tableHeading or 0.0,
            model   = data.tableModel or 0,
        }
    end

    if data.chairs and type(data.chairs) == 'table' then
        markedChairs = {}
        for _, c in ipairs(data.chairs) do
            local cc = c.coords or {}
            markedChairs[#markedChairs + 1] = {
                coords  = { cc[1] or cc.x or 0, cc[2] or cc.y or 0, cc[3] or cc.z or 0 },
                heading = c.heading or 0.0,
                model   = c.model or 0,
            }
        end
    end

    cb({ ok = true })
end)

RegisterNUICallback('creator:newTable', function(data, cb)
    editingTableId = nil
    markedTable    = nil
    markedChairs   = {}
    deleteAllPlacedProps()
    if data.mode then creatorMode = data.mode end

    -- Apply selected table style models (for spawn mode)
    if data.styleId and Config.TableStyles then
        for _, s in ipairs(Config.TableStyles) do
            if s.id == data.styleId then
                selectedTableModel = s.table
                selectedChairModel = s.chair
                break
            end
        end
    end

    cb({ ok = true })
end)

-------------------------------------------------
-- Net events from server
-------------------------------------------------

--- Receive table list for creator panel
RegisterNetEvent('prompt_poker:client:creator:tableList', function(tableList)
    SendNUIMessage({
        action = 'creator:tableList',
        tables = tableList or {},
    })
end)

--- Table saved — refresh creator panel
--- Runtime refresh happens via savedTablesData broadcast (no extra round-trip)
RegisterNetEvent('prompt_poker:client:creator:saved', function(tableData)
    if creatorActive then
        editingTableId = nil
        markedTable    = nil
        markedChairs   = {}
        deleteAllPlacedProps()
        TriggerServerEvent('prompt_poker:server:creator:getAll')
        SendNUIMessage({ action = 'creator:saveSuccess' })
    end
end)

--- Table deleted — refresh creator panel
RegisterNetEvent('prompt_poker:client:creator:deleted', function(tableId)
    if creatorActive then
        TriggerServerEvent('prompt_poker:server:creator:getAll')
    end
end)

-------------------------------------------------
-- Cleanup
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    closeCreator()
end)
