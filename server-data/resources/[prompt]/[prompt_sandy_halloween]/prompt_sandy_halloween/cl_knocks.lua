--[[
    Prompt Sandy Halloween - 3:11 knocks
    At 03:11 (in-game) every player inside Sandy hears three slow knocks nearby.
    Speaker/bank helpers: cl_audio.lua (HalloweenAudio).
]]

-- pure helpers (no natives) - tested by tests/knocks_spec.lua
HalloweenKnocks = {}

-- armed = not yet fired this night; re-arms once the hour has passed
function HalloweenKnocks.ClockTick(hour, minute, armed)
    return HalloweenAudio.ClockTick(hour, minute, armed, Config.Knocks.Hour, Config.Knocks.Minute)
end

-- random door knock 1..3, never the same as the previous one
function HalloweenKnocks.PickVariant(last)
    if not last then return math.random(1, 3) end
    local v = math.random(1, 2)
    if v >= last then v = v + 1 end
    return v
end

function HalloweenKnocks.Gap()
    return math.random(1200, 1600)
end

local function debugPrint(msg)
    if Config.Knocks.Debug then print('^3[Prompt Halloween] ' .. msg .. '^7') end
end

-- nearest wall/door around the player (8 rays at chest height), nil in the open
local function findKnockSpot(ped)
    local origin = GetEntityCoords(ped) + vector3(0.0, 0.0, 0.5)
    local best, bestDist
    for i = 0, 7 do
        local a = math.rad(i * 45.0)
        local dir = vector3(math.cos(a), math.sin(a), 0.0)
        local target = origin + dir * Config.Knocks.SearchRadius
        -- 17 = world (1) + objects (16, doors are objects)
        local ray = StartExpensiveSynchronousShapeTestLosProbe(origin.x, origin.y, origin.z,
            target.x, target.y, target.z, 17, ped, 4)
        local _, hit, endCoords = GetShapeTestResult(ray)
        if hit and hit ~= 0 then
            local d = #(endCoords - origin)
            if not bestDist or d < bestDist then
                best, bestDist = endCoords - dir * 0.15, d
            end
        end
    end
    return best
end

local playing = false

local function playKnocks()
    if playing then return end
    playing = true

    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    local speaker, ownSpeaker, under
    if veh ~= 0 then
        speaker = veh
    else
        local spot = findKnockSpot(ped)
        if not spot then
            spot = GetEntityCoords(ped) - vector3(0.0, 0.0, 2.0) -- ~1 m under the ground
            under = true
        end
        speaker, ownSpeaker = HalloweenAudio.SpawnSpeaker(spot), true
    end

    if HalloweenDirector then HalloweenDirector.PeakNow() end -- knocks are the scare: director goes quiet
    local bankOk = HalloweenAudio.LoadBank()
    debugPrint(('knocks: bank %s, %s'):format(bankOk and 'loaded' or 'NOT reported loaded (playing anyway)',
        veh ~= 0 and 'vehicle' or (under and 'underground' or 'wall')))

    local last
    for i = 1, 3 do
        if not DoesEntityExist(speaker) then break end
        local sound
        if under then
            sound = 'promptsh_knock_under'
        else
            last = HalloweenKnocks.PickVariant(last)
            sound = ('promptsh_knock_%02d'):format(last)
        end
        HalloweenAudio.Play(sound, speaker)
        if i < 3 then Wait(HalloweenKnocks.Gap()) end
    end

    Wait(1500) -- let the last knock ring out
    if ownSpeaker and DoesEntityExist(speaker) then DeleteEntity(speaker) end
    HalloweenAudio.ReleaseBank()
    playing = false
end

CreateThread(function()
    if not Config.Knocks.Enabled then return end
    local armed = true
    while true do
        Wait(1000)
        local fire
        fire, armed = HalloweenKnocks.ClockTick(GetClockHours(), GetClockMinutes(), armed)
        if fire and HalloweenAudio.InZones(GetEntityCoords(PlayerPedId()), Config.Knocks.Zones) then
            CreateThread(playKnocks)
        end
    end
end)

-- test command (sv_knocks.lua) - plays right away, ignores time and zone
RegisterNetEvent('prompt_halloween:knock', function()
    CreateThread(playKnocks)
end)
