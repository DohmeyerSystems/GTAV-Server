local configStandalone = Config.Standalone
local isMloLoopRunning = false
local stateBagName = "mrpdStandalone"

local activeFeatures = {}
activeFeatures.briefing = configStandalone.defaults.briefing
activeFeatures.gym = configStandalone.defaults.gym
activeFeatures.training = configStandalone.defaults.training
activeFeatures.lifts = configStandalone.defaults.lifts
activeFeatures._animGym = false

function ManageIPLs()
  if isMloLoopRunning then return end
  isMloLoopRunning = true

  local loadedIpls = {}

  while Standalone.isActive() do
    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)

    for _, mloData in ipairs(configStandalone.mlos) do
      local distance = #(playerCoords - mloData.probe)
      local isLoaded = loadedIpls[mloData.ipl]

      if not isLoaded then
        if distance <= configStandalone.loadRadius then
          RequestIpl(mloData.ipl)
          loadedIpls[mloData.ipl] = true

          local interiorId = GetInteriorAtCoords(mloData.probe.x, mloData.probe.y, mloData.probe.z)
          if interiorId ~= 0 then
            RefreshInterior(interiorId)
          end

          if configStandalone.debug then
            print(string.format("[prompt_mrpd] load %s (%.0fm)", mloData.ipl, distance))
          end
        end
      else
        if distance >= configStandalone.unloadRadius then
          RemoveIpl(mloData.ipl)
          loadedIpls[mloData.ipl] = false

          if configStandalone.debug then
            print(string.format("[prompt_mrpd] unload %s (%.0fm)", mloData.ipl, distance))
          end
        end
      end
    end
    Wait(1000)
  end

  isMloLoopRunning = false
end

Standalone.onArm(ManageIPLs)

CreateThread(function()
  local globalStateFeatures = GlobalState[stateBagName]
  if globalStateFeatures then
    activeFeatures = globalStateFeatures
  end
end)

AddStateBagChangeHandler(stateBagName, "global", function(bagName, key, value, _unused, replicated)
  if value then
    activeFeatures = value
  end
end)

function IsGymAnimActive()
  return activeFeatures._animGym == true
end

function GetValidInteriorAtCoords(coords)
  local interiorId = GetInteriorAtCoords(coords.x, coords.y, coords.z)

  if interiorId ~= 0 and IsValidInterior(interiorId) then
    return interiorId
  end

  local playerPed = PlayerPedId()
  local playerCoords = GetEntityCoords(playerPed)
  local distance = #(playerCoords - coords)

  if distance < 8.0 then
    interiorId = GetInteriorFromEntity(playerPed)
    if interiorId ~= 0 and IsValidInterior(interiorId) then
      return interiorId
    end
  end

  return nil
end

function ApplyInteriorFeature(featureName)
  local featureData = configStandalone.features[featureName]
  local interiorId = GetValidInteriorAtCoords(featureData.probe)

  if not interiorId then return end

  local currentMode = activeFeatures[featureName]
  local hasChanged = false

  for modeName, entitySetName in pairs(featureData.modes) do
    local shouldBeActive = (modeName == currentMode)

    if featureName == "gym" and shouldBeActive then
      if IsGymAnimActive() then
        shouldBeActive = false
      end
    end

    local isCurrentlyActive = IsInteriorEntitySetActive(interiorId, entitySetName)

    if shouldBeActive and not isCurrentlyActive then
      ActivateInteriorEntitySet(interiorId, entitySetName)
      hasChanged = true

      if configStandalone.debug then
        print(string.format("[prompt_mrpd] %s: ACTIVATE %s (int %d)", featureName, entitySetName, interiorId))
      end
    elseif not shouldBeActive and isCurrentlyActive then
      DeactivateInteriorEntitySet(interiorId, entitySetName)
      hasChanged = true

      if configStandalone.debug then
        print(string.format("[prompt_mrpd] %s: deactivate %s (int %d)", featureName, entitySetName, interiorId))
      end
    end
  end

  if hasChanged then
    RefreshInterior(interiorId)
  end
end

local isFeatureLoopRunning = false

function ManageFeatures()
  if isFeatureLoopRunning then return end
  isFeatureLoopRunning = true

  while Standalone.isActive() do
    for featureName, _ in pairs(configStandalone.features) do
      local success, err = pcall(ApplyInteriorFeature, featureName)
      if not success and configStandalone.debug then
        print("[prompt_mrpd] applyFeature " .. tostring(featureName) .. " err: " .. tostring(err))
      end
    end
    Wait(2000)
  end

  isFeatureLoopRunning = false
end

Standalone.onArm(ManageFeatures)

RegisterCommand("mrpdcheck", function()
  print(string.format("[prompt_mrpd] === check (active=%s) desired=%s ===", tostring(Standalone.isActive()),
    json.encode(activeFeatures)))

  for featureName, featureData in pairs(configStandalone.features) do
    local interiorId = GetInteriorAtCoords(featureData.probe.x, featureData.probe.y, featureData.probe.z)
    local isValid = (interiorId ~= 0 and IsValidInterior(interiorId))

    print(string.format("[prompt_mrpd] %s: probe int=%s valid=%s", tostring(featureName), tostring(interiorId),
      tostring(isValid)))

    if isValid then
      for modeName, entitySetName in pairs(featureData.modes) do
        print(string.format("[prompt_mrpd]    %s=%s active=%s", tostring(modeName), tostring(entitySetName),
          tostring(IsInteriorEntitySetActive(interiorId, entitySetName))))
      end
    end
  end

  local playerCoords = GetEntityCoords(PlayerPedId())
  local currentInterior = GetInteriorFromEntity(PlayerPedId())
  print(string.format("[prompt_mrpd] you@ %.1f, %.1f, %.1f curInterior=%s", playerCoords.x, playerCoords.y,
    playerCoords.z, tostring(currentInterior)))
end, false)
