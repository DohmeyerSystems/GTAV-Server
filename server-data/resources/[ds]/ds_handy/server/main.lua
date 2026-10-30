-- Handy „iFruit 18“: Gerät (Item phone) + SIM-Karte (Item simkarte). Die Nummer hängt an der SIM.
-- Alles Wichtige wird hier geprüft (Besitz, Netz, Guthaben, Datenvolumen); der Client zeigt nur an.

local ox = exports.ox_inventory
local GERAET, SIM = Config.GeraetItem, Config.SimItem

local geraete = {}  -- [imei] = { imei, konto, code, einstellungen }
local sims = {}     -- [iccid] = SIM-Datensatz
local nachNummer = {} -- [nummer] = iccid (nur aktive SIMs)
local sitzung = {}  -- [src] = { slot, imei } (entsperrtes Gerät)
local anrufe = {}   -- [id] = klingelnder Anruf { von, an, anonym, zeit } (Gespräche: Abschnitt Telefonate)
local anrufZaehler = 0

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function cidOf(src) local p = getPlayer(src) return p and p.PlayerData.citizenid end
local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
local function notify(src, msg, kind) lib.notify(src, { title = Config.Modell, description = msg, type = kind or 'inform' }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function cent(v) return ('$%s'):format(('%.2f'):format((v or 0) / 100):gsub('%.', ',')) end
local function enc(v) return v and json.encode(v) or nil end
local function dec(s) if not s or s == '' then return nil end local ok, v = pcall(json.decode, s) return ok and v or nil end
local function log(msg, opts) if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Handy] ' .. msg, opts) end end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end

local function nummerFormat(n) return type(n) == 'string' and n:gsub('[^%d+]', '') or '' end

---Netz-Stufe 0–4 an einer Position (ohne Innenraum-Dämpfung – die zeigt der Client)
local function signal(coords)
    local best = 0
    for _, m in ipairs(Config.Funkmasten) do
        local d = #(vec2(coords.x, coords.y) - vec2(m[1], m[2]))
        local q = 1 - d / m[3]
        if q > best then best = q end
    end
    return best > 0.6 and 4 or best > 0.4 and 3 or best > 0.2 and 2 or best > 0 and 1 or 0
end

---In einer Immobilie (ds_immobilien)? Dort gibt es WLAN und Steckdosen
local function zuHause(src)
    local p = getPlayer(src)
    return p and p.PlayerData.metadata and p.PlayerData.metadata.ds_immo_drin ~= nil or false
end

---Netz eines Spielers: Signalstufe, WLAN
local function netz(src)
    if zuHause(src) then return 2, true end -- Innenraum: Mobilfunk gedämpft, dafür WLAN
    return signal(pos(src)), false
end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_geraete` (
            `imei` varchar(20) NOT NULL,
            `konto` varchar(50) DEFAULT NULL,
            `code` varchar(10) DEFAULT NULL,
            `einstellungen` longtext DEFAULT NULL,
            PRIMARY KEY (`imei`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_sims` (
            `iccid` varchar(25) NOT NULL,
            `nummer` varchar(20) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `tarif` varchar(20) NOT NULL,
            `guthaben` int(11) NOT NULL DEFAULT 0,
            `daten_mb` float NOT NULL DEFAULT 0,
            `daten_bis` int(11) NOT NULL DEFAULT 0,
            `periode_bis` int(11) NOT NULL DEFAULT 0,
            `abo_aktiv` tinyint(1) NOT NULL DEFAULT 1,
            `status` varchar(15) NOT NULL DEFAULT 'aktiv',
            `verbrauch` longtext DEFAULT NULL,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`iccid`),
            KEY `nummer` (`nummer`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_kontakte` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `name` varchar(60) NOT NULL,
            `nummer` varchar(20) NOT NULL,
            `notiz` varchar(200) DEFAULT NULL,
            `favorit` tinyint(1) NOT NULL DEFAULT 0,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_nachrichten` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `von` varchar(20) NOT NULL,
            `an` varchar(20) NOT NULL,
            `text` varchar(1000) NOT NULL,
            `art` varchar(10) NOT NULL DEFAULT 'sms',
            `gelesen` tinyint(1) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `von` (`von`),
            KEY `an` (`an`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_anrufe` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `von` varchar(20) NOT NULL,
            `an` varchar(20) NOT NULL,
            `status` varchar(15) NOT NULL,
            `dauer` int(11) NOT NULL DEFAULT 0,
            `anonym` tinyint(1) NOT NULL DEFAULT 0,
            `gesehen` tinyint(1) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `von` (`von`),
            KEY `an` (`an`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_sperrliste` (
            `konto` varchar(50) NOT NULL,
            `nummer` varchar(20) NOT NULL,
            PRIMARY KEY (`konto`, `nummer`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_mailbox` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `an` varchar(20) NOT NULL,
            `von` varchar(20) NOT NULL,
            `text` varchar(500) NOT NULL,
            `gehoert` tinyint(1) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `an` (`an`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_gruppen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `name` varchar(40) NOT NULL,
            `mitglieder` longtext NOT NULL,
            `gelesen` longtext DEFAULT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await('ALTER TABLE `ds_handy_nachrichten` ADD COLUMN IF NOT EXISTS `blockiert` tinyint(1) NOT NULL DEFAULT 0')
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_handy_sims') or {}) do
        r.verbrauch = dec(r.verbrauch) or {}
        r.abo_aktiv = r.abo_aktiv == 1 or r.abo_aktiv == true
        sims[r.iccid] = r
        if r.status == 'aktiv' then nachNummer[r.nummer] = r.iccid end
    end
end)

local function simSpeichern(s)
    MySQL.update('UPDATE ds_handy_sims SET nummer = ?, tarif = ?, guthaben = ?, daten_mb = ?, daten_bis = ?, periode_bis = ?, abo_aktiv = ?, status = ?, verbrauch = ? WHERE iccid = ?',
        { s.nummer, s.tarif, s.guthaben, s.daten_mb, s.daten_bis, s.periode_bis, s.abo_aktiv and 1 or 0, s.status, enc(s.verbrauch), s.iccid })
end

local STANDARD = { flugmodus = false, nichtStoeren = false, lautlos = false, dunkel = true, hintergrund = 1, klingelton = 1, anonym = false, helligkeit = 100 }

local function geraet(imei)
    if geraete[imei] then return geraete[imei] end
    local r = MySQL.single.await('SELECT * FROM ds_handy_geraete WHERE imei = ?', { imei })
    if not r then
        MySQL.insert.await('INSERT INTO ds_handy_geraete (imei, einstellungen) VALUES (?, ?)', { imei, enc(STANDARD) })
        r = { imei = imei, einstellungen = enc(STANDARD) }
    end
    local e = dec(r.einstellungen) or {}
    for k, v in pairs(STANDARD) do if e[k] == nil then e[k] = v end end
    geraete[imei] = { imei = imei, konto = r.konto, code = r.code, einstellungen = e }
    return geraete[imei]
end

local function geraetSpeichern(g)
    MySQL.update('UPDATE ds_handy_geraete SET konto = ?, code = ?, einstellungen = ? WHERE imei = ?', { g.konto, g.code, enc(g.einstellungen), g.imei })
end

---------------------------------------------------------------------------
-- Sperrliste (je iFruit-Konto) und Gruppen
---------------------------------------------------------------------------

local sperrCache = {} -- [konto] = { [nummer] = true }
local function sperrliste(konto)
    if not konto then return {} end
    if not sperrCache[konto] then
        local l = {}
        for _, r in ipairs(MySQL.query.await('SELECT nummer FROM ds_handy_sperrliste WHERE konto = ?', { konto }) or {}) do l[r.nummer] = true end
        sperrCache[konto] = l
    end
    return sperrCache[konto]
end

---Hat der Inhaber der Nummer `an` die Nummer `von` gesperrt?
local function blockiert(an, von)
    local s = nachNummer[an] and sims[nachNummer[an]]
    return s ~= nil and sperrliste(s.citizenid)[von] == true
end

local function gruppeLaden(id)
    local r = MySQL.single.await('SELECT id, name, mitglieder, gelesen FROM ds_handy_gruppen WHERE id = ?', { tonumber(id) })
    if not r then return end
    r.mitglieder = dec(r.mitglieder) or {}
    r.gelesen = dec(r.gelesen) or {}
    return r
end

local function istMitglied(gr, nummer)
    for _, m in ipairs(gr.mitglieder) do if m == nummer then return true end end
    return false
end

---------------------------------------------------------------------------
-- Items: IMEI bei Erzeugung, Beschreibung aktuell halten
---------------------------------------------------------------------------

local function neueImei()
    local t = { '35' }
    for _ = 1, 13 do t[#t + 1] = tostring(math.random(0, 9)) end
    return table.concat(t)
end

local function beschreibung(meta)
    local s = meta.sim and sims[meta.sim]
    return ('%s · %s · Akku %d %%%s'):format(Config.Modell, meta.farbe or 'Schwarz', math.floor(meta.akku or 100),
        s and (' · SIM %s'):format(s.nummer) or ' · keine SIM')
end

CreateThread(function()
    while GetResourceState('ox_inventory') ~= 'started' do Wait(500) end
    ox:registerHook('createItem', function(p)
        -- nur im Spielerinventar: Ware im Lager/Regal bleibt ohne Metadaten (sonst nicht verkaufbar)
        if type(p.inventoryId) ~= 'number' then return end
        local meta = p.metadata or {}
        if meta.imei then return end
        meta.imei = neueImei()
        meta.farbe = meta.farbe or Config.Farben[1]
        meta.akku = meta.akku or 100
        meta.description = beschreibung(meta)
        return meta
    end, { itemFilter = { [GERAET] = true } })
end)

---Handy im eigenen Inventar an einem Slot
local function handyAn(src, slot)
    local item = ox:GetSlot(src, tonumber(slot) or 0)
    if not item or item.name ~= GERAET then return end
    local meta = item.metadata or {}
    if not meta.imei then
        meta = table.clone(meta)
        meta.imei, meta.farbe, meta.akku = neueImei(), meta.farbe or Config.Farben[1], meta.akku or 100
        ox:SetMetadata(src, item.slot, meta)
    end
    return item, meta
end

local function metaSetzen(src, slot, meta)
    meta.description = beschreibung(meta)
    ox:SetMetadata(src, slot, meta)
end

---Alle Handys im Inventar eines Spielers
local function handysVon(src)
    local list = {}
    for _, item in pairs(ox:GetInventoryItems(src) or {}) do
        if item.name == GERAET and item.metadata and item.metadata.imei then list[#list + 1] = item end
    end
    return list
end

---Wo ist die SIM mit dieser Nummer gerade eingelegt? (Spieler online, Handy mit Akku, kein Flugmodus)
local function erreichbar(nummer)
    local iccid = nachNummer[nummer]
    if not iccid then return end
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        for _, item in ipairs(handysVon(src)) do
            if item.metadata.sim == iccid then
                local g = geraet(item.metadata.imei)
                local an = (item.metadata.akku or 100) > 0 and not g.einstellungen.flugmodus and netz(src) > 0
                return src, item, g, an
            end
        end
    end
end

---Aktive SIM des Handys (oder nil + Grund)
local function simVon(meta)
    local s = meta and meta.sim and sims[meta.sim]
    if not s then return nil, 'Keine SIM-Karte eingelegt.' end
    if s.status ~= 'aktiv' then return nil, 'SIM-Karte gesperrt oder ungültig.' end
    return s
end

local function tarif(s) return Config.Tarife[s.tarif] or Config.Tarife.prepaid end

---Kosten in Cent für Minute/SMS (Flat, solange das Abo bezahlt ist)
local function preis(s, art)
    local t = tarif(s)
    if t[art] == 0 and (t.abo == nil or s.abo_aktiv) then return 0 end
    return t[art] ~= 0 and t[art] or Config.Tarife.prepaid[art]
end

local function datenVerfuegbar(s, mb)
    local t = tarif(s)
    if t.daten == -1 and s.abo_aktiv then return true end
    return s.daten_mb >= mb and s.daten_bis > os.time()
end

local function datenVerbrauchen(s, mb, app)
    local t = tarif(s)
    if not (t.daten == -1 and s.abo_aktiv) then s.daten_mb = math.max(0, s.daten_mb - mb) end
    s.verbrauch[app] = (s.verbrauch[app] or 0) + mb
    simSpeichern(s)
end

local function simInfo(s)
    if not s then return nil end
    local t = tarif(s)
    return {
        nummer = s.nummer, tarif = t.label, art = t.art, guthaben = s.guthaben, guthabenText = cent(s.guthaben),
        unbegrenzt = t.daten == -1 and s.abo_aktiv, datenMb = math.floor(s.daten_mb * 10) / 10,
        datenBis = s.daten_bis > 0 and os.date('%d.%m.%Y', s.daten_bis) or nil,
        periodeBis = s.periode_bis > 0 and os.date('%d.%m.%Y', s.periode_bis) or nil, aboAktiv = s.abo_aktiv,
        minute = preis(s, 'minute'), sms = preis(s, 'sms'), verbrauch = s.verbrauch, status = s.status, name = s.name,
    }
end

---------------------------------------------------------------------------
-- Öffnen, Einrichten, Entsperren
---------------------------------------------------------------------------

local function geraeteDaten(src, item, meta)
    local g = geraet(meta.imei)
    local s = meta.sim and sims[meta.sim]
    return {
        slot = item.slot, imei = meta.imei, farbe = meta.farbe, akku = meta.akku or 100, modell = Config.Modell,
        eingerichtet = g.konto ~= nil, faceId = g.konto ~= nil and g.konto == cidOf(src), codeLaenge = g.code and #g.code or 0,
        einstellungen = g.einstellungen, sim = simInfo(s), simFehler = s and s.status ~= 'aktiv' and 'SIM gesperrt' or nil,
        signal = netz(src), wlan = select(2, netz(src)), name = charName(src),
    }
end

lib.callback.register('ds_handy:server:oeffnen', function(src, slot)
    local item, meta = handyAn(src, slot)
    if not item then
        local liste = handysVon(src)
        if #liste == 0 then return nil end
        item, meta = liste[1], liste[1].metadata
    end
    if sitzung[src] and sitzung[src].imei ~= meta.imei then sitzung[src] = nil end
    return geraeteDaten(src, item, meta)
end)

local function gueltigeSitzung(src)
    local s = sitzung[src]
    if not s then return end
    local item, meta = handyAn(src, s.slot)
    if not item or meta.imei ~= s.imei then sitzung[src] = nil return end
    return item, meta, geraet(meta.imei)
end

local function inhalte(src, meta, g)
    local s = meta.sim and sims[meta.sim]
    local nummer = s and s.nummer
    local kontakte = MySQL.query.await('SELECT id, name, nummer, notiz, favorit FROM ds_handy_kontakte WHERE konto = ? ORDER BY name', { g.konto }) or {}
    local chats, anrufliste = {}, {}
    if nummer then
        chats = MySQL.query.await([[
            SELECT IF(von = ?, an, von) AS partner, MAX(zeit) AS zeit,
                   SUBSTRING_INDEX(GROUP_CONCAT(text ORDER BY zeit DESC SEPARATOR '\n\u{1F}'), '\n\u{1F}', 1) AS letzte,
                   SUM(an = ? AND gelesen = 0) AS ungelesen
            FROM ds_handy_nachrichten WHERE (von = ? OR (an = ? AND blockiert = 0)) AND an NOT LIKE 'g:%'
            GROUP BY partner ORDER BY zeit DESC LIMIT 50
        ]], { nummer, nummer, nummer, nummer }) or {}
        for _, gr in ipairs(MySQL.query.await('SELECT id, name, mitglieder, gelesen FROM ds_handy_gruppen WHERE JSON_CONTAINS(mitglieder, JSON_QUOTE(?))', { nummer }) or {}) do
            local gl = dec(gr.gelesen) or {}
            local letzte = MySQL.single.await("SELECT text, zeit, von FROM ds_handy_nachrichten WHERE an = ? ORDER BY zeit DESC, id DESC LIMIT 1", { 'g:' .. gr.id })
            local neu = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_nachrichten WHERE an = ? AND von <> ? AND zeit > ?', { 'g:' .. gr.id, nummer, tonumber(gl[nummer]) or 0 }) or 0
            chats[#chats + 1] = { partner = 'g:' .. gr.id, gruppe = gr.name, mitglieder = dec(gr.mitglieder) or {}, zeit = letzte and letzte.zeit or 0,
                letzte = letzte and letzte.text or 'Gruppe erstellt', ungelesen = neu }
        end
        table.sort(chats, function(a, b) return (tonumber(a.zeit) or 0) > (tonumber(b.zeit) or 0) end)
        anrufliste = MySQL.query.await([[
            SELECT id, IF(von = ?, an, von) AS partner, IF(von = ?, 'raus', 'rein') AS richtung, status, dauer, anonym, zeit
            FROM ds_handy_anrufe WHERE von = ? OR an = ? ORDER BY zeit DESC LIMIT 60
        ]], { nummer, nummer, nummer, nummer }) or {}
        for _, a in ipairs(anrufliste) do
            if a.richtung == 'rein' and (a.anonym == 1 or a.anonym == true) then a.partner = 'Unbekannt' end
        end
        MySQL.update('UPDATE ds_handy_anrufe SET gesehen = 1 WHERE an = ? AND gesehen = 0', { nummer })
    end
    local mailboxNeu = nummer and MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_mailbox WHERE an = ? AND gehoert = 0', { nummer }) or 0
    return { kontakte = kontakte, chats = chats, anrufe = anrufliste, mailboxNeu = mailboxNeu, sperrliste = (function()
        local l = {} for n in pairs(sperrliste(g.konto)) do l[#l + 1] = n end return l end)(), jetzt = os.time() }
end

lib.callback.register('ds_handy:server:einrichten', function(src, slot, code)
    local item, meta = handyAn(src, slot)
    if not item then return false end
    local g = geraet(meta.imei)
    if g.konto then return false, 'Dieses Gerät ist bereits eingerichtet.' end
    code = tostring(code or '')
    if not code:match('^%d%d%d%d$') and not code:match('^%d%d%d%d%d%d$') then return false, 'Code: 4 oder 6 Ziffern.' end
    g.konto, g.code = cidOf(src), code
    geraetSpeichern(g)
    sitzung[src] = { slot = item.slot, imei = meta.imei }
    log(('%s richtet ein %s ein (IMEI %s)'):format(charName(src), Config.Modell, meta.imei), { source = src })
    return true, inhalte(src, meta, g)
end)

local fehlversuche = {} -- [imei] = { anzahl, bis }

lib.callback.register('ds_handy:server:entsperren', function(src, slot, code)
    local item, meta = handyAn(src, slot)
    if not item then return false end
    local g = geraet(meta.imei)
    if not g.konto then return false, 'einrichten' end
    local f = fehlversuche[meta.imei]
    if f and f.bis > os.time() then return false, ('Gesperrt – erneut in %d s'):format(f.bis - os.time()) end
    local faceId = g.konto == cidOf(src) and code == nil
    if not faceId and tostring(code or '') ~= g.code then
        f = f or { anzahl = 0, bis = 0 }
        f.anzahl = f.anzahl + 1
        if f.anzahl >= 5 then f.bis, f.anzahl = os.time() + 60, 0 end
        fehlversuche[meta.imei] = f
        return false, 'Falscher Code.'
    end
    fehlversuche[meta.imei] = nil
    sitzung[src] = { slot = item.slot, imei = meta.imei }
    return true, inhalte(src, meta, g)
end)

lib.callback.register('ds_handy:server:aktualisieren', function(src)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    return true, inhalte(src, meta, g), geraeteDaten(src, item, meta)
end)

AddEventHandler('playerDropped', function() sitzung[source] = nil end)

---------------------------------------------------------------------------
-- Einstellungen, Code, Akku
---------------------------------------------------------------------------

local EINSTELLBAR = { flugmodus = 'boolean', nichtStoeren = 'boolean', lautlos = 'boolean', dunkel = 'boolean', anonym = 'boolean', hintergrund = 'number', klingelton = 'number', helligkeit = 'number', hintergrundFoto = 'number' }

-- Home-Bildschirm (home.js): Seiten, Dock, Ordner, Widgets – nur Struktur prüfen und Größe begrenzen
local function homeGueltig(l)
    if type(l) ~= 'table' or type(l.seiten) ~= 'table' or #l.seiten > 12 then return false end
    local ok, txt = pcall(json.encode, l)
    return ok and #txt <= 8000
end

lib.callback.register('ds_handy:server:einstellung', function(src, key, wert)
    local item, meta, g = gueltigeSitzung(src)
    if key == 'home' then
        if not item or not homeGueltig(wert) then return false end
        g.einstellungen.home = wert
        geraetSpeichern(g)
        return true
    end
    if not item or not EINSTELLBAR[key] or type(wert) ~= EINSTELLBAR[key] then return false end
    if key == 'helligkeit' then wert = math.max(20, math.min(100, wert)) end
    g.einstellungen[key] = wert
    geraetSpeichern(g)
    return true
end)

lib.callback.register('ds_handy:server:codeAendern', function(src, alt, neu)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    if tostring(alt or '') ~= g.code then return false, 'Alter Code falsch.' end
    neu = tostring(neu or '')
    if not neu:match('^%d%d%d%d$') and not neu:match('^%d%d%d%d%d%d$') then return false, 'Code: 4 oder 6 Ziffern.' end
    g.code = neu
    geraetSpeichern(g)
    return true, 'Code geändert.'
end)

-- Akku (vom Client alle 60 s; Laden nur in Plausibilitätsgrenzen)
RegisterNetEvent('ds_handy:server:akku', function(slot, wert, powerbankSlot, powerbankVerbrauch)
    local src = source
    local item, meta = handyAn(src, slot)
    if not item then return end
    wert = math.max(0, math.min(100, math.floor((tonumber(wert) or 0) * 10) / 10)) -- eine Nachkommastelle (0,2 %/Min. Standby)
    local alt = meta.akku or 100
    if wert > alt + 10 then wert = alt + 10 end
    if wert == alt then return end
    meta = table.clone(meta)
    meta.akku = wert
    metaSetzen(src, item.slot, meta)
    local pb = tonumber(powerbankSlot) and ox:GetSlot(src, tonumber(powerbankSlot))
    if pb and pb.name == 'powerbank' then
        local pm = table.clone(pb.metadata or {})
        pm.ladung = math.max(0, (pm.ladung or Config.Akku.powerbankKapazitaet) - math.min(15, tonumber(powerbankVerbrauch) or 0))
        pm.description = ('Ladung: %d %% einer Handyladung'):format(math.floor(pm.ladung))
        ox:SetMetadata(src, pb.slot, pm)
    end
end)

---------------------------------------------------------------------------
-- SIM einlegen / entnehmen
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:simEinlegen', function(src, simSlot, handySlot)
    local s = ox:GetSlot(src, tonumber(simSlot) or 0)
    if not s or s.name ~= SIM or not s.metadata or not s.metadata.iccid then return false, 'Ungültige SIM-Karte.' end
    local ziel
    if handySlot then
        local item = handyAn(src, handySlot)
        ziel = item
    else
        for _, h in ipairs(handysVon(src)) do if not h.metadata.sim then ziel = h break end end
    end
    if not ziel then return false, 'Kein Handy ohne SIM im Inventar.' end
    if ziel.metadata.sim then return false, 'In diesem Handy steckt schon eine SIM.' end
    if not ox:RemoveItem(src, SIM, 1, nil, s.slot) then return false end
    local meta = table.clone(ziel.metadata)
    meta.sim = s.metadata.iccid
    metaSetzen(src, ziel.slot, meta)
    return true, ('SIM eingelegt (%s).'):format(s.metadata.nummer or '?')
end)

local function simItemMeta(s, iccid, nummer)
    return { iccid = iccid, nummer = nummer, description = s and ('%s · %s'):format(nummer, tarif(s).label) or ('%s (ungültig)'):format(nummer or '?') }
end

lib.callback.register('ds_handy:server:simEntnehmen', function(src, handySlot)
    local item, meta = handyAn(src, handySlot)
    if not item or not meta.sim then return false, 'Keine SIM eingelegt.' end
    local s = sims[meta.sim]
    if not ox:CanCarryItem(src, SIM, 1) then return false, 'Kein Platz im Inventar.' end
    ox:AddItem(src, SIM, 1, simItemMeta(s, meta.sim, s and s.nummer or meta.sim))
    meta = table.clone(meta)
    meta.sim = nil
    metaSetzen(src, item.slot, meta)
    if sitzung[src] and sitzung[src].imei == meta.imei then sitzung[src] = nil end
    return true, 'SIM entnommen.'
end)

---------------------------------------------------------------------------
-- Kontakte
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:kontakt', function(src, d)
    local item, meta, g = gueltigeSitzung(src)
    if not item or type(d) ~= 'table' then return false end
    if d.loeschen then
        MySQL.update.await('DELETE FROM ds_handy_kontakte WHERE id = ? AND konto = ?', { tonumber(d.id), g.konto })
        return true
    end
    local name = tostring(d.name or ''):sub(1, 60)
    local nummer = nummerFormat(d.nummer):sub(1, 20)
    if #name < 1 or #nummer < 3 then return false, 'Name und Nummer angeben.' end
    local notiz = d.notiz and tostring(d.notiz):sub(1, 200) or nil
    if d.id then
        MySQL.update.await('UPDATE ds_handy_kontakte SET name = ?, nummer = ?, notiz = ?, favorit = ? WHERE id = ? AND konto = ?',
            { name, nummer, notiz, d.favorit and 1 or 0, tonumber(d.id), g.konto })
    else
        MySQL.insert.await('INSERT INTO ds_handy_kontakte (konto, name, nummer, notiz, favorit) VALUES (?, ?, ?, ?, ?)', { g.konto, name, nummer, notiz, d.favorit and 1 or 0 })
    end
    return true
end)

---------------------------------------------------------------------------
-- Nachrichten (SMS ohne Daten, iMessage mit Daten)
---------------------------------------------------------------------------

local function zustellen(an, nachricht)
    local zielSrc, _, g, aktiv = erreichbar(an)
    if zielSrc and aktiv then
        TriggerClientEvent('ds_handy:client:nachricht', zielSrc, nachricht, g.einstellungen.nichtStoeren or g.einstellungen.lautlos)
    end
end

lib.callback.register('ds_handy:server:verlauf', function(src, partner)
    local item, meta, g = gueltigeSitzung(src)
    local s = item and simVon(meta)
    if not s then return {} end
    local gid = type(partner) == 'string' and tonumber(partner:match('^g:(%d+)$'))
    if gid then
        local gr = gruppeLaden(gid)
        if not gr or not istMitglied(gr, s.nummer) then return {} end
        gr.gelesen[s.nummer] = os.time()
        MySQL.update('UPDATE ds_handy_gruppen SET gelesen = ? WHERE id = ?', { enc(gr.gelesen), gid })
        return MySQL.query.await('SELECT id, von, an, text, art, zeit FROM ds_handy_nachrichten WHERE an = ? ORDER BY zeit DESC, id DESC LIMIT 100', { 'g:' .. gid }) or {}
    end
    partner = nummerFormat(partner)
    MySQL.update('UPDATE ds_handy_nachrichten SET gelesen = 1 WHERE von = ? AND an = ? AND gelesen = 0', { partner, s.nummer })
    return MySQL.query.await('SELECT id, von, an, text, art, zeit FROM ds_handy_nachrichten WHERE (von = ? AND an = ?) OR (von = ? AND an = ? AND blockiert = 0) ORDER BY zeit DESC, id DESC LIMIT 100',
        { s.nummer, partner, partner, s.nummer }) or {}
end)

lib.callback.register('ds_handy:server:senden', function(src, an, text)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local s, fehler = simVon(meta)
    if not s then return false, fehler end
    if netz(src) == 0 then return false, 'Kein Netz.' end
    local gid = type(an) == 'string' and tonumber(an:match('^g:(%d+)$'))
    an = gid and ('g:' .. gid) or nummerFormat(an)
    text = tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, 1000)
    if gid then
        -- Gruppen gehen nur als iMessage (mobile Daten oder WLAN)
        local gr = gruppeLaden(gid)
        if not gr or not istMitglied(gr, s.nummer) then return false, 'Du bist nicht in dieser Gruppe.' end
        if #text == 0 then return false end
        local _, wlan = netz(src)
        if not wlan then
            if not datenVerfuegbar(s, Config.Daten.imessage) then return false, 'Gruppennachrichten gehen nur per iMessage – kein Datenvolumen.' end
            datenVerbrauchen(s, Config.Daten.imessage, 'Nachrichten')
        end
        local zeit = os.time()
        local id = MySQL.insert.await("INSERT INTO ds_handy_nachrichten (von, an, text, art, zeit) VALUES (?, ?, ?, 'imsg', ?)", { s.nummer, an, text, zeit })
        local n = { id = id, von = s.nummer, an = an, text = text, art = 'imsg', zeit = zeit, gruppe = gr.name }
        for _, m in ipairs(gr.mitglieder) do if m ~= s.nummer and not blockiert(m, s.nummer) then zustellen(m, n) end end
        return true, n
    end
    if #text == 0 or #an < 3 then return false end
    if Config.Notruf[an] then return false, 'Notrufe bitte anrufen (SMS an den Notruf geht nicht).' end
    local art = 'sms'
    local _, wlan = netz(src)
    if wlan then
        art = 'imsg' -- über WLAN: kein Datenvolumen
    elseif datenVerfuegbar(s, Config.Daten.imessage) then
        art = 'imsg'
        datenVerbrauchen(s, Config.Daten.imessage, 'Nachrichten')
    else
        local kosten = preis(s, 'sms')
        if kosten > 0 then
            if s.guthaben < kosten then return false, 'Nicht genug Guthaben.' end
            s.guthaben = s.guthaben - kosten
            simSpeichern(s)
        end
    end
    local zeit = os.time()
    local gesperrt = blockiert(an, s.nummer) -- wie beim iPhone: Absender sieht „gesendet“, Empfänger bekommt nichts
    local id = MySQL.insert.await('INSERT INTO ds_handy_nachrichten (von, an, text, art, zeit, blockiert) VALUES (?, ?, ?, ?, ?, ?)', { s.nummer, an, text, art, zeit, gesperrt and 1 or 0 })
    local n = { id = id, von = s.nummer, an = an, text = text, art = art, zeit = zeit }
    if not gesperrt then zustellen(an, n) end
    return true, n
end)

---------------------------------------------------------------------------
-- Telefonate (pma-voice Gesprächskanäle)
-- Anruf    = Verbindung, die klingelt (anrufe[aid]). Angenommen wird daraus eine Leitung (leg) in einem Gespräch.
-- Gespräch = Teilnehmer mit eigenem Sprachkanal (gespraeche[gid]); Konferenz entsteht durch Zusammenführen.
-- Je Spieler: höchstens ein aktives und ein gehaltenes Gespräch, ein abgehender und ein eingehender Anruf.
-- Wer keine Leitung mehr im Gespräch hat, fliegt raus (wie bei echten Konferenzen: legt der Gastgeber auf, ist sie vorbei).
---------------------------------------------------------------------------

local T_CFG = Config.Telefon or {}
local KONFERENZ_MAX = T_CFG.konferenzMax or 5
local RADIUS = T_CFG.lautsprecherRadius or 3.0
local KLINGELN = (T_CFG.klingelnSekunden or 30) * 1000
local VIDEO_MB = (Config.Daten or {}).videoProMinute or 8

local gespraeche = {}   -- [gid] = { id, kanal, mitglieder = { [src] = m }, legs = { [aid] = a }, video, videoAnfrage }
local tel = {}          -- [src] = { aktiv = gid, gehalten = gid, rein = aid, raus = aid, autoGehalten = gid }
local kanalVon = {}     -- [src] = gesetzter pma-voice-Kanal
local zuhoerer = {}     -- [src] = gid (Umstehende beim Lautsprecher)
local getrennt = {}     -- [src] = true während playerDropped (keine Sprach-/Client-Aufrufe mehr)
local gespraechZaehler = 0

local function T(src) local t = tel[src] if not t then t = {} tel[src] = t end return t end
local function frei(src) local t = tel[src] return not t or not (t.aktiv or t.gehalten or t.rein or t.raus) end

local function anrufEintrag(a, status, dauer)
    MySQL.insert('INSERT INTO ds_handy_anrufe (von, an, status, dauer, anonym, zeit) VALUES (?, ?, ?, ?, ?, ?)',
        { a.von.nummer, a.an.nummer, status, dauer or 0, a.anonym and 1 or 0, a.zeit })
end

---Sprachkanal setzen: aktives Gespräch, sonst als Zuhörer am Lautsprecher, sonst keiner
local function stimme(src)
    if getrennt[src] then return end
    local t = tel[src]
    local g = t and gespraeche[t.aktiv or 0]
    local z = not g and gespraeche[zuhoerer[src] or 0]
    local k = (g and g.kanal) or (z and z.kanal) or 0
    if (kanalVon[src] or 0) == k then return end
    kanalVon[src] = k ~= 0 and k or nil
    exports['pma-voice']:setPlayerCall(src, k)
end

local function anzeige(m) return m.anonym and 'Unbekannt' or m.nummer end

local function gespraechInfo(g, src)
    if not g or not g.mitglieder[src] then return nil end
    local l = {}
    for s, m in pairs(g.mitglieder) do
        if s ~= src then l[#l + 1] = { src = s, nummer = anzeige(m), gehalten = m.gehalten == true, stumm = m.stumm == true, lautsprecher = m.lautsprecher == true } end
    end
    table.sort(l, function(a, b) return a.src < b.src end)
    local ich = g.mitglieder[src]
    return { id = g.id, seit = os.time() - ich.start, teilnehmer = l, stumm = ich.stumm == true, lautsprecher = ich.lautsprecher == true,
        gehalten = ich.gehalten == true, video = g.video == true, videoAnfrage = g.videoAnfrage ~= nil and g.videoAnfrage ~= src, videoWartet = g.videoAnfrage == src }
end

---Telefonstatus an den Spieler (vorbei = was gerade endete: { art, nummer, grund, verpasst })
local function sync(src, vorbei)
    if getrennt[src] then return end
    local t = tel[src] or {}
    local rein, raus = anrufe[t.rein or 0], anrufe[t.raus or 0]
    TriggerClientEvent('ds_handy:client:telefon', src, {
        aktiv = gespraechInfo(gespraeche[t.aktiv or 0], src),
        gehalten = gespraechInfo(gespraeche[t.gehalten or 0], src),
        rein = rein and { id = rein.id, nummer = rein.anonym and 'Unbekannt' or rein.von.nummer, anklopfen = (t.aktiv or t.gehalten) ~= nil,
            lautlos = rein.lautlos, klingelton = rein.klingelton } or nil,
        raus = raus and { id = raus.id, nummer = raus.an.nummer } or nil,
        vorbei = vorbei,
    })
    if frei(src) then tel[src] = nil end
end

local function syncAlle(g) for s in pairs(g.mitglieder) do sync(s) end end

local function videoAus(g)
    g.video, g.videoAnfrage = nil, nil
end

---Leitung beendet: Anrufliste + Prepaid-Minuten für den Anrufer
local function legEnde(a)
    local dauer = os.time() - (a.start or os.time())
    anrufEintrag(a, 'angenommen', dauer)
    local s = sims[a.von.iccid]
    local kosten = s and preis(s, 'minute') or 0
    if s and kosten > 0 and dauer > 0 then
        s.guthaben = math.max(0, s.guthaben - math.ceil(dauer / 60) * kosten)
        simSpeichern(s)
    end
end

local function verbunden(g, src)
    for _, a in pairs(g.legs) do if a.von.src == src or a.an.src == src then return true end end
    return false
end

local function zuhoererLoesen(gid)
    for p, z in pairs(zuhoerer) do if z == gid then zuhoerer[p] = nil stimme(p) end end
end

---Spieler verlässt ein Gespräch; wer danach keine Leitung mehr hat, ist auch getrennt
local function verlassen(src, gid, grund)
    local g = gespraeche[gid]
    if not g or not g.mitglieder[src] then return end
    videoAus(g)
    g.mitglieder[src] = nil
    local t = tel[src]
    if t then
        if t.aktiv == gid then t.aktiv = nil end
        if t.gehalten == gid then t.gehalten = nil end
        if t.autoGehalten == gid then t.autoGehalten = nil end
    end
    for aid, a in pairs(g.legs) do
        if a.von.src == src or a.an.src == src then legEnde(a) g.legs[aid] = nil end
    end
    stimme(src)
    sync(src, { art = 'gespraech', grund = grund })
    local rest = {}
    for s in pairs(g.mitglieder) do if not verbunden(g, s) then rest[#rest + 1] = s end end
    for _, s in ipairs(rest) do verlassen(s, gid, grund) end
    if next(g.mitglieder) == nil then
        gespraeche[gid] = nil
        zuhoererLoesen(gid)
    elseif #rest == 0 then
        syncAlle(g)
    end
end

---Halten (an) oder Fortsetzen (aus; mit zwei Gesprächen = Wechseln)
local function halten(src, an)
    local t = tel[src]
    if not t then return false end
    if an then
        local g = gespraeche[t.aktiv or 0]
        if not g or t.gehalten then return false end
        videoAus(g)
        g.mitglieder[src].gehalten = true
        t.gehalten, t.aktiv = t.aktiv, nil
        stimme(src)
        syncAlle(g)
        return true
    end
    local g = gespraeche[t.gehalten or 0]
    if not g then return false end
    local alt = gespraeche[t.aktiv or 0]
    g.mitglieder[src].gehalten = false
    t.aktiv, t.gehalten, t.autoGehalten = g.id, nil, nil
    if alt then
        videoAus(alt)
        alt.mitglieder[src].gehalten = true
        t.gehalten = alt.id
    end
    stimme(src)
    syncAlle(g)
    if alt then syncAlle(alt) end
    return true
end

---Klingelnden Anruf verwerfen (abgelehnt, abgebrochen, keine Antwort, getrennt)
local function anrufVerwerfen(a, grund, status)
    if anrufe[a.id] ~= a then return end
    anrufe[a.id] = nil
    local tv, ta = tel[a.von.src or 0], tel[a.an.src or 0]
    if tv and tv.raus == a.id then tv.raus = nil end
    if ta and ta.rein == a.id then ta.rein = nil end
    if a.an.src then TriggerEvent('ds_handy:server:klingelnAus', a.an.src) end
    anrufEintrag(a, status, 0)
    if a.von.src then
        -- automatisch gehaltenes Gespräch („Anruf hinzufügen“) wieder aufnehmen
        if tv and tv.autoGehalten and tv.gehalten == tv.autoGehalten and not tv.aktiv then halten(a.von.src, false) end
        sync(a.von.src, { art = 'raus', nummer = a.an.nummer, grund = grund })
    end
    if a.an.src then
        sync(a.an.src, { art = 'rein', nummer = a.anonym and 'Unbekannt' or a.von.nummer, grund = grund, verpasst = status == 'verpasst' and grund ~= 'Abgelehnt' })
    end
end

local function allesBeenden(src, grund)
    local t = tel[src]
    if not t then return end
    if t.raus and anrufe[t.raus] then anrufVerwerfen(anrufe[t.raus], grund, 'verpasst') end
    if t.rein and anrufe[t.rein] then anrufVerwerfen(anrufe[t.rein], grund, 'verpasst') end
    if t.aktiv then verlassen(src, t.aktiv, grund) end
    if t.gehalten then verlassen(src, t.gehalten, grund) end
end

local function mitglied(g, src, nummer, iccid, anonym)
    g.mitglieder[src] = { nummer = nummer, iccid = iccid, anonym = anonym == true, start = os.time() }
end

lib.callback.register('ds_handy:server:anrufen', function(src, nummer)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    nummer = nummerFormat(nummer)
    if Config.Notruf[nummer] then return true, { notruf = Config.Notruf[nummer], nummer = nummer } end
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local s, fehler = simVon(meta)
    if not s then return false, fehler end
    local t = tel[src] or {}
    if t.raus then return false, 'Du rufst bereits an.' end
    if t.rein then return false, 'Nimm zuerst den eingehenden Anruf an oder lehne ihn ab.' end
    if t.aktiv and t.gehalten then return false, 'Du hast schon zwei Gespräche – beende zuerst eines.' end
    if netz(src) == 0 then return false, 'Kein Netz.' end
    if nummer == s.nummer then return false, 'Das ist deine eigene Nummer.' end
    for _, gid in ipairs({ t.aktiv or 0, t.gehalten or 0 }) do
        for _, m in pairs(gespraeche[gid] and gespraeche[gid].mitglieder or {}) do
            if m.nummer == nummer then return false, 'Mit diesem Teilnehmer telefonierst du bereits.' end
        end
    end
    local kosten = preis(s, 'minute')
    if kosten > 0 and s.guthaben < kosten then return false, ('Nicht genug Guthaben (%s/Min.).'):format(cent(kosten)) end

    anrufZaehler = anrufZaehler + 1
    local id = anrufZaehler
    local a = { id = id, von = { src = src, nummer = s.nummer, iccid = s.iccid }, an = { nummer = nummer },
        anonym = g.einstellungen.anonym == true, zeit = os.time() }
    local zielSrc, _, zg, aktiv = erreichbar(nummer)
    if not zielSrc or not aktiv or blockiert(nummer, s.nummer) then
        anrufEintrag(a, 'nicht_erreichbar', 0)
        return false, 'Der Teilnehmer ist zurzeit nicht erreichbar.', 'nicht_erreichbar'
    end
    local tz = tel[zielSrc] or {}
    local anklopfen = (tz.aktiv or tz.gehalten) ~= nil
    if zielSrc == src or tz.rein or tz.raus or (tz.aktiv and tz.gehalten) or (anklopfen and zg.einstellungen.anklopfen == false) then
        anrufEintrag(a, 'besetzt', 0)
        return false, 'Besetzt.', 'besetzt'
    end
    a.an.src, a.an.iccid = zielSrc, nachNummer[nummer]
    a.lautlos = zg.einstellungen.lautlos or zg.einstellungen.nichtStoeren
    a.klingelton = zg.einstellungen.klingelton
    anrufe[id] = a
    if t.aktiv then
        halten(src, true) -- „Anruf hinzufügen“: laufendes Gespräch wartet
        T(src).autoGehalten = tel[src].gehalten
    end
    T(src).raus = id
    T(zielSrc).rein = id
    sync(src)
    sync(zielSrc)
    SetTimeout(KLINGELN, function()
        if anrufe[id] == a then anrufVerwerfen(a, 'Keine Antwort', 'verpasst') end
    end)
    return true, { id = id, an = nummer }
end)

---Annehmen; beim Anklopfen: modus 'halten' (laufendes Gespräch halten) oder 'beenden'
lib.callback.register('ds_handy:server:annehmen', function(src, id, modus)
    local a = anrufe[tonumber(id) or 0]
    if not a or a.an.src ~= src or not a.von.src then return false end
    local t = T(src)
    if t.aktiv then
        if modus == 'beenden' then verlassen(src, t.aktiv, 'Beendet')
        elseif t.gehalten or not halten(src, true) then return false, 'Beende zuerst eines deiner Gespräche.' end
    end
    anrufe[a.id] = nil
    t = T(src)
    local tv = T(a.von.src)
    t.rein, tv.raus, tv.autoGehalten = nil, nil, nil
    TriggerEvent('ds_handy:server:klingelnAus', src)
    gespraechZaehler = gespraechZaehler + 1
    local g = { id = gespraechZaehler, kanal = 2000 + gespraechZaehler, mitglieder = {}, legs = {} }
    gespraeche[g.id] = g
    a.start = os.time()
    g.legs[a.id] = a
    mitglied(g, a.von.src, a.von.nummer, a.von.iccid, a.anonym)
    mitglied(g, src, a.an.nummer, a.an.iccid, false)
    tv.aktiv, t.aktiv = g.id, g.id
    stimme(a.von.src)
    stimme(src)
    syncAlle(g)
    return true
end)

---Auflegen: 'alles' | 'raus' (abbrechen) | 'rein' (ablehnen) | Gesprächs-ID
lib.callback.register('ds_handy:server:auflegen', function(src, was)
    local t = tel[src]
    if not t then return false end
    if was == 'alles' then allesBeenden(src, 'Beendet') return true end
    if was == 'raus' then
        local a = anrufe[t.raus or 0]
        if a then anrufVerwerfen(a, 'Abgebrochen', 'verpasst') end
        return true
    end
    if was == 'rein' then
        local a = anrufe[t.rein or 0]
        if a then anrufVerwerfen(a, 'Abgelehnt', 'verpasst') end
        return true
    end
    local gid = tonumber(was)
    if gid and (t.aktiv == gid or t.gehalten == gid) then verlassen(src, gid, 'Beendet') return true end
    return false
end)

-- Halten / Fortsetzen / Wechseln (ein Knopf, Server entscheidet nach Lage)
lib.callback.register('ds_handy:server:halten', function(src)
    local t = tel[src]
    if not t then return false end
    if t.aktiv and not t.gehalten then return halten(src, true) end
    return halten(src, false)
end)

---Gehaltenes Gespräch in das aktive holen (Konferenz)
lib.callback.register('ds_handy:server:zusammenfuehren', function(src)
    local t = tel[src]
    local g, h = t and gespraeche[t.aktiv or 0], t and gespraeche[t.gehalten or 0]
    if not g or not h then return false end
    local n = 0
    for s in pairs(g.mitglieder) do n = n + 1 end
    for s in pairs(h.mitglieder) do if s ~= src then n = n + 1 end end
    if n > KONFERENZ_MAX then return false, ('Konferenzen sind auf %d Teilnehmer begrenzt.'):format(KONFERENZ_MAX) end
    videoAus(g)
    videoAus(h)
    for s, m in pairs(h.mitglieder) do
        if s ~= src then
            g.mitglieder[s] = m
            local ts = tel[s]
            if ts then
                if ts.aktiv == h.id then ts.aktiv = g.id end
                if ts.gehalten == h.id then ts.gehalten = g.id end
            end
        end
    end
    for aid, a in pairs(h.legs) do g.legs[aid] = a end
    gespraeche[h.id] = nil
    zuhoererLoesen(h.id)
    t.gehalten, t.autoGehalten = nil, nil
    for s in pairs(g.mitglieder) do stimme(s) end
    syncAlle(g)
    return true
end)

lib.callback.register('ds_handy:server:stumm', function(src)
    local t = tel[src]
    local g = t and gespraeche[t.aktiv or 0]
    if not g then return false end
    local m = g.mitglieder[src]
    m.stumm = not m.stumm
    syncAlle(g)
    return true, m.stumm
end)

lib.callback.register('ds_handy:server:lautsprecher', function(src)
    local t = tel[src]
    local g = t and (gespraeche[t.aktiv or 0] or gespraeche[t.gehalten or 0])
    if not g then return false end
    local m = g.mitglieder[src]
    m.lautsprecher = not m.lautsprecher
    syncAlle(g)
    return true, m.lautsprecher
end)

-- Tastentöne (z. B. Menü einer Hotline) an alle anderen im Gespräch
local letzterTon = {}
lib.callback.register('ds_handy:server:ton', function(src, z)
    z = tostring(z or ''):match('^[%d%*#]$')
    local t = tel[src]
    local g = z and t and gespraeche[t.aktiv or 0]
    if not g then return false end
    local jetzt = GetGameTimer()
    if letzterTon[src] and jetzt - letzterTon[src] < 120 then return false end
    letzterTon[src] = jetzt
    for s, m in pairs(g.mitglieder) do
        if s ~= src and not m.gehalten then TriggerClientEvent('ds_handy:client:ton', s, z) end
    end
    return true
end)

---Videoanruf: Daten der SIM prüfen (über WLAN frei)
local function videoMoeglich(src, m)
    local _, wlan = netz(src)
    if wlan then return true end
    local s = sims[m.iccid or '']
    if not s or not datenVerfuegbar(s, VIDEO_MB) then return false, 'Kein Datenvolumen für Videoanrufe (ca. ' .. VIDEO_MB .. ' MB je Minute).' end
    return true
end

---Video an (anfragen bzw. Anfrage annehmen) oder aus
lib.callback.register('ds_handy:server:video', function(src, an)
    local t = tel[src]
    local g = t and gespraeche[t.aktiv or 0]
    if not g then return false end
    if not an then videoAus(g) syncAlle(g) return true end
    local partner, n = nil, 0
    for s in pairs(g.mitglieder) do
        n = n + 1
        if s ~= src then partner = s end
    end
    if n ~= 2 then return false, 'Videoanrufe gehen nur zu zweit.' end
    if g.mitglieder[partner].gehalten then return false, 'Das Gespräch wird gerade gehalten.' end
    local ok, msg = videoMoeglich(src, g.mitglieder[src])
    if not ok then return false, msg end
    if g.videoAnfrage == partner then
        g.videoAnfrage, g.video = nil, true
    elseif not g.video then
        g.videoAnfrage = src
    end
    syncAlle(g)
    return true
end)

---------------------------------------------------------------------------
-- Live-Video: Die Handys tauschen ihre Verbindungsdaten (WebRTC) über den Server aus, das Bild läuft dann direkt
-- oder über TURN. Notbetrieb: Einzelbilder über den Server (wenige Bilder je Sekunde).
---------------------------------------------------------------------------

---Partner im laufenden Videoanruf (oder nil)
local function videoPartner(src)
    local t = tel[src]
    local g = t and gespraeche[t.aktiv or 0]
    if not g or not g.video then return nil end
    for s in pairs(g.mitglieder) do if s ~= src then return s end end
end

lib.callback.register('ds_handy:server:videoIce', function(src)
    if not videoPartner(src) then return nil end
    return Turn.iceServer(cidOf(src) or src)
end)

RegisterNetEvent('ds_handy:server:rtc', function(msg)
    local src = source
    local p = videoPartner(src)
    if not p or type(msg) ~= 'table' or type(msg.typ) ~= 'string' or #json.encode(msg) > 20000 then return end
    TriggerClientEvent('ds_handy:client:rtc', p, { typ = msg.typ, daten = msg.daten })
end)

local letztesBild = {}
RegisterNetEvent('ds_handy:server:videoBild', function(bild)
    local src = source
    local p = videoPartner(src)
    if not p or type(bild) ~= 'string' or #bild > 60000 or not bild:find('^data:image/jpeg;base64,') then return end
    local t = GetGameTimer()
    if letztesBild[src] and t - letztesBild[src] < 250 then return end -- höchstens 4 Bilder je Sekunde
    letztesBild[src] = t
    TriggerLatentClientEvent('ds_handy:client:videoBild', p, 200000, bild)
end)

AddEventHandler('playerDropped', function() letztesBild[source] = nil end)

-- Laufende Gespräche: Netz, Guthaben (Prepaid), Videodaten
CreateThread(function()
    while true do
        Wait(15000)
        local ohneNetz = {}
        for s in pairs(tel) do if netz(s) == 0 then ohneNetz[#ohneNetz + 1] = s end end
        for _, s in ipairs(ohneNetz) do allesBeenden(s, 'Verbindung abgebrochen (kein Netz)') end
        local pleite = {}
        for gid, g in pairs(gespraeche) do
            for _, a in pairs(g.legs) do
                local s = sims[a.von.iccid]
                local kosten = s and preis(s, 'minute') or 0
                if kosten > 0 and s.guthaben < math.ceil((os.time() - a.start + 15) / 60) * kosten then pleite[#pleite + 1] = { a.von.src, gid } end
            end
            if g.video then
                for s, m in pairs(g.mitglieder) do
                    local ok, msg = videoMoeglich(s, m)
                    if not ok then
                        videoAus(g)
                        for x in pairs(g.mitglieder) do notify(x, 'Videoanruf beendet: ' .. msg, 'error') end
                        syncAlle(g)
                        break
                    end
                    local _, wlan = netz(s)
                    if not wlan and sims[m.iccid or ''] then datenVerbrauchen(sims[m.iccid], VIDEO_MB / 4, 'Videoanrufe') end
                end
            end
        end
        for _, p in ipairs(pleite) do verlassen(p[1], p[2], 'Guthaben aufgebraucht') end
    end
end)

-- Lautsprecher: Umstehende hören mit und werden gehört (nur wer selbst nicht telefoniert)
CreateThread(function()
    while true do
        Wait(1000)
        local quellen = {}
        for gid, g in pairs(gespraeche) do
            for s, m in pairs(g.mitglieder) do
                if m.lautsprecher and not m.gehalten then quellen[#quellen + 1] = { gid = gid, pos = pos(s), bucket = GetPlayerRoutingBucket(s) } end
            end
        end
        local neu = {}
        if #quellen > 0 then
            for _, id in ipairs(GetPlayers()) do
                local p = tonumber(id)
                if frei(p) then
                    local pp, b = pos(p), GetPlayerRoutingBucket(p)
                    for _, q in ipairs(quellen) do
                        local r = zuhoerer[p] == q.gid and RADIUS + 1.0 or RADIUS
                        if b == q.bucket and #(pp - q.pos) <= r then neu[p] = q.gid break end
                    end
                end
            end
        end
        for p in pairs(zuhoerer) do if not neu[p] then zuhoerer[p] = nil stimme(p) end end
        for p, gid in pairs(neu) do
            if zuhoerer[p] ~= gid then zuhoerer[p] = gid stimme(p) end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    getrennt[src] = true
    allesBeenden(src, 'Verbindung getrennt')
    for _, a in pairs(anrufe) do
        if a.von.src == src then anrufVerwerfen(a, 'Verbindung getrennt', 'verpasst') end
    end
    tel[src], zuhoerer[src], kanalVon[src], letzterTon[src] = nil, nil, nil, nil
    getrennt[src] = nil
end)

-- Klingelton für Umstehende (3D über die Oberfläche der Spieler in der Nähe)
local klingelt = {} -- [src] = { [hoerer] = true }

---Klingelton (oder Wecker) für alle im Umkreis von 25 m hörbar
local function klingelnAn(src, ton)
    local hoerer, eigen = {}, pos(src)
    local bucket = GetPlayerRoutingBucket(src)
    for _, id in ipairs(GetPlayers()) do
        local ziel = tonumber(id)
        if ziel == src or (GetPlayerRoutingBucket(ziel) == bucket and #(pos(ziel) - eigen) < 25.0) then
            hoerer[ziel] = true
            TriggerClientEvent('ds_handy:client:klingeln', ziel, src, tonumber(ton) or 1)
        end
    end
    klingelt[src] = hoerer
end

RegisterNetEvent('ds_handy:server:klingeln', function(ton)
    local src = source
    local t = tel[src]
    local a = t and anrufe[t.rein or 0]
    if not a or a.an.src ~= src or t.aktiv or t.gehalten then return end
    klingelnAn(src, ton)
end)

AddEventHandler('ds_handy:server:klingelnAus', function(src)
    local hoerer = klingelt[src]
    if not hoerer then return end
    klingelt[src] = nil
    for ziel in pairs(hoerer) do TriggerClientEvent('ds_handy:client:klingelnAus', ziel, src) end
end)

---------------------------------------------------------------------------
-- Notruf (110 Polizei, 112 Rettung, 911 Leitstelle)
---------------------------------------------------------------------------

local letzterNotruf = {}

lib.callback.register('ds_handy:server:notruf', function(src, art, text, strasse)
    if art ~= 'polizei' and art ~= 'rettung' then return false end
    text = tostring(text or ''):sub(1, 300)
    if #text < 3 then return false, 'Bitte kurz beschreiben, was passiert ist.' end
    if letzterNotruf[src] and os.time() - letzterNotruf[src] < 60 then return false, 'Du hast gerade erst den Notruf gewählt.' end
    letzterNotruf[src] = os.time()
    local item, meta = handyAn(src, sitzung[src] and sitzung[src].slot or -1)
    if not item then
        local l = handysVon(src)
        item, meta = l[1], l[1] and l[1].metadata
    end
    if not item then return false, 'Kein Handy.' end
    local s = meta.sim and sims[meta.sim]
    local nummer = s and s.status == 'aktiv' and s.nummer or 'ohne SIM'
    local coords = pos(src)
    strasse = type(strasse) == 'string' and strasse:sub(1, 120) or ''
    if art == 'polizei' then
        if GetResourceState('ds_police') ~= 'started' then return false, 'Leitstelle nicht erreichbar.' end
        exports.ds_police:AddDispatch({ type = 'notruf', title = 'Notruf 110', text = text, caller = charName(src), phone = nummer, street = strasse, coords = coords })
        local n = exports.ds_police:CopsOnDuty()
        log(('Notruf 110 von %s (%s): %s'):format(charName(src), nummer, text), { source = src })
        return true, n > 0 and 'Polizei-Leitstelle: „Wir schicken eine Streife.“' or 'Polizei-Leitstelle: „Derzeit ist keine Streife frei – wir melden uns.“'
    end
    if GetResourceState('ds_medical') ~= 'started' then return false, 'Leitstelle nicht erreichbar.' end
    local n = exports.ds_medical:Notruf(src, text, strasse, nummer)
    log(('Notruf 112 von %s (%s): %s'):format(charName(src), nummer, text), { source = src })
    return true, n > 0 and 'Rettungsleitstelle: „Der Rettungsdienst ist alarmiert.“' or 'Rettungsleitstelle: „Kein Rettungswagen frei – Notaufnahme im Krankenhaus ist besetzt.“'
end)

-- Karten-App: je Minute ca. 1 MB (über WLAN kostenlos)
lib.callback.register('ds_handy:server:karteDaten', function(src)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local stufe, wlan = netz(src)
    if not (g.einstellungen.apps or {}).karten then return false, 'Karten ist nicht installiert – im App Store laden.' end
    if wlan then return true end
    local s, fehler = simVon(meta)
    if not s then return false, fehler end
    if stufe == 0 then return false, 'Kein Netz.' end
    if not datenVerfuegbar(s, 1) then return false, 'Kein Datenvolumen. Buche ein Datenpaket unter Einstellungen → Mobilfunk.' end
    datenVerbrauchen(s, 1, 'Karten')
    return true
end)

---------------------------------------------------------------------------
-- Mobilfunk: Datenpaket, Online-Aufladen, Abos
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:datenpaket', function(src, index)
    local item, meta = gueltigeSitzung(src)
    local s = item and simVon(meta)
    local p = Config.Datenpakete[tonumber(index) or 0]
    if not s or not p then return false, 'Keine aktive SIM.' end
    if tarif(s).art ~= 'prepaid' then return false, 'Im Vertrag sind die Daten unbegrenzt.' end
    if netz(src) == 0 then return false, 'Kein Netz.' end
    if s.guthaben < p.preis * 100 then return false, ('Nicht genug Guthaben (%s).'):format(money(p.preis)) end
    s.guthaben = s.guthaben - p.preis * 100
    s.daten_mb = (s.daten_bis > os.time() and s.daten_mb or 0) + p.mb
    s.daten_bis = math.max(s.daten_bis, os.time() + 30 * 86400)
    simSpeichern(s)
    return true, ('%s gebucht.'):format(p.label), simInfo(s)
end)

lib.callback.register('ds_handy:server:aufladen', function(src, betrag)
    local item, meta = gueltigeSitzung(src)
    local s = item and simVon(meta)
    betrag = math.floor(tonumber(betrag) or 0)
    if not s or betrag < 5 or betrag > 200 then return false, 'Nicht möglich.' end
    if tarif(s).art ~= 'prepaid' then return false, 'Nur bei Prepaid.' end
    if netz(src) == 0 then return false, 'Kein Netz.' end
    local p = getPlayer(src)
    if p.Functions.GetMoney('bank') < betrag or not p.Functions.RemoveMoney('bank', betrag, ('Aufladung %s'):format(s.nummer)) then return false, 'Nicht genug Geld auf dem Konto.' end
    s.guthaben = s.guthaben + betrag * 100
    if tarif(s).abo and not s.abo_aktiv and s.guthaben >= tarif(s).abo * 100 then
        s.guthaben = s.guthaben - tarif(s).abo * 100
        s.abo_aktiv, s.periode_bis = true, os.time() + tarif(s).periode * 86400
        s.daten_mb, s.daten_bis = tarif(s).daten, s.periode_bis
    end
    simSpeichern(s)
    return true, ('%s aufgeladen.'):format(money(betrag)), simInfo(s)
end)

-- Abos verlängern (Prepaid Smart vom Guthaben, Vertrag vom Bankkonto)
CreateThread(function()
    while true do
        Wait(30 * 60000)
        local jetzt = os.time()
        for _, s in pairs(sims) do
            local t = tarif(s)
            if s.status == 'aktiv' and t.abo and s.periode_bis > 0 and s.periode_bis <= jetzt then
                local bezahlt = false
                if t.art == 'vertrag' then
                    bezahlt = exports.qbx_core:RemoveMoney(s.citizenid, 'bank', t.abo, ('Mobilfunkvertrag %s'):format(s.nummer)) == true
                    if not bezahlt then s.status = 'gesperrt' nachNummer[s.nummer] = nil end
                elseif s.guthaben >= t.abo * 100 then
                    s.guthaben = s.guthaben - t.abo * 100
                    bezahlt = true
                end
                s.abo_aktiv = bezahlt
                if bezahlt then
                    s.periode_bis = s.periode_bis + t.periode * 86400
                    if t.daten > 0 then s.daten_mb, s.daten_bis = t.daten, s.periode_bis end
                end
                simSpeichern(s)
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Mobilfunkladen
---------------------------------------------------------------------------

-- Standort des Verkaufsstands: gespeichert per /handyladen, sonst aus der Config
local ladenOrt = Config.Laden.npc.coords
do
    local s = GetResourceKvpString('laden_ort')
    local ok, t = pcall(json.decode, s or '')
    if ok and type(t) == 'table' and t.x then ladenOrt = vec4(t.x, t.y, t.z, t.w or 0.0) end
    GlobalState.ds_handy_laden = { x = ladenOrt.x, y = ladenOrt.y, z = ladenOrt.z, w = ladenOrt.w } -- für ds_startklar
end

local function amLaden(src) return #(pos(src) - ladenOrt.xyz) <= 5.0 end

lib.callback.register('ds_handy:server:ladenOrt', function() return ladenOrt end)

lib.addCommand('handyladen', {
    help = 'iFruit-Verkaufsstand hierher setzen (dort stehen, wo der Verkäufer stehen soll, Blick zu den Kunden)',
    restricted = Config.Laden.recht,
}, function(src)
    if src == 0 then return end
    local c = pos(src)
    ladenOrt = vec4(c.x, c.y, c.z, GetEntityHeading(GetPlayerPed(src)))
    SetResourceKvp('laden_ort', json.encode({ x = ladenOrt.x, y = ladenOrt.y, z = ladenOrt.z, w = ladenOrt.w }))
    GlobalState.ds_handy_laden = { x = ladenOrt.x, y = ladenOrt.y, z = ladenOrt.z, w = ladenOrt.w }
    TriggerClientEvent('ds_handy:client:ladenOrt', -1, ladenOrt)
    log(('%s setzt den iFruit-Verkaufsstand auf %.1f, %.1f, %.1f'):format(charName(src), c.x, c.y, c.z), { source = src })
    notify(src, 'Verkaufsstand gesetzt. Gilt sofort für alle.', 'success')
end)

local function bezahlen(src, betrag, grund)
    local p = getPlayer(src)
    if betrag <= 0 then return true end
    if p.Functions.GetMoney('bank') >= betrag then return p.Functions.RemoveMoney('bank', betrag, grund) end
    if p.Functions.GetMoney('cash') >= betrag then return p.Functions.RemoveMoney('cash', betrag, grund) end
    return false
end

local function hatAusweis(src)
    local cid = cidOf(src)
    for _, item in pairs(ox:GetInventoryItems(src) or {}) do
        if item.name == 'id_card' and (not item.metadata or not item.metadata.citizenid or item.metadata.citizenid == cid) then return true end
    end
    return false
end

local function neueNummer()
    for _ = 1, 50 do
        local n = Config.Vorwahlen[math.random(#Config.Vorwahlen)] .. tostring(math.random(1000000, 9999999))
        if not nachNummer[n] and not MySQL.scalar.await('SELECT 1 FROM ds_handy_sims WHERE nummer = ?', { n }) then return n end
    end
end

local function neueIccid() return ('8949%015d'):format(math.random(0, 999999999) * 1000000 + math.random(0, 999999)) end

---Nummer auch im Charakter hinterlegen (MDT, Aufträge, Karriere lesen charinfo.phone)
local function charinfoNummer(src, nummer)
    local p = getPlayer(src)
    if not p then return end
    local ci = p.PlayerData.charinfo
    local alt = ci.phone and nachNummer[ci.phone] and sims[nachNummer[ci.phone]]
    if alt and alt.citizenid == p.PlayerData.citizenid then return end -- hat schon eine gültige eigene Nummer
    ci.phone = nummer
    exports.qbx_core:SetPlayerData(src, 'charinfo', ci)
end

lib.callback.register('ds_handy:server:laden', function(src)
    if not amLaden(src) then return end
    local cid = cidOf(src)
    local eigene = {}
    for _, s in pairs(sims) do
        if s.citizenid == cid and s.status ~= 'gekuendigt' then eigene[#eigene + 1] = simInfo(s) eigene[#eigene].iccid = s.iccid end
    end
    local tarife = {}
    for k, t in pairs(Config.Tarife) do tarife[#tarife + 1] = { key = k, label = t.label, beschreibung = t.beschreibung, simPreis = t.simPreis, startguthaben = t.startguthaben, abo = t.abo, art = t.art } end
    table.sort(tarife, function(a, b) return (a.abo or 0) < (b.abo or 0) end)
    local handys = {}
    for _, h in ipairs(handysVon(src)) do
        local g = geraet(h.metadata.imei)
        handys[#handys + 1] = { slot = h.slot, farbe = h.metadata.farbe, imei = h.metadata.imei, eigenes = g.konto == cid, eingerichtet = g.konto ~= nil }
    end
    return { sims = eigene, tarife = tarife, handys = handys, preise = Config.Laden.preise, farben = Config.Farben, aufladen = Config.Laden.aufladen,
        wunschPreis = Config.Wunschnummer, ausweis = hatAusweis(src) }
end)

lib.callback.register('ds_handy:server:kaufen', function(src, art, farbe)
    if not amLaden(src) then return false end
    local preisDollar = Config.Laden.preise[art]
    if not preisDollar then return false end
    if not ox:CanCarryItem(src, art, 1) then return false, 'Kein Platz im Inventar.' end
    if not bezahlen(src, preisDollar, ('iFruit Store: %s'):format(art)) then return false, ('Nicht genug Geld (%s).'):format(money(preisDollar)) end
    local meta
    if art == 'phone' then
        local f = Config.Farben[1]
        for _, x in ipairs(Config.Farben) do if x == farbe then f = x end end
        meta = { farbe = f }
    elseif art == 'powerbank' then
        meta = { ladung = Config.Akku.powerbankKapazitaet, description = ('Ladung: %d %% einer Handyladung'):format(Config.Akku.powerbankKapazitaet) }
    end
    ox:AddItem(src, art, 1, meta)
    return true, ('Gekauft für %s.'):format(money(preisDollar))
end)

lib.callback.register('ds_handy:server:simKaufen', function(src, tarifKey, wunsch)
    if not amLaden(src) then return false end
    local t = Config.Tarife[tarifKey]
    if not t then return false end
    if not hatAusweis(src) then return false, 'Ohne gültigen Personalausweis keine SIM-Karte (Registrierungspflicht).' end
    if not ox:CanCarryItem(src, SIM, 1) then return false, 'Kein Platz im Inventar.' end
    local nummer
    local gesamt = t.simPreis + (t.art == 'prepaid' and (t.startguthaben or 0) or 0)
    if wunsch and wunsch ~= '' then
        nummer = nummerFormat(wunsch)
        local gueltig = false
        for _, v in ipairs(Config.Vorwahlen) do if nummer:sub(1, #v) == v and #nummer == #v + 7 then gueltig = true end end
        if not gueltig then return false, ('Wunschnummer: Vorwahl (%s) + 7 Ziffern.'):format(table.concat(Config.Vorwahlen, ', ')) end
        if nachNummer[nummer] or MySQL.scalar.await('SELECT 1 FROM ds_handy_sims WHERE nummer = ?', { nummer }) then return false, 'Diese Nummer ist schon vergeben.' end
        gesamt = gesamt + Config.Wunschnummer
    else
        nummer = neueNummer()
        if not nummer then return false, 'Gerade keine Nummer frei – bitte erneut versuchen.' end
    end
    local p = getPlayer(src)
    if t.art == 'vertrag' then
        -- erster Monat sofort vom Bankkonto
        if p.Functions.GetMoney('bank') < t.abo + gesamt or not p.Functions.RemoveMoney('bank', t.abo + gesamt, ('Mobilfunkvertrag %s'):format(nummer)) then
            return false, ('Nicht genug Geld auf dem Bankkonto (%s).'):format(money(t.abo + gesamt))
        end
    elseif not bezahlen(src, gesamt, ('SIM-Karte %s'):format(nummer)) then
        return false, ('Nicht genug Geld (%s).'):format(money(gesamt))
    end
    local jetzt = os.time()
    local s = { iccid = neueIccid(), nummer = nummer, citizenid = cidOf(src), name = charName(src), tarif = tarifKey,
        guthaben = t.art == 'prepaid' and math.floor(((t.startguthaben or 0) - (t.abo or 0)) * 100) or 0,
        daten_mb = t.daten == -1 and 0 or (t.daten or t.startdaten or 0), daten_bis = jetzt + 30 * 86400,
        periode_bis = t.abo and jetzt + (t.periode or 30) * 86400 or 0, abo_aktiv = true, status = 'aktiv', verbrauch = {} }
    if s.guthaben < 0 then s.guthaben = 0 end
    MySQL.insert.await('INSERT INTO ds_handy_sims (iccid, nummer, citizenid, name, tarif, guthaben, daten_mb, daten_bis, periode_bis, abo_aktiv, status, verbrauch) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)',
        { s.iccid, s.nummer, s.citizenid, s.name, s.tarif, s.guthaben, s.daten_mb, s.daten_bis, s.periode_bis, s.status, enc(s.verbrauch) })
    sims[s.iccid] = s
    nachNummer[nummer] = s.iccid
    ox:AddItem(src, SIM, 1, simItemMeta(s, s.iccid, nummer))
    charinfoNummer(src, nummer)
    log(('%s kauft SIM %s (%s)'):format(charName(src), nummer, t.label), { source = src })
    return true, ('SIM-Karte %s (%s). Ins Handy einlegen: SIM im Inventar benutzen.'):format(nummer, t.label)
end)

lib.callback.register('ds_handy:server:ladenAufladen', function(src, iccid, betrag)
    if not amLaden(src) then return false end
    local s = sims[iccid]
    betrag = math.floor(tonumber(betrag) or 0)
    if not s or s.citizenid ~= cidOf(src) or betrag < 5 then return false end
    if tarif(s).art ~= 'prepaid' then return false, 'Nur bei Prepaid.' end
    if not bezahlen(src, betrag, ('Aufladung %s'):format(s.nummer)) then return false, 'Nicht genug Geld.' end
    s.guthaben = s.guthaben + betrag * 100
    if tarif(s).abo and not s.abo_aktiv and s.guthaben >= tarif(s).abo * 100 then
        s.guthaben = s.guthaben - tarif(s).abo * 100
        s.abo_aktiv, s.periode_bis = true, os.time() + tarif(s).periode * 86400
        s.daten_mb, s.daten_bis = tarif(s).daten, s.periode_bis
    end
    simSpeichern(s)
    return true, ('%s aufgeladen – Guthaben %s.'):format(money(betrag), cent(s.guthaben))
end)

lib.callback.register('ds_handy:server:simErsetzen', function(src, iccid)
    if not amLaden(src) then return false end
    local s = sims[iccid]
    if not s or s.citizenid ~= cidOf(src) then return false end
    if not hatAusweis(src) then return false, 'Bitte Personalausweis vorlegen.' end
    if not ox:CanCarryItem(src, SIM, 1) then return false, 'Kein Platz im Inventar.' end
    if not bezahlen(src, 10, ('Ersatz-SIM %s'):format(s.nummer)) then return false, 'Nicht genug Geld ($10).' end
    -- alte Karte ungültig, Nummer zieht auf die neue Karte um
    local neu = neueIccid()
    MySQL.update.await('UPDATE ds_handy_sims SET iccid = ? WHERE iccid = ?', { neu, s.iccid })
    sims[s.iccid] = nil
    s.iccid = neu
    if s.status == 'gesperrt' and tarif(s).art ~= 'vertrag' then s.status = 'aktiv' end
    sims[neu] = s
    if s.status == 'aktiv' then nachNummer[s.nummer] = neu end
    simSpeichern(s)
    ox:AddItem(src, SIM, 1, simItemMeta(s, neu, s.nummer))
    log(('%s lässt SIM %s ersetzen (alte Karte gesperrt)'):format(charName(src), s.nummer), { source = src })
    return true, 'Ersatzkarte ausgegeben, die alte Karte ist gesperrt.'
end)

lib.callback.register('ds_handy:server:kuendigen', function(src, iccid)
    if not amLaden(src) then return false end
    local s = sims[iccid]
    if not s or s.citizenid ~= cidOf(src) then return false end
    s.status = 'gekuendigt'
    nachNummer[s.nummer] = nil
    simSpeichern(s)
    return true, ('Nummer %s gekündigt.'):format(s.nummer)
end)

lib.callback.register('ds_handy:server:zuruecksetzen', function(src, slot)
    if not amLaden(src) then return false end
    local item, meta = handyAn(src, slot)
    if not item then return false end
    local g = geraet(meta.imei)
    if g.konto and g.konto ~= cidOf(src) then return false, 'Aktivierungssperre: Das Gerät ist auf jemand anderen registriert.' end
    g.konto, g.code, g.einstellungen = nil, nil, table.clone(STANDARD)
    geraetSpeichern(g)
    return true, 'Gerät zurückgesetzt. Deine Kontakte bleiben in deinem iFruit-Konto gespeichert.'
end)

---------------------------------------------------------------------------
-- Exporte für andere Resources
---------------------------------------------------------------------------

---Alle aktiven Nummern eines Charakters
exports('GetNummern', function(cid)
    local list = {}
    for _, s in pairs(sims) do if s.citizenid == cid and s.status == 'aktiv' then list[#list + 1] = s.nummer end end
    return list
end)

---Nummer des ersten Handys mit aktiver SIM, das ein Spieler bei sich hat
exports('NummerVon', function(src)
    for _, h in ipairs(handysVon(src)) do
        local s = h.metadata.sim and sims[h.metadata.sim]
        if s and s.status == 'aktiv' then return s.nummer end
    end
end)

---Systemnachricht an eine Nummer (z. B. Behörden, Firmen) – kostenlos
exports('Nachricht', function(von, an, text)
    if type(an) ~= 'string' or type(text) ~= 'string' then return false end
    local zeit = os.time()
    local id = MySQL.insert.await('INSERT INTO ds_handy_nachrichten (von, an, text, art, zeit) VALUES (?, ?, ?, ?, ?)', { tostring(von):sub(1, 20), an, text:sub(1, 1000), 'sms', zeit })
    zustellen(an, { id = id, von = tostring(von):sub(1, 20), an = an, text = text:sub(1, 1000), art = 'sms', zeit = zeit })
    return true
end)

---------------------------------------------------------------------------
-- Mailbox: nicht erreicht / nicht angenommen → Nachricht aufs Band (als Transkript gespeichert)
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:mailbox', function(src, an, text)
    local item, meta, g = gueltigeSitzung(src)
    if not item then return false end
    local s, fehler = simVon(meta)
    if not s then return false, fehler end
    if g.einstellungen.flugmodus or netz(src) == 0 then return false, 'Kein Netz.' end
    an = nummerFormat(an)
    text = tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, 500)
    if #text < 2 or not nachNummer[an] then return false, 'Keine Mailbox unter dieser Nummer.' end
    local kosten = preis(s, 'minute')
    if kosten > 0 then
        if s.guthaben < kosten then return false, 'Nicht genug Guthaben.' end
        s.guthaben = s.guthaben - kosten
        simSpeichern(s)
    end
    if blockiert(an, s.nummer) then return true end -- gesperrt: verschwindet still
    MySQL.insert.await('INSERT INTO ds_handy_mailbox (an, von, text, zeit) VALUES (?, ?, ?, ?)', { an, g.einstellungen.anonym and 'Unbekannt' or s.nummer, text, os.time() })
    local zielSrc, _, zg, aktiv = erreichbar(an)
    if zielSrc and aktiv then
        TriggerClientEvent('ds_handy:client:mitteilung', zielSrc, { app = 'telefon', titel = 'Neue Sprachnachricht', text = g.einstellungen.anonym and 'Unbekannt' or s.nummer,
            stumm = zg.einstellungen.lautlos or zg.einstellungen.nichtStoeren, mailbox = true })
    end
    return true
end)

lib.callback.register('ds_handy:server:mailboxListe', function(src)
    local item, meta = gueltigeSitzung(src)
    local s = item and simVon(meta)
    if not s then return {} end
    return MySQL.query.await('SELECT id, von, text, gehoert, zeit FROM ds_handy_mailbox WHERE an = ? ORDER BY zeit DESC LIMIT 50', { s.nummer }) or {}
end)

lib.callback.register('ds_handy:server:mailboxAktion', function(src, id, aktion)
    local item, meta = gueltigeSitzung(src)
    local s = item and simVon(meta)
    if not s then return false end
    if aktion == 'loeschen' then
        MySQL.update('DELETE FROM ds_handy_mailbox WHERE id = ? AND an = ?', { tonumber(id), s.nummer })
    else
        MySQL.update('UPDATE ds_handy_mailbox SET gehoert = 1 WHERE id = ? AND an = ?', { tonumber(id), s.nummer })
    end
    return true
end)

-- Nummer sperren / entsperren (Anrufe → „nicht erreichbar“, Nachrichten kommen nicht an)
lib.callback.register('ds_handy:server:sperre', function(src, nummer, an)
    local item, _, g = gueltigeSitzung(src)
    if not item then return false end
    nummer = nummerFormat(nummer)
    if #nummer < 3 then return false end
    if an then
        MySQL.insert.await('INSERT IGNORE INTO ds_handy_sperrliste (konto, nummer) VALUES (?, ?)', { g.konto, nummer })
    else
        MySQL.update.await('DELETE FROM ds_handy_sperrliste WHERE konto = ? AND nummer = ?', { g.konto, nummer })
    end
    sperrCache[g.konto] = nil
    return true
end)

---------------------------------------------------------------------------
-- Gruppen-Chats (iMessage)
---------------------------------------------------------------------------

local function gruppeSystem(gr, text)
    local n = { id = 0, von = 'system', an = 'g:' .. gr.id, text = text, art = 'imsg', zeit = os.time(), gruppe = gr.name }
    n.id = MySQL.insert.await("INSERT INTO ds_handy_nachrichten (von, an, text, art, zeit) VALUES ('system', ?, ?, 'imsg', ?)", { n.an, text, n.zeit })
    for _, m in ipairs(gr.mitglieder) do zustellen(m, n) end
end

lib.callback.register('ds_handy:server:gruppeErstellen', function(src, name, nummern)
    local item, meta = gueltigeSitzung(src)
    local s, fehler = item and simVon(meta)
    if not s then return false, fehler end
    name = tostring(name or ''):sub(1, 40)
    if not name:find('%S') then return false, 'Bitte einen Gruppennamen angeben.' end
    local mitglieder, gesehen = { s.nummer }, { [s.nummer] = true }
    for _, n in ipairs(type(nummern) == 'table' and nummern or {}) do
        n = nummerFormat(n)
        if nachNummer[n] and not gesehen[n] and #mitglieder < 12 then mitglieder[#mitglieder + 1] = n gesehen[n] = true end
    end
    if #mitglieder < 3 then return false, 'Eine Gruppe braucht mindestens zwei weitere gültige Nummern.' end
    local id = MySQL.insert.await('INSERT INTO ds_handy_gruppen (name, mitglieder, gelesen) VALUES (?, ?, ?)', { name, enc(mitglieder), enc({ [s.nummer] = os.time() }) })
    gruppeSystem({ id = id, name = name, mitglieder = mitglieder }, ('%s hat die Gruppe „%s“ erstellt.'):format(s.nummer, name))
    return true, 'g:' .. id
end)

lib.callback.register('ds_handy:server:gruppeAendern', function(src, gruppe, d)
    local item, meta = gueltigeSitzung(src)
    local s = item and simVon(meta)
    local gid = type(gruppe) == 'string' and tonumber(gruppe:match('^g:(%d+)$'))
    local gr = s and gid and gruppeLaden(gid)
    if not gr or not istMitglied(gr, s.nummer) or type(d) ~= 'table' then return false end
    if d.verlassen then
        for i, m in ipairs(gr.mitglieder) do if m == s.nummer then table.remove(gr.mitglieder, i) break end end
        MySQL.update.await('UPDATE ds_handy_gruppen SET mitglieder = ? WHERE id = ?', { enc(gr.mitglieder), gid })
        gruppeSystem(gr, ('%s hat die Gruppe verlassen.'):format(s.nummer))
        return true
    end
    if d.name and tostring(d.name):find('%S') then
        gr.name = tostring(d.name):sub(1, 40)
        MySQL.update.await('UPDATE ds_handy_gruppen SET name = ? WHERE id = ?', { gr.name, gid })
        gruppeSystem(gr, ('%s hat die Gruppe in „%s“ umbenannt.'):format(s.nummer, gr.name))
    end
    if d.hinzu then
        local n = nummerFormat(d.hinzu)
        if not nachNummer[n] then return false, 'Unbekannte Nummer.' end
        if istMitglied(gr, n) then return false, 'Ist schon in der Gruppe.' end
        if #gr.mitglieder >= 12 then return false, 'Maximal 12 Mitglieder.' end
        gr.mitglieder[#gr.mitglieder + 1] = n
        MySQL.update.await('UPDATE ds_handy_gruppen SET mitglieder = ? WHERE id = ?', { enc(gr.mitglieder), gid })
        gruppeSystem(gr, ('%s hat %s hinzugefügt.'):format(s.nummer, n))
    end
    return true
end)

---------------------------------------------------------------------------
-- Für server/apps.lua (App Store und Apps)
---------------------------------------------------------------------------
Handy = {
    sitzung = gueltigeSitzung, netz = netz, simVon = simVon, datenVerfuegbar = datenVerfuegbar, datenVerbrauchen = datenVerbrauchen,
    geraetSpeichern = geraetSpeichern, cidOf = cidOf, charName = charName, notify = notify, log = log,
    nachNummer = nachNummer, sims = sims, erreichbar = erreichbar, handysVon = handysVon, geraet = geraet,
    simInfo = simInfo, klingelnAn = klingelnAn, enc = enc, dec = dec, zustellen = zustellen, nummerFormat = nummerFormat,
}
