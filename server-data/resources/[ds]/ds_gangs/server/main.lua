-- Gangs (Server): Gründungsantrag und Team-Freigabe, Gangs als Qbox-Gangs, Mitglieder, Einladungen, Ränge,
-- Versteck mit Lager (ox_inventory) und Kasse. Gebiete/Einfluss: server/gebiete.lua, Graffiti: server/graffiti.lua

local inv = exports.ox_inventory
local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function trim(s) return (tostring(s or ''):gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', '')) end

Gangs = {}
local GANGS = {}   -- [name] = { name, label, kuerzel, farbe, konzept, versteck, bar, schwarz, erstellt }
Gangs.liste = GANGS

local FARBEN = {}
for _, f in ipairs(Config.Farben) do FARBEN[f.key] = f end
Gangs.farbe = function(key) return FARBEN[key] or Config.Farben[1] end

function Gangs.notify(src, msg, kind) lib.notify(src, { title = 'Crew', description = msg, type = kind or 'inform', duration = 7000 }) end
function Gangs.log(msg, opts) if started('ds_logs') then exports.ds_logs:Log('krimi', '[Gangs] ' .. msg, opts) else print('[ds_gangs] ' .. msg) end end
function Gangs.cid(src) local p = getPlayer(src) return p and p.PlayerData.citizenid end
function Gangs.name(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
function Gangs.pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function geld(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
Gangs.geld = geld

---Eigene Gang des Spielers (nur Gangs aus ds_gangs): gang, rang
function Gangs.von(src)
    local p = getPlayer(src)
    local g = p and p.PlayerData.gang
    if not g or not GANGS[g.name] then return nil end
    return GANGS[g.name], g.grade and g.grade.level or 0
end

---Online-Mitglieder einer Gang (Server-IDs)
function Gangs.online(name)
    local l = {}
    for _, id in ipairs(GetPlayers()) do
        local p = getPlayer(tonumber(id))
        if p and p.PlayerData.gang and p.PlayerData.gang.name == name then l[#l + 1] = tonumber(id) end
    end
    return l
end

---Nachricht an alle Online-Mitglieder (Mitteilung aufs Handy, sonst Benachrichtigung)
function Gangs.melden(name, titel, text)
    for _, src in ipairs(Gangs.online(name)) do
        if started('ds_handy') then TriggerClientEvent('ds_handy:client:mitteilung', src, { app = 'crew', titel = titel, text = text })
        else Gangs.notify(src, text) end
    end
end

local function mail(cid, betreff, text)
    if started('ds_handy') then pcall(function() exports.ds_handy:Mail(cid, { name = 'Unbekannt', adresse = 'keine-antwort@crew.ls' }, betreff, text) end) end
end

local function charName(charinfo)
    local ok, c = pcall(json.decode, charinfo or '')
    c = ok and c or {}
    return ('%s %s'):format(c.firstname or '?', c.lastname or '?')
end

---------------------------------------------------------------------------
-- Datenbank und Laden
---------------------------------------------------------------------------

local function grades()
    local g = {}
    for lvl, r in pairs(Config.Raenge) do g[lvl] = { name = r.name, isboss = r.isboss or nil, bankAuth = r.bankAuth or nil } end
    return g
end

local function stashId(name) return 'ds_gang_' .. name end

local function versteckAnmelden(g)
    if not g.versteck then return end
    inv:RegisterStash(stashId(g.name), ('Lager · %s'):format(g.label), Config.Versteck.slots, Config.Versteck.gewicht, nil,
        { [g.name] = 0 }, vec3(g.versteck.x, g.versteck.y, g.versteck.z))
end

---Öffentliche Daten für die Clients (Tags, Blips, Verstecke)
function Gangs.senden()
    local info, verstecke = {}, {}
    for name, g in pairs(GANGS) do
        local f = Gangs.farbe(g.farbe)
        info[name] = { label = g.label, kuerzel = g.kuerzel, hex = f.hex, blip = f.blip }
        if g.versteck then verstecke[name] = g.versteck end
    end
    GlobalState.ds_gangs_info = info
    GlobalState.ds_gangs_verstecke = verstecke
end

local function speichern(g)
    MySQL.update.await('UPDATE ds_gangs SET label = ?, versteck = ?, bar = ?, schwarz = ? WHERE name = ?',
        { g.label, g.versteck and json.encode(g.versteck) or nil, g.bar, g.schwarz, g.name })
end

local function qbxAnlegen(g)
    exports.qbx_core:CreateGangs({ [g.name] = { label = g.label, grades = grades() } }, false)
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gangs` (
            `name` varchar(50) NOT NULL,
            `label` varchar(50) NOT NULL,
            `kuerzel` varchar(10) NOT NULL,
            `farbe` varchar(20) NOT NULL,
            `konzept` text NOT NULL,
            `gruender` varchar(50) NOT NULL,
            `versteck` text DEFAULT NULL,
            `bar` int(11) NOT NULL DEFAULT 0,
            `schwarz` int(11) NOT NULL DEFAULT 0,
            `erstellt` int(11) NOT NULL,
            PRIMARY KEY (`name`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_antraege` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `antragsteller` varchar(100) NOT NULL,
            `label` varchar(50) NOT NULL,
            `kuerzel` varchar(10) NOT NULL,
            `farbe` varchar(20) NOT NULL,
            `konzept` text NOT NULL,
            `status` varchar(12) NOT NULL DEFAULT 'offen',
            `grund` varchar(500) DEFAULT NULL,
            `bearbeiter` varchar(100) DEFAULT NULL,
            `zeit` int(11) NOT NULL,
            `bearbeitet` int(11) DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_einladungen` (
            `citizenid` varchar(50) NOT NULL,
            `gang` varchar(50) NOT NULL,
            `von` varchar(100) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`citizenid`, `gang`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_kasse` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `gang` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `art` varchar(10) NOT NULL,
            `waehrung` varchar(10) NOT NULL,
            `betrag` int(11) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `gang` (`gang`, `zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_gangs') or {}) do
        local ok, v = pcall(json.decode, r.versteck or '')
        GANGS[r.name] = { name = r.name, label = r.label, kuerzel = r.kuerzel, farbe = r.farbe, konzept = r.konzept, gruender = r.gruender,
            versteck = ok and type(v) == 'table' and v or nil, bar = r.bar, schwarz = r.schwarz, erstellt = r.erstellt }
        qbxAnlegen(GANGS[r.name])
        versteckAnmelden(GANGS[r.name])
    end
    Gangs.senden()
    TriggerEvent('ds_gangs:server:geladen')
end)

---Mitglieder (auch offline) aus Qbox: { citizenid, name, rang, rangName, online }
function Gangs.mitglieder(name)
    local rows = MySQL.query.await([[
        SELECT g.citizenid, g.grade, p.charinfo FROM player_groups g JOIN players p ON p.citizenid = g.citizenid
        WHERE g.`group` = ? AND g.`type` = 'gang' ORDER BY g.grade DESC
    ]], { name }) or {}
    local online = {}
    for _, src in ipairs(Gangs.online(name)) do online[Gangs.cid(src) or ''] = src end
    local l = {}
    for _, r in ipairs(rows) do
        l[#l + 1] = { citizenid = r.citizenid, name = charName(r.charinfo), rang = r.grade, rangName = (Config.Raenge[r.grade] or {}).name or '?', online = online[r.citizenid] ~= nil }
    end
    return l
end

local function rangVon(name, cid)
    return MySQL.scalar.await("SELECT grade FROM player_groups WHERE `group` = ? AND `type` = 'gang' AND citizenid = ?", { name, cid })
end

---------------------------------------------------------------------------
-- Gründungsantrag
---------------------------------------------------------------------------

local function nameFrei(label, kuerzel, ausser)
    for _, g in pairs(GANGS) do
        if g.label:lower() == label:lower() then return false, 'Diesen Namen gibt es schon.' end
        if g.kuerzel:lower() == kuerzel:lower() then return false, 'Dieses Kürzel gibt es schon.' end
    end
    local offen = MySQL.query.await("SELECT id, label, kuerzel FROM ds_gang_antraege WHERE status = 'offen'") or {}
    for _, a in ipairs(offen) do
        if a.id ~= ausser and (a.label:lower() == label:lower() or a.kuerzel:lower() == kuerzel:lower()) then return false, 'Name oder Kürzel ist schon beantragt.' end
    end
    return true
end

function Gangs.antrag(src, d)
    local p = getPlayer(src)
    if not p or type(d) ~= 'table' then return false end
    if p.PlayerData.gang and p.PlayerData.gang.name ~= 'none' then return false, 'Du bist schon in einer Gang.' end
    local cid = p.PlayerData.citizenid
    local A = Config.Antrag
    local label, kuerzel, konzept = trim(d.label), trim(d.kuerzel):upper(), trim(d.konzept)
    if #label < A.nameMin or #label > A.nameMax then return false, ('Name: %d bis %d Zeichen.'):format(A.nameMin, A.nameMax) end
    if #kuerzel < A.kuerzelMin or #kuerzel > A.kuerzelMax or kuerzel:find('[^%w]') then return false, ('Kürzel: %d bis %d Buchstaben/Ziffern.'):format(A.kuerzelMin, A.kuerzelMax) end
    if #konzept < A.konzeptMin then return false, ('Konzept: mindestens %d Zeichen (Hintergrund, Ziele, Auftreten).'):format(A.konzeptMin) end
    if not FARBEN[d.farbe] then return false, 'Farbe wählen.' end
    if MySQL.scalar.await("SELECT 1 FROM ds_gang_antraege WHERE citizenid = ? AND status = 'offen'", { cid }) then return false, 'Du hast schon einen offenen Antrag.' end
    local abgelehnt = MySQL.scalar.await("SELECT MAX(bearbeitet) FROM ds_gang_antraege WHERE citizenid = ? AND status = 'abgelehnt'", { cid })
    if abgelehnt and os.time() - abgelehnt < A.sperreTage * 86400 then
        return false, ('Nach einer Ablehnung kannst du erst nach %d Tagen erneut beantragen.'):format(A.sperreTage)
    end
    local frei, msg = nameFrei(label, kuerzel)
    if not frei then return false, msg end
    MySQL.insert.await('INSERT INTO ds_gang_antraege (citizenid, antragsteller, label, kuerzel, farbe, konzept, zeit) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { cid, Gangs.name(src), label, kuerzel, d.farbe, konzept:sub(1, 4000), os.time() })
    Gangs.log(('%s beantragt die Gang „%s“ [%s]'):format(Gangs.name(src), label, kuerzel), { source = src })
    for _, id in ipairs(GetPlayers()) do
        if IsPlayerAceAllowed(id, 'ds.admin.support') then
            lib.notify(tonumber(id), { title = 'Admin', description = ('Neuer Gang-Antrag: „%s“ – im Admin-Tablet unter Gangs.'):format(label), type = 'inform', duration = 10000 })
        end
    end
    return true
end

---------------------------------------------------------------------------
-- Team: Anträge entscheiden, Gang auflösen (Admin-Tablet über Exports)
---------------------------------------------------------------------------

local function schluessel(kuerzel)
    local basis = 'g_' .. kuerzel:lower():gsub('[^%w]', '')
    local name, i = basis, 1
    local qbx = exports.qbx_core:GetGangs() or {}
    while GANGS[name] or qbx[name] do i = i + 1 name = basis .. i end
    return name
end

function Gangs.entscheiden(src, id, annehmen, grund)
    local a = MySQL.single.await("SELECT * FROM ds_gang_antraege WHERE id = ? AND status = 'offen'", { tonumber(id) or 0 })
    if not a then return false, 'Antrag nicht gefunden oder schon bearbeitet.' end
    local bearbeiter = GetPlayerName(src) or 'Team'
    grund = trim(grund):sub(1, 500)
    if not annehmen then
        if grund == '' then return false, 'Bitte einen Grund angeben – der Antragsteller bekommt ihn per Mail.' end
        MySQL.update.await("UPDATE ds_gang_antraege SET status = 'abgelehnt', grund = ?, bearbeiter = ?, bearbeitet = ? WHERE id = ?", { grund, bearbeiter, os.time(), a.id })
        mail(a.citizenid, ('Euer Vorhaben „%s“'):format(a.label), ('Daraus wird nichts.\n\n%s\n\nIn %d Tagen kannst du es erneut versuchen.'):format(grund, Config.Antrag.sperreTage))
        Gangs.log(('%s lehnt den Gang-Antrag „%s“ ab: %s'):format(bearbeiter, a.label, grund), { source = src })
        return true, 'Abgelehnt.'
    end
    local frei, msg = nameFrei(a.label, a.kuerzel, a.id)
    if not frei then return false, msg end
    local inGang = MySQL.scalar.await("SELECT `group` FROM player_groups WHERE citizenid = ? AND `type` = 'gang'", { a.citizenid })
    if inGang then return false, ('Der Antragsteller ist inzwischen in einer Gang (%s).'):format(inGang) end
    local name = schluessel(a.kuerzel)
    local g = { name = name, label = a.label, kuerzel = a.kuerzel, farbe = a.farbe, konzept = a.konzept, gruender = a.citizenid, bar = 0, schwarz = 0, erstellt = os.time() }
    MySQL.insert.await('INSERT INTO ds_gangs (name, label, kuerzel, farbe, konzept, gruender, erstellt) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { name, g.label, g.kuerzel, g.farbe, g.konzept, g.gruender, g.erstellt })
    GANGS[name] = g
    qbxAnlegen(g)
    local ok, err = exports.qbx_core:AddPlayerToGang(a.citizenid, name, Config.BossRang)
    if ok then ok, err = exports.qbx_core:SetPlayerPrimaryGang(a.citizenid, name) end
    if not ok then
        Gangs.log(('Gang „%s“ angelegt, Boss konnte nicht gesetzt werden: %s'):format(g.label, type(err) == 'table' and err.message or tostring(err)))
    end
    MySQL.update.await("UPDATE ds_gang_antraege SET status = 'angenommen', grund = ?, bearbeiter = ?, bearbeitet = ? WHERE id = ?", { grund ~= '' and grund or nil, bearbeiter, os.time(), a.id })
    Gangs.senden()
    mail(a.citizenid, ('„%s“'):format(a.label), ('Es ist offiziell. Du führst jetzt „%s“.\n\nMit einem Tablet (gibt es bei YouTool) holst du deine Leute dazu, vergibst Ränge und siehst eure Gebiete. Ein Versteck bekommt ihr, sobald ihr einen Ort habt – sprecht das Team an.%s')
        :format(a.label, grund ~= '' and ('\n\nHinweis: ' .. grund) or ''))
    Gangs.log(('%s genehmigt die Gang „%s“ [%s] (Boss: %s)'):format(bearbeiter, a.label, a.kuerzel, a.antragsteller), { source = src })
    return true, ok and 'Gang angelegt, Antragsteller ist Boss.' or 'Gang angelegt, aber der Boss konnte nicht gesetzt werden (Server-Konsole).'
end

function Gangs.aufloesen(src, name)
    local g = GANGS[name]
    if not g then return false, 'Gang nicht gefunden.' end
    for _, m in ipairs(Gangs.mitglieder(name)) do exports.qbx_core:RemovePlayerFromGang(m.citizenid, name) end
    MySQL.update.await('DELETE FROM ds_gangs WHERE name = ?', { name })
    MySQL.update.await('DELETE FROM ds_gang_einladungen WHERE gang = ?', { name })
    pcall(function() inv:ClearInventory(stashId(name)) end)
    GANGS[name] = nil
    exports.qbx_core:RemoveGang(name, false)
    TriggerEvent('ds_gangs:server:aufgeloest', name)
    Gangs.senden()
    Gangs.log(('%s löst die Gang „%s“ auf'):format(GetPlayerName(src) or 'Team', g.label), { source = src })
    return true, 'Gang aufgelöst.'
end

exports('AdminDaten', function()
    local antraege = MySQL.query.await("SELECT id, antragsteller, citizenid, label, kuerzel, farbe, konzept, status, grund, bearbeiter, zeit FROM ds_gang_antraege ORDER BY status = 'offen' DESC, zeit DESC LIMIT 40") or {}
    for _, a in ipairs(antraege) do a.hex = Gangs.farbe(a.farbe).hex a.farbeLabel = Gangs.farbe(a.farbe).label end
    local l = {}
    for name, g in pairs(GANGS) do
        local m = Gangs.mitglieder(name)
        local boss
        for _, x in ipairs(m) do if x.rang == Config.BossRang then boss = x.name end end
        l[#l + 1] = { name = name, label = g.label, kuerzel = g.kuerzel, hex = Gangs.farbe(g.farbe).hex, mitglieder = #m, online = #Gangs.online(name), boss = boss,
            gebiete = Gebiete and Gebiete.anzahl(name) or 0, bar = g.bar, schwarz = g.schwarz, versteck = g.versteck ~= nil, erstellt = g.erstellt }
    end
    table.sort(l, function(a, b) return a.label < b.label end)
    return { antraege = antraege, gangs = l }
end)
exports('AdminEntscheiden', function(src, id, annehmen, grund) return Gangs.entscheiden(src, id, annehmen == true, grund) end)
exports('AdminAufloesen', function(src, name) return Gangs.aufloesen(src, name) end)

---------------------------------------------------------------------------
-- Mitglieder (Crew-App)
---------------------------------------------------------------------------

function Gangs.einladen(src, ziel)
    local g, rang = Gangs.von(src)
    if not g then return false, 'Du bist in keiner Gang.' end
    if not (Config.Raenge[rang] or {}).verwalten then return false, 'Nur Boss und Rechte Hand können einladen.' end
    local p = getPlayer(ziel)
    if not p or ziel == src then return false, 'Diese Person ist nicht erreichbar.' end
    if p.PlayerData.gang and p.PlayerData.gang.name ~= 'none' then return false, 'Die Person ist schon in einer Gang.' end
    if #Gangs.mitglieder(g.name) >= Config.MaxMitglieder then return false, ('Höchstens %d Mitglieder.'):format(Config.MaxMitglieder) end
    MySQL.insert.await('INSERT INTO ds_gang_einladungen (citizenid, gang, von, zeit) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE von = VALUES(von), zeit = VALUES(zeit)',
        { p.PlayerData.citizenid, g.name, Gangs.name(src), os.time() })
    if started('ds_handy') then
        TriggerClientEvent('ds_handy:client:mitteilung', ziel, { app = 'crew', titel = g.label, text = ('%s will dich dabei haben. Antworte in der Crew-App.'):format(Gangs.name(src)) })
    end
    Gangs.log(('%s lädt %s in die Gang „%s“ ein'):format(Gangs.name(src), Gangs.name(ziel), g.label), { source = src, target = ziel })
    return true
end

function Gangs.einladungen(cid)
    MySQL.update.await('DELETE FROM ds_gang_einladungen WHERE zeit < ?', { os.time() - Config.EinladungStunden * 3600 })
    local l = {}
    for _, e in ipairs(MySQL.query.await('SELECT gang, von, zeit FROM ds_gang_einladungen WHERE citizenid = ?', { cid }) or {}) do
        local g = GANGS[e.gang]
        if g then l[#l + 1] = { gang = e.gang, label = g.label, hex = Gangs.farbe(g.farbe).hex, von = e.von, zeit = e.zeit } end
    end
    return l
end

function Gangs.antworten(src, name, annehmen)
    local p = getPlayer(src)
    local cid = p and p.PlayerData.citizenid
    if not cid or type(name) ~= 'string' then return false end
    local e = MySQL.single.await('SELECT zeit FROM ds_gang_einladungen WHERE citizenid = ? AND gang = ?', { cid, name })
    MySQL.update.await('DELETE FROM ds_gang_einladungen WHERE citizenid = ? AND gang = ?', { cid, name })
    local g = GANGS[name]
    if not e or not g or os.time() - e.zeit > Config.EinladungStunden * 3600 then return false, 'Die Einladung gilt nicht mehr.' end
    if not annehmen then return true end
    if p.PlayerData.gang and p.PlayerData.gang.name ~= 'none' then return false, 'Du bist schon in einer Gang.' end
    if #Gangs.mitglieder(name) >= Config.MaxMitglieder then return false, 'Die Gang ist voll.' end
    local ok = exports.qbx_core:AddPlayerToGang(cid, name, 0)
    if ok then ok = exports.qbx_core:SetPlayerPrimaryGang(cid, name) end
    if not ok then return false, 'Beitritt nicht möglich.' end
    MySQL.update.await('DELETE FROM ds_gang_einladungen WHERE citizenid = ?', { cid })
    Gangs.melden(name, g.label, ('%s ist jetzt dabei.'):format(Gangs.name(src)))
    Gangs.log(('%s tritt der Gang „%s“ bei'):format(Gangs.name(src), g.label), { source = src })
    return true
end

function Gangs.rangSetzen(src, cid, neu)
    local g, rang = Gangs.von(src)
    neu = math.floor(tonumber(neu) or -1)
    if not g or rang ~= Config.BossRang then return false, 'Nur der Boss vergibt Ränge.' end
    if cid == Gangs.cid(src) then return false, 'Deinen eigenen Rang änderst du über „Boss übergeben“.' end
    local alt = rangVon(g.name, cid)
    if not alt then return false, 'Kein Mitglied.' end
    if not Config.Raenge[neu] then return false end
    exports.qbx_core:AddPlayerToGang(cid, g.name, neu)
    if neu == Config.BossRang then
        -- Übergabe: bisheriger Boss wird Rechte Hand
        exports.qbx_core:AddPlayerToGang(Gangs.cid(src), g.name, Config.BossRang - 1)
        Gangs.melden(g.name, g.label, 'Es gibt einen neuen Boss.')
    end
    Gangs.log(('%s setzt in „%s“ den Rang von %s auf %s'):format(Gangs.name(src), g.label, cid, Config.Raenge[neu].name), { source = src })
    return true
end

function Gangs.rauswerfen(src, cid)
    local g, rang = Gangs.von(src)
    if not g or not (Config.Raenge[rang] or {}).verwalten then return false, 'Nicht erlaubt.' end
    local r = rangVon(g.name, cid)
    if not r then return false, 'Kein Mitglied.' end
    if r >= rang then return false, 'Nur Mitglieder mit niedrigerem Rang.' end
    exports.qbx_core:RemovePlayerFromGang(cid, g.name)
    Gangs.log(('%s wirft %s aus „%s“'):format(Gangs.name(src), cid, g.label), { source = src })
    return true
end

function Gangs.austreten(src)
    local g, rang = Gangs.von(src)
    if not g then return false end
    if rang == Config.BossRang then return false, 'Als Boss erst den Posten übergeben (Mitglied → Rang → Boss).' end
    exports.qbx_core:RemovePlayerFromGang(Gangs.cid(src), g.name)
    Gangs.melden(g.name, g.label, ('%s ist raus.'):format(Gangs.name(src)))
    Gangs.log(('%s verlässt die Gang „%s“'):format(Gangs.name(src), g.label), { source = src })
    return true
end

---Alles für die Crew-App
function Gangs.daten(src)
    local p = getPlayer(src)
    if not p then return end
    local g, rang = Gangs.von(src)
    if not g then
        local cid = p.PlayerData.citizenid
        local farben = {}
        for _, f in ipairs(Config.Farben) do farben[#farben + 1] = { key = f.key, label = f.label, hex = f.hex } end
        return {
            mitglied = false, andereGang = p.PlayerData.gang and p.PlayerData.gang.name ~= 'none' and p.PlayerData.gang.label or nil,
            einladungen = Gangs.einladungen(cid),
            antrag = MySQL.single.await('SELECT label, kuerzel, status, grund, zeit FROM ds_gang_antraege WHERE citizenid = ? ORDER BY id DESC LIMIT 1', { cid }),
            farben = farben, regeln = Config.Antrag,
        }
    end
    local r = Config.Raenge[rang] or {}
    local raenge = {}
    for lvl, x in pairs(Config.Raenge) do raenge[#raenge + 1] = { rang = lvl, name = x.name } end
    table.sort(raenge, function(a, b) return a.rang < b.rang end)
    return {
        mitglied = true, ich = Gangs.cid(src),
        gang = { label = g.label, kuerzel = g.kuerzel, hex = Gangs.farbe(g.farbe).hex },
        rang = rang, rangName = r.name, verwalten = r.verwalten == true, boss = rang == Config.BossRang, raenge = raenge,
        mitglieder = Gangs.mitglieder(g.name),
        gebiete = Gebiete and Gebiete.fuerGang(g.name) or {},
        kasse = { bar = g.bar, schwarz = g.schwarz, buchungen = MySQL.query.await('SELECT name, art, waehrung, betrag, zeit FROM ds_gang_kasse WHERE gang = ? ORDER BY id DESC LIMIT 15', { g.name }) or {} },
        versteck = g.versteck and { x = g.versteck.x, y = g.versteck.y } or nil,
        tags = Graffiti and Graffiti.anzahl(g.name) or 0,
    }
end

exports('Daten', function(src) return Gangs.daten(src) end)
exports('Antrag', function(src, d) return Gangs.antrag(src, d) end)
exports('Einladen', function(src, ziel) return Gangs.einladen(src, ziel) end)
exports('Antworten', function(src, name, annehmen) return Gangs.antworten(src, name, annehmen == true) end)
exports('Rang', function(src, cid, rang) return Gangs.rangSetzen(src, cid, rang) end)
exports('Rauswerfen', function(src, cid) return Gangs.rauswerfen(src, cid) end)
exports('Austreten', function(src) return Gangs.austreten(src) end)
exports('GangVon', function(src) local g, rang = Gangs.von(src) return g and g.name, rang end)

---------------------------------------------------------------------------
-- Versteck: Kasse
---------------------------------------------------------------------------

local function amVersteck(src, g)
    return g.versteck and #(Gangs.pos(src) - vec3(g.versteck.x, g.versteck.y, g.versteck.z)) <= 4.0
end

lib.callback.register('ds_gangs:server:kasse', function(src)
    local g, rang = Gangs.von(src)
    if not g or not amVersteck(src, g) then return false end
    return true, { bar = g.bar, schwarz = g.schwarz, auszahlen = rang >= Config.Versteck.kasseAuszahlen,
        meinBar = (getPlayer(src).PlayerData.money or {}).cash or 0, meinSchwarz = inv:Search(src, 'count', Config.Schwarzgeld) or 0 }
end)

lib.callback.register('ds_gangs:server:kasseBuchen', function(src, art, waehrung, betrag)
    local g, rang = Gangs.von(src)
    betrag = math.floor(tonumber(betrag) or 0)
    if not g or not amVersteck(src, g) or betrag < 1 or (art ~= 'ein' and art ~= 'aus') or (waehrung ~= 'bar' and waehrung ~= 'schwarz') then return false end
    if art == 'aus' and rang < Config.Versteck.kasseAuszahlen then return false, ('Auszahlen erst ab Rang „%s“.'):format(Config.Raenge[Config.Versteck.kasseAuszahlen].name) end
    local feld = waehrung == 'bar' and 'bar' or 'schwarz'
    if art == 'ein' then
        if waehrung == 'bar' then
            if not exports.qbx_core:RemoveMoney(src, 'cash', betrag, 'Gang-Kasse') then return false, 'So viel Bargeld hast du nicht.' end
        else
            if (inv:Search(src, 'count', Config.Schwarzgeld) or 0) < betrag or not inv:RemoveItem(src, Config.Schwarzgeld, betrag) then return false, 'So viel Schwarzgeld hast du nicht.' end
        end
        g[feld] = g[feld] + betrag
    else
        if g[feld] < betrag then return false, 'So viel ist nicht in der Kasse.' end
        if waehrung == 'schwarz' and not inv:CanCarryItem(src, Config.Schwarzgeld, betrag) then return false, 'Das kannst du nicht tragen.' end
        g[feld] = g[feld] - betrag
        if waehrung == 'bar' then exports.qbx_core:AddMoney(src, 'cash', betrag, 'Gang-Kasse')
        else inv:AddItem(src, Config.Schwarzgeld, betrag) end
    end
    speichern(g)
    MySQL.insert.await('INSERT INTO ds_gang_kasse (gang, name, art, waehrung, betrag, zeit) VALUES (?, ?, ?, ?, ?, ?)', { g.name, Gangs.name(src), art, waehrung, betrag, os.time() })
    Gangs.log(('%s %s %s %s (Kasse „%s“)'):format(Gangs.name(src), art == 'ein' and 'zahlt' or 'nimmt', geld(betrag), waehrung == 'bar' and 'Bargeld' or 'Schwarzgeld', g.label) .. (art == 'ein' and ' ein' or ' heraus'), { source = src })
    return true
end)

---------------------------------------------------------------------------
-- Team: /gangs (Versteck setzen, Einfluss zurücksetzen)
---------------------------------------------------------------------------

lib.addCommand('gangs', { help = 'Gangs: Verstecke setzen, Einfluss zurücksetzen (Anträge im Admin-Tablet)', restricted = Config.Recht }, function(src)
    local l = {}
    for name, g in pairs(GANGS) do l[#l + 1] = { name = name, label = g.label, versteck = g.versteck ~= nil, gebiete = Gebiete and Gebiete.anzahl(name) or 0 } end
    table.sort(l, function(a, b) return a.label < b.label end)
    TriggerClientEvent('ds_gangs:client:admin', src, l)
end)

lib.callback.register('ds_gangs:server:admin', function(src, aktion, name)
    if not IsPlayerAceAllowed(src, 'command.gangs') then return false, 'Keine Berechtigung.' end
    local g = GANGS[name or '']
    if aktion == 'einflussAlle' then
        Gebiete.zuruecksetzen()
        Gangs.log(('%s setzt den Einfluss aller Gangs zurück'):format(GetPlayerName(src)), { source = src })
        return true, 'Alle Gebiete sind wieder frei.'
    end
    if not g then return false, 'Gang nicht gefunden.' end
    if aktion == 'versteck' then
        local ped = GetPlayerPed(src)
        local c = GetEntityCoords(ped)
        g.versteck = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
        speichern(g)
        versteckAnmelden(g)
        Gangs.senden()
        Gangs.log(('%s setzt das Versteck von „%s“'):format(GetPlayerName(src), g.label), { source = src })
        return true, 'Versteck gesetzt (Lager und Kasse hier).'
    elseif aktion == 'versteckWeg' then
        g.versteck = nil
        speichern(g)
        Gangs.senden()
        return true, 'Versteck entfernt. Das Lager bleibt gespeichert, bis ein neues Versteck gesetzt ist.'
    elseif aktion == 'einfluss' then
        Gebiete.zuruecksetzen(name)
        Gangs.log(('%s setzt den Einfluss von „%s“ zurück'):format(GetPlayerName(src), g.label), { source = src })
        return true, 'Einfluss zurückgesetzt.'
    end
    return false
end)
