-- Alltag im Haus: Klima/Kamin (Sollwert, Strom), Dreck und Putzen (Saugroboter), Lieferungen mit Lieferwagen an den
-- Lieferpunkt, Gäste einladen (Zutritt auf Zeit, ohne Schlüssel).

local I = ImmoIntern
local A = Config.Alltag
local money = I.money

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function vs(o) o.versorgung = o.versorgung or {} return o.versorgung end
local function up(o) o.upgrades = o.upgrades or {} return o.upgrades end
local function markieren(o) if VersorgungVerbrauch then VersorgungVerbrauch(o, 0, 0) end end

local function hatMoebel(o, flag)
    for _, m in pairs(I.moebel[o.id] or {}) do
        local k = I.KATALOG[m.key]
        if k and k[flag] and m.bereich == 'innen' then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Klima / Kamin
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:klima', function(src, an, soll)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    if not o or not I.hatSchluessel(src, o) then return false, 'Nur Bewohner.' end
    if not (hatMoebel(o, 'klima') or hatMoebel(o, 'kamin')) then return false, 'Hier gibt es keine Klimaanlage und keinen Kamin.' end
    if an and VersorgungGesperrt and VersorgungGesperrt(o) and not hatMoebel(o, 'kamin') then return false, 'Kein Strom.' end
    soll = math.max(A.temperatur.soll[1], math.min(A.temperatur.soll[2], math.floor(tonumber(soll) or 21)))
    vs(o).klima = { an = an == true, soll = soll, kamin = hatMoebel(o, 'kamin') and not hatMoebel(o, 'klima') or nil }
    markieren(o)
    I.senden(o)
    return true, an and ('Eingestellt auf %d °C.'):format(soll) or 'Ausgeschaltet.'
end)

---------------------------------------------------------------------------
-- Dreck
---------------------------------------------------------------------------

local function dreckSetzen(o, wert)
    local v = vs(o)
    local alt = math.floor((v.dreck or 0) / 5)
    v.dreck = math.max(0, math.min(100, wert))
    markieren(o)
    if math.floor(v.dreck / 5) ~= alt then I.senden(o) end
end

function DreckPlus(o, menge)
    if not menge or menge <= 0 or not o.vorlage then return end
    dreckSetzen(o, (vs(o).dreck or 0) + menge)
end

local putzen = {}
lib.callback.register('ds_immo:server:putzenStart', function(src)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    if not o or not I.darfBetreten(src, o) then return false end
    if (vs(o).dreck or 0) < 5 then return false, 'Hier ist alles sauber.' end
    putzen[src] = { id = o.id, zeit = os.time() }
    return true, A.dreck.putzen.dauerSek
end)

lib.callback.register('ds_immo:server:putzen', function(src)
    local p = putzen[src]
    putzen[src] = nil
    local o = p and I.objekte[p.id]
    if not o or I.drinnen[src] ~= o.id or os.time() - p.zeit < A.dreck.putzen.dauerSek - 1 then return false, 'Abgebrochen.' end
    dreckSetzen(o, (vs(o).dreck or 0) - A.dreck.putzen.minus)
    return true, ('Geputzt. Sauberkeit jetzt %d %%.'):format(100 - math.floor(vs(o).dreck))
end)

-- Jede Minute: Dreck durch Anwesenheit, Saugroboter räumt auf, Klima braucht Strom
CreateThread(function()
    while true do
        Wait(60000)
        for id, o in pairs(I.objekte) do
            if o.besitzer and o.vorlage then
                local leute = 0
                for _ in pairs(I.insassen[id] or {}) do leute = leute + 1 end
                local d = vs(o).dreck or 0
                local neu = d + leute * A.dreck.proStundeUndPerson / 60
                if d > 0 and hatMoebel(o, 'roboter') and not (VersorgungGesperrt and VersorgungGesperrt(o)) then neu = neu - A.dreck.roboterProStunde / 60 end
                if neu ~= d then dreckSetzen(o, neu) end
                local k = vs(o).klima
                if k and k.an and hatMoebel(o, 'klima') and not (VersorgungGesperrt and VersorgungGesperrt(o)) then VersorgungVerbrauch(o, A.temperatur.klimaStrom / 60, 0) end
            end
        end
    end
end)

AddEventHandler('playerDropped', function() putzen[source] = nil end)

---------------------------------------------------------------------------
-- Lieferungen
---------------------------------------------------------------------------

local lieferungen = {} -- id -> { id, immo, cid, key, anzahl, faellig, gemeldet }

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_lieferungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `immo_id` int(11) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `moebel` varchar(60) NOT NULL,
            `anzahl` int(11) NOT NULL DEFAULT 1,
            `faellig` int(11) NOT NULL,
            PRIMARY KEY (`id`), KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_immo_lieferungen') or {}) do
        lieferungen[r.id] = { id = r.id, immo = r.immo_id, cid = r.citizenid, key = r.moebel, anzahl = r.anzahl, faellig = r.faellig }
    end
end)

local function lieferpunkt(o) return (o.upgrades and o.upgrades.lieferpunkt) or o.tuer end

function LieferungAnlegen(src, o, key, anzahl)
    local minuten = math.random(A.lieferung.minuten[1], A.lieferung.minuten[2])
    local cid = I.cidOf(src)
    local faellig = os.time() + minuten * 60
    local id = MySQL.insert.await('INSERT INTO ds_immo_lieferungen (immo_id, citizenid, moebel, anzahl, faellig) VALUES (?, ?, ?, ?, ?)', { o.id, cid, key, anzahl, faellig })
    lieferungen[id] = { id = id, immo = o.id, cid = cid, key = key, anzahl = anzahl, faellig = faellig }
    return minuten
end

---Fällige Lieferungen des Spielers (für den Lieferwagen am Client)
lib.callback.register('ds_immo:server:lieferungen', function(src)
    local cid = I.cidOf(src)
    local l, jetzt = {}, os.time()
    for _, d in pairs(lieferungen) do
        local o = I.objekte[d.immo]
        if d.cid == cid and d.faellig <= jetzt and o then
            local k = I.KATALOG[d.key]
            l[#l + 1] = { id = d.id, pos = lieferpunkt(o), objekt = o.name, label = ('%dx %s'):format(d.anzahl, k and k.label or d.key) }
        end
    end
    return l
end)

lib.callback.register('ds_immo:server:lieferungAnnehmen', function(src, lid)
    local d = lieferungen[tonumber(lid) or 0]
    local o = d and I.objekte[d.immo]
    if not d or d.cid ~= I.cidOf(src) or d.faellig > os.time() then return false, 'Keine Lieferung für dich.' end
    local p = o and lieferpunkt(o)
    if p and #(I.pedPos(src) - vec3(p.x, p.y, p.z)) > 15.0 then return false, 'Zu weit vom Lieferwagen.' end
    lieferungen[d.id] = nil
    MySQL.query.await('DELETE FROM ds_immo_lieferungen WHERE id = ?', { d.id })
    I.lagerAendern(d.cid, d.key, d.anzahl)
    return true, 'Lieferung angenommen – liegt in „Meine Möbel“.'
end)

-- Ankunft melden (einmal)
CreateThread(function()
    while true do
        Wait(20000)
        local jetzt = os.time()
        for _, d in pairs(lieferungen) do
            if d.faellig <= jetzt and not d.gemeldet then
                local p = exports.qbx_core:GetPlayerByCitizenId(d.cid)
                local o = I.objekte[d.immo]
                if p and o then
                    d.gemeldet = true
                    I.notify(p.PlayerData.source, ('Deine Möbellieferung steht bei %s. Am Lieferwagen annehmen.'):format(o.name), 'inform', 'Lieferung')
                    TriggerClientEvent('ds_immo:client:lieferung', p.PlayerData.source)
                end
            end
        end
    end
end)

lib.callback.register('ds_immo:server:lieferpunkt', function(src, id, weg)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Nur wer dort wohnt.' end
    if weg then up(o).lieferpunkt = nil I.speichern(o) return true, 'Lieferpunkt zurückgesetzt (Haustür).' end
    if I.drinnen[src] then return false, 'Draußen hinstellen, wo der Lieferwagen halten soll.' end
    local c = I.pedPos(src)
    if #(c - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > A.lieferung.maxAbstandTuer then return false, ('Höchstens %d m von der Haustür.'):format(math.floor(A.lieferung.maxAbstandTuer)) end
    up(o).lieferpunkt = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    I.speichern(o)
    return true, 'Lieferpunkt gesetzt – hier hält der Lieferwagen.'
end)

---------------------------------------------------------------------------
-- Gäste
---------------------------------------------------------------------------

function GastZugang(src, o)
    local g = o.upgrades and o.upgrades.gaeste
    local cid = g and I.cidOf(src)
    return cid ~= nil and g[cid] ~= nil and g[cid].bis > os.time()
end

lib.callback.register('ds_immo:server:gaeste', function(src, id, aktion, d)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Nur wer dort wohnt.' end
    local u = up(o)
    u.gaeste = u.gaeste or {}
    local jetzt = os.time()
    for cid, g in pairs(u.gaeste) do if g.bis <= jetzt then u.gaeste[cid] = nil end end
    if aktion == 'einladen' then
        local ziel = tonumber(d and d.ziel)
        local p = ziel and I.getPlayer(ziel)
        if not p or ziel == src then return false, 'Diese Person ist nicht da (Server-ID prüfen).' end
        local n = 0
        for _ in pairs(u.gaeste) do n = n + 1 end
        if n >= A.gaeste.max then return false, ('Höchstens %d Gäste gleichzeitig.'):format(A.gaeste.max) end
        local stunden = math.max(1, math.min(A.gaeste.maxStunden, math.floor(tonumber(d.stunden) or 2)))
        local cid = p.PlayerData.citizenid
        u.gaeste[cid] = { name = I.charName(ziel), bis = jetzt + stunden * 3600 }
        I.speichern(o)
        I.notify(ziel, ('%s hat dich für %d Stunde(n) nach %s eingeladen. Du kommst ohne Klingeln hinein.'):format(I.charName(src), stunden, o.name), 'success', 'Einladung')
        I.mail(cid, I.charName(src), ('Einladung: %s'):format(o.name), ('Du bist eingeladen!\n\n%s%s\n\nGültig %d Stunde(n). Die Haustür lässt dich ohne Klingeln hinein.'):format(o.name, I.adresseVon(o) and ('\n' .. I.adresseVon(o)) or '', stunden))
        TriggerClientEvent('ds_immo:client:wegpunkt', ziel, o.tuer)
    elseif aktion == 'weg' then
        u.gaeste[tostring(d)] = nil
        I.speichern(o)
    end
    local l = {}
    for cid, g in pairs(u.gaeste) do l[#l + 1] = { cid = cid, name = g.name, minuten = math.ceil((g.bis - jetzt) / 60) } end
    return true, l
end)
