-- ============================================================
-- client/tables.lua — Runtime proximity for saved poker tables
-- Uses lib.points to detect player proximity, then finds
-- chair entities and registers ox_target for interaction.
-- Handles entity handle invalidation on stream-out/in.
-- ============================================================

-------------------------------------------------
-- State
-------------------------------------------------
local savedTableConfigs = {}    -- [tableId] = { coords, chairs, model, label, settings, ... }
local activePoints      = {}    -- [tableId] = lib.point handle
local activeTargets     = {}    -- [tableId] = { entities = {}, optionNames = {}, registered = bool }
local spawnedEntities   = {}    -- [tableId] = { table = entity, chairs = { entity, ... } }
local RECHECK_INTERVAL  = 5000 -- ms between entity handle re-checks

-- Global: coord keys of saved tables (used by main.lua to exclude from auto-detect)
_pokerSavedTableKeys = {}

-------------------------------------------------
-- Helper: build currentChairs from saved data
-------------------------------------------------
local function buildCurrentChairs(tbl)
    local chairs = {}
    for si, sc in ipairs(tbl.chairs or {}) do
        local scc = sc.coords or {}
        chairs[si] = {
            coords  = vector3(
                scc[1] or scc.x or 0.0,
                scc[2] or scc.y or 0.0,
                scc[3] or scc.z or 0.0
            ),
            heading = sc.heading or 0.0,
        }
    end
    return chairs
end

-------------------------------------------------
-- Spawn / Despawn entities for spawned tables
-------------------------------------------------

--- Spawn table + chair props for a spawned table
local function spawnTableEntities(tableId, tbl)
    if spawnedEntities[tableId] then return end -- already spawned

    local tc = tbl.tableCoords
    local tableCoords = vector3(tc[1] or tc.x or 0.0, tc[2] or tc.y or 0.0, tc[3] or tc.z or 0.0)
    local tableHeading = tonumber(tbl.tableHeading) or 0.0
    local tableModelHash = tbl.tableModel

    local spawned = { table = nil, chairs = {} }

    -- Spawn table prop
    if tableModelHash then
        lib.requestModel(tableModelHash)
        local ent = CreateObject(tableModelHash, tableCoords.x, tableCoords.y, tableCoords.z, false, false, false)
        if ent and ent ~= 0 then
            SetEntityHeading(ent, tableHeading)
            FreezeEntityPosition(ent, true)
            SetEntityAsMissionEntity(ent, true, false)
            PlaceObjectOnGroundProperly(ent)
            spawned.table = ent
        end
        SetModelAsNoLongerNeeded(tableModelHash)
    end

    -- Spawn chair props
    for i, chair in ipairs(tbl.chairs or {}) do
        local cc = chair.coords or {}
        local cx = cc[1] or cc.x or 0.0
        local cy = cc[2] or cc.y or 0.0
        local cz = cc[3] or cc.z or 0.0
        local ch = tonumber(chair.heading) or 0.0
        local chairModelHash = chair.model

        if chairModelHash then
            lib.requestModel(chairModelHash)
            local ent = CreateObject(chairModelHash, cx, cy, cz, false, false, false)
            if ent and ent ~= 0 then
                SetEntityHeading(ent, ch)
                FreezeEntityPosition(ent, true)
                SetEntityAsMissionEntity(ent, true, false)
                PlaceObjectOnGroundProperly(ent)
                spawned.chairs[i] = ent
            end
            SetModelAsNoLongerNeeded(chairModelHash)
        end
    end

    spawnedEntities[tableId] = spawned

    if Config.Debug then
        print(('[prompt_poker] Spawned entities for table %d (table + %d chairs)'):format(
            tableId, #spawned.chairs))
    end
end

--- Despawn all entities for a spawned table
local function despawnTableEntities(tableId)
    local spawned = spawnedEntities[tableId]
    if not spawned then return end

    -- Delete chairs first
    for _, ent in pairs(spawned.chairs) do
        if ent and DoesEntityExist(ent) then
            SetEntityAsMissionEntity(ent, true, true)
            DeleteEntity(ent)
        end
    end

    -- Delete table
    if spawned.table and DoesEntityExist(spawned.table) then
        SetEntityAsMissionEntity(spawned.table, true, true)
        DeleteEntity(spawned.table)
    end

    spawnedEntities[tableId] = nil

    if Config.Debug then
        print(('[prompt_poker] Despawned entities for table %d'):format(tableId))
    end
end

-------------------------------------------------
-- Remove ox_target from tracked entities
-------------------------------------------------
local function removeTargets(tableId)
    local data = activeTargets[tableId]
    if not data then return end
    for _, ent in ipairs(data.entities or {}) do
        if DoesEntityExist(ent) then
            Target.removeEntity(ent, data.optionNames or {})
        end
    end
    activeTargets[tableId] = { entities = {}, optionNames = {}, registered = false }
end

-------------------------------------------------
-- Find entities and register ox_target
-------------------------------------------------
local function registerTargetsForTable(tableId, tbl, tableCoords)
    -- Clean up any existing targets first
    removeTargets(tableId)

    local foundEntities = {}
    local optionNames = {}

    -- Find and register ox_target on each chair — "Sit Here" with seat index
    for i, chair in ipairs(tbl.chairs or {}) do
        local cc = chair.coords or {}
        local cx = cc[1] or cc.x or 0.0
        local cy = cc[2] or cc.y or 0.0
        local cz = cc[3] or cc.z or 0.0
        local chairModel = chair.model

        if chairModel then
            local ent = GetClosestObjectOfType(cx, cy, cz, 2.0, chairModel, false, false, false)
            if ent and ent ~= 0 and DoesEntityExist(ent) then
                local optName = 'poker_sit_' .. tableId .. '_' .. i
                Target.addEntity(ent, {
                    {
                        name     = optName,
                        label    = 'Join Poker',
                        icon     = 'fas fa-chair',
                        distance = 2.0,
                        canInteract = function()
                            return not isSeated
                        end,
                        onSelect = function(data)
                            ClearPedTasksImmediately(PlayerPedId())
                            local clickedEnt = data and data.entity or ent
                            currentChairs = buildCurrentChairs(tbl)
                            -- Record the clicked chair's pose so joinQueue
                            -- binds this seat slot to the correct world pos.
                            pendingChair = {
                                coords  = GetEntityCoords(clickedEnt),
                                heading = GetEntityHeading(clickedEnt),
                                entity  = clickedEnt,
                            }
                            if tbl.tableModel then
                                local te = GetClosestObjectOfType(
                                    tableCoords.x, tableCoords.y, tableCoords.z,
                                    2.0, tbl.tableModel, false, false, false
                                )
                                if te and te ~= 0 and DoesEntityExist(te) then
                                    currentTableEntity = te
                                end
                            end
                            TriggerServerEvent('prompt_poker:server:requestTableInfo', tableId)
                        end,
                    },
                })
                foundEntities[#foundEntities + 1] = ent
                optionNames[#optionNames + 1] = optName
            end
        end
    end

    -- Also register on table prop itself
    if tbl.tableModel then
        local tableEnt = GetClosestObjectOfType(
            tableCoords.x, tableCoords.y, tableCoords.z,
            2.0, tbl.tableModel, false, false, false
        )
        if tableEnt and tableEnt ~= 0 and DoesEntityExist(tableEnt) then
            local optName = 'poker_table_' .. tableId
            Target.addEntity(tableEnt, {
                {
                    name     = optName,
                    label    = 'View ' .. (tbl.label or 'Poker Table'),
                    icon     = 'fas fa-eye',
                    distance = 2.5,
                    canInteract = function()
                        return not isSeated
                    end,
                    onSelect = function()
                        currentTableEntity = tableEnt
                        currentChairs = buildCurrentChairs(tbl)
                        -- Table-click has no specific chair; server will fall
                        -- back to the table center if buyIn proceeds with
                        -- no pendingChair.
                        pendingChair = nil
                        TriggerServerEvent('prompt_poker:server:requestTableInfo', tableId)
                    end,
                },
            })
            foundEntities[#foundEntities + 1] = tableEnt
            optionNames[#optionNames + 1] = optName
        end
    end

    activeTargets[tableId] = {
        entities    = foundEntities,
        optionNames = optionNames,
        registered  = #foundEntities > 0,
    }

    return #foundEntities > 0
end

-------------------------------------------------
-- Check if tracked entities are still valid
-- Returns false if any entity handle is stale
-------------------------------------------------
local function entitiesStillValid(tableId)
    local data = activeTargets[tableId]
    if not data or not data.registered then return false end
    for _, ent in ipairs(data.entities) do
        if not DoesEntityExist(ent) then
            return false
        end
    end
    return true
end

-------------------------------------------------
-- Cleanup all proximity points and targets
-------------------------------------------------
local function clearAllProximity()
    for tableId in pairs(activeTargets) do
        removeTargets(tableId)
    end
    activeTargets = {}

    for tableId in pairs(spawnedEntities) do
        despawnTableEntities(tableId)
    end
    spawnedEntities = {}

    for _, point in pairs(activePoints) do
        point:remove()
    end
    activePoints = {}
end

-------------------------------------------------
-- Setup proximity for a single saved table
-------------------------------------------------
local function setupProximity(tableId, tbl)
    if not tbl or not tbl.tableCoords then return end

    local tc = tbl.tableCoords
    local tableCoords = vector3(tc[1] or tc.x or 0.0, tc[2] or tc.y or 0.0, tc[3] or tc.z or 0.0)
    local lastRecheck = 0

    activeTargets[tableId] = { entities = {}, optionNames = {}, registered = false }

    local isSpawned = tbl.spawned or false

    activePoints[tableId] = lib.points.new({
        coords   = tableCoords,
        distance = 50.0,

        onEnter = function()
            if Config.Debug then
                print(('[prompt_poker] Proximity enter — saved table %d (spawned=%s)'):format(tableId, tostring(isSpawned)))
            end
            if isSpawned then
                spawnTableEntities(tableId, tbl)
                -- Small delay for entities to settle before registering targets
                Wait(200)
            end
            registerTargetsForTable(tableId, tbl, tableCoords)
            lastRecheck = GetGameTimer()
        end,

        nearby = function(self)
            local now = GetGameTimer()
            if (now - lastRecheck) < RECHECK_INTERVAL then return end
            lastRecheck = now

            if not entitiesStillValid(tableId) then
                if Config.Debug then
                    print(('[prompt_poker] Re-registering targets — saved table %d (entity handles stale)'):format(tableId))
                end
                if isSpawned and not spawnedEntities[tableId] then
                    spawnTableEntities(tableId, tbl)
                    Wait(200)
                end
                registerTargetsForTable(tableId, tbl, tableCoords)
            end
        end,

        onExit = function()
            if Config.Debug then
                print(('[prompt_poker] Proximity exit — saved table %d'):format(tableId))
            end
            removeTargets(tableId)
            if isSpawned then
                despawnTableEntities(tableId)
            end
        end,
    })
end

-------------------------------------------------
-- Build all proximity points from saved configs
-------------------------------------------------
local function buildAllProximity()
    clearAllProximity()
    for tableId, tbl in pairs(savedTableConfigs) do
        setupProximity(tableId, tbl)
    end
    if Config.Debug and next(savedTableConfigs) then
        local count = 0
        for _ in pairs(savedTableConfigs) do count = count + 1 end
        print(('[prompt_poker] Proximity registered for %d saved table(s)'):format(count))
    end
end

-------------------------------------------------
-- Receive saved table data from server
-------------------------------------------------
RegisterNetEvent('prompt_poker:client:savedTablesData', function(tableList)
    savedTableConfigs = {}
    _pokerSavedTableKeys = {}
    if type(tableList) == 'table' then
        for _, tbl in ipairs(tableList) do
            if tbl.id then
                savedTableConfigs[tbl.id] = tbl
                -- Track coords so main.lua auto-detect skips these tables
                local tc = tbl.tableCoords
                if tc then
                    local key = string.format('%.1f_%.1f_%.1f',
                        tc[1] or tc.x or 0, tc[2] or tc.y or 0, tc[3] or tc.z or 0)
                    _pokerSavedTableKeys[key] = true
                end
            end
        end
    end
    buildAllProximity()
end)

--- Refresh handler (called by creator when tables change)
AddEventHandler('prompt_poker:client:refreshTables', function()
    Wait(200) -- small delay for server state to propagate
    TriggerServerEvent('prompt_poker:server:getSavedTables')
end)

-------------------------------------------------
-- Initialize on resource start
-------------------------------------------------
CreateThread(function()
    Wait(1500) -- wait for server to load saved tables
    TriggerServerEvent('prompt_poker:server:getSavedTables')
end)

-------------------------------------------------
-- Cleanup
-------------------------------------------------
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    clearAllProximity()
end)
