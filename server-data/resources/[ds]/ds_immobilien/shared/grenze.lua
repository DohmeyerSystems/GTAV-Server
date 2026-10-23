-- Grundstücksgrenze (Client + Server): Polygon aus Eckpunkten { x, y } mit Bodenhöhe z.
-- Gespeichert in o.garten = { punkte = { {x,y}, ... }, z, x, y, r } (x/y = Mittelpunkt, r = Abstand zur weitesten Ecke).

Grenze = {}

---Alter Garten (Kreis) → Achteck, sonst unverändert
function Grenze.normalisieren(g)
    if type(g) ~= 'table' then return nil end
    if not g.punkte and g.r then
        local punkte = {}
        for i = 0, 7 do
            local a = i * math.pi / 4
            punkte[#punkte + 1] = { x = g.x + math.cos(a) * g.r, y = g.y + math.sin(a) * g.r }
        end
        return { punkte = punkte, x = g.x, y = g.y, z = g.z, r = g.r }
    end
    return g
end

---Mittelpunkt und Radius aus den Ecken berechnen
function Grenze.bauen(punkte, z)
    local sx, sy = 0, 0
    for _, p in ipairs(punkte) do sx, sy = sx + p.x, sy + p.y end
    local mx, my = sx / #punkte, sy / #punkte
    local r = 0
    for _, p in ipairs(punkte) do r = math.max(r, math.sqrt((p.x - mx) ^ 2 + (p.y - my) ^ 2)) end
    return { punkte = punkte, x = mx, y = my, z = z, r = r }
end

---Fläche in m² (Gaußsche Trapezformel)
function Grenze.flaeche(punkte)
    local a = 0
    for i = 1, #punkte do
        local p, q = punkte[i], punkte[i % #punkte + 1]
        a = a + p.x * q.y - q.x * p.y
    end
    return math.abs(a) / 2
end

---Liegt (x, y) im Polygon? (Strahlverfahren)
function Grenze.innen(punkte, x, y)
    local drin, j = false, #punkte
    for i = 1, #punkte do
        local pi, pj = punkte[i], punkte[j]
        if ((pi.y > y) ~= (pj.y > y)) and (x < (pj.x - pi.x) * (y - pi.y) / (pj.y - pi.y) + pi.x) then drin = not drin end
        j = i
    end
    return drin
end

---Kürzester Abstand von (x, y) zur Grenzlinie
function Grenze.abstand(punkte, x, y)
    local best = math.huge
    for i = 1, #punkte do
        local a, b = punkte[i], punkte[i % #punkte + 1]
        local dx, dy = b.x - a.x, b.y - a.y
        local l2 = dx * dx + dy * dy
        local t = l2 > 0 and math.max(0, math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / l2)) or 0
        local px, py = a.x + t * dx, a.y + t * dy
        best = math.min(best, math.sqrt((x - px) ^ 2 + (y - py) ^ 2))
    end
    return best
end

---Position auf dem Grundstück? toleranz = Meter über die Grenze hinaus (z. B. Tore auf der Grenzlinie)
function Grenze.enthaelt(g, pos, toleranz)
    g = Grenze.normalisieren(g)
    if not g or not g.punkte then return false end
    if g.z and (pos.z < g.z - Config.Grundstueck.hoehe.unten or pos.z > g.z + Config.Grundstueck.hoehe.oben) then return false end
    if Grenze.innen(g.punkte, pos.x, pos.y) then return true end
    return (toleranz or 0) > 0 and Grenze.abstand(g.punkte, pos.x, pos.y) <= toleranz
end

local function schneiden(a, b, c, d)
    local function ccw(p, q, r) return (r.y - p.y) * (q.x - p.x) > (q.y - p.y) * (r.x - p.x) end
    return ccw(a, c, d) ~= ccw(b, c, d) and ccw(a, b, c) ~= ccw(a, b, d)
end

---Überschneiden sich zwei Grundstücke?
function Grenze.ueberlappt(p1, p2)
    for i = 1, #p1 do
        local a, b = p1[i], p1[i % #p1 + 1]
        for j = 1, #p2 do
            if schneiden(a, b, p2[j], p2[j % #p2 + 1]) then return true end
        end
    end
    return Grenze.innen(p2, p1[1].x, p1[1].y) or Grenze.innen(p1, p2[1].x, p2[1].y)
end

---Kreuzt sich die Grenzlinie selbst?
function Grenze.selbstSchnitt(punkte)
    local n = #punkte
    for i = 1, n do
        for j = i + 1, n do
            -- benachbarte Kanten teilen eine Ecke und zählen nicht
            if j ~= i + 1 and not (i == 1 and j == n) then
                if schneiden(punkte[i], punkte[i % n + 1], punkte[j], punkte[j % n + 1]) then return true end
            end
        end
    end
    return false
end
