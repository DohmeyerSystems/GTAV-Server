-- ════════════════════════════════════════════════════════════════════════════
--  POINTS   (OPEN FILE — client)
--  Proximity areas with ONE shared 500 ms scan thread for all of them, so the
--  resource idles at ~0.00 ms.
--    Points.new{ coords, distance }                        sphere
--    Points.new{ coords, size = vec3, rotation = deg }      rotated box (like a target box zone)
--    callbacks:  onEnter(p)  onExit(p)  nearby(p)   — nearby runs EVERY FRAME, only while inside
--    Points.remove(p)                                      fires onExit if the player is inside
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

Points = {}

local points, nextId, scanning = {}, 1, false

local function isInside(p, pos)
    if not p.size then return #(pos - p.coords) <= p.distance end
    local d = pos - p.coords
    local r = math.rad(-(p.rotation or 0.0))
    local lx = d.x * math.cos(r) - d.y * math.sin(r)
    local ly = d.x * math.sin(r) + d.y * math.cos(r)
    return math.abs(lx) <= p.size.x / 2 and math.abs(ly) <= p.size.y / 2 and math.abs(d.z) <= p.size.z / 2
end

local function leave(p)
    if not p.inside then return end
    p.inside = false
    if p.onExit then
        local ok, err = pcall(p.onExit, p)
        if not ok then PILLBOX.error('points', 'onExit: %s', tostring(err)) end
    end
end

-- Per-frame while inside: runs nearby() and detects the exit without waiting for the scan.
local function runNearby(p)
    CreateThread(function()
        while p.inside and points[p.id] do
            if not isInside(p, GetEntityCoords(PlayerPedId())) then leave(p) break end
            local ok, err = pcall(p.nearby, p)
            if not ok then PILLBOX.error('points', 'nearby: %s', tostring(err)) break end
            Wait(0)
        end
    end)
end

local function enter(p)
    p.inside = true
    if p.onEnter then
        local ok, err = pcall(p.onEnter, p)
        if not ok then PILLBOX.error('points', 'onEnter: %s', tostring(err)) end
    end
    if p.nearby then runNearby(p) end
end

local function scan()
    if scanning then return end
    scanning = true
    CreateThread(function()
        while next(points) do
            local pos = GetEntityCoords(PlayerPedId())
            for _, p in pairs(points) do
                local now = isInside(p, pos)
                if now and not p.inside then enter(p)
                elseif not now and p.inside then leave(p) end
            end
            Wait(500)
        end
        scanning = false
    end)
end

function Points.new(opts)
    local p = {
        id = nextId, coords = opts.coords, distance = opts.distance,
        size = opts.size, rotation = opts.rotation,
        onEnter = opts.onEnter, onExit = opts.onExit, nearby = opts.nearby,
        inside = false,
    }
    nextId = nextId + 1
    points[p.id] = p
    scan()
    return p
end

function Points.remove(p)
    if not p or not points[p.id] then return end
    points[p.id] = nil
    leave(p)
end
