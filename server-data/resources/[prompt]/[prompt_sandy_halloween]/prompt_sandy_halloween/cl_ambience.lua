--[[
    Prompt Sandy Halloween - ambience helpers + midnight church bell
    The distant night sounds are scheduled by the scare director (cl_director.lua).
    The bell tolls at midnight (synced game clock, so everyone in Sandy hears it together).
]]

HalloweenAmbience = HalloweenAmbience or {}

local CHURCH_IPL = 'sandy_halloween_church' -- the bell needs the church map

-- one sound from a hidden speaker at coords, held long enough to finish
function HalloweenAmbience.PlayAt(sound, coords, holdMs)
    local bank = HalloweenAudio.BankFor(sound)
    local speaker = HalloweenAudio.SpawnSpeaker(coords)
    HalloweenAudio.LoadBank(bank)
    HalloweenAudio.Play(sound, speaker)
    Wait(holdMs)
    if DoesEntityExist(speaker) then DeleteEntity(speaker) end
    HalloweenAudio.ReleaseBank(bank)
end

-- for other resources (Murder of 8 plays its scare sounds through our bank): one bank sound in 3D,
-- local to this client. 'footsteps' or 'promptsh_footsteps'. Returns true when accepted; the sound
-- runs on its own thread so the caller never waits. Unknown sound -> false (caller plays its own).
exports('PlayAt', function(sound, x, y, z, holdMs)
    sound = HalloweenSoundTest.Resolve(sound)
    if not sound then return false end
    CreateThread(function() HalloweenAmbience.PlayAt(sound, vector3(x, y, z), holdMs or 6000) end)
    return true
end)

-- from a ped/object this client owns (a scare figure): a hidden speaker rides along with it while it
-- exists and stays where it was once it is deleted, so a scream does not die with the ped (sounds
-- played on the entity itself stop the moment the entity goes).
exports('PlayFromEntity', function(sound, entity, holdMs)
    sound = HalloweenSoundTest.Resolve(sound)
    if not sound then return false end
    CreateThread(function()
        if not DoesEntityExist(entity) then return end
        local bank = HalloweenAudio.BankFor(sound)
        local speaker = HalloweenAudio.SpawnSpeaker(GetEntityCoords(entity))
        HalloweenAudio.LoadBank(bank)
        if speaker ~= 0 then HalloweenAudio.Play(sound, speaker) end
        local stopAt = GetGameTimer() + (holdMs or 6000)
        while GetGameTimer() < stopAt do
            Wait(50)
            if speaker ~= 0 and DoesEntityExist(entity) then
                local c = GetEntityCoords(entity)
                SetEntityCoordsNoOffset(speaker, c.x, c.y, c.z, false, false, false)
            end
        end
        if DoesEntityExist(speaker) then DeleteEntity(speaker) end
        HalloweenAudio.ReleaseBank(bank)
    end)
    return true
end)

local function ringBell()
    if HalloweenDirector then HalloweenDirector.PeakNow() end
    local p = Config.Ambience.BellPosition
    local speaker = HalloweenAudio.SpawnSpeaker(vector3(p.x, p.y, p.z))
    HalloweenAudio.LoadBank()
    for i = 1, 3 do -- three slow tolls
        HalloweenAudio.Play('promptsh_amb_bell', speaker)
        if i < 3 then Wait(4000) end
    end
    Wait(7000)
    if DoesEntityExist(speaker) then DeleteEntity(speaker) end
    HalloweenAudio.ReleaseBank()
end

-- church bell at midnight
CreateThread(function()
    if not Config.Ambience.Bell then return end
    local armed = true
    while true do
        Wait(1000)
        local fire
        fire, armed = HalloweenAudio.ClockTick(GetClockHours(), GetClockMinutes(), armed, 0, 0)
        if fire and IsIplActive(CHURCH_IPL)
            and HalloweenAudio.InZones(GetEntityCoords(PlayerPedId()), Config.Ambience.Zones) then
            CreateThread(ringBell)
        end
    end
end)

-- dev: hear the bell right away
if Config.TestCommands then
    RegisterCommand('hbell', function() ringBell() end, false)
end
