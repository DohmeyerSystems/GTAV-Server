--[[
    Prompt Sandy Halloween - prop sounds
    Rope creaks at hanging corpses, chains at cages, bubbling barrels, the house fire and ghost wails,
    plus night area sounds per map: crypt drone, sheriff radio static, university laugh, hospital whispers.
    A spot only runs while the player is near it, and only if its map's Halloween IPL is loaded.
]]

-- pure helpers + data (no natives at load) - tested by tests/propsounds_spec.lua
HalloweenProps = HalloweenProps or {}

HalloweenProps.Kinds = {
    rope   = { sounds = { 'promptsh_rope_creak' } },
    chains = { sounds = { 'promptsh_chains' } },
    toxic  = { sounds = { 'promptsh_toxic_bubble' }, loop = true },
    fire   = { sounds = { 'promptsh_fire_crackle' }, loop = true, fire = true },
    ghost  = { sounds = { 'promptsh_ghost_wail', 'promptsh_ghost_whisper' }, ghost = true },
    -- area sounds per map, night only
    drone   = { sounds = { 'promptsh_elias_drone' }, loop = true, night = true },
    static  = { sounds = { 'promptsh_radio_static' }, loop = true, night = true },
    laugh   = { sounds = { 'promptsh_amb_child_laugh' }, night = true },
    whisper = { sounds = { 'promptsh_ghost_whisper' }, night = true },
}

-- prop positions from the Halloween ymaps; ipl = nil -> always-on street decorations
local function v(x, y, z) return { x = x, y = y, z = z } end
HalloweenProps.Spots = {
    { kind = 'chains', ipl = 'sandy_halloween_apts', pos = v(1342.86, 3540.11, 37.50) },   -- torture cage
    { kind = 'rope', ipl = 'sandy_halloween_church', pos = v(1833.13, 3914.53, 35.92) },   -- hanging corpse
    { kind = 'chains', ipl = 'sandy_halloween_church', pos = v(1840.15, 3916.06, 35.87) }, -- torture cage
    { kind = 'ghost', ipl = 'sandy_halloween_church', pos = v(1846.79, 3908.14, 32.54) },  -- ghost_01
    { kind = 'ghost', ipl = 'sandy_halloween_church', pos = v(1840.15, 3916.06, 35.95) },  -- ghost_02 (in the cage)
    { kind = 'ghost', ipl = 'sandy_halloween_church', pos = v(1784.14, 3900.91, 51.15) },  -- ghost_02 (roof)
    { kind = 'rope', ipl = 'sandy_halloween_church', pos = v(1836.98, 3911.62, 36.55) },   -- hanging corpse
    { kind = 'rope', ipl = 'sandy_halloween_church', pos = v(1836.91, 3917.36, 36.55) },   -- hanging corpse
    { kind = 'rope', ipl = 'sandy_halloween_hospital', pos = v(1752.58, 3633.19, 40.17) }, -- hanging corpse
    { kind = 'ghost', ipl = 'sandy_halloween_hospital', pos = v(1755.60, 3634.42, 46.08) },-- female ghost
    { kind = 'fire', ipl = 'sandy_halloween_houses', pos = v(1434.83, 3627.77, 37.85) },   -- burning house
    { kind = 'rope', ipl = 'sandy_halloween_houses', pos = v(1826.06, 3734.14, 34.55) },   -- hanging corpse
    { kind = 'chains', ipl = 'sandy_halloween_houses', pos = v(1806.95, 3750.47, 33.76) }, -- torture cage
    { kind = 'ghost', ipl = 'sandy_halloween_houses', pos = v(1806.95, 3750.47, 33.76) },  -- ghost_01 (in the cage)
    { kind = 'rope', ipl = 'sandy_halloween_houses', pos = v(1644.85, 3643.74, 36.39) },   -- hanging corpse
    { kind = 'toxic', ipl = 'sandy_halloween_houses', pos = v(1734.84, 3858.68, 34.61) },  -- 7 toxic barrels (centre)
    { kind = 'ghost', ipl = 'sandy_halloween_university', pos = v(1531.96, 3714.66, 37.87) }, -- ghost_02
    { kind = 'ghost', ipl = 'sandy_halloween_university', pos = v(1532.88, 3712.59, 37.87) }, -- ghost_01
    { kind = 'rope', ipl = 'sandy_halloween_roads', pos = v(1695.87, 3498.18, 42.73) },    -- town-entrance arch corpse
    { kind = 'rope', ipl = 'sandy_halloween_roads', pos = v(1708.03, 3504.65, 42.84) },    -- town-entrance arch corpse
    { kind = 'rope', ipl = 'sandy_halloween_roads', pos = v(2081.03, 3739.65, 39.05) },    -- town-entrance arch corpse
    { kind = 'rope', ipl = 'sandy_halloween_roads', pos = v(2088.25, 3728.08, 39.05) },    -- town-entrance arch corpse
    -- area sounds (range = metres, overrides Config.PropSounds.Range)
    { kind = 'drone', ipl = 'sandy_halloween_church', pos = v(1826.00, 3929.50, 34.50) },  -- crypt / graves
    { kind = 'static', ipl = 'sandy_halloween_sheriff', pos = v(1828.80, 3663.30, 34.50), range = 25.0 }, -- dispatch radio
    { kind = 'laugh', ipl = 'sandy_halloween_university', pos = v(1517.30, 3688.80, 35.50) },
    { kind = 'whisper', ipl = 'sandy_halloween_hospital', pos = v(1753.00, 3637.70, 36.60) },
    -- 2026-10-06 map update
    { kind = 'chains', ipl = 'sandy_halloween_hornys', pos = v(1889.12, 3809.97, 34.22) },  -- torture cage (skeleton)
    { kind = 'chains', ipl = 'sandy_halloween_hornys', pos = v(1892.27, 3786.61, 34.04) },  -- torture cage
    { kind = 'toxic', ipl = 'sandy_halloween_marina', pos = v(1529.76, 3778.37, 34.24) },   -- 2 piles of 3 barrels (centre)
}

-- start inside range, stop only past range + 10 m so walking along the edge doesn't flap
function HalloweenProps.ShouldBeActive(dist, active, range)
    local r = range or Config.PropSounds.Range
    if active then return dist <= r + 10.0 end
    return dist <= r
end

-- one-shot spots within `radius` of each other (chained) sound as one group; loops are not grouped
function HalloweenProps.BuildClusters(spots, radius)
    local parent, idx = {}, {}
    local function find(i)
        while parent[i] ~= i do
            parent[i] = parent[parent[i]]
            i = parent[i]
        end
        return i
    end
    for i, s in ipairs(spots) do
        if not HalloweenProps.Kinds[s.kind].loop then parent[i] = i; idx[#idx + 1] = i end
    end
    for a = 1, #idx do
        for b = a + 1, #idx do
            local p, q = spots[idx[a]].pos, spots[idx[b]].pos
            local dx, dy, dz = p.x - q.x, p.y - q.y, p.z - q.z
            if dx * dx + dy * dy + dz * dz <= radius * radius then parent[find(idx[a])] = find(idx[b]) end
        end
    end
    local byRoot, out = {}, {}
    for _, i in ipairs(idx) do
        local r = find(i)
        if not byRoot[r] then byRoot[r] = { members = {} }; out[#out + 1] = byRoot[r] end
        table.insert(byRoot[r].members, i)
    end
    return out
end

-- group rhythm: idle -> burst (2-3 sounds, 2-4 s apart, starting 1-3 s after arriving) -> ambient
-- (one sound every 15-25 s). A quick return (< ReburstAfter) skips the burst.
function HalloweenProps.NewClusterState()
    return { phase = 'idle', nextAt = 0, burstLeft = 0, lastBurstAt = nil, lastMember = nil }
end

local function ambientGapMs()
    local g = Config.PropSounds.AmbientGap
    return math.random(g[1] * 1000, g[2] * 1000)
end

-- true when the group should play now (does not consume it - see ClusterFired)
function HalloweenProps.ClusterDue(cs, now, near)
    if not near then
        cs.phase = 'idle'
        return false
    end
    if cs.phase == 'idle' then
        local c = Config.PropSounds
        if not cs.lastBurstAt or now - cs.lastBurstAt >= c.ReburstAfter * 1000 then
            cs.phase = 'burst'
            cs.burstLeft = math.random(c.BurstMin, c.BurstMax)
            cs.nextAt = now + math.random(1000, 3000)
            cs.lastBurstAt = now
        else
            cs.phase = 'ambient'
            cs.nextAt = now + ambientGapMs()
        end
    end
    return now >= cs.nextAt
end

function HalloweenProps.ClusterFired(cs, now)
    if cs.phase == 'burst' then
        cs.burstLeft = cs.burstLeft - 1
        if cs.burstLeft > 0 then
            cs.nextAt = now + math.random(2000, 4000)
            return
        end
        cs.phase = 'ambient'
    end
    cs.nextAt = now + ambientGapMs()
end

function HalloweenProps.ClusterStep(cs, now, near)
    if HalloweenProps.ClusterDue(cs, now, near) then
        HalloweenProps.ClusterFired(cs, now)
        return true
    end
    return false
end

-- groups never overlap: at least MinSpacing seconds between any two prop sounds
local lastPropSoundAt = -math.huge
function HalloweenProps.ResetSpacing() lastPropSoundAt = -math.huge end
function HalloweenProps.TrySpacing(now)
    if now - lastPropSoundAt < Config.PropSounds.MinSpacing * 1000 then return false end
    lastPropSoundAt = now
    return true
end

-- ghosts follow the night-only ghost models, the fire its 01:00-03:00 model, area sounds the night,
-- props always sound
function HalloweenProps.KindActiveAt(kind, hour)
    local k, c = HalloweenProps.Kinds[kind], Config.PropSounds
    if k.ghost then return HalloweenAudio.InHourWindow(hour, c.GhostFrom, c.GhostTo) end
    if k.fire then return HalloweenAudio.InHourWindow(hour, Config.HousesFire.From, Config.HousesFire.To) end
    if k.night then return HalloweenAudio.InHourWindow(hour, c.NightFrom, c.NightTo) end
    return true
end

-- runtime: spot index -> { speaker, soundId (loops) }
local running = {}
local clusters = HalloweenProps.BuildClusters(HalloweenProps.Spots, Config.PropSounds.ClusterRadius)
for _, c in ipairs(clusters) do c.state = HalloweenProps.NewClusterState() end

-- director hook: is any Halloween prop near the player right now?
function HalloweenProps.AnyNear()
    return next(running) ~= nil
end

-- (re)start a loop on its own sound id so it can be stopped; -1 = no free id, retried next tick
local function playLoop(state, sound)
    if state.soundId then
        StopSound(state.soundId)
        ReleaseSoundId(state.soundId)
    end
    local id = GetSoundId()
    state.soundId = id ~= -1 and id or nil
    if state.soundId then
        PlaySoundFromEntity(state.soundId, sound, state.speaker, HalloweenAudio.Set, false, 0)
    end
end

local function start(i, spot)
    local p = spot.pos
    local speaker = HalloweenAudio.SpawnSpeaker(vector3(p.x, p.y, p.z))
    if speaker == 0 then return end -- model not loaded yet; the next tick tries again
    local state = { speaker = speaker }
    HalloweenAudio.LoadBank()
    local kind = HalloweenProps.Kinds[spot.kind]
    if kind.loop then playLoop(state, kind.sounds[1]) end
    running[i] = state
end

local function stop(i)
    local state = running[i]
    if state.soundId then
        StopSound(state.soundId)
        ReleaseSoundId(state.soundId)
    end
    if DoesEntityExist(state.speaker) then DeleteEntity(state.speaker) end
    HalloweenAudio.ReleaseBank()
    running[i] = nil
end

CreateThread(function()
    if not Config.PropSounds.Enabled then return end
    while true do
        Wait(1000)
        local me = GetEntityCoords(PlayerPedId())
        local hour = GetClockHours()
        for i, spot in ipairs(HalloweenProps.Spots) do
            local p = spot.pos
            local want = HalloweenProps.ShouldBeActive(#(me - vector3(p.x, p.y, p.z)), running[i] ~= nil, spot.range)
                and (not spot.ipl or IsIplActive(spot.ipl))
                and HalloweenProps.KindActiveAt(spot.kind, hour)
            if want and not running[i] then
                start(i, spot)
            elseif not want and running[i] then
                stop(i)
            end
            local state = running[i]
            local kind = HalloweenProps.Kinds[spot.kind]
            if state and kind.loop then
                -- a loop that failed to start (bank not ready yet) or got cut restarts here
                if not state.soundId or HasSoundFinished(state.soundId) then playLoop(state, kind.sounds[1]) end
            end
        end

        -- one-shot groups: burst on arrival, then a steady rhythm; never the same prop twice in a row
        local now = GetGameTimer()
        for _, c in ipairs(clusters) do
            local live = {}
            for _, i in ipairs(c.members) do if running[i] then live[#live + 1] = i end end
            if HalloweenProps.ClusterDue(c.state, now, #live > 0) and HalloweenProps.TrySpacing(now) then
                HalloweenProps.ClusterFired(c.state, now)
                local pool = {}
                for _, i in ipairs(live) do if #live == 1 or i ~= c.state.lastMember then pool[#pool + 1] = i end end
                local pick = pool[math.random(#pool)]
                c.state.lastMember = pick
                local sounds = HalloweenProps.Kinds[HalloweenProps.Spots[pick].kind].sounds
                HalloweenAudio.Play(sounds[math.random(#sounds)], running[pick].speaker)
            end
        end

    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for i in pairs(running) do stop(i) end
end)
