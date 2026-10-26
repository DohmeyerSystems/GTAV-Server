-- Entity Set persistence + GlobalState sync
-- Persists toggle state to JSON file so it survives restarts

local STATE_FILE = 'data/entitysets_state.json'
local states = {}
local shouldSaveBackfilledState = false
local rcoreDetected = false

-- ============================================
-- rcore detection (mirrors logistics ONX pattern)
-- ============================================

local function IsRcoreConfigEnabled()
    local cfg = Config.rcore
    return cfg and cfg.enabled == true and type(cfg.resource) == 'string' and cfg.resource ~= ''
end

local function SyncRcoreState()
    GlobalState.chcasino_rcore = rcoreDetected
end

local function SetRcoreDetected(detected, reason)
    if rcoreDetected == detected then return end
    rcoreDetected = detected
    SyncRcoreState()
    if detected then
        print(('^2[chinese_casino] ^0rcore detected (^2%s^0%s) — rcore entity sets enabled')
            :format(Config.rcore.resource, reason and (', ' .. reason) or ''))
    else
        print(('[chinese_casino] rcore %s — reverting to vanilla entity sets')
            :format(reason or 'disabled'))
    end
end

AddEventHandler('onResourceStart', function(resourceName)
    if not IsRcoreConfigEnabled() then return end
    if resourceName ~= Config.rcore.resource then return end
    SetRcoreDetected(true, 'late start')
end)

AddEventHandler('onResourceStop', function(resourceName)
    if not IsRcoreConfigEnabled() then return end
    if resourceName ~= Config.rcore.resource then return end
    SetRcoreDetected(false, 'stopped')
end)

-- ============================================
-- Persistence
-- ============================================

local function MergeEntitySetStatesFromConfig()
    local changed = false

    for _, set in ipairs(Config.entitySets.sets) do
        -- Config-only sets (no toggleCoords) should always follow config on restart.
        -- Player-toggleable sets keep persisted state and only backfill if missing.
        if not set.toggleCoords then
            if states[set.name] ~= set.enabled then
                states[set.name] = set.enabled
                changed = true
            end
        elseif states[set.name] == nil then
            states[set.name] = set.enabled
            changed = true
        end
    end

    return changed
end

local function LoadState()
    local raw = LoadResourceFile(GetCurrentResourceName(), STATE_FILE)
    if raw then
        local decoded = json.decode(raw)
        if decoded then
            states = decoded
            shouldSaveBackfilledState = MergeEntitySetStatesFromConfig()
            if Config.debug then
                print('[chinese_casino] Loaded entity set state from file')
            end
            return
        end
    end

    -- Fall back to config defaults
    shouldSaveBackfilledState = MergeEntitySetStatesFromConfig()
    if Config.debug then
        print('[chinese_casino] Using default entity set state from config')
    end
end

local function SaveState()
    local raw = json.encode(states)
    SaveResourceFile(GetCurrentResourceName(), STATE_FILE, raw, -1)
    if Config.debug then
        print('[chinese_casino] Saved entity set state to file')
    end
end

local function SyncGlobalState()
    GlobalState.chcasino_entitysets = states
end

-- ============================================
-- Toggle logic
-- ============================================

---@param setName string
---@param source number|nil Player who triggered (for logging)
---@return boolean newState
local function ToggleEntitySet(setName, source)
    states[setName] = not states[setName]
    SaveState()
    SyncGlobalState()

    if Config.debug then
        print(('[chinese_casino] Entity set "%s" toggled to %s (by %s)'):format(
            setName,
            tostring(states[setName]),
            source and tostring(source) or 'server'
        ))
    end

    return states[setName]
end

-- ============================================
-- Callback: client requests toggle
-- ============================================

local hasOxLib = GetResourceState('ox_lib') == 'started'

if hasOxLib then
    lib.callback.register('chinese_casino:toggleEntitySet', function(source, setName)
        -- Access check (reuses elevator access control)
        if Config.entitySets.useAccessControl then
            local allowed, reason = CanPlayerUseElevator(source)
            if not allowed then
                return false, reason, nil
            end
        end

        -- Validate set name + must have toggleCoords (config-only sets can't be toggled by players)
        local valid = false
        for _, set in ipairs(Config.entitySets.sets) do
            if set.name == setName and set.toggleCoords then valid = true break end
        end
        if not valid then return false, 'Invalid entity set', nil end

        local newState = ToggleEntitySet(setName, source)
        return true, nil, newState
    end)
else
    RegisterNetEvent('chinese_casino:requestToggleEntitySet', function(setName)
        local src = source

        -- Access check
        if Config.entitySets.useAccessControl then
            local allowed, reason = CanPlayerUseElevator(src)
            if not allowed then
                TriggerClientEvent('chinese_casino:toggleEntitySetResult', src, false, reason, nil)
                return
            end
        end

        -- Validate set name + must have toggleCoords
        local valid = false
        for _, set in ipairs(Config.entitySets.sets) do
            if set.name == setName and set.toggleCoords then valid = true break end
        end
        if not valid then
            TriggerClientEvent('chinese_casino:toggleEntitySetResult', src, false, 'Invalid entity set', nil)
            return
        end

        local newState = ToggleEntitySet(setName, src)
        TriggerClientEvent('chinese_casino:toggleEntitySetResult', src, true, nil, newState)
    end)
end

-- ============================================
-- Server command: /entityset <name>
-- ============================================

RegisterCommand('entityset', function(source, args)
    if source ~= 0 then return end -- server console only

    local setName = args[1]
    if not setName then
        print('[chinese_casino] Usage: entityset <name>')
        print('[chinese_casino] Available sets:')
        for _, set in ipairs(Config.entitySets.sets) do
            print(('  %s (%s) = %s'):format(set.name, set.label, tostring(states[set.name])))
        end
        return
    end

    local valid = false
    for _, set in ipairs(Config.entitySets.sets) do
        if set.name == setName then valid = true break end
    end

    if not valid then
        print(('[chinese_casino] Unknown entity set: %s'):format(setName))
        return
    end

    local newState = ToggleEntitySet(setName)
    print(('[chinese_casino] Entity set "%s" is now %s'):format(setName, newState and 'ENABLED' or 'DISABLED'))
end, false)

-- ============================================
-- Init
-- ============================================

CreateThread(function()
    Wait(500) -- wait for framework detection
    LoadState()
    if shouldSaveBackfilledState then
        SaveState()
    end
    SyncGlobalState()

    -- Detect rcore_casino (it may have started before or after this resource).
    -- onResourceStart handler covers late starts; this covers the already-running case.
    if IsRcoreConfigEnabled() then
        if GetResourceState(Config.rcore.resource) == 'started' then
            SetRcoreDetected(true, 'startup')
        else
            SyncRcoreState() -- publish explicit false so clients don't fall back to default
            if Config.debug then
                print(('[chinese_casino] rcore (%s) not running — listening for late start'):format(Config.rcore.resource))
            end
        end
    else
        SyncRcoreState()
    end

    if Config.debug then
        for name, enabled in pairs(states) do
            print(('[chinese_casino] Entity set "%s" = %s'):format(name, tostring(enabled)))
        end
    end
end)
