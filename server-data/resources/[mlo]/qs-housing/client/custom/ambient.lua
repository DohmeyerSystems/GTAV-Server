local ambientActive = false

local staticEmitters = {
    'LOS_SANTOS_VANILLA_UNICORN_01_STAGE',
    'LOS_SANTOS_VANILLA_UNICORN_02_MAIN_ROOM',
    'LOS_SANTOS_VANILLA_UNICORN_03_BACK_ROOM',
}

local scenarioTypes = {
    'WORLD_VEHICLE_STREETRACE',
    'WORLD_VEHICLE_SALTON_DIRT_BIKE',
    'WORLD_VEHICLE_SALTON',
    'WORLD_VEHICLE_POLICE_NEXT_TO_CAR',
    'WORLD_VEHICLE_POLICE_CAR',
    'WORLD_VEHICLE_POLICE_BIKE',
    'WORLD_VEHICLE_MILITARY_PLANES_SMALL',
    'WORLD_VEHICLE_MILITARY_PLANES_BIG',
    'WORLD_VEHICLE_MECHANIC',
    'WORLD_VEHICLE_EMPTY',
    'WORLD_VEHICLE_BUSINESSMEN',
    'WORLD_VEHICLE_BIKE_OFF_ROAD_RACE',
}

local audioScenes = {
    'DLC_MPHEIST_TRANSITION_TO_APT_FADE_IN_RADIO_SCENE',
    'FBI_HEIST_H5_MUTE_AMBIENCE_SCENE',
    'CHARACTER_CHANGE_IN_SKY_SCENE',
}

local function setAmbientMuted(muted)
    for i = 1, #audioScenes do
        if muted then
            StartAudioScene(audioScenes[i])
        else
            StopAudioScene(audioScenes[i])
        end
    end

    for i = 1, #staticEmitters do
        SetStaticEmitterEnabled(staticEmitters[i], not muted)
    end

    SetAmbientZoneListStatePersistent('AZL_DLC_Hei4_Island_Disabled_Zones', not muted, true)
    SetAmbientZoneListStatePersistent('AZL_DLC_Hei4_Island_Zones', muted, true)

    for i = 1, #scenarioTypes do
        SetScenarioTypeEnabled(scenarioTypes[i], not muted)
    end

    SetAudioFlag('PoliceScannerDisabled', muted)
    SetAudioFlag('DisableFlightMusic', muted)
    SetRandomEventFlag(not muted)
    SetDeepOceanScaler(muted and 0.0 or 1.0)
end

AddEventHandler('housing:onEnterHouse', function()
    if not Config.DisableAmbientSounds then return end
    if ambientActive then return end
    ambientActive = true
    setAmbientMuted(true)
end)

AddEventHandler('housing:onExitHouse', function()
    if not ambientActive then return end
    ambientActive = false
    setAmbientMuted(false)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if not ambientActive then return end
    ambientActive = false
    setAmbientMuted(false)
end)
