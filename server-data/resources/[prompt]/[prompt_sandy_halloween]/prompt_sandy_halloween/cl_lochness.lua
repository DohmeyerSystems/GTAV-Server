--[[
    Prompt Sandy Halloween - Loch Ness (client)
    The server picks the moment (sv_lochness.lua); everyone hears the same roar from the monster.
    Roars: town-wide (60x rolloff in the sound data). Idle growls: local, near the lake only (25x).
]]

local MARINA_IPL = 'sandy_halloween_marina' -- the monster prop lives in this IPL (beaches map)

-- pure helpers (no natives) - tested by tests/lochness_spec.lua
HalloweenLochness = HalloweenLochness or {}

-- night window may wrap midnight (21 -> 5)
function HalloweenLochness.IsNight(hour)
    return HalloweenAudio.InHourWindow(hour, Config.Lochness.NightFrom, Config.Lochness.NightTo)
end

function HalloweenLochness.NextIdleMs()
    return math.random(Config.Lochness.IdleMinSeconds * 1000, Config.Lochness.IdleMaxSeconds * 1000)
end

-- idle growl 1..15, never the previous one
function HalloweenLochness.PickIdle(last)
    if not last then return math.random(1, 15) end
    local g = math.random(1, 14)
    if g >= last then g = g + 1 end
    return g
end

local function playFromMonster(sound, holdMs)
    local p = Config.Lochness.Position
    local speaker = HalloweenAudio.SpawnSpeaker(vector3(p.x, p.y, p.z))
    HalloweenAudio.LoadBank('lochness')
    HalloweenAudio.Play(sound, speaker)
    Wait(holdMs)
    if DoesEntityExist(speaker) then DeleteEntity(speaker) end
    HalloweenAudio.ReleaseBank('lochness')
end

-- roar 1..6 from the server; force = test command (ignores the night window)
RegisterNetEvent('prompt_halloween:lochness', function(clip, force)
    if not IsIplActive(MARINA_IPL) then return end
    if not force and not HalloweenLochness.IsNight(GetClockHours()) then return end
    if HalloweenDirector then HalloweenDirector.PeakNow() end -- the roar is the scare; quiet after it
    playFromMonster(('promptsh_lochness_%02d'):format(clip), 10000) -- longest roar is 8 s
end)

-- idle growls/breaths at night, only for players near the lake (sound data: ~250 m range)
CreateThread(function()
    if not Config.Lochness.Enabled then return end
    local last
    while true do
        Wait(HalloweenLochness.NextIdleMs())
        local p = Config.Lochness.Position
        local near = #(GetEntityCoords(PlayerPedId()) - vector3(p.x, p.y, p.z)) <= Config.Lochness.IdleHearRange
        local quiet = HalloweenDirector and GetGameTimer() < HalloweenDirector.state.quietUntil
        if near and not quiet and IsIplActive(MARINA_IPL) and HalloweenLochness.IsNight(GetClockHours()) then
            last = HalloweenLochness.PickIdle(last)
            playFromMonster(('promptsh_lochness_idle_%02d'):format(last), 6000) -- longest growl ~4 s
        end
    end
end)

-- /hlochness args -> sound name: {} = random roar, {'4'} = roar 4, {'idle'} = random growl,
-- {'idle','12'} = growl 12, anything out of range = nil
function HalloweenLochness.TestSound(args)
    if args[1] == 'idle' then
        local n = tonumber(args[2]) or math.random(1, 15)
        if n < 1 or n > 15 or n % 1 ~= 0 then return nil end
        return ('promptsh_lochness_idle_%02d'):format(n)
    end
    local n = args[1] == nil and math.random(1, 6) or tonumber(args[1])
    if not n or n < 1 or n > 6 or n % 1 ~= 0 then return nil end
    return ('promptsh_lochness_%02d'):format(n)
end

-- dev: hear a roar/growl from the monster's spot right now (only you; ignores night and IPL)
if Config.TestCommands then
    RegisterCommand('hlochness', function(_, args)
        local sound = HalloweenLochness.TestSound(args)
        if not sound then
            print('^3usage: /hlochness [1-6]  |  /hlochness idle [1-15]^7')
            return
        end
        print(('^2[hlochness] %s from the monster^7'):format(sound))
        playFromMonster(sound, 10000)
    end, false)
end
