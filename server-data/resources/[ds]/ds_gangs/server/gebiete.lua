-- Gebiete (Server): Einfluss je Stadtteil und Gang. Quellen: Präsenz, Drogenverkauf (ds_krimi), Graffiti,
-- gegnerische Mitglieder ausschalten (ds_medical). Wer am meisten Einfluss hat (ab Config.Einfluss.besitzAb), besitzt das Gebiet.

local E = Config.Einfluss
Gebiete = {}

local ERLAUBT = {}
for _, z in ipairs(Config.Gebiete) do ERLAUBT[z] = true end

local EINFLUSS = {} -- [zone][gang] = wert
local BESITZ = {}   -- [zone] = gang
local ZONEN = {}    -- [zone] = { x, y, r, teil } aus ds_karte
local geaendert = {}

local function runden(v) return math.floor(v * 10 + 0.5) / 10 end

---Stadtteil des Spielers (nur besetzbare): code, teil
function Gebiete.zoneVon(src)
    local ok, z = pcall(function() return exports.ds_karte:Zone(Gangs.pos(src)) end)
    if not ok or not z or not ERLAUBT[z.code] then return nil end
    return z.code, z.teil
end

local function teil(zone) return ZONEN[zone] and ZONEN[zone].teil or zone end

local function senden()
    local l = {}
    for zone in pairs(ERLAUBT) do
        local z = ZONEN[zone]
        if z then l[zone] = { x = z.x, y = z.y, r = z.r, teil = z.teil, besitzer = BESITZ[zone] } end
    end
    GlobalState.ds_gangs_gebiete = l
end

---Besitzer neu bestimmen und Wechsel melden
local function besitzPruefen(zone)
    local e = EINFLUSS[zone] or {}
    local best, bw, zweit = nil, 0, 0
    for gang, w in pairs(e) do
        if w > bw then best, zweit, bw = gang, bw, w elseif w > zweit then zweit = w end
    end
    local alt = BESITZ[zone]
    local neu = bw >= E.besitzAb and best or nil
    -- Gleichstand: bisheriger Besitzer bleibt
    if alt and neu ~= alt and e[alt] and e[alt] >= bw and e[alt] >= E.besitzAb then neu = alt end
    if neu == alt then return end
    BESITZ[zone] = neu
    local name = teil(zone)
    if alt and Gangs.liste[alt] then Gangs.melden(alt, Gangs.liste[alt].label, ('%s ist verloren.'):format(name)) end
    if neu and Gangs.liste[neu] then Gangs.melden(neu, Gangs.liste[neu].label, ('%s gehört jetzt euch.'):format(name)) end
    Gangs.log(('Gebiet %s: %s → %s'):format(name, alt and Gangs.liste[alt] and Gangs.liste[alt].label or 'frei', neu and Gangs.liste[neu] and Gangs.liste[neu].label or 'frei'))
    senden()
end

---Einfluss gewinnen; andere Gangs werden verdrängt, Summe höchstens E.max
function Gebiete.plus(zone, gang, punkte)
    if not ERLAUBT[zone] or not Gangs.liste[gang] or punkte <= 0 then return end
    local e = EINFLUSS[zone] or {}
    EINFLUSS[zone] = e
    local andere = 0
    for g, w in pairs(e) do if g ~= gang then andere = andere + w end end
    if andere > 0 then
        local weg = math.min(andere, punkte * E.verdraengen)
        for g, w in pairs(e) do if g ~= gang then e[g] = math.max(0, w - weg * w / andere) end end
        andere = andere - weg
    end
    e[gang] = math.min(E.max - andere, (e[gang] or 0) + punkte)
    geaendert[zone] = true
    besitzPruefen(zone)
end

function Gebiete.minus(zone, gang, punkte)
    local e = EINFLUSS[zone]
    if not e or not e[gang] then return end
    e[gang] = math.max(0, e[gang] - punkte)
    geaendert[zone] = true
    besitzPruefen(zone)
end

function Gebiete.besitzer(zone) return BESITZ[zone] end
function Gebiete.anzahl(gang)
    local n = 0
    for _, g in pairs(BESITZ) do if g == gang then n = n + 1 end end
    return n
end

---Liste für die Crew-App: alle Gebiete mit eigenem Einfluss, Besitzer und Stärkstem
function Gebiete.fuerGang(gang)
    local l = {}
    for zone in pairs(ERLAUBT) do
        local e = EINFLUSS[zone] or {}
        local b = BESITZ[zone] and Gangs.liste[BESITZ[zone]]
        l[#l + 1] = { zone = zone, teil = teil(zone), eigen = runden(e[gang] or 0), besitzer = b and b.label or nil,
            hex = b and Gangs.farbe(b.farbe).hex or nil, unser = BESITZ[zone] == gang, x = ZONEN[zone] and ZONEN[zone].x, y = ZONEN[zone] and ZONEN[zone].y }
    end
    table.sort(l, function(a, b)
        if a.unser ~= b.unser then return a.unser end
        if a.eigen ~= b.eigen then return a.eigen > b.eigen end
        return a.teil < b.teil
    end)
    return l
end

function Gebiete.zuruecksetzen(gang)
    for zone, e in pairs(EINFLUSS) do
        if gang then e[gang] = nil else EINFLUSS[zone] = {} end
        geaendert[zone] = true
        besitzPruefen(zone)
    end
    if gang then MySQL.update.await('DELETE FROM ds_gang_einfluss WHERE gang = ?', { gang }) else MySQL.update.await('DELETE FROM ds_gang_einfluss') end
end

AddEventHandler('ds_gangs:server:aufgeloest', function(gang) Gebiete.zuruecksetzen(gang) end)

---------------------------------------------------------------------------
-- Laden / Speichern
---------------------------------------------------------------------------

local function zonenLaden()
    local ok, z = pcall(function() return exports.ds_karte:Zonen() end)
    if not ok or type(z) ~= 'table' or not next(z) then return false end
    for code in pairs(ERLAUBT) do
        local d = z[code]
        if d then ZONEN[code] = { x = d.x, y = d.y, r = math.sqrt(d.flaeche / math.pi), teil = d.teil } end
    end
    return true
end

AddEventHandler('ds_gangs:server:geladen', function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_einfluss` (
            `zone` varchar(20) NOT NULL,
            `gang` varchar(50) NOT NULL,
            `wert` float NOT NULL DEFAULT 0,
            PRIMARY KEY (`zone`, `gang`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    for _, r in ipairs(MySQL.query.await('SELECT zone, gang, wert FROM ds_gang_einfluss') or {}) do
        if Gangs.liste[r.gang] then
            EINFLUSS[r.zone] = EINFLUSS[r.zone] or {}
            EINFLUSS[r.zone][r.gang] = r.wert
        end
    end
    -- Besitz still bestimmen (ohne Meldungen beim Start)
    for zone, e in pairs(EINFLUSS) do
        local best, bw = nil, 0
        for g, w in pairs(e) do if w > bw then best, bw = g, w end end
        BESITZ[zone] = bw >= E.besitzAb and best or nil
    end
    -- Kartendaten kommen evtl. etwas später (ds_karte lädt die Scandaten im Thread)
    CreateThread(function()
        for _ = 1, 30 do
            if zonenLaden() then break end
            Wait(2000)
        end
        if not next(ZONEN) then print('[ds_gangs] Keine Stadtteile von ds_karte – wurde /kartescan schon ausgeführt? Gebiete funktionieren erst danach.') end
        senden()
    end)
end)

local function speichern()
    local q = {}
    for zone in pairs(geaendert) do
        q[#q + 1] = { query = 'DELETE FROM ds_gang_einfluss WHERE zone = ?', values = { zone } }
        for gang, w in pairs(EINFLUSS[zone] or {}) do
            if w >= 0.05 then q[#q + 1] = { query = 'INSERT INTO ds_gang_einfluss (zone, gang, wert) VALUES (?, ?, ?)', values = { zone, gang, w } } end
        end
    end
    geaendert = {}
    if #q > 0 then MySQL.transaction.await(q) end
end

CreateThread(function()
    while true do
        Wait(5 * 60000)
        speichern()
    end
end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then speichern() end end)

---------------------------------------------------------------------------
-- Präsenz und Verfall
---------------------------------------------------------------------------

CreateThread(function()
    while true do
        Wait(E.praesenzMinuten * 60000)
        local zaehler = {} -- [zone][gang] = n
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id)
            local g = Gangs.von(src)
            if g and GetEntityHealth(GetPlayerPed(src)) > 0 and not (Player(src).state.isDead) then
                local zone = Gebiete.zoneVon(src)
                if zone then
                    zaehler[zone] = zaehler[zone] or {}
                    zaehler[zone][g.name] = (zaehler[zone][g.name] or 0) + 1
                end
            end
        end
        for zone, l in pairs(zaehler) do
            for gang, n in pairs(l) do Gebiete.plus(zone, gang, E.praesenz * math.min(n, E.praesenzMax)) end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(60 * 60000)
        for zone, e in pairs(EINFLUSS) do
            for gang, w in pairs(e) do
                local halten = Graffiti and Graffiti.anzahl(gang, zone) * E.tagHalten or 0
                e[gang] = math.max(0, w - E.verfall + halten)
                if e[gang] <= 0.05 then e[gang] = nil end
            end
            geaendert[zone] = true
            besitzPruefen(zone)
        end
    end
end)

---------------------------------------------------------------------------
-- Drogenverkauf (ds_krimi) und Boni
---------------------------------------------------------------------------

---Bonus für den Straßenverkauf: { preis, polizeiRuf } (1/1 ohne Bonus)
exports('VerkaufBonus', function(src)
    local g = Gangs.von(src)
    local zone = g and Gebiete.zoneVon(src)
    if zone and BESITZ[zone] == g.name then return { preis = Config.Boni.preis, polizeiRuf = Config.Boni.polizeiRuf, gebiet = teil(zone) } end
    return { preis = 1.0, polizeiRuf = 1.0 }
end)

exports('Verkauf', function(src, menge)
    local g = Gangs.von(src)
    local zone = g and Gebiete.zoneVon(src)
    if zone then Gebiete.plus(zone, g.name, E.verkauf * (tonumber(menge) or 1)) end
end)

---------------------------------------------------------------------------
-- Gegnerisches Mitglied ausgeschaltet (ds_medical)
---------------------------------------------------------------------------

local zuletzt = {} -- ["opfer:taeter"] = os.time()
AddEventHandler('ds_medical:server:bewusstlos', function(opfer, taeter)
    taeter = tonumber(taeter)
    if not taeter or taeter == opfer then return end
    local go, gt = Gangs.von(opfer), Gangs.von(taeter)
    if not go or not gt or go.name == gt.name then return end
    local zone = Gebiete.zoneVon(opfer)
    if not zone then return end
    local k = ('%s:%s'):format(Gangs.cid(opfer), Gangs.cid(taeter))
    if zuletzt[k] and os.time() - zuletzt[k] < E.ausschaltenSperre * 60 then return end
    zuletzt[k] = os.time()
    Gebiete.plus(zone, gt.name, E.ausschalten)
    Gebiete.minus(zone, go.name, E.ausschalten * E.verdraengen)
end)

exports('Besitzer', function(zone) return BESITZ[zone] end)
