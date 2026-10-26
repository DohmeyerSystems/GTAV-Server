--[[
    Prompt Sandy Halloween - scare director
    One brain per player decides what plays and when, so the sounds never pile up or repeat.
    Tension (0-100) builds at night on foot - faster when alone, near Halloween props or standing
    still - and drains in vehicles, in daytime and outside the zones.
      low  -> far sounds (80-150 m)            every 25-45 s
      mid  -> nearer sounds (30-80 m)          every 20-35 s
      high -> something close to you, then 60-90 s of 'quiet' with only far sounds (release)
    The prop sounds (cl_propsounds.lua) are their own system and keep playing regardless.
    Loch Ness roars, the midnight bell, the 3:11 knocks and the screamer count as peaks too.
    Everything here is client-only: nobody else hears it.
]]

-- pure helpers + data (no natives at load) - tested by tests/director_spec.lua
HalloweenDirector = HalloweenDirector or {}
local D = HalloweenDirector

D.state = { tension = 0, quietUntil = 0, nextEventAt = 0 }

D.Pools = {
    far = { 'promptsh_amb_owl', 'promptsh_amb_coyotes', 'promptsh_amb_wind_chimes',
            'promptsh_amb_music_box', 'promptsh_amb_howl', 'promptsh_amb_whistle' },
    mid = { 'promptsh_amb_door_slam', 'promptsh_amb_dog_whimper', 'promptsh_amb_woman_sob',
            'promptsh_amb_metal_creak', 'promptsh_amb_glass_break', 'promptsh_amb_scream' },
    high = { 'promptsh_footsteps', 'promptsh_amb_child_laugh', 'promptsh_ghost_whisper',
             'promptsh_ghost_wail', 'promptsh_amb_music_box' },
}

local INTENSITY_RISE = { calm = 0.6, normal = 1.0, intense = 1.5 }
local INTENSITY_GAP = { calm = 1.5, normal = 1.0, intense = 0.7 }

-- ctx = { active, alone, nearProps, still, quiet }; dt in seconds. Holds during the quiet after a
-- peak, otherwise the next event after the quiet would be another peak (the "peak loop").
function D.UpdateTension(t, ctx, dt)
    local c = Config.Director
    if not ctx.active then return math.max(0, t - c.Decay * dt) end
    if ctx.quiet then return t end
    local r = c.Rise
    local rate = r.base + (ctx.alone and r.alone or 0) + (ctx.nearProps and r.props or 0) + (ctx.still and r.still or 0)
    return math.min(100, t + rate * (INTENSITY_RISE[c.Intensity] or 1.0) * dt)
end

function D.LayerFor(t)
    if t < 40 then return 'low' end
    if t < 75 then return 'mid' end
    return 'high'
end

function D.GapMs(layer)
    local g = Config.Director.Gaps[layer]
    return math.floor(math.random(g[1] * 1000, g[2] * 1000) * (INTENSITY_GAP[Config.Director.Intensity] or 1.0))
end

-- shuffle bag: every item once before any repeat, never the same item twice in a row
function D.NewBag(items)
    return { items = items, left = {}, last = nil }
end

function D.Draw(bag)
    if #bag.left == 0 then
        local l = {}
        for i, v in ipairs(bag.items) do l[i] = v end
        for i = #l, 2, -1 do
            local j = math.random(i)
            l[i], l[j] = l[j], l[i]
        end
        if #l > 1 and l[#l] == bag.last then l[#l], l[1] = l[1], l[#l] end -- next draw comes from the end
        bag.left = l
    end
    local s = table.remove(bag.left)
    bag.last = s
    return s
end

-- a direction (radians) at least 60 degrees away from the previous one
function D.PickAngle(last)
    if not last then return math.random() * 2 * math.pi end
    return (last + math.rad(60) + math.random() * math.rad(240)) % (2 * math.pi)
end

function D.Peak(now)
    local q = Config.Director.QuietAfterPeak
    local m = INTENSITY_GAP[Config.Director.Intensity] or 1.0
    local f = Config.Director.QuietFarGap
    D.state.tension = Config.Director.ReleaseTension
    D.state.quietUntil = math.max(D.state.quietUntil or 0, now + math.floor(math.random(q[1] * 1000, q[2] * 1000) * m))
    D.state.nextQuietAt = now + math.random(f[1] * 1000, f[2] * 1000) -- first far sound well into the quiet
end

-- one director tick (1 s): returns the layer to play now, or nil
function D.Step(S, ctx, now)
    if ctx.active and not S.wasActive then -- just got out of the car / night started: not instantly
        S.nextEventAt = math.max(S.nextEventAt, now + math.random(20000, 60000))
    end
    S.wasActive = ctx.active
    ctx.quiet = now < S.quietUntil
    S.tension = D.UpdateTension(S.tension, ctx, 1.0)
    if not ctx.active then return nil end
    if ctx.quiet then -- after a scare: no close/near sounds, but the night never goes dead silent
        if now >= (S.nextQuietAt or 0) then
            local f = Config.Director.QuietFarGap
            S.nextQuietAt = now + math.random(f[1] * 1000, f[2] * 1000)
            S.nextEventAt = math.max(S.nextEventAt, now + 15000) -- no event right after it when the quiet ends
            return 'low'
        end
        return nil
    end
    if now < S.nextEventAt then return nil end
    local layer = D.LayerFor(S.tension)
    S.nextEventAt = now + D.GapMs(layer)
    if layer == 'high' then D.Peak(now) end
    return layer
end

-- for the other modules (roar, bell, knocks, screamer)
function D.PeakNow()
    D.Peak(GetGameTimer())
end

-- Murder of 8 (the detective story) runs its own scare director for a player who is on the case;
-- ours steps back for them so the two never pile up. Prop sounds, knocks, Loch Ness and the bell
-- carry on. Asked once a second; false when the resource is off or has no such export.
function D.Investigating()
    if GetResourceState('murder_of_8') ~= 'started' then return false end
    local ok, v = pcall(function() return exports.murder_of_8:IsInvestigating() end)
    return ok and v == true
end

-- runtime ---------------------------------------------------------------------------------------

local bags = { far = D.NewBag(D.Pools.far), mid = D.NewBag(D.Pools.mid), high = D.NewBag(D.Pools.high) }
local lastAngle

local function isAlone(me)
    local myId = PlayerId()
    for _, pid in ipairs(GetActivePlayers()) do
        if pid ~= myId and #(GetEntityCoords(GetPlayerPed(pid)) - me) < 30.0 then return false end
    end
    return true
end

local function distances(key, outside)
    local d = Config.Director.Distances[key]
    if outside then
        local s = Config.Director.OutsideScale
        return { d[1] * s, d[2] * s }
    end
    return d
end

local function around(me, dist)
    lastAngle = D.PickAngle(lastAngle)
    local d = dist[1] + math.random() * (dist[2] - dist[1])
    return me + vector3(math.cos(lastAngle) * d, math.sin(lastAngle) * d, 0.0)
end

local function playEvent(layer, outside)
    local ped = PlayerPedId()
    local me = GetEntityCoords(ped)
    if layer ~= 'high' then
        local pool, key = (layer == 'low') and bags.far or bags.mid, (layer == 'low') and 'far' or 'mid'
        HalloweenAmbience.PlayAt(D.Draw(pool), around(me, distances(key, outside)), 9000)
    else
        local s = D.Draw(bags.high)
        local footstepsOk = Config.Situations.Enabled and Config.Situations.Footsteps.Enabled
            and GetInteriorFromEntity(ped) == 0
        if s == 'promptsh_footsteps' and not footstepsOk then s = D.Draw(bags.high) end -- indoors: next one
        if s == 'promptsh_footsteps' and footstepsOk then
            HalloweenSituations.Footsteps()
        elseif s ~= 'promptsh_footsteps' then
            HalloweenAmbience.PlayAt(s, around(me, Config.Director.Distances.close), 6000)
        end
    end
end

CreateThread(function()
    local c = Config.Director
    if not c.Enabled then return end
    D.state.nextEventAt = GetGameTimer() + 30000 -- nothing in the first 30 s after joining
    local stillFor = 0
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        local me = GetEntityCoords(ped)
        local night = HalloweenAudio.InHourWindow(GetClockHours(), c.NightFrom, c.NightTo)
        local inSandy = HalloweenAudio.InZones(me, Config.Ambience.Zones)
        local outside = not inSandy and HalloweenAudio.InZones(me, Config.Ambience.OutsideZones)
        local onFoot = not IsPedInAnyVehicle(ped, false)
        stillFor = GetEntitySpeed(ped) < 0.3 and stillFor + 1 or 0

        local ctx = {
            active = night and onFoot and (inSandy or outside) and not IsEntityDead(ped) and not D.Investigating(),
            alone = isAlone(me),
            nearProps = HalloweenProps.AnyNear(),
            still = stillFor >= 5,
        }
        local layer = D.Step(D.state, ctx, GetGameTimer())
        if layer then
            CreateThread(function() playEvent(layer, outside) end)
        end
    end
end)

-- dev: /hambience [low|mid|high] plays one event now, /htension shows the current state
if Config.TestCommands then
    RegisterCommand('hambience', function(_, args)
        local layer = (args[1] == 'mid' or args[1] == 'high') and args[1] or 'low'
        playEvent(layer, false)
    end, false)
    RegisterCommand('htension', function()
        local S = D.state
        print(('^3[director] tension %.0f (%s), quiet for %ds, next event in %ds%s^7'):format(S.tension,
            D.LayerFor(S.tension), math.max(0, (S.quietUntil - GetGameTimer()) // 1000),
            math.max(0, (S.nextEventAt - GetGameTimer()) // 1000),
            D.Investigating() and ', yielding to Murder of 8' or ''))
    end, false)
end
