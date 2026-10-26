-- Firmen in Spielerhand: Standorte, Kauf beim Gewerbeamt, Firmenkonto, Ränge/Rechte, Dienst und Lohn,
-- Lager/Regal, Selbstbedienung (ox_inventory-Shop aus dem Regal), Kasse, Großhandel, Herstellung, Pacht, Verkauf

local ox = exports.ox_inventory
local bank = exports['Renewed-Banking']

local standorte = {}  -- [id] = { id, name, typ, preis, pacht, punkte = {}, shop = 'General 1'? }
local firmen = {}     -- [id] = { id, standort, name, typ, inhaber, inhaberName, offen, daten = { preise, raenge, bank }, faellig, rueckstand }
local mitglieder = {} -- [firmaId][citizenid] = { name, rang }
local dienst = {}     -- [src] = firmaId
local uebernommen = {} -- ['General 1'] = firmaId
local herstellung = {} -- [src] = { firma, rezept, anzahl, start }

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

---Mail ins Handy-Postfach (ds_handy), kommt auch offline an
local function mail(citizenid, von, betreff, text)
    if citizenid and GetResourceState('ds_handy') == 'started' then exports.ds_handy:Mail(citizenid, von, betreff, text) end
end

local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function enc(v) return v and json.encode(v) or nil end
local function dec(s)
    if not s or s == '' then return nil end
    local ok, v = pcall(json.decode, s)
    return ok and v or nil
end
local function v3(t) return t and vec3(t.x, t.y, t.z) end
local function v4(t) return t and vec4(t.x, t.y, t.z, t.w or 0.0) end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Firma', description = msg, type = kind or 'inform', duration = 8000 })
end

local function log(message, opts)
    if started('ds_logs') then exports.ds_logs:Log('wirtschaft', message, opts) else print('[ds_firmen] ' .. message) end
end

local function cidOf(src)
    local p = getPlayer(src)
    return p and p.PlayerData.citizenid
end

local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local function pedPos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function istAdmin(src) return IsPlayerAceAllowed(src, Config.AdminAce) end

local function konto(f) return ('firma_%d'):format(f.id) end
local function lagerId(f) return ('firma_%d_lager'):format(f.id) end
local function regalId(f) return ('firma_%d_regal'):format(f.id) end
local function shopTyp(f) return ('firma_%d'):format(f.id) end

local function typOf(f) return Config.Typen[f.typ] or {} end

local function nahAnPunkt(src, standort, punkt, r)
    local p = standort and standort.punkte[punkt]
    return p ~= nil and #(pedPos(src) - v3(p)) <= (r or 3.0)
end

local function nahAmStandort(src, standort, r)
    for _, p in pairs(standort.punkte) do
        if #(pedPos(src) - v3(p)) <= r then return true end
    end
    return false
end

---Zustimmung einer Person (Dialog beim Ziel)
local function zustimmung(ziel, frage)
    local ok, antwort = pcall(lib.callback.await, 'ds_firmen:client:zustimmung', ziel, frage)
    return ok and antwort == true
end

---Bezahlen: erst Bank, dann Bargeld
local function bezahlen(src, betrag, grund)
    local p = getPlayer(src)
    if not p then return false end
    if p.Functions.GetMoney('bank') >= betrag then return p.Functions.RemoveMoney('bank', betrag, grund) end
    if p.Functions.GetMoney('cash') >= betrag then return p.Functions.RemoveMoney('cash', betrag, grund) end
    return false
end

---Bezahlen an der Kasse: erst Bargeld, dann Karte
local function bezahlenKasse(src, betrag, grund)
    local p = getPlayer(src)
    if not p then return false end
    if p.Functions.GetMoney('cash') >= betrag then return p.Functions.RemoveMoney('cash', betrag, grund), 'bar' end
    if p.Functions.GetMoney('bank') >= betrag then return p.Functions.RemoveMoney('bank', betrag, grund), 'Karte' end
    return false
end

local function kontostand(f) return tonumber(bank:getAccountMoney(konto(f))) or 0 end

local function abbuchen(f, betrag, titel, text, empfaenger)
    if betrag <= 0 then return true end
    if kontostand(f) < betrag or not bank:removeAccountMoney(konto(f), betrag) then return false end
    bank:handleTransaction(konto(f), titel, betrag, text, f.name, empfaenger or titel, 'withdraw')
    return true
end

local function gutschreiben(f, betrag, titel, text, von)
    if betrag <= 0 then return end
    bank:addAccountMoney(konto(f), betrag)
    bank:handleTransaction(konto(f), titel, betrag, text, von or titel, f.name, 'deposit')
end

local function anStaat(betrag, titel, text, von)
    if betrag <= 0 or not started('Renewed-Banking') then return end
    if bank:getAccountMoney(Config.Staatskonto) == false then pcall(function() bank:CreateJobAccount({ name = Config.Staatskonto, label = 'Staatskasse' }, 0) end) end
    bank:addAccountMoney(Config.Staatskonto, betrag)
    bank:handleTransaction(Config.Staatskonto, titel, betrag, text, von or titel, 'Staatskasse', 'deposit')
end

---Einnahme aus einem Verkauf: Umsatzsteuer an die Staatskasse, Rest aufs Firmenkonto
local function einnahme(f, brutto, text, von)
    local steuer = math.floor(brutto * Config.Umsatzsteuer + 0.5)
    gutschreiben(f, brutto - steuer, 'Umsatz', text, von)
    anStaat(steuer, 'Umsatzsteuer', ('%s: %s'):format(f.name, text), f.name)
end

---------------------------------------------------------------------------
-- Rollen und Rechte
---------------------------------------------------------------------------

---Firma und Rolle eines Charakters (Inhaber oder Mitarbeiter)
local function firmaVonCid(cid)
    if not cid then return end
    for id, f in pairs(firmen) do
        if f.inhaber == cid then return f, true end
        if mitglieder[id] and mitglieder[id][cid] then return f, false, mitglieder[id][cid] end
    end
end

local function rolle(src, f)
    local cid = cidOf(src)
    if not cid or not f then return end
    if f.inhaber == cid then return { inhaber = true, rang = { name = 'Inhaber/in', lohn = 0, rechte = {} } } end
    local m = mitglieder[f.id] and mitglieder[f.id][cid]
    if not m then return end
    return { inhaber = false, rangIndex = m.rang, rang = f.daten.raenge[m.rang] or { name = '?', lohn = 0, rechte = {} } }
end

local function recht(src, f, key)
    local r = rolle(src, f)
    if not r then return false end
    return r.inhaber or (r.rang.rechte and r.rang.rechte[key] == true)
end

local function rechteListe(src, f)
    local r = rolle(src, f)
    if not r then return {} end
    local out = {}
    for _, re in ipairs(Config.Rechte) do out[re.key] = r.inhaber or (r.rang.rechte and r.rang.rechte[re.key] == true) end
    return out
end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen_standorte` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `name` varchar(100) NOT NULL,
            `typ` varchar(30) NOT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `pacht` int(11) NOT NULL DEFAULT 0,
            `punkte` longtext DEFAULT NULL,
            `shop` varchar(40) DEFAULT NULL,
            PRIMARY KEY (`id`),
            UNIQUE KEY `shop` (`shop`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `standort` int(11) NOT NULL,
            `name` varchar(60) NOT NULL,
            `typ` varchar(30) NOT NULL,
            `inhaber` varchar(50) NOT NULL,
            `inhaber_name` varchar(100) NOT NULL,
            `offen` tinyint(1) NOT NULL DEFAULT 0,
            `daten` longtext DEFAULT NULL,
            `faellig` int(11) NOT NULL DEFAULT 0,
            `rueckstand` int(11) NOT NULL DEFAULT 0,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            UNIQUE KEY `standort` (`standort`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_firmen_mitglieder` (
            `firma` int(11) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `rang` int(11) NOT NULL DEFAULT 1,
            PRIMARY KEY (`firma`, `citizenid`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function standortSpeichern(s)
    MySQL.update.await('UPDATE ds_firmen_standorte SET name = ?, typ = ?, preis = ?, pacht = ?, punkte = ? WHERE id = ?',
        { s.name, s.typ, s.preis, s.pacht, enc(s.punkte), s.id })
end

local function firmaSpeichern(f)
    MySQL.update.await('UPDATE ds_firmen SET name = ?, inhaber = ?, inhaber_name = ?, offen = ?, daten = ?, faellig = ?, rueckstand = ? WHERE id = ?',
        { f.name, f.inhaber, f.inhaberName, f.offen and 1 or 0, enc(f.daten), f.faellig, f.rueckstand, f.id })
end

---------------------------------------------------------------------------
-- Öffentliche Daten für die Clients
---------------------------------------------------------------------------

local function oeffentlich(s)
    local f
    for _, x in pairs(firmen) do if x.standort == s.id then f = x break end end
    return { id = s.id, name = s.name, typ = s.typ, preis = s.preis, pacht = s.pacht, punkte = s.punkte, shop = s.shop,
        firma = f and f.id or nil, firmaName = f and f.name or nil, offen = f and f.offen or false }
end

local function standortVon(f) return standorte[f.standort] end

local function senden(s) if s then TriggerClientEvent('ds_firmen:client:standort', -1, oeffentlich(s)) end end

local function meineDaten(src)
    local f, inhaber = firmaVonCid(cidOf(src))
    if not f then return nil end
    local r = rolle(src, f)
    return { firma = f.id, name = f.name, typ = f.typ, standort = f.standort, inhaber = inhaber, rang = r and r.rang.name,
        rechte = rechteListe(src, f), dienst = dienst[src] == f.id }
end

local function meineSenden(src) TriggerClientEvent('ds_firmen:client:meine', src, meineDaten(src)) end

local function mitgliederSenden(f)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local mf = firmaVonCid(cidOf(src))
        if mf and mf.id == f.id then meineSenden(src) end
    end
end

lib.callback.register('ds_firmen:server:daten', function(src)
    local list = {}
    for _, s in pairs(standorte) do list[#list + 1] = oeffentlich(s) end
    return { standorte = list, meine = meineDaten(src) }
end)

---------------------------------------------------------------------------
-- Firmenkonto: Zugriff in der Bank (Renewed-Banking) für Inhaber + Recht „finanzen“
---------------------------------------------------------------------------

local function kontoZugriff(f)
    if not started('Renewed-Banking') then return end
    f.daten.bank = f.daten.bank or {}
    local berechtigt = { [f.inhaber] = true }
    for cid, m in pairs(mitglieder[f.id] or {}) do
        local rang = f.daten.raenge[m.rang]
        if rang and rang.rechte and rang.rechte.finanzen then berechtigt[cid] = true end
    end
    local geaendert = false
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = cidOf(src)
        if cid then
            if berechtigt[cid] and not f.daten.bank[cid] then
                bank:addAccountMember(konto(f), src)
                f.daten.bank[cid] = true
                geaendert = true
            elseif not berechtigt[cid] and f.daten.bank[cid] then
                bank:removeAccountMember(konto(f), src)
                f.daten.bank[cid] = nil
                geaendert = true
            end
        end
    end
    if geaendert then firmaSpeichern(f) end
end

---------------------------------------------------------------------------
-- Lager, Regal, Selbstbedienung (ox_inventory-Shop aus dem Regal), Garage
---------------------------------------------------------------------------

local GRUPPE = { __ds_firma = 0 } -- niemand: Lager nur über forceOpenInventory

---Darf dieser Gegenstand im Regal verkauft werden? (nur Ware ohne besondere Metadaten)
local function verkaufbar(item)
    if not item or not item.name or item.name:sub(1, 7) == 'WEAPON_' then return false end
    for k in pairs(item.metadata or {}) do
        if k ~= 'durability' and k ~= 'degrade' then return false end
    end
    return true
end

---Bestand im Regal je Item (nur verkaufbare)
local function regalBestand(f)
    local bestand = {}
    for _, item in pairs(ox:GetInventoryItems(regalId(f)) or {}) do
        if verkaufbar(item) then bestand[item.name] = (bestand[item.name] or 0) + item.count end
    end
    return bestand
end

local function shopAktualisieren(f)
    if not typOf(f).regal then return end
    local s = standortVon(f)
    local theke = s and v3(s.punkte.theke)
    if not theke then return end
    local inventar = {}
    for name, anzahl in pairs(regalBestand(f)) do
        local preis = tonumber(f.daten.preise[name])
        if preis and preis > 0 then inventar[#inventar + 1] = { name = name, price = preis, count = anzahl } end
    end
    table.sort(inventar, function(a, b) return a.name < b.name end)
    -- Kunden mit offenem Shop schließen (der Shop wird neu aufgebaut)
    for _, id in ipairs(GetPlayers()) do
        local inv = ox:GetInventory(tonumber(id))
        if inv and inv.currentShop == shopTyp(f) .. ' 1' then TriggerClientEvent('ox_inventory:closeInventory', tonumber(id)) end
    end
    ox:RegisterShop(shopTyp(f), {
        name = f.name,
        inventory = inventar,
        locations = { theke },
        targets = { { loc = theke, length = 2.0, width = 2.0, heading = 0.0, minZ = theke.z - 1.5, maxZ = theke.z + 1.5, distance = 3.0 } },
    })
end

local function garageRegistrieren(f)
    local s = standortVon(f)
    if not s or not s.punkte.garage or not started('qbx_garages') then return end
    exports.qbx_garages:RegisterGarage(shopTyp(f), {
        label = ('Firmenparkplatz: %s'):format(f.name),
        vehicleType = 'car',
        shared = true,
        maxSlots = Config.GarageStellplaetze,
        accessPoints = { { coords = v4(s.punkte.garage), spawn = v4(s.punkte.garageSpawn or s.punkte.garage) } },
        canAccess = function(src)
            local mf = firmaVonCid(cidOf(src))
            return mf ~= nil and mf.id == f.id
        end,
    })
end

local function firmaEinrichten(f)
    local typ = typOf(f)
    ox:RegisterStash(lagerId(f), ('Lager – %s'):format(f.name), Config.Lager.slots, Config.Lager.gewicht, nil, GRUPPE)
    if typ.regal then ox:RegisterStash(regalId(f), ('Regal – %s'):format(f.name), Config.Regal.slots, Config.Regal.gewicht, nil, GRUPPE) end
    if started('Renewed-Banking') and bank:getAccountMoney(konto(f)) == false then
        local ok, err = pcall(function() bank:CreateJobAccount({ name = konto(f), label = f.name }, 0) end)
        if not ok then log(('Firmenkonto für „%s“ konnte nicht angelegt werden: %s'):format(f.name, tostring(err))) end
    end
    local s = standortVon(f)
    if s and s.shop then uebernommen[s.shop] = f.id end
    shopAktualisieren(f)
    garageRegistrieren(f)
end

---------------------------------------------------------------------------
-- Laden
---------------------------------------------------------------------------

local geladen = false

local function laden()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_standorte') or {}) do
        standorte[r.id] = { id = r.id, name = r.name, typ = r.typ, preis = r.preis, pacht = r.pacht, punkte = dec(r.punkte) or {}, shop = r.shop }
    end
    -- NPC-Läden als Standorte anlegen (einmalig)
    local vorhanden = {}
    for _, s in pairs(standorte) do if s.shop then vorhanden[s.shop] = true end end
    for _, l in ipairs(Config.Laeden) do
        local key = ('%s %d'):format(l.shop, l.id)
        if not vorhanden[key] then
            local p = { x = l.theke.x, y = l.theke.y, z = l.theke.z }
            local punkte = { theke = p, lager = p, buero = p }
            local t = Config.Typen.laden
            local id = MySQL.insert.await('INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, shop) VALUES (?, ?, ?, ?, ?, ?)',
                { l.name, 'laden', t.preis, t.pacht, enc(punkte), key })
            standorte[id] = { id = id, name = l.name, typ = 'laden', preis = t.preis, pacht = t.pacht, punkte = punkte, shop = key }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen') or {}) do
        local daten = dec(r.daten) or {}
        daten.preise = daten.preise or {}
        daten.raenge = daten.raenge or table.clone(Config.StandardRaenge)
        daten.bank = daten.bank or {}
        firmen[r.id] = { id = r.id, standort = r.standort, name = r.name, typ = r.typ, inhaber = r.inhaber, inhaberName = r.inhaber_name,
            offen = r.offen == 1 or r.offen == true, daten = daten, faellig = r.faellig, rueckstand = r.rueckstand }
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_firmen_mitglieder') or {}) do
        mitglieder[r.firma] = mitglieder[r.firma] or {}
        mitglieder[r.firma][r.citizenid] = { name = r.name, rang = r.rang }
    end
    for _, f in pairs(firmen) do firmaEinrichten(f) end
    geladen = true
end

CreateThread(function()
    while not started('oxmysql') or not started('ox_inventory') do Wait(200) end
    Wait(2000)
    laden()
end)

AddEventHandler('onResourceStart', function(res)
    if not geladen then return end
    if res == 'qbx_garages' then SetTimeout(2000, function() for _, f in pairs(firmen) do garageRegistrieren(f) end end) end
    if res == 'ox_inventory' then SetTimeout(3000, function() for _, f in pairs(firmen) do firmaEinrichten(f) end end) end
end)

AddEventHandler('QBCore:Server:PlayerLoaded', function(p)
    local src = p and p.PlayerData and p.PlayerData.source or source
    SetTimeout(2000, function()
        if not getPlayer(src) then return end
        meineSenden(src)
        local cid = cidOf(src)
        -- Bank-Zugriff nachziehen (auch Entzug bei Entlassung, während man offline war)
        for _, f in pairs(firmen) do
            if f.inhaber == cid or (mitglieder[f.id] and mitglieder[f.id][cid]) or (f.daten.bank and f.daten.bank[cid]) then kontoZugriff(f) end
        end
    end)
end)

AddEventHandler('playerDropped', function()
    dienst[source], herstellung[source] = nil, nil
end)

---------------------------------------------------------------------------
-- Gewerbeamt: freie Standorte, Kauf
---------------------------------------------------------------------------

-- Ort: ingame per /firmenadmin gesetzt (KVP), sonst Config.Gewerbeamt.npc.coords
local function gewerbeamtOrt()
    local ok, v = pcall(json.decode, GetResourceKvpString('gewerbeamt') or '')
    if ok and type(v) == 'table' and v.x then return vec4(v.x, v.y, v.z, v.w or 0.0) end
    return Config.Gewerbeamt.npc.coords
end
do
    local o = gewerbeamtOrt()
    GlobalState.ds_firmen_gewerbeamt = { x = o.x, y = o.y, z = o.z, w = o.w }
end

local function amGewerbeamt(src) return #(pedPos(src) - gewerbeamtOrt().xyz) <= 5.0 end

local function standortFrei(s)
    for _, f in pairs(firmen) do if f.standort == s.id then return false end end
    return true
end

lib.callback.register('ds_firmen:server:gewerbeamt', function(src)
    local list = {}
    for _, s in pairs(standorte) do
        if standortFrei(s) then
            list[#list + 1] = { id = s.id, name = s.name, typ = s.typ, typLabel = (Config.Typen[s.typ] or {}).label or s.typ, preis = s.preis, pacht = s.pacht, coords = s.punkte.theke or s.punkte.buero }
        end
    end
    table.sort(list, function(a, b) return a.typLabel == b.typLabel and a.name < b.name or a.typLabel < b.typLabel end)
    return { frei = list, meine = meineDaten(src) }
end)

local function neueFirma(src, s, name)
    local cid = cidOf(src)
    local f = { standort = s.id, name = name, typ = s.typ, inhaber = cid, inhaberName = charName(src), offen = false,
        daten = { preise = {}, raenge = table.clone(Config.StandardRaenge), bank = {} },
        faellig = os.time() + Config.PachtIntervallTage * 86400, rueckstand = 0 }
    f.id = MySQL.insert.await('INSERT INTO ds_firmen (standort, name, typ, inhaber, inhaber_name, offen, daten, faellig, rueckstand) VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0)',
        { s.id, name, s.typ, cid, f.inhaberName, enc(f.daten), f.faellig })
    firmen[f.id] = f
    mitglieder[f.id] = {}
    firmaEinrichten(f)
    kontoZugriff(f)
    return f
end

lib.callback.register('ds_firmen:server:kaufen', function(src, standortId, name)
    local s = standorte[tonumber(standortId) or 0]
    if not s or not amGewerbeamt(src) then return false, 'Nur im Gewerbeamt.' end
    if not standortFrei(s) then return false, 'Dieser Standort ist schon vergeben.' end
    if firmaVonCid(cidOf(src)) then return false, 'Du gehörst schon zu einer Firma (Inhaber oder Mitarbeiter).' end
    name = type(name) == 'string' and name:gsub('^%s+', ''):gsub('%s+$', ''):sub(1, 60) or ''
    if #name < 3 then return false, 'Bitte einen Firmennamen angeben (mind. 3 Zeichen).' end
    local gesamt = s.preis + Config.Gewerbeanmeldung
    if not bezahlen(src, gesamt, ('Gewerbe: %s'):format(s.name)) then return false, ('Nicht genug Geld (%s).'):format(money(gesamt)) end
    anStaat(gesamt, 'Gewerbe', ('Kauf %s + Gewerbeanmeldung'):format(s.name), charName(src))
    local f = neueFirma(src, s, name)
    senden(s)
    meineSenden(src)
    log(('%s gründet „%s“ (%s, %s)'):format(charName(src), name, s.name, money(gesamt)), { source = src })
    return true, ('„%s“ gehört jetzt dir. Wochenpacht %s vom Firmenkonto – zahl erst Geld ein (Bank → Firmenkonto).'):format(f.name, money(s.pacht))
end)

---------------------------------------------------------------------------
-- Auflösen (Verkauf an die Stadt, Insolvenz, Team)
---------------------------------------------------------------------------

local function aufloesen(f, grund, restAnInhaber)
    local s = standortVon(f)
    local rest = started('Renewed-Banking') and kontostand(f) or 0
    if rest > 0 and bank:removeAccountMoney(konto(f), rest) then
        bank:handleTransaction(konto(f), 'Auflösung', rest, grund, f.name, restAnInhaber and f.inhaberName or 'Staatskasse', 'withdraw')
        if restAnInhaber then
            exports.qbx_core:AddMoney(f.inhaber, 'bank', rest, ('Auflösung %s'):format(f.name))
        else
            anStaat(rest, 'Insolvenzmasse', f.name, f.name)
        end
    end
    for src, id in pairs(dienst) do if id == f.id then dienst[src] = nil end end
    ox:ClearInventory(lagerId(f))
    if typOf(f).regal then ox:ClearInventory(regalId(f)) end
    if s and s.shop then uebernommen[s.shop] = nil end
    f.daten.bank = f.daten.bank or {}
    -- Bank-Zugriff entziehen (online sofort, offline bleibt das leere Konto sichtbar)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = cidOf(src)
        if cid and f.daten.bank[cid] then bank:removeAccountMember(konto(f), src) end
    end
    local alle = { f.inhaber }
    for cid in pairs(mitglieder[f.id] or {}) do alle[#alle + 1] = cid end
    MySQL.query.await('DELETE FROM ds_firmen_mitglieder WHERE firma = ?', { f.id })
    MySQL.query.await('DELETE FROM ds_firmen WHERE id = ?', { f.id })
    firmen[f.id], mitglieder[f.id] = nil, nil
    for _, cid in ipairs(alle) do
        mail(cid, f.name, 'Firma aufgelöst', ('„%s“ wurde aufgelöst: %s'):format(f.name, grund))
        local p = exports.qbx_core:GetPlayerByCitizenId(cid)
        if p then
            notify(p.PlayerData.source, ('„%s“ wurde aufgelöst: %s'):format(f.name, grund), 'warning')
            meineSenden(p.PlayerData.source)
        end
    end
    senden(s)
    log(('Firma „%s“ aufgelöst: %s (Restguthaben %s %s)'):format(f.name, grund, money(rest), restAnInhaber and 'an Inhaber' or 'an Staatskasse'))
end

---------------------------------------------------------------------------
-- Verwaltung (Büro)
---------------------------------------------------------------------------

local function firmaFuer(src, firmaId)
    local f = firmen[tonumber(firmaId) or 0]
    if not f or not rolle(src, f) then return end
    return f
end

lib.callback.register('ds_firmen:server:verwaltung', function(src, firmaId)
    local f = firmaFuer(src, firmaId)
    if not f then return end
    local r = rolle(src, f)
    local liste = {}
    for cid, m in pairs(mitglieder[f.id] or {}) do
        local p = exports.qbx_core:GetPlayerByCitizenId(cid)
        liste[#liste + 1] = { cid = cid, name = m.name, rang = m.rang, rangName = (f.daten.raenge[m.rang] or {}).name or '?',
            online = p ~= nil, dienst = p ~= nil and dienst[p.PlayerData.source] == f.id }
    end
    table.sort(liste, function(a, b) return a.rang == b.rang and a.name < b.name or a.rang > b.rang end)
    local regal = {}
    if typOf(f).regal then
        for name, anzahl in pairs(regalBestand(f)) do
            regal[#regal + 1] = { item = name, label = ox:Items(name)?.label or name, anzahl = anzahl, preis = f.daten.preise[name] }
        end
        table.sort(regal, function(a, b) return a.label < b.label end)
    end
    local s = standortVon(f)
    return {
        id = f.id, name = f.name, typ = f.typ, typLabel = typOf(f).label, standort = s and s.name, inhaber = f.inhaberName,
        ichInhaber = r.inhaber, rang = r.rang.name, rangIndex = r.rangIndex, rechte = rechteListe(src, f), dienst = dienst[src] == f.id,
        konto = kontostand(f), pacht = s and s.pacht or 0, faellig = f.faellig, faelligText = os.date('%d.%m. %H:%M', f.faellig), rueckstand = f.rueckstand, offen = f.offen,
        raenge = f.daten.raenge, mitglieder = liste, regal = regal, preise = f.daten.preise, rechteDef = Config.Rechte,
        regalTyp = typOf(f).regal == true, rueckkauf = math.floor((s and s.preis or 0) * Config.RueckkaufStadt),
    }
end)

lib.callback.register('ds_firmen:server:dienst', function(src, firmaId)
    local f = firmaFuer(src, firmaId)
    if not f then return false end
    if dienst[src] == f.id then
        dienst[src] = nil
        meineSenden(src)
        return true, 'Dienst beendet.'
    end
    local s = standortVon(f)
    if typOf(f).garage ~= true and not nahAmStandort(src, s, 30.0) then return false, 'Dienstbeginn nur am Standort.' end
    dienst[src] = f.id
    meineSenden(src)
    return true, 'Dienst begonnen.'
end)

lib.callback.register('ds_firmen:server:lagerOeffnen', function(src, firmaId, welches)
    local f = firmaFuer(src, firmaId)
    if not f or not recht(src, f, 'lager') then return false, 'Dafür fehlt dir das Recht.' end
    local s = standortVon(f)
    if welches == 'regal' then
        if not typOf(f).regal or not nahAnPunkt(src, s, 'theke', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', regalId(f))
    else
        if not nahAnPunkt(src, s, 'lager', 4.0) then return false end
        ox:forceOpenInventory(src, 'stash', lagerId(f))
    end
    return true
end)

-- Preise und Öffnen/Schließen
lib.callback.register('ds_firmen:server:preis', function(src, firmaId, item, preis)
    local f = firmaFuer(src, firmaId)
    if not f or not recht(src, f, 'preise') then return false, 'Dafür fehlt dir das Recht.' end
    if type(item) ~= 'string' or not ox:Items(item) then return false end
    preis = math.floor(tonumber(preis) or 0)
    f.daten.preise[item] = preis > 0 and clamp(preis, 1, 1000000) or nil
    firmaSpeichern(f)
    shopAktualisieren(f)
    return true, preis > 0 and ('Preis gesetzt: %s.'):format(money(preis)) or 'Wird nicht mehr verkauft.'
end)

lib.callback.register('ds_firmen:server:oeffnen', function(src, firmaId, offen)
    local f = firmaFuer(src, firmaId)
    if not f or not recht(src, f, 'preise') then return false, 'Dafür fehlt dir das Recht.' end
    f.offen = offen == true
    firmaSpeichern(f)
    senden(standortVon(f))
    log(('„%s“ ist jetzt %s (%s)'):format(f.name, f.offen and 'geöffnet' or 'geschlossen', charName(src)), { source = src })
    return true, f.offen and 'Geöffnet – Kunden können am Tresen einkaufen.' or 'Geschlossen.'
end)

-- Personal
lib.callback.register('ds_firmen:server:einstellen', function(src, firmaId, ziel)
    local f = firmaFuer(src, firmaId)
    ziel = tonumber(ziel)
    if not f or not recht(src, f, 'personal') then return false, 'Dafür fehlt dir das Recht.' end
    if not ziel or not getPlayer(ziel) or ziel == src then return false end
    if #(pedPos(src) - pedPos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    if firmaVonCid(cidOf(ziel)) then return false, 'Die Person arbeitet schon in einer Firma.' end
    if not zustimmung(ziel, ('%s möchte dich bei „%s“ als %s einstellen. Annehmen?'):format(charName(src), f.name, f.daten.raenge[1].name)) then
        return false, 'Abgelehnt.'
    end
    local cid, name = cidOf(ziel), charName(ziel)
    MySQL.insert.await('INSERT INTO ds_firmen_mitglieder (firma, citizenid, name, rang) VALUES (?, ?, ?, 1)', { f.id, cid, name })
    mitglieder[f.id] = mitglieder[f.id] or {}
    mitglieder[f.id][cid] = { name = name, rang = 1 }
    meineSenden(ziel)
    kontoZugriff(f)
    notify(ziel, ('Willkommen bei „%s“!'):format(f.name), 'success')
    mail(cid, f.name, 'Arbeitsvertrag', ('Hallo %s,\n\nwillkommen bei „%s“! Du bist ab sofort als %s eingestellt.\n\nViele Grüße\n%s'):format(name, f.name, f.daten.raenge[1].name, charName(src)))
    log(('%s stellt %s bei „%s“ ein'):format(charName(src), name, f.name), { source = src, target = ziel })
    return true, ('%s eingestellt.'):format(name)
end)

local function darfAnRang(src, f, rangIndex)
    local r = rolle(src, f)
    return r and (r.inhaber or (r.rangIndex and rangIndex < r.rangIndex))
end

lib.callback.register('ds_firmen:server:entlassen', function(src, firmaId, cid)
    local f = firmaFuer(src, firmaId)
    if not f or not recht(src, f, 'personal') then return false, 'Dafür fehlt dir das Recht.' end
    local m = mitglieder[f.id] and mitglieder[f.id][cid]
    local selbst = cid == cidOf(src)
    if not m then return false end
    if not selbst and not darfAnRang(src, f, m.rang) then return false, 'Nur Mitarbeiter mit niedrigerem Rang.' end
    MySQL.query.await('DELETE FROM ds_firmen_mitglieder WHERE firma = ? AND citizenid = ?', { f.id, cid })
    mitglieder[f.id][cid] = nil
    local p = exports.qbx_core:GetPlayerByCitizenId(cid)
    if p then
        dienst[p.PlayerData.source] = nil
        meineSenden(p.PlayerData.source)
        if not selbst then notify(p.PlayerData.source, ('Du wurdest bei „%s“ entlassen.'):format(f.name), 'warning') end
    end
    if not selbst then mail(cid, f.name, 'Kündigung', ('Hallo %s,\n\nhiermit beenden wir das Arbeitsverhältnis bei „%s“ mit sofortiger Wirkung.\n\n%s'):format(m.name, f.name, f.name)) end
    kontoZugriff(f)
    log(('%s %s bei „%s“'):format(charName(src), selbst and 'kündigt' or ('entlässt ' .. m.name), f.name), { source = src })
    return true, selbst and 'Du hast gekündigt.' or ('%s entlassen.'):format(m.name)
end)

lib.callback.register('ds_firmen:server:rangSetzen', function(src, firmaId, cid, rang)
    local f = firmaFuer(src, firmaId)
    rang = tonumber(rang)
    if not f or not recht(src, f, 'personal') or not rang or not f.daten.raenge[rang] then return false, 'Nicht erlaubt.' end
    local m = mitglieder[f.id] and mitglieder[f.id][cid]
    if not m then return false end
    if not darfAnRang(src, f, m.rang) or not darfAnRang(src, f, rang) then return false, 'Nur unterhalb deines eigenen Rangs.' end
    m.rang = rang
    MySQL.update.await('UPDATE ds_firmen_mitglieder SET rang = ? WHERE firma = ? AND citizenid = ?', { rang, f.id, cid })
    local p = exports.qbx_core:GetPlayerByCitizenId(cid)
    if p then meineSenden(p.PlayerData.source) notify(p.PlayerData.source, ('Neuer Rang bei „%s“: %s'):format(f.name, f.daten.raenge[rang].name), 'inform') end
    mail(cid, f.name, 'Neue Position', ('Hallo %s,\n\ndu bist bei „%s“ ab sofort %s.\n\n%s'):format(m.name, f.name, f.daten.raenge[rang].name, f.name))
    kontoZugriff(f)
    return true, ('%s ist jetzt %s.'):format(m.name, f.daten.raenge[rang].name)
end)

-- Ränge bearbeiten (nur Inhaber)
lib.callback.register('ds_firmen:server:rang', function(src, firmaId, index, daten)
    local f = firmaFuer(src, firmaId)
    local r = f and rolle(src, f)
    if not r or not r.inhaber or type(daten) ~= 'table' then return false, 'Nur der Inhaber.' end
    index = tonumber(index)
    if daten.loeschen then
        if not index or not f.daten.raenge[index] or #f.daten.raenge <= 1 then return false, 'Mindestens ein Rang muss bleiben.' end
        for _, m in pairs(mitglieder[f.id] or {}) do if m.rang == index then return false, 'Diesen Rang hat noch jemand.' end end
        table.remove(f.daten.raenge, index)
        for cid, m in pairs(mitglieder[f.id] or {}) do
            if m.rang > index then
                m.rang = m.rang - 1
                MySQL.update.await('UPDATE ds_firmen_mitglieder SET rang = ? WHERE firma = ? AND citizenid = ?', { m.rang, f.id, cid })
            end
        end
    else
        local rechte = {}
        for _, re in ipairs(Config.Rechte) do if type(daten.rechte) == 'table' and daten.rechte[re.key] then rechte[re.key] = true end end
        local eintrag = { name = tostring(daten.name or 'Rang'):sub(1, 40), lohn = clamp(math.floor(tonumber(daten.lohn) or 0), 0, 1000), rechte = rechte }
        if index and f.daten.raenge[index] then f.daten.raenge[index] = eintrag
        else
            if #f.daten.raenge >= 8 then return false, 'Höchstens 8 Ränge.' end
            f.daten.raenge[#f.daten.raenge + 1] = eintrag
        end
    end
    firmaSpeichern(f)
    kontoZugriff(f)
    mitgliederSenden(f)
    return true, 'Ränge gespeichert.'
end)

---------------------------------------------------------------------------
-- Kasse (Mitarbeiter im Dienst kassieren Kunden ab)
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:kassieren', function(src, firmaId, ziel, betrag, zweck)
    local f = firmaFuer(src, firmaId)
    ziel = tonumber(ziel)
    betrag = math.floor(tonumber(betrag) or 0)
    if not f or not recht(src, f, 'kasse') then return false, 'Dafür fehlt dir das Recht.' end
    if dienst[src] ~= f.id then return false, 'Nur im Dienst.' end
    if not ziel or ziel == src or not getPlayer(ziel) then return false end
    if betrag < 1 or betrag > 100000 then return false, 'Ungültiger Betrag.' end
    if #(pedPos(src) - pedPos(ziel)) > 5.0 then return false, 'Der Kunde muss vor dir stehen.' end
    zweck = type(zweck) == 'string' and zweck:sub(1, 80) or 'Einkauf'
    if not zustimmung(ziel, ('%s (%s) kassiert %s für: %s. Bezahlen?'):format(f.name, charName(src), money(betrag), zweck)) then
        return false, 'Der Kunde hat nicht bezahlt.'
    end
    local ok, art = bezahlenKasse(ziel, betrag, ('%s: %s'):format(f.name, zweck))
    if not ok then return false, 'Der Kunde kann nicht bezahlen.' end
    einnahme(f, betrag, zweck, charName(ziel))
    notify(ziel, ('%s an %s bezahlt (%s).'):format(money(betrag), f.name, art), 'success')
    log(('Kasse „%s“: %s kassiert %s von %s (%s)'):format(f.name, charName(src), money(betrag), charName(ziel), zweck), { source = src, target = ziel })
    return true, ('%s kassiert (%s).'):format(money(betrag), art)
end)

---------------------------------------------------------------------------
-- Großhandel (Lieferung ins Lager, Firmenkonto)
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:katalog', function(src, firmaId)
    local f = firmaFuer(src, firmaId)
    if not f then return end
    local list = {}
    for i, k in ipairs(Config.Grosshandel[typOf(f).katalog or ''] or {}) do
        list[#list + 1] = { index = i, item = k.item, label = ox:Items(k.item)?.label or k.item, menge = k.menge, preis = k.preis }
    end
    return { katalog = list, konto = kontostand(f), aufschlag = Config.LieferungAufschlag, min = Config.LieferungMin }
end)

lib.callback.register('ds_firmen:server:bestellen', function(src, firmaId, index, gebinde)
    local f = firmaFuer(src, firmaId)
    if not f or not recht(src, f, 'einkauf') then return false, 'Dafür fehlt dir das Recht.' end
    local k = (Config.Grosshandel[typOf(f).katalog or ''] or {})[tonumber(index) or 0]
    gebinde = clamp(math.floor(tonumber(gebinde) or 1), 1, 50)
    if not k or not ox:Items(k.item) then return false end
    local anzahl = k.menge * gebinde
    if not ox:CanCarryItem(lagerId(f), k.item, anzahl) then return false, 'Dafür ist im Lager kein Platz.' end
    local ware = k.preis * gebinde
    local lieferung = math.max(Config.LieferungMin, math.floor(ware * Config.LieferungAufschlag))
    local label = ox:Items(k.item).label
    if not abbuchen(f, ware + lieferung, 'Großhandel', ('%dx %s + Lieferung'):format(anzahl, label), 'Großhandel Los Santos') then
        return false, ('Das Firmenkonto reicht nicht (%s).'):format(money(ware + lieferung))
    end
    ox:AddItem(lagerId(f), k.item, anzahl)
    log(('„%s“ bestellt %dx %s für %s (%s)'):format(f.name, anzahl, label, money(ware + lieferung), charName(src)), { source = src })
    return true, ('%dx %s ins Lager geliefert (%s inkl. Lieferung).'):format(anzahl, label, money(ware + lieferung))
end)

---------------------------------------------------------------------------
-- Herstellung (Zutaten aus dem eigenen Inventar, Mindestzeit serverseitig)
---------------------------------------------------------------------------

local function rezeptVon(f, index)
    return (Config.Rezepte[typOf(f).rezepte or ''] or {})[tonumber(index) or 0]
end

local function genugZutaten(src, r, anzahl)
    for item, n in pairs(r.zutaten) do
        if (ox:Search(src, 'count', item) or 0) < n * anzahl then return false, item end
    end
    return true
end

lib.callback.register('ds_firmen:server:herstellenStart', function(src, firmaId, index, anzahl)
    local f = firmaFuer(src, firmaId)
    local r = f and rezeptVon(f, index)
    anzahl = clamp(math.floor(tonumber(anzahl) or 1), 1, Config.MaxProDurchgang)
    if not r or not recht(src, f, 'produktion') then return false, 'Dafür fehlt dir das Recht.' end
    if dienst[src] ~= f.id then return false, 'Nur im Dienst.' end
    if not nahAnPunkt(src, standortVon(f), 'station', 4.0) then return false, 'Nur am Arbeitsplatz.' end
    local ok, fehlt = genugZutaten(src, r, anzahl)
    if not ok then return false, ('Dir fehlt: %s (Lager → ins eigene Inventar nehmen).'):format(ox:Items(fehlt)?.label or fehlt) end
    -- Gastro: Koch-Minigame aus ds_alltag (Qualität), sonst Fortschrittsbalken
    local spiel = r.schritte ~= nil and started('ds_alltag')
    herstellung[src] = { firma = f.id, index = tonumber(index), anzahl = anzahl, start = os.time(), ab = GetGameTimer(), spiel = spiel }
    return true, r.dauer * anzahl, spiel and r.schritte or nil
end)

lib.callback.register('ds_firmen:server:herstellen', function(src, ergebnis)
    local h = herstellung[src]
    herstellung[src] = nil
    local f = h and firmen[h.firma]
    local r = f and rezeptVon(f, h.index)
    if not r then return false end
    if h.spiel then
        if type(ergebnis) ~= 'table' or ergebnis.abbruch then return false, 'Abgebrochen – die Zutaten hast du noch.' end
        local min = exports.ds_alltag:Mindestdauer(r.schritte) * 0.8 + (h.anzahl - 1) * 800
        if GetGameTimer() - h.ab < min then return false, 'Zu schnell.' end
    elseif os.time() - h.start < (r.dauer * h.anzahl) / 1000 - 2 then return false, 'Zu schnell.' end
    if not nahAnPunkt(src, standortVon(f), 'station', 5.0) then return false, 'Du hast den Arbeitsplatz verlassen.' end
    local ok, fehlt = genugZutaten(src, r, h.anzahl)
    if not ok then return false, ('Dir fehlt: %s.'):format(ox:Items(fehlt)?.label or fehlt) end
    local menge = r.menge * h.anzahl
    if not ox:CanCarryItem(src, r.item, menge) then return false, 'Du kannst das nicht mehr tragen.' end
    for item, n in pairs(r.zutaten) do ox:RemoveItem(src, item, n * h.anzahl) end
    if h.spiel then
        local q = exports.ds_alltag:Bewerten(r.schritte, ergebnis)
        if q == 0 then
            ox:AddItem(src, 'verkohltes_essen', menge)
            return false, ('Angebrannt – %dx verkohltes Essen. Die Zutaten sind weg.'):format(menge)
        end
        ox:AddItem(src, r.item, menge, { qualitaet = q, description = ('%s  Zubereitet bei %s'):format(exports.ds_alltag:Sterne(q), f.name) })
        return true, ('%dx %s – %s'):format(menge, ox:Items(r.item)?.label or r.item, ({ 'essbar.', 'gut.', 'hervorragend!' })[q])
    end
    ox:AddItem(src, r.item, menge)
    return true, ('%dx %s hergestellt.'):format(menge, ox:Items(r.item)?.label or r.item)
end)

---------------------------------------------------------------------------
-- Verkauf der Firma
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:verkaufenStadt', function(src, firmaId)
    local f = firmaFuer(src, firmaId)
    local r = f and rolle(src, f)
    if not r or not r.inhaber then return false, 'Nur der Inhaber.' end
    if not nahAmStandort(src, standortVon(f), 30.0) and not amGewerbeamt(src) then return false, 'Im Büro oder im Gewerbeamt.' end
    local s = standortVon(f)
    local erloes = math.floor(s.preis * Config.RueckkaufStadt)
    aufloesen(f, 'an die Stadt verkauft', true)
    exports.qbx_core:AddMoney(cidOf(src), 'bank', erloes, ('Rückkauf %s'):format(s.name))
    log(('%s verkauft „%s“ an die Stadt (%s)'):format(charName(src), f.name, money(erloes)), { source = src })
    return true, ('Verkauft. %s Rückkaufpreis + Restguthaben des Firmenkontos auf dein Bankkonto.'):format(money(erloes))
end)

lib.callback.register('ds_firmen:server:verkaufenAn', function(src, firmaId, ziel, preis)
    local f = firmaFuer(src, firmaId)
    local r = f and rolle(src, f)
    ziel, preis = tonumber(ziel), math.floor(tonumber(preis) or 0)
    if not r or not r.inhaber then return false, 'Nur der Inhaber.' end
    if not ziel or ziel == src or not getPlayer(ziel) or preis < 1 then return false end
    if #(pedPos(src) - pedPos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    local zf = firmaVonCid(cidOf(ziel))
    if zf and zf.id ~= f.id then return false, 'Die Person gehört schon zu einer anderen Firma.' end
    if not zustimmung(ziel, ('%s verkauft dir „%s“ (mit Konto, Lager und Personal) für %s. Kaufen?'):format(charName(src), f.name, money(preis))) then
        return false, 'Abgelehnt.'
    end
    local p = getPlayer(ziel)
    if p.Functions.GetMoney('bank') < preis or not p.Functions.RemoveMoney('bank', preis, ('Kauf %s'):format(f.name)) then return false, 'Der Käufer kann nicht bezahlen.' end
    exports.qbx_core:AddMoney(cidOf(src), 'bank', preis, ('Verkauf %s'):format(f.name))
    local neu = cidOf(ziel)
    if mitglieder[f.id] and mitglieder[f.id][neu] then
        MySQL.query.await('DELETE FROM ds_firmen_mitglieder WHERE firma = ? AND citizenid = ?', { f.id, neu })
        mitglieder[f.id][neu] = nil
    end
    f.inhaber, f.inhaberName = neu, charName(ziel)
    dienst[src] = nil
    firmaSpeichern(f)
    kontoZugriff(f)
    meineSenden(src)
    meineSenden(ziel)
    log(('%s verkauft „%s“ an %s für %s'):format(charName(src), f.name, f.inhaberName, money(preis)), { source = src, target = ziel })
    return true, ('„%s“ für %s verkauft.'):format(f.name, money(preis))
end)

---------------------------------------------------------------------------
-- Selbstbedienung (ox_inventory-Hooks)
---------------------------------------------------------------------------

local function firmaVonShop(shopType)
    local id = type(shopType) == 'string' and tonumber(shopType:match('^firma_(%d+)$'))
    return id and firmen[id]
end

CreateThread(function()
    while not started('ox_inventory') do Wait(500) end

    -- NPC-Laden übernommen → Firmenladen öffnen; Firmenladen geschlossen/leer → Hinweis
    ox:registerHook('openShop', function(p)
        local key = ('%s %s'):format(p.shopType, tostring(p.shopId))
        local id = uebernommen[key]
        if id and firmen[id] then
            local src = p.source
            SetTimeout(300, function() TriggerClientEvent('ds_firmen:client:laden', src, id) end)
            return false
        end
        local f = firmaVonShop(p.shopType)
        if f then
            if not f.offen then notify(p.source, ('„%s“ hat gerade geschlossen.'):format(f.name), 'error') return false end
            if not p.items or #p.items == 0 then notify(p.source, ('Bei „%s“ ist das Regal leer.'):format(f.name), 'error') return false end
        elseif p.shopType and p.shopType:match('^firma_') then
            return false
        end
    end, {})

    -- Kauf am Tresen: Ware aus dem Regal, Geld (abzgl. Umsatzsteuer) aufs Firmenkonto
    ox:registerHook('buyItem', function(p)
        local f = firmaVonShop(p.shopType)
        if not f then return end
        if not f.offen then return false end
        if (ox:Search(regalId(f), 'count', p.itemName) or 0) < p.count then return false end
        if not ox:RemoveItem(regalId(f), p.itemName, p.count) then return false end
        local label = ox:Items(p.itemName)?.label or p.itemName
        local kaeufer = charName(p.source)
        SetTimeout(0, function() einnahme(f, p.totalPrice, ('%dx %s (Selbstbedienung)'):format(p.count, label), kaeufer) end)
    end, {})

    -- Regal geändert → Shop neu aufbauen
    ox:registerHook('swapItems', function(p)
        for _, inv in ipairs({ p.fromInventory, p.toInventory }) do
            local id = type(inv) == 'string' and tonumber(inv:match('^firma_(%d+)_regal$'))
            if id and firmen[id] then SetTimeout(300, function() if firmen[id] then shopAktualisieren(firmen[id]) end end) end
        end
    end, {})
end)

---------------------------------------------------------------------------
-- Lohn (alle X Minuten im Dienst, vom Firmenkonto)
---------------------------------------------------------------------------

CreateThread(function()
    while true do
        Wait(Config.Lohn.intervallMin * 60000)
        for src, id in pairs(dienst) do
            local f = firmen[id]
            local r = f and rolle(src, f)
            if not r then
                dienst[src] = nil
            elseif typOf(f).garage ~= true and not nahAmStandort(src, standortVon(f), Config.Lohn.dienstradius) then
                dienst[src] = nil
                meineSenden(src)
                notify(src, ('Dienst bei „%s“ beendet – du warst nicht am Arbeitsplatz.'):format(f.name), 'warning')
            elseif (r.rang.lohn or 0) > 0 then
                local lohn = r.rang.lohn
                if abbuchen(f, lohn, 'Lohn', ('Lohn %s'):format(charName(src)), charName(src)) then
                    exports.qbx_core:AddMoney(src, 'bank', lohn, ('Lohn %s'):format(f.name))
                    notify(src, ('Lohn von „%s“: %s'):format(f.name, money(lohn)), 'success')
                else
                    notify(src, ('„%s“ konnte deinen Lohn nicht zahlen (Firmenkonto leer).'):format(f.name), 'error')
                    local inh = exports.qbx_core:GetPlayerByCitizenId(f.inhaber)
                    if inh then notify(inh.PlayerData.source, ('Lohn für %s konnte nicht gezahlt werden – Firmenkonto leer!'):format(charName(src)), 'error') end
                end
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Wochenpacht / Gewerbesteuer
---------------------------------------------------------------------------

CreateThread(function()
    while not geladen do Wait(1000) end
    while true do
        local jetzt = os.time()
        for _, f in pairs(firmen) do
            if f.faellig <= jetzt then
                local s = standortVon(f)
                local pacht = s and s.pacht or 0
                f.faellig = f.faellig + Config.PachtIntervallTage * 86400
                if abbuchen(f, pacht, 'Pacht & Gewerbesteuer', ('Woche bis %s'):format(os.date('%d.%m.', f.faellig)), 'Staatskasse') then
                    anStaat(pacht, 'Pacht & Gewerbesteuer', f.name, f.name)
                    f.rueckstand = 0
                else
                    f.rueckstand = f.rueckstand + 1
                    local inh = exports.qbx_core:GetPlayerByCitizenId(f.inhaber)
                    if inh then notify(inh.PlayerData.source, ('Pacht für „%s“ nicht bezahlt (%d/%d Wochen offen)!'):format(f.name, f.rueckstand, Config.Insolvenz), 'error') end
                    log(('„%s“: Pacht %s nicht bezahlt (%d/%d)'):format(f.name, money(pacht), f.rueckstand, Config.Insolvenz))
                end
                if f.rueckstand >= Config.Insolvenz then
                    aufloesen(f, ('Insolvenz – %d Wochen Pacht offen'):format(f.rueckstand), false)
                else
                    firmaSpeichern(f)
                end
            end
        end
        Wait(30 * 60000)
    end
end)

---------------------------------------------------------------------------
-- Team: Standorte anlegen/bearbeiten, Firmen entziehen
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:adminListe', function(src)
    if not istAdmin(src) then return end
    local list = {}
    for _, s in pairs(standorte) do
        local o = oeffentlich(s)
        o.typLabel = (Config.Typen[s.typ] or {}).label or s.typ
        list[#list + 1] = o
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    local typen = {}
    for k, t in pairs(Config.Typen) do typen[#typen + 1] = { value = k, label = t.label, preis = t.preis, pacht = t.pacht } end
    table.sort(typen, function(a, b) return a.label < b.label end)
    return { standorte = list, typen = typen }
end)

local function gewerbeamtSetzen(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    local o = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
    SetResourceKvp('gewerbeamt', json.encode(o))
    GlobalState.ds_firmen_gewerbeamt = o
    log(('%s verlegt das Gewerbeamt nach %.1f, %.1f, %.1f'):format(GetPlayerName(src), o.x, o.y, o.z), { source = src })
    return true, 'Gewerbeamt hierher verlegt (Mitarbeiter schaut in deine Blickrichtung).'
end

lib.callback.register('ds_firmen:server:adminGewerbeamt', function(src)
    if not istAdmin(src) then return false, 'Nicht erlaubt.' end
    return gewerbeamtSetzen(src)
end)

lib.addCommand('gewerbeamtsetzen', { help = 'Gewerbeamt (NPC) an deine Position stellen, Blick in deine Richtung (Team)' }, function(src)
    if not istAdmin(src) then return notify(src, 'Nicht erlaubt.', 'error') end
    local ok, msg = gewerbeamtSetzen(src)
    notify(src, msg, ok and 'success' or 'error')
end)

lib.callback.register('ds_firmen:server:adminAnlegen', function(src, d)
    if not istAdmin(src) or type(d) ~= 'table' or not Config.Typen[d.typ] then return false, 'Nicht erlaubt.' end
    local name = tostring(d.name or ''):sub(1, 100)
    if #name < 3 then return false, 'Namen angeben.' end
    local c = pedPos(src)
    local p = { x = c.x, y = c.y, z = c.z }
    local punkte = { theke = p, lager = p, buero = p }
    if Config.Typen[d.typ].station then punkte.station = p end
    local preis, pacht = math.max(0, math.floor(tonumber(d.preis) or 0)), math.max(0, math.floor(tonumber(d.pacht) or 0))
    local id = MySQL.insert.await('INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte) VALUES (?, ?, ?, ?, ?)', { name, d.typ, preis, pacht, enc(punkte) })
    standorte[id] = { id = id, name = name, typ = d.typ, preis = preis, pacht = pacht, punkte = punkte }
    senden(standorte[id])
    log(('%s legt Standort „%s“ an (%s)'):format(charName(src), name, d.typ), { source = src })
    return true, 'Standort angelegt – alle Punkte stehen hier. Jetzt einzeln setzen (Theke, Lager, Büro …).', id
end)

lib.callback.register('ds_firmen:server:adminBearbeiten', function(src, id, feld, wert)
    local s = standorte[tonumber(id) or 0]
    if not istAdmin(src) or not s then return false, 'Nicht erlaubt.' end
    local c = pedPos(src)
    local hier = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    if feld == 'punkt' and ({ theke = 1, lager = 1, buero = 1, station = 1, garage = 1, garageSpawn = 1 })[wert] then
        if wert == 'garageSpawn' then
            local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
            if veh ~= 0 then local vc = GetEntityCoords(veh) hier = { x = vc.x, y = vc.y, z = vc.z, w = GetEntityHeading(veh) } end
        end
        s.punkte[wert] = hier
    elseif feld == 'punktEntfernen' and (wert == 'station' or wert == 'garage' or wert == 'garageSpawn') then
        s.punkte[wert] = nil
    elseif feld == 'name' and type(wert) == 'string' and #wert >= 3 then
        s.name = wert:sub(1, 100)
    elseif (feld == 'preis' or feld == 'pacht') and tonumber(wert) then
        s[feld] = math.max(0, math.floor(tonumber(wert)))
    elseif feld == 'loeschen' then
        if not standortFrei(s) then return false, 'Erst die Firma entziehen.' end
        if s.shop then return false, 'NPC-Läden können nicht gelöscht werden.' end
        MySQL.query.await('DELETE FROM ds_firmen_standorte WHERE id = ?', { s.id })
        standorte[s.id] = nil
        TriggerClientEvent('ds_firmen:client:standortWeg', -1, s.id)
        return true, 'Standort gelöscht.'
    else
        return false, 'Unbekanntes Feld.'
    end
    standortSpeichern(s)
    for _, f in pairs(firmen) do
        if f.standort == s.id then shopAktualisieren(f) garageRegistrieren(f) end
    end
    senden(s)
    return true, 'Gespeichert.'
end)

lib.callback.register('ds_firmen:server:adminEntziehen', function(src, id)
    local s = standorte[tonumber(id) or 0]
    if not istAdmin(src) or not s then return false, 'Nicht erlaubt.' end
    for _, f in pairs(firmen) do
        if f.standort == s.id then
            aufloesen(f, ('vom Team entzogen (%s)'):format(charName(src)), true)
            log(('%s entzieht Firma „%s“'):format(charName(src), f.name), { source = src })
            return true, 'Firma entzogen. Restguthaben ging an den Inhaber.'
        end
    end
    return false, 'Keine Firma an diesem Standort.'
end)

---------------------------------------------------------------------------
-- Für andere Resources
---------------------------------------------------------------------------

exports('GetFirma', function(src)
    local f, inhaber = firmaVonCid(cidOf(src))
    return f and { id = f.id, name = f.name, typ = f.typ, inhaber = inhaber, dienst = dienst[src] == f.id } or nil
end)
