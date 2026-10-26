--[[
    Prompt Sandy Halloween - shared helpers for playing bank sounds in 3D
    Sounds play FROM AN ENTITY: coordinate-only sounds ignore walls, entity sounds get muffled.
]]

-- two banks: a script bank must fit one PC wave slot (ambient_script_slot = 4,267,152 bytes),
-- so the Loch Ness roars/growls live in their own bank, loaded only when the monster sounds
HalloweenAudio = {
    Banks = {
        main = 'promptsh_halloween/promptsh_sounds',
        lochness = 'promptsh_halloween/promptsh_lochness',
    },
    Set = 'promptsh_soundset',
}

local SPEAKER_MODEL = 'prop_golf_ball'
local bankUsers, bankReady = {}, {}   -- per bank key

-- pure helpers (no natives) - tested by tests/audio_spec.lua

-- in-game hour window, may wrap midnight (22 -> 4 = 22:00-03:59)
function HalloweenAudio.InHourWindow(hour, from, to)
    if from > to then return hour >= from or hour < to end
    return hour >= from and hour < to
end

-- fires once when the clock shows atHour:atMinute; armed again once the hour has passed
function HalloweenAudio.ClockTick(hour, minute, armed, atHour, atMinute)
    if hour ~= atHour then return false, true end
    if armed and minute == atMinute then return true, false end
    return false, armed
end

-- which bank a sound is in
function HalloweenAudio.BankFor(sound)
    if sound:find('^promptsh_lochness') then return 'lochness' end
    return 'main'
end

function HalloweenAudio.InZones(coords, zones)
    local zone = GetNameOfZone(coords.x, coords.y, coords.z)
    for _, z in ipairs(zones) do
        if zone == z then return true end
    end
    return false
end

-- invisible, frozen, collision-less local prop to play sounds from (0 if the model failed to load)
function HalloweenAudio.SpawnSpeaker(coords)
    local model = GetHashKey(SPEAKER_MODEL)
    RequestModel(model)
    local deadline = GetGameTimer() + 2000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(0) end
    local obj = CreateObjectNoOffset(model, coords.x, coords.y, coords.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityVisible(obj, false, false)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    return obj
end

-- ref-counted per bank so one sound releasing it can't cut another one still playing.
-- Requested once while held (no 2 s re-poll per sound). RequestScriptAudioBank can report
-- false negatives, so callers play anyway. key = 'main' (default) or 'lochness'.
function HalloweenAudio.LoadBank(key)
    key = key or 'main'
    bankUsers[key] = (bankUsers[key] or 0) + 1
    if bankReady[key] then return true end
    local deadline = GetGameTimer() + 2000
    while not RequestScriptAudioBank(HalloweenAudio.Banks[key], false) do
        if GetGameTimer() > deadline then return false end
        Wait(0)
    end
    bankReady[key] = true
    return true
end

function HalloweenAudio.ReleaseBank(key)
    key = key or 'main'
    bankUsers[key] = math.max((bankUsers[key] or 0) - 1, 0)
    if bankUsers[key] == 0 then
        ReleaseNamedScriptAudioBank(HalloweenAudio.Banks[key])
        bankReady[key] = false
    end
end

function HalloweenAudio.Play(sound, entity)
    PlaySoundFromEntity(-1, sound, entity, HalloweenAudio.Set, false, 0)
end
