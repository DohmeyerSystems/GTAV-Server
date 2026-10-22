Standalone = {}
local configStandalone = Config.Standalone
local isStandaloneActive = false
local armCallbacks = {}
local disarmCallbacks = {}

function Standalone.onArm(cb)
  armCallbacks[#armCallbacks + 1] = cb
end

function Standalone.onDisarm(cb)
  disarmCallbacks[#disarmCallbacks + 1] = cb
end

function IsScriptsResourceStarted()
  return GetResourceState(configStandalone.scriptsResource) == "started"
end

function Standalone.isActive()
  -- [Review] The original obfuscated code appeared to sequentially overwrite the `configStandalone.enabled` check due to how the decompiler handled short-circuit evaluation.
  -- It has been reconstructed here as a logical `and not` statement, which represents the intended original behavior.
  return configStandalone.enabled and not IsScriptsResourceStarted()
end

function ExecuteCallbacks(callbackList)
  for _, cb in ipairs(callbackList) do
    CreateThread(function()
      local success, err = pcall(cb)
      if not success then
        print("[prompt_mrpd] standalone callback error: " .. tostring(err))
      end
    end)
  end
end

function Standalone.evaluate()
  local isActive = Standalone.isActive()

  if isActive == isStandaloneActive then
    return
  end

  isStandaloneActive = isActive

  local callbacksToRun = isStandaloneActive and armCallbacks or disarmCallbacks
  ExecuteCallbacks(callbacksToRun)

  if configStandalone.debug then
    print("[prompt_mrpd] standalone active = " .. tostring(isStandaloneActive))
  end
end

AddEventHandler("onResourceStart", function(resourceName)
  if resourceName == configStandalone.scriptsResource then
    Standalone.evaluate()
  end
end)

AddEventHandler("onResourceStop", function(resourceName)
  if resourceName == configStandalone.scriptsResource then
    Standalone.evaluate()
  end
end)

CreateThread(function()
  while true do
    Standalone.evaluate()
    Wait(1000)
  end
end)
