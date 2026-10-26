-- ════════════════════════════════════════════════════════════════════════════
--  POINTS (OPEN, client) — proximity enter/exit with ONE 500 ms scan thread.
--  This is the whole reason the resource idles at 0.00 ms: nothing else runs.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

Points = {}
local points, nextId = {}, 1
local running = false

local function ensureThread()
    if running then return end
    running = true
    CreateThread(function()
        while next(points) do
            local pos = GetEntityCoords(PlayerPedId())
            for _, p in pairs(points) do
                local d = #(pos - p.coords)
                p.currentDistance = d
                if d <= p.distance then
                    if not p.inside then
                        p.inside = true
                        if p.onEnter then pcall(p.onEnter, p) end
                    end
                elseif p.inside then
                    p.inside = false
                    if p.onExit then pcall(p.onExit, p) end
                end
            end
            Wait(500)
        end
        running = false
    end)
end

function Points.new(opts)
    local p = {
        id = nextId, coords = opts.coords, distance = opts.distance,
        onEnter = opts.onEnter, onExit = opts.onExit, inside = false,
    }
    nextId = nextId + 1
    points[p.id] = p
    ensureThread()
    return p
end

function Points.remove(p)
    if not p or not points[p.id] then return end
    points[p.id] = nil
    if p.inside then
        p.inside = false
        if p.onExit then pcall(p.onExit, p) end
    end
end
