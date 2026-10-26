local config = require 'config.config'
local AUDIO_BANK = 'audiodirectory/prompt_train'
local SOUNDSET   = 'prompt_train'

local ROUTE_CLIPS = {
    lossantos = 'pa_route_lossantos',
    sandy     = 'pa_route_sandy',
}

local DEST_CLIPS = {
    ['Los Santos']   = 'pa_dest_los_santos',
    ['Sandy Shores'] = 'pa_dest_sandy_shores',
    ['Paleto Bay']   = 'pa_dest_paleto_bay',
}

local STATION_CLIPS = {
    paletobay            = 'pa_station_paleto_bay',
    lossantos1           = 'pa_station_los_santos_track_1',
    lossantos2           = 'pa_station_los_santos_track_2',
    ['Sandy Shores']     = nil,
    ['Power station']    = nil,
}

local TRACK_CLIPS = {
    [1] = 'pa_num_1',
    [2] = 'pa_num_2',
    [3] = 'pa_num_3',
    [4] = 'pa_num_4',
}
local stationToPa = nil

local function buildStationIndex()
    if stationToPa then return end
    stationToPa = {}
    if not config.paStations then return end
    for _, entry in ipairs(config.paStations) do
        for _, stationName in ipairs(entry.stations or {}) do
            stationToPa[stationName] = entry
        end
    end
end

local function getPaEntry(stationName)
    buildStationIndex()
    return stationToPa[stationName]
end

--- @param event  'arriving' | 'arrived' | 'departed' | number
--- @param route  string
--- @param destination  string
--- @param stationName  string
--- @param track  number
--- @return table  lista
local function buildClips(event, route, destination, stationName, track)
    local clips = {}
    local function add(c) if c then clips[#clips + 1] = c end end

    add('pa_intro_chime')
    add('pa_train')
    add(ROUTE_CLIPS[route])
    add('pa_to')
    add(DEST_CLIPS[destination])
    add('pa_via')
    add(STATION_CLIPS[stationName])

    if event == 'arriving' then
        add('pa_is_arriving')
        add('pa_on_track')
        add(TRACK_CLIPS[track] or 'pa_num_1')

    elseif event == 'arrived' then
        add('pa_has_arrived')
        add('pa_on_track')
        add(TRACK_CLIPS[track] or 'pa_num_1')

    elseif event == 'departed' then
        add('pa_has_departed')
        add('pa_on_track')
        add(TRACK_CLIPS[track] or 'pa_num_1')

    elseif type(event) == 'number' then
        add('pa_in')
        add('pa_num_' .. math.min(event, 10))
        add('pa_minutes')
        add('pa_on_track')
        add(TRACK_CLIPS[track] or 'pa_num_1')
    end

    return clips
end

local paActive = {}

local function normalizeCoords(coords)
    if type(coords) == 'vector3' then return { coords } end
    return coords
end

local SOUND_ENTITY_MODEL = `prop_pool_ball_01`

local function createSoundEntity(coords)
    RequestModel(SOUND_ENTITY_MODEL)
    local t = 0
    while not HasModelLoaded(SOUND_ENTITY_MODEL) and t < 50 do
        Wait(10)
        t = t + 1
    end
    local obj = CreateObject(SOUND_ENTITY_MODEL, coords.x, coords.y, coords.z, false, false, false)
    SetEntityVisible(obj, false, false)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(SOUND_ENTITY_MODEL)
    return obj
end

local function playAnnouncement(paId, coordsList, range, clips)
    if paActive[paId] then return end
    if #clips == 0 or #coordsList == 0 then return end

    paActive[paId] = true

    CreateThread(function()
        RequestScriptAudioBank(AUDIO_BANK, false)
        Wait(200)

        local entities = {}
        for _, coords in ipairs(coordsList) do
            entities[#entities + 1] = createSoundEntity(coords)
        end

        for _, clip in ipairs(clips) do
            local soundIds = {}
            for _, entity in ipairs(entities) do
                local soundId = GetSoundId()
                PlaySoundFromEntity(soundId, clip, entity, SOUNDSET, true, range)
                soundIds[#soundIds + 1] = soundId
            end
            while not HasSoundFinished(soundIds[1]) do
                Wait(100)
            end
            for _, soundId in ipairs(soundIds) do
                ReleaseSoundId(soundId)
            end
        end

        for _, entity in ipairs(entities) do
            DeleteObject(entity)
        end

        Wait(500)
        paActive[paId] = false
    end)
end

local trainStates = {}
local STABLE_TICKS_REQUIRED = 3

local function getState(trainId, paId, currentOnStation, currentEtaMin)
    if not trainStates[trainId] then
        trainStates[trainId] = {}
    end

    if not trainStates[trainId][paId] then
        trainStates[trainId][paId] = {
            onStation        = currentOnStation,
            lastEtaMin       = currentEtaMin,
            arrivedScheduled = currentOnStation,
            pendingOn        = 0,
            pendingOff       = 0,
        }
        return trainStates[trainId][paId], true
    end

    return trainStates[trainId][paId], false
end

RegisterNetEvent('prompt_train:syncTrains', function(payload)
    local trains = payload and payload.trains or {}

    for _, trainData in ipairs(trains) do
        local trainId     = trainData.train
        local stationName = trainData.stationName
        local etaEntry    = trainData.stationEtas and trainData.stationEtas[stationName]

        if not etaEntry then goto continuePA end

        local paEntry = getPaEntry(stationName)
        if not paEntry then goto continuePA end

        local paId      = paEntry.id
        local coords    = normalizeCoords(paEntry.coords)
        local range     = paEntry.range or 120.0

        local onStation = etaEntry.onStation == true
        local etaMs     = etaEntry.eta or 0
        local etaMin    = math.max(0, math.ceil(etaMs / 60000))
        local route     = trainData.route
        local dest      = trainData.destination or route
        local track     = trainData.track or 1

        local state, isNew = getState(trainId, paId, onStation, etaMin)

        if isNew then goto continuePA end

        if onStation then
            state.pendingOn  = (state.pendingOn  or 0) + 1
            state.pendingOff = 0
        else
            state.pendingOff = (state.pendingOff or 0) + 1
            state.pendingOn  = 0
        end

        local confirmedOn  = not state.onStation and state.pendingOn  >= STABLE_TICKS_REQUIRED
        local confirmedOff = state.onStation     and state.pendingOff >= STABLE_TICKS_REQUIRED

        if confirmedOn then
            state.onStation        = true
            state.pendingOn        = 0
            state.arrivedScheduled = false
            state.lastEtaMin       = 0

            playAnnouncement(paId, coords, range,
                buildClips('arriving', route, dest, stationName, track))

            local capturedRoute, capturedDest, capturedStation, capturedTrack =
                route, dest, stationName, track
            state.arrivedScheduled = true
            CreateThread(function()
                Wait(12000)
                if state.onStation then
                    playAnnouncement(paId, coords, range,
                        buildClips('arrived', capturedRoute, capturedDest, capturedStation, capturedTrack))
                end
            end)

        elseif confirmedOff then
            state.onStation        = false
            state.pendingOff       = 0
            state.arrivedScheduled = false
            state.lastEtaMin       = etaMin

            playAnnouncement(paId, coords, range,
                buildClips('departed', route, dest, stationName, track))
        end

        ::continuePA::
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        trainStates  = {}
        stationToPa  = nil
    end
end)