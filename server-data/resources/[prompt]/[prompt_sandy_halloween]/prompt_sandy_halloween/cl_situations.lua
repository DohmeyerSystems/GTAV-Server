--[[
    Prompt Sandy Halloween - situations
    Night, inside Sandy, only the player it happens to hears it:
      - footsteps on the dirt a few metres behind you (played by the director at peak tension)
      - screamer: once per night, a scream right behind you a few seconds after entering
        the root cellar, the church or the hospital
]]

-- pure helpers (no natives at load) - tested by tests/situations_spec.lua
HalloweenSituations = HalloweenSituations or {}

local SCREAMS = { 'promptsh_scream_gta', 'promptsh_scream_el' }

-- one night runs from the evening to the next morning (hours before noon belong to the previous date)
function HalloweenSituations.NightKey(day, month, hour)
    if hour < 12 then day = day - 1 end
    return month .. ':' .. day
end

function HalloweenSituations.PickScream()
    return SCREAMS[math.random(#SCREAMS)]
end

function HalloweenSituations.ScreamDelayMs()
    local d = Config.Situations.Screamer.DelaySeconds
    return math.random(d[1] * 1000, d[2] * 1000)
end

local function isNight()
    local c = Config.Situations
    return HalloweenAudio.InHourWindow(GetClockHours(), c.NightFrom, c.NightTo)
end

-- hashes from natives can come back signed; compare them unsigned
local function u32(h) return h & 0xFFFFFFFF end

-- one sound from `dist` metres behind the player, at foot height
local function playBehind(sound, dist, holdMs)
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped) - GetEntityForwardVector(ped) * dist - vector3(0.0, 0.0, 0.9)
    local speaker = HalloweenAudio.SpawnSpeaker(pos)
    HalloweenAudio.LoadBank()
    HalloweenAudio.Play(sound, speaker)
    Wait(holdMs)
    if DoesEntityExist(speaker) then DeleteEntity(speaker) end
    HalloweenAudio.ReleaseBank()
end

local function footsteps()
    playBehind('promptsh_footsteps', Config.Situations.Footsteps.Distance, 8000)
end
HalloweenSituations.Footsteps = footsteps -- played by the director at peak tension

local function scream()
    playBehind(HalloweenSituations.PickScream(), 1.0, 3000)
end

-- screamer: once per night, a few seconds after entering one of the interiors
CreateThread(function()
    local c = Config.Situations
    if not (c.Enabled and c.Screamer.Enabled) then return end
    local targets = {}
    for _, name in ipairs(c.Screamer.Interiors) do targets[u32(GetHashKey(name))] = true end
    local screamedNight
    while true do
        Wait(1000)
        local interior = GetInteriorFromEntity(PlayerPedId())
        if interior ~= 0 and isNight() then
            local _, nameHash = GetInteriorLocationAndNamehash(interior)
            local night = HalloweenSituations.NightKey(GetClockDayOfMonth(), GetClockMonth(), GetClockHours())
            if targets[u32(nameHash)] and screamedNight ~= night then
                Wait(HalloweenSituations.ScreamDelayMs())
                if GetInteriorFromEntity(PlayerPedId()) == interior then -- still inside
                    screamedNight = night
                    if HalloweenDirector then HalloweenDirector.PeakNow() end
                    scream()
                end
            end
        end
    end
end)

-- dev: hear them right away (ignore night/zone)
if Config.TestCommands then
    RegisterCommand('hfootsteps', function() footsteps() end, false)
    RegisterCommand('hscreamer', function() scream() end, false)
end
