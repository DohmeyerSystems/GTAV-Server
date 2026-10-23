-- Drogen (Server): Cannabis-Pflanzen (Wasser, Dünger, Wachstum, Ernte), Abpacken mit der Feinwaage, Straßenverkauf an Passanten

local inv = exports.ox_inventory
local P = Config.Pflanzen

---------------------------------------------------------------------------
-- Pflanzen
---------------------------------------------------------------------------

local pflanzen = {} -- [id] = { id, besitzer, x, y, z, wachstum (0–100), wasser (0–100), duenger, trocken (Minuten ohne Wasser), gepflanzt }

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_krimi_pflanzen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `besitzer` varchar(50) NOT NULL,
            `x` float NOT NULL, `y` float NOT NULL, `z` float NOT NULL,
            `wachstum` float NOT NULL DEFAULT 0,
            `wasser` float NOT NULL DEFAULT 0,
            `duenger` tinyint(1) NOT NULL DEFAULT 0,
            `trocken` int(11) NOT NULL DEFAULT 0,
            `gepflanzt` int(11) NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_krimi_pflanzen') or {}) do
        pflanzen[r.id] = { id = r.id, besitzer = r.besitzer, x = r.x, y = r.y, z = r.z, wachstum = r.wachstum, wasser = r.wasser, duenger = r.duenger == 1, trocken = r.trocken, gepflanzt = r.gepflanzt }
    end
    PflanzenSenden()
end)

local function stufe(p) return p.wachstum >= 100 and 3 or p.wachstum >= 45 and 2 or 1 end

---Öffentliche Liste für alle Clients (nur Position und Zustand, kein Besitzer)
function PflanzenSenden()
    local l = {}
    for id, p in pairs(pflanzen) do
        l[#l + 1] = { id = id, x = p.x, y = p.y, z = p.z, stufe = stufe(p), wasser = math.floor(p.wasser), reif = p.wachstum >= 100, duenger = p.duenger }
    end
    GlobalState.ds_krimi_pflanzen = l
end

local function speichern(p)
    MySQL.update('UPDATE ds_krimi_pflanzen SET wachstum = ?, wasser = ?, duenger = ?, trocken = ? WHERE id = ?', { p.wachstum, p.wasser, p.duenger and 1 or 0, p.trocken, p.id })
end

local function entfernen(id)
    pflanzen[id] = nil
    MySQL.update('DELETE FROM ds_krimi_pflanzen WHERE id = ?', { id })
end

-- Jede Minute: wachsen (nur mit Wasser), Wasser verbraucht sich, vertrocknen
CreateThread(function()
    while true do
        Wait(60000)
        local geaendert = false
        for id, p in pairs(pflanzen) do
            if p.wasser > 0 then
                if p.wachstum < 100 then p.wachstum = math.min(100, p.wachstum + 100 / P.wachstumMin * (p.duenger and P.duengerFaktor or 1)) end
                p.wasser = math.max(0, p.wasser - 100 / P.wasserMin)
                p.trocken = 0
            else
                p.trocken = p.trocken + 1
            end
            if p.trocken >= P.vertrocknetMin then
                entfernen(id)
            else
                speichern(p)
            end
            geaendert = true
        end
        if geaendert then PflanzenSenden() end
    end
end)

local function nah(src, p, max) return #(Krimi.pos(src) - vec3(p.x, p.y, p.z)) <= (max or 3.0) end

lib.callback.register('ds_krimi:server:pflanzen', function(src, c)
    local cid = Krimi.cid(src)
    if not cid or type(c) ~= 'table' then return false end
    local pos = vec3(tonumber(c.x) or 0, tonumber(c.y) or 0, tonumber(c.z) or 0)
    if #(Krimi.pos(src) - pos) > 3.0 then return false, 'Zu weit weg.' end
    local eigene, gesamt = 0, 0
    for _, p in pairs(pflanzen) do
        gesamt = gesamt + 1
        if p.besitzer == cid then eigene = eigene + 1 end
        if #(vec3(p.x, p.y, p.z) - pos) < P.abstand then return false, 'Zu nah an einer anderen Pflanze.' end
    end
    if eigene >= P.maxJeSpieler then return false, ('Du kümmerst dich schon um %d Pflanzen.'):format(eigene) end
    if gesamt >= P.maxGesamt then return false, 'Hier wächst schon genug.' end
    if not inv:RemoveItem(src, 'cannabis_samen', 1) then return false, 'Kein Samen.' end
    local jetzt = os.time()
    local id = MySQL.insert.await('INSERT INTO ds_krimi_pflanzen (besitzer, x, y, z, wachstum, wasser, gepflanzt) VALUES (?, ?, ?, ?, 0, 0, ?)', { cid, pos.x, pos.y, pos.z, jetzt })
    pflanzen[id] = { id = id, besitzer = cid, x = pos.x, y = pos.y, z = pos.z, wachstum = 0, wasser = 0, duenger = false, trocken = 0, gepflanzt = jetzt }
    PflanzenSenden()
    return true, 'Eingepflanzt. Gieß die Pflanze, sonst wächst sie nicht.'
end)

lib.callback.register('ds_krimi:server:pflanze', function(src, id, aktion)
    local p = pflanzen[tonumber(id) or 0]
    if not p or not nah(src, p) then return false, 'Zu weit weg.' end
    if aktion == 'info' then
        local rest = p.wachstum >= 100 and 0 or math.ceil((100 - p.wachstum) / (100 / P.wachstumMin * (p.duenger and P.duengerFaktor or 1)))
        return true, { wachstum = math.floor(p.wachstum), wasser = math.floor(p.wasser), duenger = p.duenger, restMin = rest, trocken = p.trocken }
    elseif aktion == 'giessen' then
        if p.wasser >= 90 then return false, 'Die Erde ist noch nass.' end
        if not inv:RemoveItem(src, P.wasserItem, 1) then return false, 'Du brauchst eine Flasche Wasser.' end
        p.wasser, p.trocken = 100, 0
    elseif aktion == 'duengen' then
        if p.duenger then return false, 'Schon gedüngt.' end
        if not inv:RemoveItem(src, 'duenger', 1) then return false, 'Du hast keinen Dünger.' end
        p.duenger = true
    elseif aktion == 'ernten' then
        if p.wachstum < 100 then return false, 'Noch nicht reif.' end
        local menge = math.random(P.ernte[1], P.ernte[2]) + (p.duenger and P.duengerBonus or 0)
        if not inv:CanCarryItem(src, 'cannabis_knospe', menge) then return false, 'Du kannst nicht mehr tragen.' end
        inv:AddItem(src, 'cannabis_knospe', menge)
        if math.random() < 0.5 then inv:AddItem(src, 'cannabis_samen', 1) end
        entfernen(p.id)
        PflanzenSenden()
        Krimi.log(('%s erntet Cannabis (%d g)'):format(Krimi.name(src), menge), { source = src })
        return true, ('%d g Blüten geerntet.'):format(menge)
    elseif aktion == 'ausreissen' then
        local p2 = exports.qbx_core:GetPlayer(src)
        local polizei = p2 and p2.PlayerData.job.type == 'leo' and p2.PlayerData.job.onduty
        entfernen(p.id)
        PflanzenSenden()
        if polizei then Krimi.log(('%s (Polizei) vernichtet eine Cannabis-Pflanze'):format(Krimi.name(src)), { source = src }) end
        return true, polizei and 'Pflanze sichergestellt und vernichtet.' or 'Ausgerissen.'
    else
        return false
    end
    speichern(p)
    PflanzenSenden()
    return true, aktion == 'giessen' and 'Gegossen.' or 'Gedüngt – wächst jetzt schneller.'
end)

---------------------------------------------------------------------------
-- Abpacken (Feinwaage)
---------------------------------------------------------------------------

local abpacken = {} -- [src] = { key, anzahl, ab }

local function rezept(key) for _, r in ipairs(Config.Abpacken) do if r.key == key then return r end end end

lib.callback.register('ds_krimi:server:abpackenStart', function(src, key, anzahl)
    local r = rezept(key)
    anzahl = math.floor(tonumber(anzahl) or 1)
    if not r or anzahl < 1 or anzahl > r.max then return false end
    if (inv:Search(src, 'count', 'feinwaage') or 0) < 1 then return false, 'Ohne Feinwaage geht das nicht.' end
    for item, n in pairs(r.zutaten) do
        if (inv:Search(src, 'count', item) or 0) < n * anzahl then return false, ('Es fehlt: %s'):format((inv:Items(item) or {}).label or item) end
    end
    abpacken[src] = { key = key, anzahl = anzahl, ab = GetGameTimer() }
    return true, r.dauer * anzahl
end)

lib.callback.register('ds_krimi:server:abpackenFertig', function(src)
    local a = abpacken[src]
    abpacken[src] = nil
    local r = a and rezept(a.key)
    if not r or GetGameTimer() - a.ab < r.dauer * a.anzahl - 1500 then return false end
    for item, n in pairs(r.zutaten) do
        if (inv:Search(src, 'count', item) or 0) < n * a.anzahl then return false, 'Zutaten fehlen.' end
    end
    for item, n in pairs(r.zutaten) do inv:RemoveItem(src, item, n * a.anzahl) end
    inv:AddItem(src, r.ergebnis, r.menge * a.anzahl)
    return true, ('%dx %s abgepackt.'):format(r.menge * a.anzahl, (inv:Items(r.ergebnis) or {}).label or r.ergebnis)
end)

---------------------------------------------------------------------------
-- Straßenverkauf
---------------------------------------------------------------------------

local letzterVerkauf = {}

---Ergebnis: 'kauf' (mit Menge/Preis), 'nein', 'polizei'
lib.callback.register('ds_krimi:server:verkaufen', function(src, pedNet)
    if letzterVerkauf[src] and os.time() - letzterVerkauf[src] < Config.Verkauf.sperreSek then return false, 'Nicht so hektisch.' end
    local ok, msg = Krimi.genugPolizei('verkauf')
    if not ok then return false, msg end
    -- Passanten sind mit OneSync vernetzt; ohne Netz-ID (lokaler Ped) wird nur der Rest geprüft
    local ped = (tonumber(pedNet) or 0) ~= 0 and NetworkGetEntityFromNetworkId(tonumber(pedNet)) or 0
    if ped ~= 0 and (not DoesEntityExist(ped) or IsPedAPlayer(ped) or #(GetEntityCoords(ped) - Krimi.pos(src)) > 4.0) then return false, 'Niemand da.' end
    letzterVerkauf[src] = os.time()
    -- welche Ware hat der Spieler?
    local angebot = {}
    for item in pairs(Config.Verkauf.preise) do
        local n = inv:Search(src, 'count', item) or 0
        if n > 0 then angebot[#angebot + 1] = { item = item, n = n } end
    end
    if #angebot == 0 then return false, 'Du hast nichts zu verkaufen.' end
    local c = Krimi.pos(src)
    -- eigenes Gang-Gebiet: besserer Preis, Anwohner rufen seltener die Polizei (ds_gangs)
    local bonus = { preis = 1.0, polizeiRuf = 1.0 }
    if GetResourceState('ds_gangs') == 'started' then
        local ok, b = pcall(function() return exports.ds_gangs:VerkaufBonus(src) end)
        if ok and type(b) == 'table' then bonus = b end
    end
    if math.random() < Config.Verkauf.polizeiRuf * bonus.polizeiRuf then
        SetTimeout(math.random(8000, 20000), function()
            Krimi.alarm('Verdacht auf Drogenhandel', 'Anrufer meldet: Person bietet auf offener Straße Drogen an.', c)
        end)
        return true, 'polizei'
    end
    if math.random() > Config.Verkauf.annahme then return true, 'nein' end
    local a = angebot[math.random(#angebot)]
    local menge = math.min(a.n, math.random(1, Config.Verkauf.maxStueck))
    local preis = 0
    for _ = 1, menge do preis = preis + math.random(Config.Verkauf.preise[a.item][1], Config.Verkauf.preise[a.item][2]) end
    preis = math.floor(preis * bonus.preis)
    if not inv:RemoveItem(src, a.item, menge) then return false end
    Krimi.schwarzgeld(src, preis)
    if GetResourceState('ds_gangs') == 'started' then pcall(function() exports.ds_gangs:Verkauf(src, menge) end) end
    Krimi.log(('%s verkauft %dx %s für $%d'):format(Krimi.name(src), menge, a.item, preis), { source = src })
    return true, 'kauf', { menge = menge, label = (inv:Items(a.item) or {}).label or a.item, preis = preis }
end)

AddEventHandler('playerDropped', function() abpacken[source] = nil letzterVerkauf[source] = nil end)
