-- ============================================================
-- server/creator.lua — Poker Table Creator persistence
-- Loads/saves table configurations to saved_tables.json
-- Admin-only: requires ace permission 'prompt_poker.creator'
-- ============================================================

local SAVE_FILE = 'saved_tables.json'
local savedTables = {}  -- array of saved table configs
local nextSavedId = 1   -- IDs 1-999 for saved tables (1000+ = dynamic)

-------------------------------------------------
-- Persistence: Load / Save
-------------------------------------------------

--- Load saved tables from JSON and register in Config.Tables
--- Called at file parse time (before initTables in main.lua)
local function loadSavedTables()
    local raw = LoadResourceFile(GetCurrentResourceName(), SAVE_FILE)
    if not raw or raw == '' then
        savedTables = {}
        return
    end

    local ok, data = pcall(json.decode, raw)
    if not ok or not data then
        print('[prompt_poker] ^1ERROR: Failed to parse saved_tables.json — starting fresh^0')
        savedTables = {}
        return
    end

    savedTables = data.tables or {}

    -- Register each saved table in Config.Tables
    local maxId = 0
    for _, tbl in ipairs(savedTables) do
        local id = tbl.id
        if id > maxId then maxId = id end

        -- Build seats config from saved chair data
        local seats = {}
        local chairModels = {}
        for i, chair in ipairs(tbl.chairs or {}) do
            local c = chair.coords or {}
            seats[i] = {
                coords  = vector3(c[1] or 0.0, c[2] or 0.0, c[3] or 0.0),
                heading = tonumber(chair.heading) or 0.0,
            }
            chairModels[i] = chair.model
        end

        local tc = tbl.tableCoords or {}
        Config.Tables[id] = {
            label   = tbl.label or ('Table ' .. id),
            coords  = vector3(tc[1] or 0.0, tc[2] or 0.0, tc[3] or 0.0),
            heading = tonumber(tbl.tableHeading) or 0.0,
            seats   = seats,
            -- Per-table overrides (nil = use Config.Defaults)
            smallBlind = tbl.settings and tbl.settings.smallBlind or nil,
            bigBlind   = tbl.settings and tbl.settings.bigBlind or nil,
            buyInMin   = tbl.settings and tbl.settings.buyInMin or nil,
            buyInMax   = tbl.settings and tbl.settings.buyInMax or nil,
            allowRebuy = tbl.settings and tbl.settings.allowRebuy,
            -- Creator metadata (prefixed with _ to avoid conflicts)
            _savedTable  = true,
            _spawned     = tbl.spawned or false,
            _tableModel  = tbl.tableModel,
            _chairModels = chairModels,
        }
    end

    nextSavedId = maxId + 1
    if #savedTables > 0 then
        print(('[prompt_poker] ^2Loaded %d saved poker table(s)^0'):format(#savedTables))
    end
end

--- Save all tables to JSON file
local function saveTablesToFile()
    local ok, encoded = pcall(json.encode, { tables = savedTables })
    if not ok then
        print('[prompt_poker] ^1ERROR: Failed to encode saved_tables.json^0')
        return
    end
    SaveResourceFile(GetCurrentResourceName(), SAVE_FILE, encoded, -1)
end

-------------------------------------------------
-- Admin permission check
-------------------------------------------------

--- @param src number player server ID
--- @return boolean
local function isAdmin(src)
    local cfg = Config.CreatorAccess

    -- Permissions disabled — everyone has access
    if not cfg or not cfg.enabled then
        return true
    end

    local mode = cfg.mode or 'ace'

    -- ACE permission
    if mode == 'ace' then
        return IsPlayerAceAllowed(src, cfg.acePermission or 'prompt_poker.creator')

    -- Framework job check
    elseif mode == 'job' then
        local jobs = cfg.jobs or {}
        if Framework.GetName() == 'qbcore' or Framework.GetName() == 'qbox' then
            local QBCore = exports['qb-core']:GetCoreObject()
            local p = QBCore.Functions.GetPlayer(tonumber(src))
            if p then
                local jobName = p.PlayerData.job and p.PlayerData.job.name
                local jobGrade = p.PlayerData.job and p.PlayerData.job.grade and p.PlayerData.job.grade.level or 0
                if jobName and jobs[jobName] ~= nil then
                    local minGrade = jobs[jobName]
                    if minGrade == true or jobGrade >= minGrade then return true end
                end
            end
        elseif Framework.GetName() == 'esx' then
            local ESX = exports['es_extended']:getSharedObject()
            local xPlayer = ESX.GetPlayerFromId(tonumber(src))
            if xPlayer then
                local jobName = xPlayer.getJob() and xPlayer.getJob().name
                local jobGrade = xPlayer.getJob() and xPlayer.getJob().grade or 0
                if jobName and jobs[jobName] ~= nil then
                    local minGrade = jobs[jobName]
                    if minGrade == true or jobGrade >= minGrade then return true end
                end
            end
        end
        return false

    -- Identifier whitelist
    elseif mode == 'identifier' then
        local allowed = cfg.identifiers or {}
        local id = Framework.GetPlayerIdentifier(src)
        if id then
            for _, allowedId in ipairs(allowed) do
                if id == allowedId then return true end
            end
        end
        -- Also check FiveM identifiers directly
        for i = 0, GetNumPlayerIdentifiers(src) - 1 do
            local pid = GetPlayerIdentifier(src, i)
            if pid then
                for _, allowedId in ipairs(allowed) do
                    if pid == allowedId then return true end
                end
            end
        end
        return false
    end

    return false
end

-------------------------------------------------
-- Helper: create/update a table session from saved data
-------------------------------------------------
local function ensureTableSession(id, chairCount)
    if tables and tables[id] then return end -- already exists
    if not tables then return end -- main.lua not loaded yet

    local seatCount = chairCount or 6
    local seats = {}
    for i = 1, seatCount do
        seats[i] = {
            playerId   = nil,
            playerName = nil,
            state      = 'EMPTY',
            chips      = 0,
            bet        = 0,
            hand       = {},
            totalBet   = 0,
        }
    end

    tables[id] = {
        id              = id,
        phase           = 'IDLE',
        seats           = seats,
        deck            = nil,
        communityCards  = {},
        pot             = 0,
        sidePots        = {},
        dealerSeat      = 0,
        activeSeat      = nil,
        actionStartTime = nil,
        currentBet      = 0,
        lastRaiseSize   = 0,
    }
end

-------------------------------------------------
-- Load on file parse (runs before main.lua's initTables)
-------------------------------------------------
loadSavedTables()

-------------------------------------------------
-- Events
-------------------------------------------------

--- Admin access check — gate the NUI from opening at all
RegisterNetEvent('prompt_poker:server:creator:checkAccess', function()
    local src = source
    if not isAdmin(src) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'No permission.' })
        return
    end
    TriggerClientEvent('prompt_poker:client:creator:accessGranted', src)
end)

--- Admin requests all saved tables (for creator NUI list)
RegisterNetEvent('prompt_poker:server:creator:getAll', function()
    local src = source
    if not isAdmin(src) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'No permission.' })
        return
    end
    TriggerClientEvent('prompt_poker:client:creator:tableList', src, savedTables)
end)

--- Any client requests saved table data (for runtime proximity)
RegisterNetEvent('prompt_poker:server:getSavedTables', function()
    local src = source
    TriggerClientEvent('prompt_poker:client:savedTablesData', src, savedTables)
end)

--- Admin saves a new or edited table
RegisterNetEvent('prompt_poker:server:creator:save', function(tableData)
    local src = source
    if not isAdmin(src) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'No permission.' })
        return
    end

    -- Validate input
    if type(tableData) ~= 'table' then return end
    if not tableData.tableCoords or type(tableData.tableCoords) ~= 'table' then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'No table position marked.' })
        return
    end
    if not tableData.chairs or type(tableData.chairs) ~= 'table' or #tableData.chairs < 2 then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Need at least 2 chairs.' })
        return
    end

    -- Determine ID (edit existing or create new)
    local isEdit = tableData.id and tableData.id > 0
    local id

    if isEdit then
        id = tableData.id
        -- Update in savedTables array
        local found = false
        for i, t in ipairs(savedTables) do
            if t.id == id then
                tableData.id = id
                savedTables[i] = tableData
                found = true
                break
            end
        end
        if not found then
            -- ID doesn't exist — treat as new
            isEdit = false
        end
    end

    if not isEdit then
        id = nextSavedId
        nextSavedId = nextSavedId + 1
        tableData.id = id
        savedTables[#savedTables + 1] = tableData
    end

    -- Update Config.Tables for the server
    local seats = {}
    local chairModels = {}
    for i, chair in ipairs(tableData.chairs) do
        local c = chair.coords or {}
        seats[i] = {
            coords  = vector3(c[1] or 0.0, c[2] or 0.0, c[3] or 0.0),
            heading = tonumber(chair.heading) or 0.0,
        }
        chairModels[i] = chair.model
    end

    local tc = tableData.tableCoords
    Config.Tables[id] = {
        label    = tableData.label or ('Table ' .. id),
        coords   = vector3(tc[1] or 0.0, tc[2] or 0.0, tc[3] or 0.0),
        heading  = tonumber(tableData.tableHeading) or 0.0,
        seats    = seats,
        smallBlind = tableData.settings and tableData.settings.smallBlind or nil,
        bigBlind   = tableData.settings and tableData.settings.bigBlind or nil,
        buyInMin   = tableData.settings and tableData.settings.buyInMin or nil,
        buyInMax   = tableData.settings and tableData.settings.buyInMax or nil,
        allowRebuy   = tableData.settings and tableData.settings.allowRebuy,
        currencyMode = tableData.settings and tableData.settings.currencyMode or 'auto',
        buyInStep    = tableData.settings and tableData.settings.buyInStep or nil,
        betStep      = tableData.settings and tableData.settings.betStep or nil,
        _savedTable  = true,
        _spawned     = tableData.spawned or false,
        _tableModel  = tableData.tableModel,
        _chairModels = chairModels,
    }

    -- Create game session if not exists
    ensureTableSession(id, #tableData.chairs)

    -- Persist
    saveTablesToFile()

    -- Notify all clients with full updated list (avoids N round-trip re-fetches)
    TriggerClientEvent('prompt_poker:client:savedTablesData', -1, savedTables)
    -- Notify creator panel (admin only)
    TriggerClientEvent('prompt_poker:client:creator:saved', src, tableData)
    TriggerClientEvent('ox_lib:notify', src, {
        type = 'success',
        description = ('Table "%s" saved (ID: %d)'):format(tableData.label or 'Unnamed', id),
    })

    print(('[prompt_poker] ^2Admin %d %s table %d (%s)^0'):format(
        src, isEdit and 'updated' or 'created', id, tableData.label or 'Unnamed'
    ))
end)

--- Admin deletes a saved table
RegisterNetEvent('prompt_poker:server:creator:delete', function(tableId)
    local src = source
    if not isAdmin(src) then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'No permission.' })
        return
    end

    tableId = tonumber(tableId)
    if not tableId then return end

    -- Check no players seated
    if tables and tables[tableId] then
        local seated = 0
        for _, seat in pairs(tables[tableId].seats) do
            if seat.state ~= 'EMPTY' then seated = seated + 1 end
        end
        if seated > 0 then
            TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Cannot delete — players are seated.' })
            return
        end
    end

    -- Remove from savedTables array
    local removed = false
    for i, t in ipairs(savedTables) do
        if t.id == tableId then
            table.remove(savedTables, i)
            removed = true
            break
        end
    end

    if not removed then
        TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Table not found.' })
        return
    end

    -- Remove from runtime
    Config.Tables[tableId] = nil
    if tables then tables[tableId] = nil end

    -- Persist
    saveTablesToFile()

    -- Notify all clients with updated list (avoids N round-trip re-fetches)
    TriggerClientEvent('prompt_poker:client:savedTablesData', -1, savedTables)
    -- Notify creator panel (admin only)
    TriggerClientEvent('prompt_poker:client:creator:deleted', src, tableId)
    TriggerClientEvent('ox_lib:notify', src, {
        type = 'success',
        description = ('Table %d deleted.'):format(tableId),
    })

    print(('[prompt_poker] ^3Admin %d deleted table %d^0'):format(src, tableId))
end)
