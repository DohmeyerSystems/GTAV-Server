---------------------------------------------------------------------
-- PROMPT LOGISTICS — Leaderboards (Client)
-- /logistics_leaderboard command + physical board (DUI) interaction
---------------------------------------------------------------------

if not Config.leaderboard or not Config.leaderboard.enabled then return end

local CATEGORIES = {
    { key = 'boxesPacked',     label = L.leaderboardBoxesPacked or 'Boxes Packed',       unit = 'boxes'  },
    { key = 'palletsMoved',    label = L.leaderboardPalletsMoved or 'Pallets Moved',     unit = 'pallets' },
    { key = 'trucksDelivered', label = L.leaderboardTrucksDelivered or 'Trucks Delivered', unit = 'trucks' },
}

-- ── DUI state ─────────────────────────────────────────────────────
local duiObj      = nil
local boardEnt    = nil
local boardActive = false  -- true once prop + DUI are initialised
local lastRefresh = 0
local BOARD_DIST  = 120.0      -- spawn prop + init DUI within this distance
local REFRESH_MS  = 60 * 1000  -- auto-refresh interval (ms)

local LB = '[Leaderboard DUI] '

-- Declared early — called by event handlers registered below
local function PushToDui(data)
    if not duiObj then
        Dbg(LB .. 'PushToDui called but duiObj is nil')
        return
    end
    Dbg(LB .. 'Pushing data to DUI')
    SendDuiMessage(duiObj, json.encode({
        type = 'lb_update',
        data = {
            playerIdentifier = data.playerIdentifier,
            boxesPacked      = data.boxesPacked,
            palletsMoved     = data.palletsMoved,
            trucksDelivered  = data.trucksDelivered,
            locale = {
                title        = L.leaderboardTitle        or 'Warehouse BEST Workers',
                loading      = L.leaderboardLoading      or 'Loading data...',
                you          = L.leaderboardYou          or 'YOU',
                boxesPacked  = L.leaderboardBoxesPacked  or 'Boxes Packed',
                palletsMoved = L.leaderboardPalletsMoved or 'Pallets Moved',
                deliveries   = L.leaderboardDeliveries   or 'Deliveries',
                noEntries    = L.leaderboardNoEntries    or 'No entries yet',
            },
        },
    }))
end

-- Spawn prop + init DUI — one-shot async, called from onEnter
local function InitBoard()
    if boardActive then return end
    boardActive = true
    lastRefresh = GetGameTimer()  -- set early to prevent nearby() from firing during async init
    local board = Config.leaderboard.board
    Dbg(LB .. 'Starting setup...')

    local propHash = GetHashKey('prompt_logistics_ch_prop_whiteboard')
    Dbg(LB .. 'Requesting model hash=' .. propHash)
    RequestAndWaitModel(propHash)
    boardEnt = CreateObject(propHash,
        board.coords.x, board.coords.y, board.coords.z,
        false, false, false)
    SetEntityHeading(boardEnt, board.coords.w)
    FreezeEntityPosition(boardEnt, true)
    SetEntityAsMissionEntity(boardEnt, true, false)
    SetModelAsNoLongerNeeded(propHash)
    Dbg(LB .. 'Prop spawned, entity=' .. boardEnt)

    local duiUrl = ('nui://%s/html/leaderboard.html'):format(GetCurrentResourceName())
    duiObj = CreateDui(duiUrl, 512, 512)
    local t0 = GetGameTimer()
    while not IsDuiAvailable(duiObj) do Wait(50) end
    Dbg(LB .. 'DUI available after ' .. (GetGameTimer() - t0) .. 'ms')

    local handle = GetDuiHandle(duiObj)
    Dbg(LB .. 'DUI handle=' .. tostring(handle))
    local txd = CreateRuntimeTxd('prompt_logistics_lb_txd')
    local tex  = CreateRuntimeTextureFromDuiHandle(txd, 'prompt_logistics_lb_tex', handle)
    Dbg(LB .. 'RuntimeTexture=' .. tostring(tex))
    AddReplaceTexture('prompt_logistics_ch_prop_whiteboard', 'script_rt_arcadeplan_01',
        'prompt_logistics_lb_txd', 'prompt_logistics_lb_tex')
    Dbg(LB .. 'AddReplaceTexture done')

    lastRefresh = GetGameTimer()
    TriggerServerEvent('prompt_logistics:requestLeaderboardDui')
    Dbg(LB .. 'Setup complete')
end

local function CleanupBoard()
    if not boardActive then return end
    boardActive = false
    Dbg(LB .. 'Cleaning up')
    if duiObj then
        RemoveReplaceTexture('prompt_logistics_ch_prop_whiteboard', 'script_rt_arcadeplan_01')
        DestroyDui(duiObj)
        duiObj = nil
    end
    if boardEnt and DoesEntityExist(boardEnt) then
        SetEntityAsMissionEntity(boardEnt, false, true)
        DeleteEntity(boardEnt)
        boardEnt = nil
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then CleanupBoard() end
end)

-- Silent DUI-only update — never opens menu or console
RegisterNetEvent('prompt_logistics:receiveLeaderboardDui', function(data)
    PushToDui(data)
end)

-- ── Console printer ───────────────────────────────────────────────
local function PrintCategory(cat, entries, playerIdentifier, topCount)
    print(('=== %s ==='):format(cat.label))
    local shown, playerPrinted = 0, false
    for _, e in ipairs(entries) do
        if shown < topCount then
            local marker = e.identifier == playerIdentifier and ' <<< YOU' or ''
            print(('#%-3d %-24s %d %s%s'):format(e.rank, e.name, e.count, cat.unit, marker))
            shown = shown + 1
            if e.identifier == playerIdentifier then playerPrinted = true end
        end
    end
    if not playerPrinted then
        for _, e in ipairs(entries) do
            if e.identifier == playerIdentifier then
                print('...')
                print(('#%-3d %-24s %d %s  <<< YOU'):format(e.rank, e.name, e.count, cat.unit))
                playerPrinted = true
                break
            end
        end
        if not playerPrinted then
            print(L.leaderboardNoEntriesYou or '(You have no entries yet)')
        end
    end
    print('')
end

local function PrintAllToConsole(data)
    local number = data.topCount or 10
    print('╔══════════════════════════════════╗')
    print('║     ' .. (L.leaderboardConsoleHeader or 'PROMPT LOGISTICS - TOP %d'):format(number) .. '     ║')
    print('╚══════════════════════════════════╝')
    for _, cat in ipairs(CATEGORIES) do
        PrintCategory(cat, data[cat.key], data.playerIdentifier, data.topCount or 10)
    end
end

-- ── ox_lib menu ───────────────────────────────────────────────────
local function BuildCategoryMenu(cat, entries, playerIdentifier, topCount)
    local options = {}
    local shown, playerPrinted = 0, false
    for _, e in ipairs(entries) do
        if shown >= topCount then break end
        local isMe = e.identifier == playerIdentifier
        table.insert(options, {
            title       = ('#%d  %s'):format(e.rank, e.name),
            description = ('%d %s'):format(e.count, cat.unit),
            disabled    = true,
            icon        = isMe and 'fa-solid fa-star' or nil,
        })
        shown = shown + 1
        if isMe then playerPrinted = true end
    end
    if not playerPrinted then
        local playerEntry = nil
        for _, e in ipairs(entries) do
            if e.identifier == playerIdentifier then playerEntry = e break end
        end
        table.insert(options, { title = '─────────────────', disabled = true })
        if playerEntry then
            table.insert(options, {
                title       = ('#%d  %s  %s'):format(playerEntry.rank, playerEntry.name, L.leaderboardYouMarker or '(You)'),
                description = ('%d %s'):format(playerEntry.count, cat.unit),
                disabled    = true,
                icon        = 'fa-solid fa-star',
            })
        else
            table.insert(options, { title = L.leaderboardNoEntriesCategory or 'No entries yet', disabled = true })
        end
    end
    lib.registerContext({
        id      = 'logistics_lb_' .. cat.key,
        title   = cat.label,
        menu    = 'logistics_lb_main',
        options = options,
    })
end

local function OpenLeaderboardMenu(data)
    local mainOptions = {}
    for _, cat in ipairs(CATEGORIES) do
        BuildCategoryMenu(cat, data[cat.key], data.playerIdentifier, data.topCount or 10)
        table.insert(mainOptions, {
            title       = cat.label,
            description = (L.leaderboardPlayersRanked or '%d players ranked'):format(#data[cat.key]),
            arrow       = true,
            onSelect    = function() lib.showContext('logistics_lb_' .. cat.key) end,
        })
    end
    lib.registerContext({ id = 'logistics_lb_main', title = L.leaderboardMenuTitle or 'Logistics Leaderboards', options = mainOptions })
    lib.showContext('logistics_lb_main')
end

-- ── Receive data (full — command / board interaction) ─────────────
local hasOxLib = GetResourceState('ox_lib') == 'started'

RegisterNetEvent('prompt_logistics:receiveLeaderboard', function(data)
    PushToDui(data)
    lastRefresh = GetGameTimer()  -- reset auto-refresh timer after a manual request
    PrintAllToConsole(data)
    if Config.leaderboard.oxLib and hasOxLib then OpenLeaderboardMenu(data) end
end)

-- ── Command (only registered when ox_lib mode is on) ──────────────
if Config.leaderboard.oxLib then
    RegisterCommand('logistics_leaderboard', function()
        TriggerServerEvent('prompt_logistics:requestLeaderboard')
    end, false)
end

-- ── Physical board — interaction + proximity spawn + auto-refresh ─
local board = Config.leaderboard.board
if Config.leaderboard.dui and board then
    local hasOxTarget = TargetSystem ~= 'none'
    local boardCoords = vector3(board.coords.x, board.coords.y, board.coords.z)

    -- ox_target: click interaction — refreshes DUI board silently, no menu
    if hasOxTarget then
        TargetAddSphereZone({
            name   = 'logistics_leaderboard_board',
            coords = boardCoords,
            radius = board.radius or 1.5,
            options = {{
                name     = 'logistics_lb_view',
                icon     = 'fa-solid fa-trophy',
                label    = L.viewLeaderboard or 'View Leaderboard',
                onSelect = function() TriggerServerEvent('prompt_logistics:requestLeaderboardDui') end,
            }},
        })
    end

    -- lib.points: handles prop spawning (120m), DUI refresh (30m), E key interaction
    -- Using the existing nearby loop — no separate polling thread created
    if hasOxLib then
        lib.points.new({
            coords   = boardCoords,
            distance = BOARD_DIST,
            onEnter  = function()
                CreateThread(InitBoard)  -- one-shot async: prop + DUI
            end,
            onExit   = function()
                CleanupBoard()
            end,
            nearby   = function(self)
                local dist = #(GetEntityCoords(PlayerPedId()) - boardCoords)

                -- Auto-refresh every 60s
                if boardActive then
                    local now = GetGameTimer()
                    if now - lastRefresh >= REFRESH_MS then
                        lastRefresh = now
                        TriggerServerEvent('prompt_logistics:requestLeaderboardDui')
                    end
                end

                -- E key interaction (only when ox_target is not handling it)
                -- refreshes DUI board silently, no menu
                if not hasOxTarget and dist <= (board.radius or 2.0)
                    and IsControlJustPressed(0, 38) then
                    TriggerServerEvent('prompt_logistics:requestLeaderboardDui')
                end
            end,
        })
    end
end
