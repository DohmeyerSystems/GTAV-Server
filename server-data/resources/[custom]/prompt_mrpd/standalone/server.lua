local configStandalone = Config.Standalone
local stateBagName = "mrpdStandalone"

local currentState = {}

local function loadState()
    local defaults = configStandalone.defaults
    local savedKvp = GetResourceKvpString("mrpd_standalone_state")
    
    local state = {}
    if savedKvp then
        local success, decoded = pcall(json.decode, savedKvp)
        if success and type(decoded) == "table" then
            for k, v in pairs(defaults) do
                state[k] = decoded[k] or v
            end
        else
            for k, v in pairs(defaults) do
                state[k] = v
            end
        end
    else
        for k, v in pairs(defaults) do
            state[k] = v
        end
    end
    
    state._animGym = false
    currentState = state
    GlobalState[stateBagName] = state
end

local function saveState()
    local toSave = {}
    for k, v in pairs(currentState) do
        if k ~= "_animGym" then
            toSave[k] = v
        end
    end
    SetResourceKvp("mrpd_standalone_state", json.encode(toSave))
end

Standalone.onArm(function()
    loadState()
end)

-- Ensure state is loaded if already active on start
if Standalone.isActive() then
    loadState()
end

if configStandalone.command and configStandalone.command.name then
    local restricted = configStandalone.command.restricted
    local isRestricted = restricted ~= false

    RegisterCommand(configStandalone.command.name, function(source, args, rawCommand)
        if not Standalone.isActive() then
            print("[prompt_mrpd] Standalone is not active. Changes not applied.")
            return
        end

        local feature = args[1]
        local mode = args[2]

        if not feature or not mode then
            if source == 0 then
                print("Usage: /" .. configStandalone.command.name .. " [feature] [mode]")
            end
            return
        end

        local featureData = configStandalone.features[feature]
        if featureData and featureData.modes[mode] then
            currentState[feature] = mode
            GlobalState[stateBagName] = currentState
            saveState()
            
            local msg = "[prompt_mrpd] Set " .. feature .. " to " .. mode
            if source == 0 then
                print(msg)
            else
                print(msg .. " by player " .. tostring(source))
            end
        else
            if source == 0 then
                print("[prompt_mrpd] Invalid feature or mode")
            end
        end
    end, isRestricted)
end
