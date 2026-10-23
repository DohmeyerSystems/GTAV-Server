-- Phase 3 „Stadtleben“: Garage, Arbeit, Dienste (Leitstelle mobil), Taxi, Marktplatz, Birdy, News.
-- Nutzt Handy.* aus server/main.lua und server/apps.lua.

local APPS = {}
for _, a in ipairs(Config.Apps) do APPS[a.key] = a end

local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function text(v, min, max)
    if type(v) ~= 'string' then return nil end
    v = trim(v)
    if #v < min then return nil end
    return v:sub(1, max)
end

---App installiert + Internet (WLAN oder Netz + Datenvolumen). mb = Verbrauch dieses Abrufs
local function online(src, key, mb)
    local item, meta, g = Handy.mitApp(src, key)
    if not item then return nil, meta end
    local ok, fehler = Handy.internet(src, meta, g, mb or Config.AppDaten[key] or 0, APPS[key] and APPS[key].name or key)
    if not ok then return nil, fehler end
    return item, meta, g
end

local function mitteilen(src, app, titel, txt, extra)
    local m = { app = app, titel = titel, text = txt }
    for k, v in pairs(extra or {}) do m[k] = v end
    TriggerClientEvent('ds_handy:client:mitteilung', src, m)
end

local function meineNummer(meta)
    local s = Handy.simVon(meta)
    return s and s.nummer or nil
end

---------------------------------------------------------------------------
-- Medien (Fotos in öffentlichen Beiträgen: Kopie, damit Löschen in der Mediathek den Beitrag nicht leert)
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_medien` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `bild` longtext NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_anzeigen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `nummer` varchar(20) NOT NULL,
            `name` varchar(100) NOT NULL,
            `kategorie` varchar(20) NOT NULL,
            `titel` varchar(60) NOT NULL,
            `text` text NOT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `medium` int(11) DEFAULT NULL,
            `zeit` int(11) NOT NULL,
            `ablauf` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `ablauf` (`ablauf`),
            KEY `konto` (`konto`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_birdy_profile` (
            `konto` varchar(50) NOT NULL,
            `handle` varchar(20) NOT NULL,
            `name` varchar(40) NOT NULL,
            `bio` varchar(160) DEFAULT NULL,
            PRIMARY KEY (`konto`),
            UNIQUE KEY `handle` (`handle`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_birdy` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `text` varchar(280) NOT NULL,
            `medium` int(11) DEFAULT NULL,
            `antwort` int(11) DEFAULT NULL,
            `likes` int(11) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`),
            KEY `antwort` (`antwort`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_birdy_likes` (
            `post` int(11) NOT NULL,
            `konto` varchar(50) NOT NULL,
            PRIMARY KEY (`post`, `konto`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_news` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `autor` varchar(50) NOT NULL,
            `autor_name` varchar(100) NOT NULL,
            `titel` varchar(100) NOT NULL,
            `text` text NOT NULL,
            `medium` int(11) DEFAULT NULL,
            `eil` tinyint(1) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

---Eigenes Foto (Mediathek) als öffentliches Medium kopieren
local function medium(g, fotoId)
    fotoId = tonumber(fotoId)
    if not fotoId then return nil end
    local bild = MySQL.scalar.await('SELECT bild FROM ds_handy_fotos WHERE id = ? AND konto = ?', { fotoId, g.konto })
    if not bild then return nil end
    return MySQL.insert.await('INSERT INTO ds_handy_medien (bild, zeit) VALUES (?, ?)', { bild, os.time() })
end

-- Bild eines Beitrags/einer Anzeige laden (0,3 MB)
lib.callback.register('ds_handy:server:medium', function(src, id, app)
    if not APPS[app] then return false end
    local item, fehler = online(src, app, 0.3)
    if not item then return false, fehler end
    local bild = MySQL.scalar.await('SELECT bild FROM ds_handy_medien WHERE id = ?', { tonumber(id) })
    return bild ~= nil, bild
end)

---------------------------------------------------------------------------
-- Garage: eigene Fahrzeuge, Papiere, Zustand, orten
---------------------------------------------------------------------------

local STATUS = { [0] = 'unterwegs', [1] = 'garage', [2] = 'verwahrt' }

lib.callback.register('ds_handy:server:garage', function(src)
    local item, fehler = online(src, 'garage')
    if not item then return false, fehler end
    if not started('qbx_vehicles') then return false, 'Fahrzeugdaten nicht erreichbar.' end
    local cid = Handy.cidOf(src)
    local modelle = exports.qbx_core:GetVehiclesByName() or {}
    local garagen = started('qbx_garages') and exports.qbx_garages:GetGarages() or {}
    local liste = {}
    for _, v in ipairs(exports.qbx_vehicles:GetPlayerVehicles({ citizenid = cid }) or {}) do
        local m = modelle[v.modelName] or {}
        local props = v.props or {}
        local papiere
        if started('ds_zulassung') then
            local ok, p = pcall(function() return exports.ds_zulassung:GetPapiere(v.id) end)
            papiere = ok and p or nil
        end
        local gar = garagen[v.garage]
        liste[#liste + 1] = {
            id = v.id, kennzeichen = trim(props.plate), name = trim(((m.brand or '') .. ' ' .. (m.name or v.modelName))),
            status = STATUS[v.state] or 'garage', garage = gar and gar.label or v.garage, abschlepp = v.depotPrice or 0,
            tank = props.fuelLevel and math.floor(props.fuelLevel) or nil,
            motor = props.engineHealth and math.floor(props.engineHealth / 10) or nil,
            karosserie = props.bodyHealth and math.floor(props.bodyHealth / 10) or nil,
            papiere = papiere,
        }
    end
    table.sort(liste, function(a, b) return a.name < b.name end)
    return true, liste
end)

lib.callback.register('ds_handy:server:garageOrten', function(src, id)
    local item, fehler = online(src, 'garage', 0.05)
    if not item then return false, fehler end
    local v = exports.qbx_vehicles:GetPlayerVehicle(tonumber(id), { citizenid = Handy.cidOf(src) })
    if not v then return false, 'Fahrzeug nicht gefunden.' end
    local garagen = started('qbx_garages') and exports.qbx_garages:GetGarages() or {}
    if v.state == 0 then
        local kz = trim(v.props and v.props.plate):upper()
        for _, veh in ipairs(GetAllVehicles()) do
            if trim(GetVehicleNumberPlateText(veh)):upper() == kz then
                local c = GetEntityCoords(veh)
                return true, { x = c.x, y = c.y, text = 'GPS-Position des Fahrzeugs' }
            end
        end
        return false, 'Kein GPS-Signal. Das Fahrzeug ist nicht mehr auf der Straße – vermutlich abgeschleppt (Verwahrstelle).'
    end
    local gar = garagen[v.garage]
    if v.state == 2 or not gar then
        for _, g in pairs(garagen) do
            if g.type == 'depot' and g.accessPoints and g.accessPoints[1] then
                local c = g.accessPoints[1].coords
                return true, { x = c.x, y = c.y, text = g.label }
            end
        end
    end
    if gar and gar.accessPoints and gar.accessPoints[1] then
        local c = gar.accessPoints[1].coords
        return true, { x = c.x, y = c.y, text = gar.label }
    end
    return false, 'Standort unbekannt.'
end)

---------------------------------------------------------------------------
-- Arbeit: Job, Firma, Immobilien (Karriere holt der Client direkt bei ds_karriere)
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:arbeit', function(src)
    local item, fehler = online(src, 'arbeit')
    if not item then return false, fehler end
    local p = getPlayer(src)
    if not p then return false end
    local j = p.PlayerData.job
    local d = { job = { name = j.name, label = j.label, rang = j.grade and j.grade.name, dienst = j.onduty == true, chef = j.isboss == true } }
    if started('ds_firmen') then
        local ok, f = pcall(function() return exports.ds_firmen:GetFirma(src) end)
        d.firma = ok and f or nil
    end
    if started('ds_immobilien') then
        local ok, l = pcall(function() return exports.ds_immobilien:GetObjekte(p.PlayerData.citizenid) end)
        d.immobilien = {}
        for _, o in ipairs(ok and l or {}) do
            d.immobilien[#d.immobilien + 1] = { id = o.id, name = o.name, adresse = o.adresse, art = o.art, x = o.tuer and o.tuer.x, y = o.tuer and o.tuer.y }
        end
    end
    return true, d
end)

---------------------------------------------------------------------------
-- Taxi (Kunden) und Dienste (Polizei, Rettungsdienst, Werkstatt, Taxi)
---------------------------------------------------------------------------

local taxi, taxiId = {}, 0 -- [id] = { id, src, name, nummer, x, y, z, strasse, text, zeit, fahrer, fahrerName }

local function taxiFahrer()
    local l = {}
    for _, id in ipairs(GetPlayers()) do
        local p = getPlayer(tonumber(id))
        if p and p.PlayerData.job.name == Config.TaxiJob and p.PlayerData.job.onduty then l[#l + 1] = tonumber(id) end
    end
    return l
end

local function taxiAufraeumen()
    local jetzt = os.time()
    for id, a in pairs(taxi) do
        if jetzt - a.zeit > 1800 or GetPlayerPed(a.src) == 0 then taxi[id] = nil end
    end
end

local function meinTaxi(src)
    for _, a in pairs(taxi) do if a.src == src then return a end end
end

lib.callback.register('ds_handy:server:taxi', function(src)
    local item, fehler = online(src, 'taxi')
    if not item then return false, fehler end
    taxiAufraeumen()
    local a = meinTaxi(src)
    return true, { fahrer = #taxiFahrer(), auftrag = a and { id = a.id, fahrer = a.fahrerName, fahrerNummer = a.fahrerNummer, minuten = math.floor((os.time() - a.zeit) / 60) } or nil }
end)

lib.callback.register('ds_handy:server:taxiRufen', function(src, hinweis, strasse)
    local item, meta = online(src, 'taxi', 0.05)
    if not item then return false, meta end
    taxiAufraeumen()
    if meinTaxi(src) then return false, 'Du hast schon ein Taxi bestellt.' end
    local fahrer = taxiFahrer()
    if #fahrer == 0 then return false, 'Gerade ist kein Taxifahrer im Dienst.' end
    local nummer = meineNummer(meta)
    if not nummer then return false, 'Ohne SIM-Karte kann der Fahrer dich nicht erreichen.' end
    local c = GetEntityCoords(GetPlayerPed(src))
    taxiId = taxiId + 1
    taxi[taxiId] = { id = taxiId, src = src, name = Handy.charName(src), nummer = nummer, x = c.x, y = c.y, z = c.z,
        strasse = text(strasse, 1, 80) or 'Unbekannt', text = text(hinweis, 1, 140) or '', zeit = os.time() }
    for _, f in ipairs(fahrer) do
        mitteilen(f, 'dienste', 'Taxi-Auftrag', ('%s · %s'):format(taxi[taxiId].strasse, taxi[taxiId].text ~= '' and taxi[taxiId].text or 'Abholung'))
    end
    return true, #fahrer
end)

lib.callback.register('ds_handy:server:taxiStornieren', function(src)
    local a = meinTaxi(src)
    if not a then return false end
    taxi[a.id] = nil
    if a.fahrer then mitteilen(a.fahrer, 'dienste', 'Taxi storniert', ('%s hat die Fahrt storniert.'):format(a.name)) end
    return true
end)

---Bereich des Spielers im Dienst
local function bereich(src)
    local p = getPlayer(src)
    local j = p and p.PlayerData.job
    if not j or not j.onduty then return nil end
    if j.type == 'leo' then return 'polizei', j end
    if j.type == 'ems' then return 'rettung', j end
    if j.name == Config.WerkstattJob then return 'werkstatt', j end
    if j.name == Config.TaxiJob then return 'taxi', j end
end

local function fmsVon(src) return Player(src).state.ds_fms or 1 end

local function kollegenGleicherArt(art)
    local l = {}
    for _, id in ipairs(GetPlayers()) do
        local s = tonumber(id)
        if bereich(s) == art then
            l[#l + 1] = { name = Handy.charName(s), status = Config.FMS[fmsVon(s)] or '' }
        end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end

lib.callback.register('ds_handy:server:dienste', function(src)
    local item, fehler = online(src, 'dienste')
    if not item then return false, fehler end
    local art, job = bereich(src)
    if not art then return true, { art = nil } end
    local d = { art = art, label = job.label, status = fmsVon(src), statusListe = Config.FMS, einsaetze = {}, kollegen = {} }
    if art == 'polizei' and started('ds_police') then
        for _, e in ipairs(exports.ds_police:GetDispatches() or {}) do
            local c = e.coords
            d.einsaetze[#d.einsaetze + 1] = { id = e.id, titel = e.title, text = e.text, strasse = e.street, zeit = e.time, x = c and c.x, y = c and c.y,
                uebernommen = e.assigned, telefon = e.phone }
        end
        for _, o in ipairs(exports.ds_police:GetOfficers() or {}) do
            d.kollegen[#d.kollegen + 1] = { name = (o.callsign and (o.callsign .. ' · ') or '') .. o.name, status = o.statusLabel or '' }
            if o.source == src then d.status = o.status end
        end
    elseif art == 'rettung' and started('ds_medical') then
        for _, e in ipairs(exports.ds_medical:GetEinsaetze() or {}) do
            d.einsaetze[#d.einsaetze + 1] = { id = e.id, titel = e.titel, text = e.text, strasse = e.strasse, zeit = os.date('%H:%M', e.zeit), x = e.x, y = e.y,
                uebernommen = e.uebernommen, erledigen = true }
        end
        d.kollegen = kollegenGleicherArt(art)
    elseif art == 'werkstatt' and started('ds_mechaniker') then
        for _, a in ipairs(exports.ds_mechaniker:GetAuftraege() or {}) do
            d.einsaetze[#d.einsaetze + 1] = { id = a.id, titel = a.art == 'abschleppen' and 'Abschleppen' or 'Panne', text = ('%s%s'):format(a.name, a.text ~= '' and (' – ' .. a.text) or ''),
                strasse = a.strasse, zeit = ('vor %d Min.'):format(a.minuten), uebernommen = a.mechaniker, telefon = a.telefon, erledigen = true }
        end
        d.kollegen = kollegenGleicherArt(art)
    elseif art == 'taxi' then
        taxiAufraeumen()
        for _, a in pairs(taxi) do
            d.einsaetze[#d.einsaetze + 1] = { id = a.id, titel = 'Abholung', text = ('%s%s'):format(a.name, a.text ~= '' and (' – ' .. a.text) or ''), strasse = a.strasse,
                zeit = ('vor %d Min.'):format(math.floor((os.time() - a.zeit) / 60)), x = a.x, y = a.y, uebernommen = a.fahrerName, telefon = a.nummer, erledigen = true }
        end
        table.sort(d.einsaetze, function(a, b) return a.id > b.id end)
        d.kollegen = kollegenGleicherArt(art)
    end
    return true, d
end)

lib.callback.register('ds_handy:server:dienstStatus', function(src, n)
    n = tonumber(n)
    local art = bereich(src)
    if not art or not Config.FMS[n] then return false end
    Player(src).state:set('ds_fms', n, true)
    if art == 'polizei' and started('ds_police') then exports.ds_police:SetStatus(src, n) end
    return true
end)

---Taxi-Auftrag übernehmen (Dienste-App und Dienst-Tablet)
function TaxiAnnehmen(src, id)
    local a = taxi[tonumber(id) or 0]
    if not a then return false, 'Auftrag nicht mehr offen.' end
    if a.fahrer and a.fahrer ~= src then return false, ('Schon übernommen von %s.'):format(a.fahrerName) end
    local _, meta = Handy.mitApp(src)
    a.fahrer, a.fahrerName, a.fahrerNummer = src, Handy.charName(src), type(meta) == 'table' and meineNummer(meta) or nil
    if GetPlayerPed(a.src) ~= 0 then
        local c = GetEntityCoords(GetPlayerPed(a.src))
        a.x, a.y, a.z = c.x, c.y, c.z
        mitteilen(a.src, 'taxi', 'Dein Taxi kommt', ('%s ist unterwegs zu dir.%s'):format(a.fahrerName, a.fahrerNummer and (' Tel. ' .. a.fahrerNummer) or ''))
    end
    return true, vec3(a.x, a.y, a.z)
end

-- Für das Dienst-Tablet (ds_diensttablet)
exports('GetTaxiAuftraege', function()
    taxiAufraeumen()
    local l = {}
    for _, a in pairs(taxi) do
        l[#l + 1] = { id = a.id, name = a.name, nummer = a.nummer, strasse = a.strasse, text = a.text, minuten = math.floor((os.time() - a.zeit) / 60),
            x = a.x, y = a.y, fahrer = a.fahrerName }
    end
    table.sort(l, function(x, y) return x.id > y.id end)
    return l
end)
exports('TaxiAnnehmen', function(src, id) return TaxiAnnehmen(src, id) end)
exports('TaxiErledigt', function(src, id)
    local a = taxi[tonumber(id) or 0]
    if a and (a.fahrer == src or not a.fahrer) then taxi[a.id] = nil return true end
    return false
end)

lib.callback.register('ds_handy:server:dienstUebernehmen', function(src, id)
    local item, fehler = online(src, 'dienste', 0.02)
    if not item then return false, fehler end
    local art = bereich(src)
    id = tonumber(id)
    local ziel
    if art == 'polizei' and started('ds_police') then
        local d = exports.ds_police:AssignDispatch(src, id)
        if not d then return false, 'Einsatz nicht mehr offen.' end
        ziel = d.coords
    elseif art == 'rettung' and started('ds_medical') then
        ziel = exports.ds_medical:Uebernehmen(src, id)
        if not ziel then return false, 'Einsatz nicht mehr offen.' end
    elseif art == 'werkstatt' and started('ds_mechaniker') then
        local ok, c = exports.ds_mechaniker:Annehmen(src, id)
        if not ok then return false, c or 'Auftrag nicht mehr offen.' end
        ziel = c
    elseif art == 'taxi' then
        local ok, c = TaxiAnnehmen(src, id)
        if not ok then return false, c end
        ziel = c
    else
        return false, 'Nicht im Dienst.'
    end
    Player(src).state:set('ds_fms', 3, true)
    if art == 'polizei' then exports.ds_police:SetStatus(src, 3) end
    return true, ziel and { x = ziel.x, y = ziel.y } or nil
end)

lib.callback.register('ds_handy:server:dienstErledigt', function(src, id)
    local art = bereich(src)
    id = tonumber(id)
    if art == 'rettung' and started('ds_medical') then exports.ds_medical:Erledigt(src, id)
    elseif art == 'werkstatt' and started('ds_mechaniker') then exports.ds_mechaniker:Erledigt(src, id)
    elseif art == 'taxi' and taxi[id] and (taxi[id].fahrer == src or not taxi[id].fahrer) then taxi[id] = nil
    else return false end
    Player(src).state:set('ds_fms', 1, true)
    return true
end)

AddEventHandler('playerDropped', function()
    local src = source
    for id, a in pairs(taxi) do
        if a.src == src then taxi[id] = nil
        elseif a.fahrer == src then a.fahrer, a.fahrerName, a.fahrerNummer = nil, nil, nil end
    end
end)

---------------------------------------------------------------------------
-- Marktplatz: Kleinanzeigen (7 Tage, max. 5 je Konto)
---------------------------------------------------------------------------

local KATEGORIEN = {}
for _, k in ipairs(Config.Markt.kategorien) do KATEGORIEN[k.key] = k end

lib.callback.register('ds_handy:server:markt', function(src, kategorie)
    local item, fehler, g = online(src, 'markt')
    if not item then return false, fehler end
    local jetzt = os.time()
    local sql = 'SELECT id, konto, nummer, name, kategorie, titel, text, preis, medium, zeit FROM ds_handy_anzeigen WHERE ablauf > ?'
    local args = { jetzt }
    if KATEGORIEN[kategorie] then sql = sql .. ' AND kategorie = ?' args[#args + 1] = kategorie end
    local liste = MySQL.query.await(sql .. ' ORDER BY zeit DESC LIMIT 80', args) or {}
    for _, a in ipairs(liste) do a.eigen = a.konto == g.konto a.konto = nil end
    return true, liste
end)

lib.callback.register('ds_handy:server:marktAnzeige', function(src, d)
    local item, meta, g = online(src, 'markt', 0.1)
    if not item then return false, meta end
    if type(d) ~= 'table' or not KATEGORIEN[d.kategorie] then return false, 'Kategorie wählen.' end
    local titel, txt = text(d.titel, 3, 60), text(d.text, 3, 1000)
    if not titel or not txt then return false, 'Titel (mind. 3 Zeichen) und Text angeben.' end
    local nummer = meineNummer(meta)
    if not nummer then return false, 'Ohne SIM-Karte kann dich niemand erreichen.' end
    local aktiv = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_anzeigen WHERE konto = ? AND ablauf > ?', { g.konto, os.time() }) or 0
    if aktiv >= Config.Markt.maxJeKonto then return false, ('Höchstens %d aktive Anzeigen.'):format(Config.Markt.maxJeKonto) end
    local preis = math.max(0, math.min(100000000, math.floor(tonumber(d.preis) or 0)))
    local m = d.foto and medium(g, d.foto) or nil
    local jetzt = os.time()
    local id = MySQL.insert.await('INSERT INTO ds_handy_anzeigen (konto, nummer, name, kategorie, titel, text, preis, medium, zeit, ablauf) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { g.konto, nummer, Handy.charName(src), d.kategorie, titel, txt, preis, m, jetzt, jetzt + Config.Markt.tage * 86400 })
    return id ~= nil, id
end)

lib.callback.register('ds_handy:server:marktLoeschen', function(src, id)
    local item, _, g = Handy.mitApp(src, 'markt')
    if not item then return false end
    MySQL.update.await('DELETE FROM ds_handy_anzeigen WHERE id = ? AND konto = ?', { tonumber(id), g.konto })
    return true
end)

---------------------------------------------------------------------------
-- Birdy: Kurzbeiträge (280 Zeichen), Fotos, Antworten, Likes, Profil mit @Name
---------------------------------------------------------------------------

local function birdyProfil(konto)
    return MySQL.single.await('SELECT handle, name, bio FROM ds_handy_birdy_profile WHERE konto = ?', { konto })
end

local SELECT_POST = [[SELECT b.id, b.text, b.medium, b.antwort, b.likes, b.zeit, p.handle, p.name, (b.konto = ?) AS eigen,
    (SELECT COUNT(*) FROM ds_handy_birdy x WHERE x.antwort = b.id) AS antworten,
    EXISTS(SELECT 1 FROM ds_handy_birdy_likes l WHERE l.post = b.id AND l.konto = ?) AS geliked
    FROM ds_handy_birdy b JOIN ds_handy_birdy_profile p ON p.konto = b.konto]]

lib.callback.register('ds_handy:server:birdy', function(src, ansicht, wert)
    local item, fehler, g = online(src, 'birdy')
    if not item then return false, fehler end
    local profil = birdyProfil(g.konto)
    local posts
    if ansicht == 'post' then
        posts = MySQL.query.await(SELECT_POST .. ' WHERE b.id = ? OR b.antwort = ? ORDER BY (b.id = ?) DESC, b.zeit ASC LIMIT 60', { g.konto, g.konto, tonumber(wert), tonumber(wert), tonumber(wert) })
    elseif ansicht == 'profil' and type(wert) == 'string' then
        posts = MySQL.query.await(SELECT_POST .. ' WHERE p.handle = ? ORDER BY b.zeit DESC LIMIT 50', { g.konto, g.konto, wert })
    else
        posts = MySQL.query.await(SELECT_POST .. ' WHERE b.antwort IS NULL ORDER BY b.zeit DESC LIMIT 50', { g.konto, g.konto })
    end
    for _, p in ipairs(posts or {}) do p.eigen = p.eigen == 1 or p.eigen == true p.geliked = p.geliked == 1 or p.geliked == true end
    return true, { profil = profil, posts = posts or {} }
end)

lib.callback.register('ds_handy:server:birdyProfil', function(src, handle, name, bio)
    local item, fehler, g = online(src, 'birdy', 0.02)
    if not item then return false, fehler end
    handle = type(handle) == 'string' and handle:lower():gsub('^@', '') or ''
    if not handle:match('^[a-z0-9_]+$') or #handle < 3 or #handle > 15 then return false, '@Name: 3–15 Zeichen, nur a–z, 0–9 und _.' end
    name = text(name, 2, 40)
    if not name then return false, 'Anzeigename angeben.' end
    local belegt = MySQL.scalar.await('SELECT konto FROM ds_handy_birdy_profile WHERE handle = ?', { handle })
    if belegt and belegt ~= g.konto then return false, ('@%s ist schon vergeben.'):format(handle) end
    MySQL.insert.await('INSERT INTO ds_handy_birdy_profile (konto, handle, name, bio) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE handle = VALUES(handle), name = VALUES(name), bio = VALUES(bio)',
        { g.konto, handle, name, text(bio, 1, 160) })
    return true
end)

local letzterPost = {}
lib.callback.register('ds_handy:server:birdyPost', function(src, txt, foto, antwort)
    local item, fehler, g = online(src, 'birdy', 0.05)
    if not item then return false, fehler end
    local profil = birdyProfil(g.konto)
    if not profil then return false, 'Erst ein Profil anlegen.' end
    txt = text(txt, 1, 280)
    if not txt then return false, 'Leerer Beitrag.' end
    if letzterPost[g.konto] and os.time() - letzterPost[g.konto] < 15 then return false, 'Nicht so schnell – warte ein paar Sekunden.' end
    letzterPost[g.konto] = os.time()
    antwort = tonumber(antwort)
    if antwort and not MySQL.scalar.await('SELECT id FROM ds_handy_birdy WHERE id = ?', { antwort }) then antwort = nil end
    local m = foto and medium(g, foto) or nil
    local id = MySQL.insert.await('INSERT INTO ds_handy_birdy (konto, text, medium, antwort, zeit) VALUES (?, ?, ?, ?, ?)', { g.konto, txt, m, antwort, os.time() })
    Handy.log(('Birdy @%s: %s'):format(profil.handle, txt), { source = src })
    return id ~= nil, id
end)

lib.callback.register('ds_handy:server:birdyLike', function(src, id)
    local item, fehler, g = online(src, 'birdy', 0.01)
    if not item then return false, fehler end
    id = tonumber(id)
    if MySQL.scalar.await('SELECT 1 FROM ds_handy_birdy_likes WHERE post = ? AND konto = ?', { id, g.konto }) then
        MySQL.update.await('DELETE FROM ds_handy_birdy_likes WHERE post = ? AND konto = ?', { id, g.konto })
        MySQL.update.await('UPDATE ds_handy_birdy SET likes = GREATEST(likes - 1, 0) WHERE id = ?', { id })
        return true, false
    end
    MySQL.insert.await('INSERT IGNORE INTO ds_handy_birdy_likes (post, konto) VALUES (?, ?)', { id, g.konto })
    MySQL.update.await('UPDATE ds_handy_birdy SET likes = likes + 1 WHERE id = ?', { id })
    return true, true
end)

lib.callback.register('ds_handy:server:birdyLoeschen', function(src, id)
    local item, _, g = Handy.mitApp(src, 'birdy')
    if not item then return false end
    id = tonumber(id)
    if MySQL.update.await('DELETE FROM ds_handy_birdy WHERE id = ? AND konto = ?', { id, g.konto }) > 0 then
        -- Antworten verschwinden mit dem Beitrag
        MySQL.update.await('DELETE l FROM ds_handy_birdy_likes l JOIN ds_handy_birdy b ON b.id = l.post WHERE b.antwort = ?', { id })
        MySQL.update.await('DELETE FROM ds_handy_birdy WHERE antwort = ?', { id })
        MySQL.update.await('DELETE FROM ds_handy_birdy_likes WHERE post = ?', { id })
    end
    return true
end)

---------------------------------------------------------------------------
-- News (Weazel News): Artikel schreiben nur Reporter im Dienst, Eilmeldung an alle mit der App
---------------------------------------------------------------------------

local function istReporter(src)
    local p = getPlayer(src)
    local j = p and p.PlayerData.job
    return j and j.name == Config.ReporterJob and j.onduty, j
end

lib.callback.register('ds_handy:server:news', function(src)
    local item, fehler = online(src, 'news')
    if not item then return false, fehler end
    local liste = MySQL.query.await('SELECT id, autor_name, titel, text, medium, eil, zeit, autor FROM ds_handy_news ORDER BY zeit DESC LIMIT 40') or {}
    local cid = Handy.cidOf(src)
    local reporter, j = istReporter(src)
    for _, a in ipairs(liste) do
        a.eigen = a.autor == cid or (reporter and j.isboss) or false
        a.autor = nil
        a.eil = a.eil == 1 or a.eil == true
    end
    return true, { artikel = liste, reporter = reporter == true }
end)

lib.callback.register('ds_handy:server:newsSchreiben', function(src, d)
    local item, meta, g = online(src, 'news', 0.1)
    if not item then return false, meta end
    if not istReporter(src) then return false, 'Nur Reporter im Dienst können Artikel veröffentlichen.' end
    if type(d) ~= 'table' then return false end
    local titel, txt = text(d.titel, 5, 100), text(d.text, 20, 6000)
    if not titel or not txt then return false, 'Titel (mind. 5) und Text (mind. 20 Zeichen) angeben.' end
    local m = d.foto and medium(g, d.foto) or nil
    local id = MySQL.insert.await('INSERT INTO ds_handy_news (autor, autor_name, titel, text, medium, eil, zeit) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { Handy.cidOf(src), Handy.charName(src), titel, txt, m, d.eil and 1 or 0, os.time() })
    if d.eil then
        TriggerClientEvent('ds_handy:client:mitteilung', -1, { app = 'news', titel = 'Eilmeldung · Weazel News', text = titel, nurMitApp = true })
    end
    Handy.log(('News-Artikel #%d „%s“ von %s'):format(id or 0, titel, Handy.charName(src)), { source = src })
    return id ~= nil, id
end)

lib.callback.register('ds_handy:server:newsLoeschen', function(src, id)
    local item = Handy.mitApp(src, 'news')
    if not item then return false end
    local reporter, j = istReporter(src)
    if reporter and j.isboss then
        MySQL.update.await('DELETE FROM ds_handy_news WHERE id = ?', { tonumber(id) })
    else
        MySQL.update.await('DELETE FROM ds_handy_news WHERE id = ? AND autor = ?', { tonumber(id), Handy.cidOf(src) })
    end
    return true
end)
