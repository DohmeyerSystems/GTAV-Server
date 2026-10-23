-- Hausnummern aus den Scandaten (data/karte.json), wie in Deutschland:
-- Zählung beginnt am Straßenende, das näher am Ortszentrum liegt; links ungerade, rechts gerade
-- (in Zählrichtung gesehen); je Straßenseite alle Config.Hausnummern.abstand Meter eine Nummer.
-- Autobahnen/Highways bekommen statt Hausnummern eine Kilometerangabe.
-- „abstand“ = Weg entlang der Straße je Straßenknoten in Metern (wird nach dem Scan berechnet).

Hausnummern = {}

local K, S, A, R, B -- Knoten (flach: x, y, Straße, Feldweg), Straßennamen, Abstände, Raster, Bereich
local gitter
local ZELLE = 60

local function key(x, y) return math.floor(x / ZELLE) * 100000 + math.floor(y / ZELLE) end
local function kx(i) return K[(i - 1) * 4 + 1] end
local function ky(i) return K[(i - 1) * 4 + 2] end
local function ks(i) return K[(i - 1) * 4 + 3] end

function Hausnummern.istAutobahn(name)
    name = (name or ''):lower()
    return name:find('fwy') or name:find('freeway') or name:find('hwy') or name:find('highway') or name:find('route %d') or name:find('interstate')
end

---Daten übernehmen (Ergebnis von json.decode der karte.json)
function Hausnummern.laden(daten, mitRaster)
    if type(daten) ~= 'table' or type(daten.knoten) ~= 'table' or #daten.knoten == 0 then return false end
    K, S, A = daten.knoten, daten.strassen or {}, daten.abstand
    R, B = mitRaster and daten.raster or nil, daten.bereich
    gitter = {}
    for i = 1, #K // 4 do
        local k = key(kx(i), ky(i))
        local l = gitter[k]
        if not l then l = {} gitter[k] = l end
        l[#l + 1] = i
    end
    return true
end

function Hausnummern.bereit() return K ~= nil and A ~= nil end

---Alle Knoten in Zellen um (x, y) im Umkreis von r Zellen
local function umgebung(x, y, r, fn)
    local gx, gy = math.floor(x / ZELLE), math.floor(y / ZELLE)
    for a = -r, r do
        for b = -r, r do
            local l = gitter[(gx + a) * 100000 + gy + b]
            if l then for _, j in ipairs(l) do fn(j) end end
        end
    end
end

---------------------------------------------------------------------------
-- Berechnung (Server, nach dem Scan)
---------------------------------------------------------------------------

local function dijkstra(adj, start)
    local dist, heap = { [start] = 0 }, { { 0, start } }
    local function push(d, i)
        heap[#heap + 1] = { d, i }
        local c = #heap
        while c > 1 do
            local p = c // 2
            if heap[p][1] <= heap[c][1] then break end
            heap[p], heap[c] = heap[c], heap[p]
            c = p
        end
    end
    local function pop()
        local top = heap[1]
        local last = table.remove(heap)
        if #heap > 0 then
            heap[1] = last
            local c = 1
            while true do
                local l, r, m = c * 2, c * 2 + 1, c
                if heap[l] and heap[l][1] < heap[m][1] then m = l end
                if heap[r] and heap[r][1] < heap[m][1] then m = r end
                if m == c then break end
                heap[m], heap[c] = heap[c], heap[m]
                c = m
            end
        end
        return top
    end
    local weitest, wd = start, 0
    while #heap > 0 do
        local d, i = table.unpack(pop())
        if d <= (dist[i] or math.huge) then
            if d > wd then weitest, wd = i, d end
            for _, e in ipairs(adj[i]) do
                local nd = d + e[2]
                if nd < (dist[e[1]] or math.huge) then
                    dist[e[1]] = nd
                    push(nd, e[1])
                end
            end
        end
    end
    return dist, weitest
end

---Berechnet die Abstände entlang jeder Straße
---@param zentren vector2[] Ortszentren (Zählbeginn)
---@param warte function? wird regelmäßig aufgerufen (Wait im Thread)
---@return number[] abstand je Knoten
function Hausnummern.berechnen(zentren, warte)
    local n = #K // 4
    local abstand = {}
    for i = 1, n do abstand[i] = 0 end
    local proStrasse = {}
    for i = 1, n do
        local si = ks(i)
        if S[si] and S[si] ~= '' then
            local l = proStrasse[si]
            if not l then l = {} proStrasse[si] = l end
            l[#l + 1] = i
        end
    end
    local function zentrumAbstand(i)
        local best = math.huge
        for _, z in ipairs(zentren) do
            local d = (kx(i) - z.x) ^ 2 + (ky(i) - z.y) ^ 2
            if d < best then best = d end
        end
        return best
    end
    local gezaehlt = 0
    for si, liste in pairs(proStrasse) do
        local adj = {}
        for _, i in ipairs(liste) do adj[i] = {} end
        for _, i in ipairs(liste) do
            local x, y = kx(i), ky(i)
            umgebung(x, y, 1, function(j)
                if j ~= i and ks(j) == si then
                    local d = math.sqrt((kx(j) - x) ^ 2 + (ky(j) - y) ^ 2)
                    if d <= 60 then adj[i][#adj[i] + 1] = { j, d } end
                end
            end)
        end
        -- Lücken (nicht erfasste Knoten) bis 400 m überbrücken: jede Teilstrecke an die nächste andere anbinden
        local komp = {}
        local anzahl = 0
        for _, i in ipairs(liste) do
            if not komp[i] then
                anzahl += 1
                local stapel = { i }
                komp[i] = anzahl
                while #stapel > 0 do
                    local c = table.remove(stapel)
                    for _, e in ipairs(adj[c]) do
                        if not komp[e[1]] then komp[e[1]] = anzahl stapel[#stapel + 1] = e[1] end
                    end
                end
            end
        end
        if anzahl > 1 then
            local mitglieder = {}
            for _, i in ipairs(liste) do
                local k = komp[i]
                mitglieder[k] = mitglieder[k] or {}
                mitglieder[k][#mitglieder[k] + 1] = i
            end
            for k, m in pairs(mitglieder) do
                local schritt = #m > 200 and 5 or 1
                local bi, bj, bd = nil, nil, 400
                for idx = 1, #m, schritt do
                    local i = m[idx]
                    umgebung(kx(i), ky(i), 7, function(j)
                        if ks(j) == si and komp[j] ~= k then
                            local d = math.sqrt((kx(j) - kx(i)) ^ 2 + (ky(j) - ky(i)) ^ 2)
                            if d < bd then bi, bj, bd = i, j, d end
                        end
                    end)
                end
                if bi then
                    adj[bi][#adj[bi] + 1] = { bj, bd }
                    adj[bj][#adj[bj] + 1] = { bi, bd }
                end
            end
        end
        -- je zusammenhängendem Teil: Endpunkte suchen, am zentrumsnahen Ende mit 0 beginnen
        local fertig = {}
        for _, i in ipairs(liste) do
            if not fertig[i] then
                local _, a = dijkstra(adj, i)
                local distA, b = dijkstra(adj, a)
                local dist = distA
                if zentrumAbstand(b) < zentrumAbstand(a) then dist = dijkstra(adj, b) end
                for j, d in pairs(dist) do
                    fertig[j] = true
                    abstand[j] = math.floor(d + 0.5)
                end
            end
        end
        gezaehlt += #liste
        if warte and gezaehlt > 3000 then gezaehlt = 0 warte() end
    end
    A = abstand
    return abstand
end

---------------------------------------------------------------------------
-- Abfrage
---------------------------------------------------------------------------

---Zone aus dem Raster (Server, dort gibt es GetNameOfZone nicht)
function Hausnummern.zone(x, y)
    if not R or not B then return end
    local i = math.floor((x - B.x0) / R.schritt + 0.5)
    local j = math.floor((y - B.y0) / R.schritt + 0.5)
    if i < 0 or j < 0 or i >= R.nx or j >= R.ny then return end
    local z = R.zone[j * R.nx + i + 1]
    return z and R.zonen[z]
end

---Mittelpunkt und Fläche je Zone aus dem Raster (einmal berechnet), z. B. für Gebiets-Blips
local zonenCache
function Hausnummern.zonenInfo()
    if zonenCache or not R or not B then return zonenCache end
    local summe = {}
    for j = 0, R.ny - 1 do
        for i = 0, R.nx - 1 do
            local z = R.zone[j * R.nx + i + 1]
            local code = z and R.zonen[z]
            if code then
                local e = summe[code]
                if not e then e = { x = 0, y = 0, n = 0 } summe[code] = e end
                e.x, e.y, e.n = e.x + B.x0 + i * R.schritt, e.y + B.y0 + j * R.schritt, e.n + 1
            end
        end
    end
    zonenCache = {}
    for code, e in pairs(summe) do
        zonenCache[code] = { x = e.x / e.n, y = e.y / e.n, flaeche = e.n * R.schritt * R.schritt }
    end
    return zonenCache
end

---Hausnummer an einer Position
---@param name string? Straßenname (bevorzugt, z. B. aus GetStreetNameAtCoord)
---@return { strasse: string, nr: string?, km: string? }?
function Hausnummern.an(x, y, name, maxEntfernung)
    if not Hausnummern.bereit() then return end
    maxEntfernung = maxEntfernung or 70
    local best, bd, bestName, bnd = nil, maxEntfernung, nil, maxEntfernung
    umgebung(x, y, 2, function(j)
        local s = S[ks(j)]
        if s and s ~= '' then
            local d = math.sqrt((kx(j) - x) ^ 2 + (ky(j) - y) ^ 2)
            if d < bd then best, bd = j, d end
            if name and s == name and d < bnd then bestName, bnd = j, d end
        end
    end)
    local i = bestName or best
    if not i then return end
    local si = ks(i)
    -- bestes Straßenstück (zu einem Nachbarknoten derselben Straße) und Lotpunkt darauf
    local d, links = A[i] or 0, true
    local bestJ, bestQ, bestT = nil, math.huge, 0
    local ix, iy = kx(i), ky(i)
    umgebung(ix, iy, 1, function(j)
        if j == i or ks(j) ~= si then return end
        local dx, dy = kx(j) - ix, ky(j) - iy
        local l2 = dx * dx + dy * dy
        if l2 == 0 or l2 > 3600 then return end
        local t = math.max(0, math.min(1, ((x - ix) * dx + (y - iy) * dy) / l2))
        local qx, qy = ix + dx * t, iy + dy * t
        local q = (x - qx) ^ 2 + (y - qy) ^ 2
        if q < bestQ then bestJ, bestQ, bestT = j, q, t end
    end)
    if bestJ then
        local j = bestJ
        local dj = A[j] or 0
        d = d + (dj - d) * bestT
        local dx, dy = kx(j) - ix, ky(j) - iy
        if dj < (A[i] or 0) then dx, dy = -dx, -dy end
        local qx, qy = ix + (kx(j) - ix) * bestT, iy + (ky(j) - iy) * bestT
        links = dx * (y - qy) - dy * (x - qx) > 0
    end
    local strasse = S[si]
    if Hausnummern.istAutobahn(strasse) then
        return { strasse = strasse, km = (('%.1f'):format(d / 1000)):gsub('%.', ',') }
    end
    local k = math.floor(d / (Config.Hausnummern and Config.Hausnummern.abstand or 15))
    return { strasse = strasse, nr = tostring(links and 2 * k + 1 or 2 * k + 2) }
end
