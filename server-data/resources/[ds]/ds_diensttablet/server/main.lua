-- Dienst-Tablet (Server): Übersicht, Team und Schwarzes Brett, Rettungsdienst (Einsätze, Patientenakte, Untersuchung),
-- Taxi (Anfragen, Taxameter, Fahrtenbuch), Autohaus (Katalog, Verkaufsbuch). Rechnungen laufen über ds_billing.

local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function nameVon(p) return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or '?' end
local function money(v) return ('$ %s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function text(v, min, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('^%s+', ''):gsub('%s+$', '')
    if #v < min then return nil end
    return v:sub(1, max)
end
local function log(msg, opts)
    if started('ds_logs') then exports.ds_logs:Log('team', '[Dienst-Tablet] ' .. msg, opts) end
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_dt_brett` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `job` varchar(50) NOT NULL,
            `autor` varchar(50) NOT NULL,
            `autor_name` varchar(100) NOT NULL,
            `text` varchar(500) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `job` (`job`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_dt_akten` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `art` varchar(20) NOT NULL,
            `text` text NOT NULL,
            `autor_name` varchar(100) NOT NULL,
            `job` varchar(50) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    -- Bearbeiten: Urheber (citizenid) und letzte Änderung; frühere Fassungen bleiben im Verlauf erhalten
    MySQL.query.await('ALTER TABLE `ds_dt_akten` ADD COLUMN IF NOT EXISTS `autor` varchar(50) DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_dt_akten` ADD COLUMN IF NOT EXISTS `geaendert` int(11) DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_dt_akten` ADD COLUMN IF NOT EXISTS `geaendert_von` varchar(100) DEFAULT NULL')
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_dt_akten_verlauf` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `eintrag` int(11) NOT NULL,
            `art` varchar(20) NOT NULL,
            `text` text NOT NULL,
            `von` varchar(100) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `eintrag` (`eintrag`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_dt_fahrten` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `fahrer` varchar(50) NOT NULL,
            `fahrer_name` varchar(100) NOT NULL,
            `fahrgast_name` varchar(100) DEFAULT NULL,
            `km` float NOT NULL DEFAULT 0,
            `minuten` int(11) NOT NULL DEFAULT 0,
            `betrag` int(11) NOT NULL DEFAULT 0,
            `zahlung` varchar(20) NOT NULL DEFAULT 'bar',
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `fahrer` (`fahrer`, `zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

---Spieler mit Modul; nur im Dienst = Funktionen, sonst nur ansehen
local function wer(src)
    local p = getPlayer(src)
    local j = p and p.PlayerData.job
    local modul = j and Config.Jobs[j.name]
    if not modul then return nil end
    return p, j, modul
end

---Callback nur für Mitarbeiter (dienst = true: nur im Dienst)
local function cb(name, dienst, fn)
    lib.callback.register('ds_dt:server:' .. name, function(src, ...)
        local p, j, modul = wer(src)
        if not p then return false, 'Kein Zugriff.' end
        if dienst and not j.onduty then return false, 'Nur im Dienst.' end
        return fn(src, p, j, modul, ...)
    end)
end

local function heute() local t = os.date('*t') t.hour, t.min, t.sec = 0, 0, 0 return os.time(t) end

---------------------------------------------------------------------------
-- Übersicht, Team, Schwarzes Brett
---------------------------------------------------------------------------

local function kollegen(job)
    local l = {}
    for _, id in ipairs(GetPlayers()) do
        local p = getPlayer(tonumber(id))
        if p and p.PlayerData.job.name == job then
            l[#l + 1] = { name = nameVon(p), rang = p.PlayerData.job.grade and p.PlayerData.job.grade.name or '', dienst = p.PlayerData.job.onduty == true,
                status = p.PlayerData.job.onduty and Config.FMS[Player(tonumber(id)).state.ds_fms or 1] or nil }
        end
    end
    table.sort(l, function(a, b) return (a.dienst and 0 or 1) .. a.name < (b.dienst and 0 or 1) .. b.name end)
    return l
end

cb('start', false, function(src, p, j, modul)
    local d = {
        modul = modul, modulLabel = Config.ModulLabel[modul], firma = j.label,
        ich = { name = nameVon(p), rang = j.grade and j.grade.name or '', dienst = j.onduty == true, chef = j.isboss == true, status = Player(src).state.ds_fms or 1 },
        fms = Config.FMS, vorlagen = Config.Vorlagen[modul] or {}, akteArten = Config.AkteArten, taxameter = Config.Taxameter,
        kollegen = kollegen(j.name),
        brett = MySQL.query.await('SELECT id, autor, autor_name, text, zeit FROM ds_dt_brett WHERE job = ? ORDER BY id DESC LIMIT 30', { j.name }) or {},
    }
    for _, b in ipairs(d.brett) do b.eigen = b.autor == p.PlayerData.citizenid or j.isboss b.autor = nil end
    if j.isboss and started('Renewed-Banking') then
        local ok, k = pcall(function() return exports['Renewed-Banking']:getAccountMoney(j.name) end)
        d.konto = ok and k or nil
    end
    local seit = heute()
    if modul == 'taxi' then
        local r = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(SUM(betrag), 0) AS summe, COALESCE(SUM(km), 0) AS km FROM ds_dt_fahrten WHERE fahrer = ? AND zeit >= ?', { p.PlayerData.citizenid, seit })
        d.statistik = { { label = 'Fahrten heute', wert = r and r.n or 0 }, { label = 'Umsatz heute', wert = money(r and r.summe) }, { label = 'Kilometer heute', wert = (('%.1f km'):format(r and r.km or 0):gsub('%.', ',')) } }
    elseif modul == 'autohaus' then
        local r = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(SUM(preis), 0) AS summe, COALESCE(SUM(CASE WHEN haendler = ? THEN provision ELSE 0 END), 0) AS prov FROM ds_autohaus_verkaeufe WHERE zeit >= ?',
            { p.PlayerData.citizenid, os.time() - 7 * 86400 })
        d.statistik = { { label = 'Verkäufe (7 Tage)', wert = r and r.n or 0 }, { label = 'Umsatz (7 Tage)', wert = money(r and r.summe) }, { label = 'Deine Provision', wert = money(r and r.prov) } }
    elseif modul == 'rettung' then
        local e = started('ds_medical') and exports.ds_medical:GetEinsaetze() or {}
        local offen = 0
        for _, x in ipairs(e) do if not x.uebernommen then offen = offen + 1 end end
        local akten = MySQL.scalar.await('SELECT COUNT(*) FROM ds_dt_akten WHERE zeit >= ?', { seit }) or 0
        d.statistik = { { label = 'Offene Einsätze', wert = offen }, { label = 'Einsätze (1 Std.)', wert = #e }, { label = 'Akteneinträge heute', wert = akten } }
    end
    return true, d
end)

-- Zum Dienst melden / abmelden (überall)
cb('dienst', false, function(src, p, j, modul)
    local an = not j.onduty
    if modul == 'rettung' and GetResourceState('ds_medical') == 'started' then
        exports.ds_medical:SetDienst(src, an)
    else
        exports.qbx_core:SetJobDuty(src, an)
        lib.notify(src, { title = j.label, description = an and 'Dienst begonnen.' or 'Dienst beendet.', type = 'inform' })
    end
    Player(src).state:set('ds_fms', an and 2 or nil, true)
    log(('%s %s (%s)'):format(nameVon(p), an and 'meldet sich zum Dienst' or 'beendet den Dienst', j.label), { source = src })
    return true, an
end)

cb('status', true, function(src, _, _, _, n)
    n = tonumber(n)
    if not Config.FMS[n] then return false end
    Player(src).state:set('ds_fms', n, true)
    return true
end)

cb('brett', false, function(src, p, j, _, aktion, wert)
    if aktion == 'neu' then
        local t = text(wert, 2, 500)
        if not t then return false, 'Text fehlt.' end
        MySQL.insert.await('INSERT INTO ds_dt_brett (job, autor, autor_name, text, zeit) VALUES (?, ?, ?, ?, ?)', { j.name, p.PlayerData.citizenid, nameVon(p), t, os.time() })
        return true
    elseif aktion == 'loeschen' then
        if j.isboss then MySQL.update.await('DELETE FROM ds_dt_brett WHERE id = ? AND job = ?', { tonumber(wert), j.name })
        else MySQL.update.await('DELETE FROM ds_dt_brett WHERE id = ? AND job = ? AND autor = ?', { tonumber(wert), j.name, p.PlayerData.citizenid }) end
        return true
    end
    return false
end)

-- Namen zu Spielern in der Nähe (für Rechnung, Verkauf, Untersuchung)
cb('personen', false, function(src, _, _, _, ids)
    local l = {}
    local hier = GetEntityCoords(GetPlayerPed(src))
    for _, id in ipairs(type(ids) == 'table' and ids or {}) do
        id = tonumber(id)
        local p = id and id ~= src and getPlayer(id)
        if p then
            local dist = #(GetEntityCoords(GetPlayerPed(id)) - hier)
            if dist <= 8.0 then l[#l + 1] = { id = id, name = nameVon(p), abstand = math.floor(dist * 10) / 10 } end
        end
    end
    table.sort(l, function(a, b) return a.abstand < b.abstand end)
    return true, l
end)

---------------------------------------------------------------------------
-- Rettungsdienst: Einsätze, Patientenakte, Untersuchung
---------------------------------------------------------------------------

cb('einsaetze', false, function(_, _, _, modul)
    if modul ~= 'rettung' or not started('ds_medical') then return true, {} end
    local l = {}
    for _, e in ipairs(exports.ds_medical:GetEinsaetze() or {}) do
        l[#l + 1] = { id = e.id, titel = e.titel, text = e.text, strasse = e.strasse, zeit = os.date('%H:%M', e.zeit), x = e.x, y = e.y, uebernommen = e.uebernommen }
    end
    return true, l
end)

cb('einsatz', true, function(src, _, _, modul, aktion, id)
    if modul ~= 'rettung' or not started('ds_medical') then return false end
    if aktion == 'uebernehmen' then
        local c = exports.ds_medical:Uebernehmen(src, id)
        if not c then return false, 'Einsatz nicht mehr offen.' end
        Player(src).state:set('ds_fms', 3, true)
        return true, { x = c.x, y = c.y }
    elseif aktion == 'erledigt' then
        exports.ds_medical:Erledigt(src, id)
        Player(src).state:set('ds_fms', 1, true)
        return true
    end
    return false
end)

cb('patientSuche', false, function(_, _, _, modul, q)
    if modul ~= 'rettung' then return false end
    q = text(q, 2, 50)
    if not q then return true, {} end
    local like = ('%%%s%%'):format(q:gsub('[%%_]', ''))
    local rows = MySQL.query.await([[
        SELECT citizenid, charinfo FROM players
        WHERE citizenid = ? OR CONCAT(JSON_VALUE(charinfo, '$.firstname'), ' ', JSON_VALUE(charinfo, '$.lastname')) LIKE ?
        ORDER BY JSON_VALUE(charinfo, '$.lastname') LIMIT 25
    ]], { q:upper(), like }) or {}
    local l = {}
    for _, r in ipairs(rows) do
        local c = json.decode(r.charinfo) or {}
        l[#l + 1] = { citizenid = r.citizenid, name = ('%s %s'):format(c.firstname or '', c.lastname or ''), geburt = c.birthdate,
            eintraege = MySQL.scalar.await('SELECT COUNT(*) FROM ds_dt_akten WHERE citizenid = ?', { r.citizenid }) or 0 }
    end
    return true, l
end)

---Darf diesen Akteneintrag ändern: Verfasser selbst oder Leitung (Alt-Einträge ohne citizenid: über den Namen)
local function darfAendern(p, j, e)
    if j.isboss then return true end
    if e.autor then return e.autor == p.PlayerData.citizenid end
    return e.autor_name == nameVon(p)
end

local function eintraegeVon(_, p, j, cid)
    local l = MySQL.query.await([[
        SELECT e.id, e.art, e.text, e.autor, e.autor_name, e.zeit, e.geaendert, e.geaendert_von,
            (SELECT COUNT(*) FROM ds_dt_akten_verlauf v WHERE v.eintrag = e.id) AS fassungen
        FROM ds_dt_akten e WHERE e.citizenid = ? ORDER BY e.zeit DESC LIMIT 100
    ]], { cid }) or {}
    for _, e in ipairs(l) do
        e.bearbeitbar = darfAendern(p, j, e)
        e.autor = nil
    end
    return l
end

cb('akte', false, function(src, p, j, modul, cid)
    if modul ~= 'rettung' or type(cid) ~= 'string' then return false end
    local row = MySQL.single.await('SELECT charinfo, metadata FROM players WHERE citizenid = ?', { cid })
    if not row then return false, 'Person nicht gefunden.' end
    local c = json.decode(row.charinfo) or {}
    local m = json.decode(row.metadata) or {}
    return true, {
        citizenid = cid, name = ('%s %s'):format(c.firstname or '', c.lastname or ''), geburt = c.birthdate, geschlecht = c.gender == 1 and 'weiblich' or 'männlich',
        blutgruppe = m.bloodtype, telefon = c.phone,
        eintraege = eintraegeVon(src, p, j, cid),
    }
end)

cb('akteEintrag', true, function(src, p, j, modul, cid, art, t)
    if modul ~= 'rettung' or type(cid) ~= 'string' then return false end
    local gueltig = false
    for _, a in ipairs(Config.AkteArten) do if a == art then gueltig = true end end
    t = text(t, 3, 2000)
    if not gueltig or not t then return false, 'Art und Text (mind. 3 Zeichen) angeben.' end
    if not MySQL.scalar.await('SELECT 1 FROM players WHERE citizenid = ?', { cid }) then return false, 'Person nicht gefunden.' end
    MySQL.insert.await('INSERT INTO ds_dt_akten (citizenid, art, text, autor, autor_name, job, zeit) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { cid, art, t, p.PlayerData.citizenid, nameVon(p), j.name, os.time() })
    log(('%s schreibt in die Patientenakte %s (%s)'):format(nameVon(p), cid, art), { source = src })
    return true
end)

cb('akteBearbeiten', true, function(src, p, j, modul, id, art, t)
    if modul ~= 'rettung' then return false end
    local gueltig = false
    for _, a in ipairs(Config.AkteArten) do if a == art then gueltig = true end end
    t = text(t, 3, 2000)
    if not gueltig or not t then return false, 'Art und Text (mind. 3 Zeichen) angeben.' end
    local e = MySQL.single.await('SELECT id, citizenid, art, text, autor, autor_name, zeit, geaendert, geaendert_von FROM ds_dt_akten WHERE id = ?', { tonumber(id) or 0 })
    if not e then return false, 'Eintrag nicht gefunden.' end
    if not darfAendern(p, j, e) then return false, 'Nur der Verfasser oder die Leitung kann diesen Eintrag ändern.' end
    if e.art == art and e.text == t then return true end
    -- alte Fassung sichern (Dokumentationspflicht: nichts geht verloren)
    MySQL.insert.await('INSERT INTO ds_dt_akten_verlauf (eintrag, art, text, von, zeit) VALUES (?, ?, ?, ?, ?)',
        { e.id, e.art, e.text, e.geaendert_von or e.autor_name, e.geaendert or e.zeit })
    MySQL.update.await('UPDATE ds_dt_akten SET art = ?, text = ?, geaendert = ?, geaendert_von = ? WHERE id = ?', { art, t, os.time(), nameVon(p), e.id })
    log(('%s ändert Eintrag #%d in der Patientenakte %s'):format(nameVon(p), e.id, e.citizenid), { source = src })
    return true
end)

cb('akteVerlauf', false, function(_, _, _, modul, id)
    if modul ~= 'rettung' then return false end
    return true, MySQL.query.await('SELECT art, text, von, zeit FROM ds_dt_akten_verlauf WHERE eintrag = ? ORDER BY id DESC', { tonumber(id) or 0 }) or {}
end)

cb('untersuchen', true, function(src, _, _, modul, ziel)
    if modul ~= 'rettung' then return false end
    ziel = tonumber(ziel)
    local p = ziel and getPlayer(ziel)
    if not p or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(ziel))) > 3.0 then return false, 'Patient muss direkt neben dir sein.' end
    local d = { name = nameVon(p), citizenid = p.PlayerData.citizenid, befunde = {}, blut = 100, bewusstlos = false }
    if started('ds_koerper') then
        local ok, z = pcall(function() return exports.ds_koerper:GetZustand(ziel) end)
        if ok and type(z) == 'table' then
            d.blut = math.floor(tonumber(z.blut) or 100)
            for zone, liste in pairs(z.z or {}) do
                for _, v in ipairs(liste) do
                    d.befunde[#d.befunde + 1] = { zone = Config.Zonen[zone] or zone, art = Config.Verletzungen[v.a] or v.a, stufe = Config.Stufen[v.s] or tostring(v.s),
                        blutet = v.b == true and not v.v, versorgt = v.v == true, gips = v.g }
                end
            end
        end
    end
    if started('ds_medical') then
        local ok, unten = pcall(function() return exports.ds_medical:IsDowned(ziel) end)
        d.bewusstlos = ok and unten == true
    end
    local ped = GetPlayerPed(ziel)
    d.puls = d.bewusstlos and math.random(40, 55) or (d.blut < 60 and math.random(110, 140) or math.random(62, 92))
    d.leben = math.floor(math.max(0, GetEntityHealth(ped) - 100))
    return true, d
end)

---------------------------------------------------------------------------
-- Taxi: Anfragen (Handy-App), Taxameter, Fahrtenbuch
---------------------------------------------------------------------------

cb('fahrten', false, function(_, p, _, modul)
    if modul ~= 'taxi' then return false end
    local anfragen = started('ds_handy') and exports.ds_handy:GetTaxiAuftraege() or {}
    local buch = MySQL.query.await('SELECT fahrgast_name, km, minuten, betrag, zahlung, zeit FROM ds_dt_fahrten WHERE fahrer = ? ORDER BY id DESC LIMIT 30', { p.PlayerData.citizenid }) or {}
    return true, { anfragen = anfragen, buch = buch }
end)

cb('fahrtAktion', true, function(src, _, _, modul, aktion, id)
    if modul ~= 'taxi' or not started('ds_handy') then return false end
    if aktion == 'annehmen' then
        local ok, c = exports.ds_handy:TaxiAnnehmen(src, id)
        if not ok then return false, c end
        Player(src).state:set('ds_fms', 3, true)
        return true, { x = c.x, y = c.y }
    elseif aktion == 'erledigt' then
        return exports.ds_handy:TaxiErledigt(src, id)
    end
    return false
end)

local taxameter = {} -- [src] = { ab = os.time(), fahrzeug }

cb('taxameterStart', true, function(src, _, _, modul)
    if modul ~= 'taxi' then return false end
    local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return false, 'Nur am Steuer eines Fahrzeugs.' end
    taxameter[src] = { ab = os.time(), fahrzeug = veh }
    return true
end)

---Fahrt beenden: km und Wartezeit vom Client, begrenzt auf das physikalisch Mögliche. zahlung = 'rechnung' (an Fahrgast im Auto) oder 'bar'
cb('taxameterEnde', true, function(src, p, j, modul, km, wartenMin, zahlung, fahrgast)
    local t = taxameter[src]
    taxameter[src] = nil
    if modul ~= 'taxi' or not t then return false, 'Kein Taxameter aktiv.' end
    local dauer = math.max(1, os.time() - t.ab)
    km = math.max(0, math.min(tonumber(km) or 0, dauer * (Config.Taxameter.maxKmh / 3600)))
    wartenMin = math.max(0, math.min(tonumber(wartenMin) or 0, dauer / 60))
    local betrag = math.floor(Config.Taxameter.grund + km * Config.Taxameter.proKm + wartenMin * Config.Taxameter.proMinWarten + 0.5)
    local gastName
    if zahlung == 'rechnung' then
        fahrgast = tonumber(fahrgast)
        local g = fahrgast and getPlayer(fahrgast)
        if not g or GetVehiclePedIsIn(GetPlayerPed(fahrgast), false) ~= t.fahrzeug then return false, 'Der Fahrgast muss noch im Taxi sitzen.' end
        gastName = nameVon(g)
        if not started('ds_billing') then return false, 'Rechnungen nicht verfügbar.' end
        exports.ds_billing:CreateBill({ recipient = g.PlayerData.citizenid, recipientName = gastName, issuer = p.PlayerData.citizenid, issuerName = nameVon(p),
            job = j.name, jobLabel = j.label, typ = 'rechnung', amount = betrag, reason = ('Taxifahrt %.1f km'):format(km) })
    else
        zahlung = 'bar'
        fahrgast = tonumber(fahrgast)
        local g = fahrgast and getPlayer(fahrgast)
        gastName = g and nameVon(g) or nil
    end
    MySQL.insert.await('INSERT INTO ds_dt_fahrten (fahrer, fahrer_name, fahrgast_name, km, minuten, betrag, zahlung, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { p.PlayerData.citizenid, nameVon(p), gastName, math.floor(km * 10) / 10, math.floor(dauer / 60), betrag, zahlung, os.time() })
    if started('ds_karriere') then pcall(function() exports.ds_karriere:Aufgabe(src, 'fahrt') end) end
    return true, { betrag = betrag, km = km, zahlung = zahlung }
end)

cb('taxameterAbbruch', false, function(src) taxameter[src] = nil return true end)

AddEventHandler('playerDropped', function() taxameter[source] = nil end)

---------------------------------------------------------------------------
-- Autohaus: Katalog und Verkaufsbuch (Verkauf selbst über ds_vehicleshop:server:dealerSell)
---------------------------------------------------------------------------

cb('katalog', false, function(_, _, _, modul)
    if modul ~= 'autohaus' or not started('ds_vehicleshop') then return false, 'Katalog nicht verfügbar.' end
    local l = {}
    for _, e in pairs(exports.ds_vehicleshop:GetCatalog() or {}) do
        l[#l + 1] = { model = e.model, name = e.brand and (e.brand .. ' ' .. e.name) or e.name, preis = e.price, kategorie = e.category }
    end
    table.sort(l, function(a, b) return a.preis < b.preis end)
    return true, l
end)

cb('verkaeufe', false, function(_, _, _, modul)
    if modul ~= 'autohaus' or not started('ds_vehicleshop') then return false end
    return true, exports.ds_vehicleshop:GetVerkaeufe(60)
end)
