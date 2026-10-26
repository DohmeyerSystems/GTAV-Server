-- ============================================
-- SERVER: Dancer state management, payment, persistence, timers
-- Same pattern as server/entitysets.lua
-- ============================================

if not Config.dancers or not Config.dancers.enabled then return end

local STATE_FILE = 'data/dancers_state.json'

-- State: { vipgame01 = { active = true, anim = {dict=..., name=...}, expiresAt = os.time() or 0 }, ... }
local states = {}

-- Active timer generations (prevents stale timers from expiring re-spawned dancers)
local timerGeneration = {} -- timerGeneration[id] = number

-- ============================================
-- Persistence
-- ============================================

local function LoadState()
    local raw = LoadResourceFile(GetCurrentResourceName(), STATE_FILE)
    if raw and raw ~= '' then
        local ok, data = pcall(json.decode, raw)
        if ok and data then
            -- Clean up expired dancers on load
            local now = os.time()
            for id, state in pairs(data) do
                if state.active and state.expiresAt and state.expiresAt > 0 and state.expiresAt <= now then
                    data[id] = { active = false }
                end
            end
            states = data
            return
        end
    end
    states = {}
end

local function SaveState()
    local raw = json.encode(states)
    SaveResourceFile(GetCurrentResourceName(), STATE_FILE, raw, -1)
end

-- ============================================
-- GlobalState sync
-- ============================================

local function SyncGlobalState()
    GlobalState.chcasino_dancers = states
end

-- ============================================
-- Pick a random animation from the config list
-- ============================================

local function PickRandomAnim(anims)
    if not anims or #anims == 0 then return nil end
    return anims[math.random(#anims)]
end

-- ============================================
-- Get duration for a dancer type
-- ============================================

local function GetDuration(dancerType)
    local cfg = Config.dancers
    if dancerType == 'pole' then
        return cfg.poleDancers.duration or 0
    elseif dancerType == 'private' then
        return cfg.privateDancers.duration or 0
    end
    return 0
end

-- ============================================
-- Auto-expire a dancer after duration
-- ============================================

local function StartTimer(dancerId, duration)
    if duration <= 0 then return end

    -- Bump generation — any older timer thread becomes stale
    local gen = (timerGeneration[dancerId] or 0) + 1
    timerGeneration[dancerId] = gen

    CreateThread(function()
        Wait(duration * 1000)

        -- Only expire if generation still matches (no re-spawn happened)
        if timerGeneration[dancerId] ~= gen then return end

        if states[dancerId] and states[dancerId].active then
            states[dancerId] = { active = false }
            SaveState()
            SyncGlobalState()
            if Config.debug then
                print(('[chinese_casino] Dancer %s expired after %ds'):format(dancerId, duration))
            end
        end
    end)
end

-- ============================================
-- Toggle a dancer (pole or private)
-- ============================================

---@param dancerId string e.g. 'vipgame01' or 'private1'
---@param source number player server ID
---@param dancerType string 'pole' | 'private'
---@return boolean success, string? reason
local function ToggleDancer(dancerId, source, dancerType)
    local cfg = Config.dancers

    -- Access check
    if cfg.useAccessControl then
        local allowed, reason = CanPlayerUseElevator(source)
        if not allowed then return false, reason end
    end

    -- If currently active, despawn (free — no charge to remove)
    if states[dancerId] and states[dancerId].active then
        states[dancerId] = { active = false }
        timerGeneration[dancerId] = (timerGeneration[dancerId] or 0) + 1 -- invalidate timer
        SaveState()
        SyncGlobalState()
        return true, nil
    end

    -- Spawning — charge money
    local price = 0
    local anims = nil

    if dancerType == 'pole' then
        price = cfg.poleDancers.price or 0
        for _, room in ipairs(cfg.poleDancers.rooms) do
            if room.id == dancerId then
                anims = room.anims
                break
            end
        end
    elseif dancerType == 'private' then
        price = cfg.privateDancers.price or 0
        for _, tbl in ipairs(cfg.privateDancers.tables) do
            if tbl.id == dancerId then
                anims = tbl.anims
                break
            end
        end
    end

    if not anims then return false, 'Invalid dancer ID' end

    -- Charge player
    if price > 0 then
        local paid = RemovePlayerMoney(source, price, cfg.moneyType or 'cash', 'Dancer: ' .. dancerId)
        if not paid then
            return false, ('Not enough money ($%d)'):format(price)
        end
    end

    -- Pick random animation
    local anim = PickRandomAnim(anims)
    local duration = GetDuration(dancerType)
    local expiresAt = duration > 0 and (os.time() + duration) or 0

    states[dancerId] = {
        active = true,
        anim = anim,
        expiresAt = expiresAt,
    }

    SaveState()
    SyncGlobalState()

    -- Start auto-expire timer
    StartTimer(dancerId, duration)

    return true, nil
end

-- ============================================
-- Validate dancer ID exists in config
-- ============================================

local validIds = {}

local function BuildValidIds()
    if Config.dancers.poleDancers then
        for _, room in ipairs(Config.dancers.poleDancers.rooms) do
            validIds[room.id] = 'pole'
        end
    end
    if Config.dancers.privateDancers then
        for _, tbl in ipairs(Config.dancers.privateDancers.tables) do
            validIds[tbl.id] = 'private'
        end
    end
end

-- ============================================
-- Callbacks
-- ============================================

if GetResourceState('ox_lib') == 'started' then
    lib.callback.register('chinese_casino:toggleDancer', function(source, dancerId)
        local dancerType = validIds[dancerId]
        if not dancerType then return false, 'Invalid dancer' end
        local success, reason = ToggleDancer(dancerId, source, dancerType)
        return success, reason
    end)
else
    RegisterNetEvent('chinese_casino:requestToggleDancer', function(dancerId)
        local src = source
        local dancerType = validIds[dancerId]
        if not dancerType then
            TriggerClientEvent('chinese_casino:dancerResult', src, false, 'Invalid dancer')
            return
        end
        local success, reason = ToggleDancer(dancerId, src, dancerType)
        TriggerClientEvent('chinese_casino:dancerResult', src, success, reason)
    end)
end

-- ============================================
-- Server console command
-- ============================================

RegisterCommand('dancertoggle', function(source, args)
    if source ~= 0 then return end -- console only
    if not args[1] then
        print('Usage: dancertoggle <id> — toggle a dancer')
        print('Active dancers:')
        for id, state in pairs(states) do
            if state.active then
                local expStr = ''
                if state.expiresAt and state.expiresAt > 0 then
                    local remaining = state.expiresAt - os.time()
                    expStr = (' (expires in %ds)'):format(math.max(0, remaining))
                end
                local animStr = state.anim and ('%s / %s'):format(state.anim.dict, state.anim.name) or 'no anim'
                print(('  %s — %s%s'):format(id, animStr, expStr))
            end
        end
        return
    end
    local dancerId = args[1]
    local dancerType = validIds[dancerId]
    if not dancerType then
        print('Invalid dancer ID: ' .. dancerId)
        return
    end
    -- Console toggle — bypass payment
    if states[dancerId] and states[dancerId].active then
        states[dancerId] = { active = false }
        timerGeneration[dancerId] = (timerGeneration[dancerId] or 0) + 1 -- invalidate timer
    else
        local anims
        if dancerType == 'pole' then
            for _, room in ipairs(Config.dancers.poleDancers.rooms) do
                if room.id == dancerId then anims = room.anims break end
            end
        else
            for _, tbl in ipairs(Config.dancers.privateDancers.tables) do
                if tbl.id == dancerId then anims = tbl.anims break end
            end
        end
        local duration = GetDuration(dancerType)
        states[dancerId] = {
            active = true,
            anim = PickRandomAnim(anims),
            expiresAt = duration > 0 and (os.time() + duration) or 0,
        }
        StartTimer(dancerId, duration)
    end
    SaveState()
    SyncGlobalState()
    print(('Dancer %s: %s'):format(dancerId, states[dancerId].active and 'ON' or 'OFF'))
end, false)

-- ============================================
-- Init — load state, restart timers for active timed dancers
-- ============================================

CreateThread(function()
    Wait(500)
    BuildValidIds()
    LoadState()

    -- Prune state entries whose ID no longer exists in config
    for id in pairs(states) do
        if not validIds[id] then
            states[id] = nil
        end
    end

    -- Restart timers for any dancers that haven't expired yet
    local now = os.time()
    for id, state in pairs(states) do
        if state.active and state.expiresAt and state.expiresAt > 0 then
            local remaining = state.expiresAt - now
            if remaining > 0 then
                StartTimer(id, remaining)
            else
                -- Already expired
                states[id] = { active = false }
            end
        end
    end

    SaveState()
    SyncGlobalState()
end)
