-- Graffiti (Server): Gang-Tags sprühen (Spraydose), übersprühen, entfernen (Reiniger oder Polizei im Dienst).
-- Tags bringen Einfluss im Stadtteil und halten ihn, bis sie entfernt werden oder verblassen.

local inv = exports.ox_inventory
local GR, E = Config.Graffiti, Config.Einfluss
Graffiti = {}

local TAGS = {} -- [id] = { id, gang, zone, x, y, z, h, zeit }
local laufend = {} -- [src] = { art, ab, ... }

local function senden()
    local l = {}
    for id, t in pairs(TAGS) do l[#l + 1] = { id = id, gang = t.gang, x = t.x, y = t.y, z = t.z, h = t.h } end
    GlobalState.ds_gangs_tags = l
end

---Anzahl Tags einer Gang (optional nur in einem Gebiet)
function Graffiti.anzahl(gang, zone)
    local n = 0
    for _, t in pairs(TAGS) do if t.gang == gang and (not zone or t.zone == zone) then n = n + 1 end end
    return n
end

local function entfernen(id)
    TAGS[id] = nil
    MySQL.update.await('DELETE FROM ds_gang_tags WHERE id = ?', { id })
end

AddEventHandler('ds_gangs:server:geladen', function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_tags` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `gang` varchar(50) NOT NULL,
            `zone` varchar(20) NOT NULL,
            `x` float NOT NULL, `y` float NOT NULL, `z` float NOT NULL,
            `h` float NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.update.await('DELETE FROM ds_gang_tags WHERE zeit < ?', { os.time() - GR.haltbarTage * 86400 })
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_gang_tags') or {}) do
        if Gangs.liste[r.gang] then TAGS[r.id] = { id = r.id, gang = r.gang, zone = r.zone, x = r.x, y = r.y, z = r.z, h = r.h, zeit = r.zeit } end
    end
    senden()
end)

AddEventHandler('ds_gangs:server:aufgeloest', function(gang)
    for id, t in pairs(TAGS) do if t.gang == gang then entfernen(id) end end
    senden()
end)

-- verblasste Tags stündlich entfernen
CreateThread(function()
    while true do
        Wait(60 * 60000)
        local grenze, weg = os.time() - GR.haltbarTage * 86400, false
        for id, t in pairs(TAGS) do if t.zeit < grenze then entfernen(id) weg = true end end
        if weg then senden() end
    end
end)

local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end

---------------------------------------------------------------------------
-- Sprühen (auch übersprühen: alt = ID des fremden Tags)
---------------------------------------------------------------------------

lib.callback.register('ds_gangs:server:spruehenStart', function(src, d)
    local g = Gangs.von(src)
    if not g then return false, 'Nur Gangmitglieder hinterlassen hier ein Tag.' end
    if laufend[src] or type(d) ~= 'table' then return false end
    if (inv:Search(src, 'count', GR.item) or 0) < 1 then return false, 'Du hast keine Spraydose.' end
    local x, y, z, h = zahl(d.x), zahl(d.y), zahl(d.z), zahl(d.h)
    if not x or not y or not z or not h then return false end
    local pos = vec3(x, y, z)
    if #(Gangs.pos(src) - pos) > GR.reichweite + 2.0 then return false, 'Zu weit weg.' end
    local zone, teil = Gebiete.zoneVon(src)
    if not zone then return false, 'Hier lohnt sich das nicht – kein Gang-Gebiet.' end
    local alt = tonumber(d.alt) and TAGS[tonumber(d.alt)] or nil
    if alt and (alt.gang == g.name or #(vec3(alt.x, alt.y, alt.z) - pos) > 3.0) then alt = nil end
    if not alt and Graffiti.anzahl(g.name, zone) >= GR.maxJeGangGebiet then
        return false, ('In %s habt ihr schon %d Tags.'):format(teil, GR.maxJeGangGebiet)
    end
    for id, t in pairs(TAGS) do
        if (not alt or id ~= alt.id) and #(vec3(t.x, t.y, t.z) - pos) < GR.abstand then return false, 'Hier ist schon ein Tag in der Nähe.' end
    end
    laufend[src] = { art = 'spruehen', ab = GetGameTimer(), gang = g.name, zone = zone, x = x, y = y, z = z, h = h, alt = alt and alt.id }
    return true, GR.dauer
end)

lib.callback.register('ds_gangs:server:spruehenFertig', function(src, abbruch)
    local l = laufend[src]
    laufend[src] = nil
    if not l or l.art ~= 'spruehen' then return false end
    if abbruch or GetGameTimer() - l.ab < GR.dauer - 1500 or #(Gangs.pos(src) - vec3(l.x, l.y, l.z)) > GR.reichweite + 3.0 then return false, 'Abgebrochen.' end
    local g = Gangs.von(src)
    if not g or g.name ~= l.gang or not inv:RemoveItem(src, GR.item, 1) then return false end
    if l.alt and TAGS[l.alt] then
        local alt = TAGS[l.alt]
        entfernen(l.alt)
        Gebiete.minus(alt.zone, alt.gang, E.tagEntfernt)
        if Gangs.liste[alt.gang] then Gangs.melden(alt.gang, Gangs.liste[alt.gang].label, 'Jemand hat eins eurer Tags übersprüht.') end
    end
    local zeit = os.time()
    local id = MySQL.insert.await('INSERT INTO ds_gang_tags (gang, zone, x, y, z, h, zeit) VALUES (?, ?, ?, ?, ?, ?, ?)', { l.gang, l.zone, l.x, l.y, l.z, l.h, zeit })
    TAGS[id] = { id = id, gang = l.gang, zone = l.zone, x = l.x, y = l.y, z = l.z, h = l.h, zeit = zeit }
    senden()
    Gebiete.plus(l.zone, l.gang, E.tag)
    Gangs.log(('%s sprüht ein Tag von „%s“ (%s)'):format(Gangs.name(src), g.label, l.zone), { source = src })
    if math.random() < GR.polizeiRuf and GetResourceState('ds_police') == 'started' then
        local c = vec3(l.x, l.y, l.z)
        SetTimeout(math.random(10000, 30000), function()
            local strasse
            if GetResourceState('ds_karte') == 'started' then
                local ok, a = pcall(function() return exports.ds_karte:Adresse(c) end)
                strasse = ok and a and a.text or nil
            end
            exports.ds_police:AddDispatch({ type = 'krimi', title = 'Sachbeschädigung', text = 'Anwohner meldet: Jemand besprüht eine Hauswand.', street = strasse or 'Unbekannte Adresse', coords = c })
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- Entfernen (Reiniger, oder Polizei im Dienst ohne Reiniger)
---------------------------------------------------------------------------

local function imDienst(src)
    local p = exports.qbx_core:GetPlayer(src)
    local j = p and p.PlayerData.job
    return j and GR.entfernerJobs[j.name] and j.onduty
end

lib.callback.register('ds_gangs:server:entfernenStart', function(src, id)
    local t = TAGS[tonumber(id) or 0]
    if not t or laufend[src] then return false end
    if #(Gangs.pos(src) - vec3(t.x, t.y, t.z)) > 3.5 then return false, 'Zu weit weg.' end
    if not imDienst(src) and (inv:Search(src, 'count', GR.entferner) or 0) < 1 then return false, 'Du brauchst einen Graffiti-Entferner.' end
    laufend[src] = { art = 'entfernen', ab = GetGameTimer(), id = t.id }
    return true, GR.entfernenDauer
end)

lib.callback.register('ds_gangs:server:entfernenFertig', function(src, abbruch)
    local l = laufend[src]
    laufend[src] = nil
    if not l or l.art ~= 'entfernen' then return false end
    local t = TAGS[l.id]
    if not t then return false, 'Das Tag ist schon weg.' end
    if abbruch or GetGameTimer() - l.ab < GR.entfernenDauer - 1500 or #(Gangs.pos(src) - vec3(t.x, t.y, t.z)) > 4.0 then return false, 'Abgebrochen.' end
    if not imDienst(src) and not inv:RemoveItem(src, GR.entferner, 1) then return false, 'Du brauchst einen Graffiti-Entferner.' end
    entfernen(t.id)
    senden()
    Gebiete.minus(t.zone, t.gang, E.tagEntfernt)
    if Gangs.liste[t.gang] then Gangs.melden(t.gang, Gangs.liste[t.gang].label, 'Eins eurer Tags wurde entfernt.') end
    Gangs.log(('%s entfernt ein Tag von „%s“ (%s)'):format(Gangs.name(src), Gangs.liste[t.gang] and Gangs.liste[t.gang].label or t.gang, t.zone), { source = src })
    return true
end)

AddEventHandler('playerDropped', function() laufend[source] = nil end)
