-- Immobilien: Objekte (Tür außen → eigene Instanz innen), Kauf/Miete/Weiterverkauf, Makler, Schlüssel, Klingel,
-- Möbel (innen + Garten), Bilder per Link, Lager/Kleiderschrank, Garage am Haus (qbx_garages), Einbruch, Kosten.

local objekte = {}      -- id -> Objekt
local schluessel = {}   -- id -> { [citizenid] = name }
local moebel = {}       -- id -> { [moebelId] = { id, key, bereich, pos, rot, daten } }
local drinnen = {}      -- source -> objektId
local insassen = {}     -- objektId -> { [source] = true }
local zugang = {}       -- objektId -> { [source] = Ablaufzeit } (Besuch, Einbruch)
local ausgaenge = {}    -- Vorlage -> vec4 (ingame gesetzt)
local angebote, angebotId = {}, 0
local einbruchStart = {}

local KATALOG = {}
for _, m in ipairs(Config.Moebel) do KATALOG[m.key] = m end

---Mail ins Handy-Postfach (ds_handy), kommt auch offline an
local function mail(citizenid, von, betreff, text)
    if citizenid and GetResourceState('ds_handy') == 'started' then exports.ds_handy:Mail(citizenid, von, betreff, text) end
end

local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function notify(src, msg, kind, title)
    lib.notify(src, { title = title or 'Immobilien', description = msg, type = kind or 'inform', duration = 8000 })
end

local function log(message, opts)
    if started('ds_logs') then exports.ds_logs:Log('immobilien', message, opts) else print(('[immobilien] %s'):format(message)) end
end

local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local function cidOf(src)
    local p = getPlayer(src)
    return p and p.PlayerData.citizenid
end

local function v4(t) return t and vec4(t.x + 0.0, t.y + 0.0, t.z + 0.0, (t.w or 0) + 0.0) end
local function enc(v) return v and json.encode(v) or nil end
local function dec(s)
    if not s or s == '' then return nil end
    local ok, v = pcall(json.decode, s)
    return ok and v or nil
end
local function pedPos(src) return GetEntityCoords(GetPlayerPed(src)) end

local function istMakler(src)
    local p = getPlayer(src)
    return p and p.PlayerData.job.name == Config.MaklerJob and p.PlayerData.job.onduty
end

local function istAdmin(src) return IsPlayerAceAllowed(src, Config.AdminAce) end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immobilien` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `name` varchar(100) NOT NULL,
            `typ` varchar(20) NOT NULL,
            `vorlage` varchar(40) DEFAULT NULL,
            `tuer` varchar(200) NOT NULL,
            `garage` varchar(300) DEFAULT NULL,
            `garten` varchar(200) DEFAULT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `miete` int(11) NOT NULL DEFAULT 0,
            `besitzer` varchar(50) DEFAULT NULL,
            `besitzer_name` varchar(100) DEFAULT NULL,
            `art` varchar(10) DEFAULT NULL,
            `abgeschlossen` tinyint(1) NOT NULL DEFAULT 1,
            `faellig` int(11) NOT NULL DEFAULT 0,
            `rueckstand` int(11) NOT NULL DEFAULT 0,
            `kaution` int(11) NOT NULL DEFAULT 0,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `besitzer` (`besitzer`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_schluessel` (
            `immo_id` int(11) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            PRIMARY KEY (`immo_id`, `citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_moebel` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `immo_id` int(11) NOT NULL,
            `moebel` varchar(40) NOT NULL,
            `bereich` varchar(10) NOT NULL DEFAULT 'innen',
            `x` float NOT NULL, `y` float NOT NULL, `z` float NOT NULL,
            `rx` float NOT NULL DEFAULT 0, `ry` float NOT NULL DEFAULT 0, `rz` float NOT NULL DEFAULT 0,
            `daten` varchar(500) DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `immo_id` (`immo_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_moebellager` (
            `citizenid` varchar(50) NOT NULL,
            `moebel` varchar(40) NOT NULL,
            `anzahl` int(11) NOT NULL DEFAULT 0,
            PRIMARY KEY (`citizenid`, `moebel`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_vorlagen` (
            `vorlage` varchar(40) NOT NULL,
            `ausgang` varchar(200) NOT NULL,
            PRIMARY KEY (`vorlage`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function zeileZuObjekt(r)
    return {
        id = r.id, name = r.name, typ = r.typ, vorlage = r.vorlage, tuer = dec(r.tuer), garage = dec(r.garage), garten = Grenze.normalisieren(dec(r.garten)), grundstueck = dec(r.grundstueck) or {},
        preis = r.preis, miete = r.miete, besitzer = r.besitzer, besitzerName = r.besitzer_name, art = r.art,
        abgeschlossen = r.abgeschlossen == 1 or r.abgeschlossen == true, faellig = r.faellig, rueckstand = r.rueckstand, kaution = r.kaution,
        stil = r.stil,
        vermietung = dec(r.vermietung), versorgung = dec(r.versorgung) or {}, hypothek = r.hypothek, upgrades = dec(r.upgrades) or {},
    }
end

local function speichern(o)
    MySQL.update.await([[UPDATE ds_immobilien SET name = ?, typ = ?, vorlage = ?, tuer = ?, garage = ?, garten = ?, preis = ?, miete = ?,
        besitzer = ?, besitzer_name = ?, art = ?, abgeschlossen = ?, faellig = ?, rueckstand = ?, kaution = ?, grundstueck = ?,
        vermietung = ?, versorgung = ?, hypothek = ?, upgrades = ? WHERE id = ?]], {
        o.name, o.typ, o.vorlage, enc(o.tuer), enc(o.garage), enc(o.garten), o.preis, o.miete,
        o.besitzer, o.besitzerName, o.art, o.abgeschlossen and 1 or 0, o.faellig or 0, o.rueckstand or 0, o.kaution or 0, enc(o.grundstueck),
        enc(o.vermietung), enc(o.versorgung), o.hypothek, enc(o.upgrades or {}), o.id,
    })
end

---Öffentliche Daten für alle Clients
---Stellplätze der Garage: eigener Wert am Objekt, sonst Standard des Typs
local function stellplaetze(o)
    return o.garage and tonumber(o.garage.plaetze) or (Config.Typen[o.typ] or {}).stellplaetze or 1
end

---Postanschrift der Haustür (ds_karte, aus Scandaten mit Hausnummer), zwischengespeichert je Türposition
local function adresseVon(o)
    if not o.tuer or GetResourceState('ds_karte') ~= 'started' then return nil end
    local k = ('%.1f:%.1f'):format(o.tuer.x, o.tuer.y)
    if o._adresseKey ~= k then
        local ok, a = pcall(function() return exports.ds_karte:Adresse(vec3(o.tuer.x, o.tuer.y, o.tuer.z)) end)
        o._adresse = ok and a and a.text or nil
        o._adresseKey = o._adresse and k or nil -- ohne Ergebnis (Karte noch nicht geladen) später erneut versuchen
    end
    return o._adresse
end

local function oeffentlich(o)
    return {
        id = o.id, name = o.name, adresse = adresseVon(o), typ = o.typ, vorlage = o.vorlage, tuer = o.tuer, garten = o.garten,
        garage = o.garage and true or false, stellplaetze = o.garage and stellplaetze(o) or nil, preis = o.preis, miete = o.miete, frei = o.besitzer == nil, art = o.art,
        abgeschlossen = o.abgeschlossen,
        tore = o.grundstueck and o.grundstueck.tore, entfernt = o.grundstueck and o.grundstueck.entfernt,
        vermietet = o.vermietung ~= nil, schild = o.grundstueck and o.grundstueck.schild, upgrades = UpgradesOeffentlich and UpgradesOeffentlich(o) or nil, tuerKaputt = o.upgrades and o.upgrades.tuerKaputt or nil,
        klima = (o.versorgung or {}).klima, dreck = math.floor(((o.versorgung or {}).dreck or 0) / 5) * 5,
        haustiere = HaustiereOeffentlich and HaustiereOeffentlich(o) or nil,
        verkauf = VerkaufsAuftrag and VerkaufsAuftrag(o) and { preis = o.grundstueck.verkauf.preis, makler = o.grundstueck.verkauf.maklerName } or nil, licht = (o.versorgung or {}).licht ~= false, stromAus = VersorgungGesperrt and VersorgungGesperrt(o) or false,
    }
end

local function senden(o) TriggerClientEvent('ds_immo:client:objekt', -1, oeffentlich(o)) end

---------------------------------------------------------------------------
-- Zugriff
---------------------------------------------------------------------------

local function istBesitzer(src, o) return o.besitzer ~= nil and o.besitzer == cidOf(src) end

---Wer wohnt dort (Hausrecht, Schlüsselvergabe, Versorgung)? Bei Vermietung der Mieter, sonst der Eigentümer bzw. Firmenmieter
local function bewohnerCid(o) return o.vermietung and o.vermietung.cid or o.besitzer end
local function istBewohner(src, o) local b = bewohnerCid(o) return b ~= nil and b == cidOf(src) end

---Schlüssel: Bewohner und wem er einen gegeben hat. Vermietet: der Eigentümer hat keinen Zutritt (Hausrecht des Mieters).
local function hatSchluessel(src, o)
    local cid = cidOf(src)
    if cid == nil then return false end
    if bewohnerCid(o) == cid or (schluessel[o.id] and schluessel[o.id][cid] ~= nil) then return true end
    -- Hausschlüssel als Item, Zugriff für Job/Gang (server/einbruch.lua)
    return SchluesselExtra ~= nil and SchluesselExtra(src, o) == true
end
local function tempZugang(src, id)
    local t = zugang[id] and zugang[id][src]
    return t and t > os.time()
end

---Darf der Spieler das Objekt betreten?
local function darfBetreten(src, o)
    if o.besitzer == nil then return true end           -- frei: Besichtigung
    if hatSchluessel(src, o) or tempZugang(src, o.id) then return true end
    if GastZugang and GastZugang(src, o) then return true end -- eingeladene Gäste (server/alltag.lua)
    return not o.abgeschlossen
end

---Darf einrichten (Möbel)?
local function darfEinrichten(src, o) return hatSchluessel(src, o) end

---------------------------------------------------------------------------
-- Lager-Möbel (ox_inventory-Stashes; nur serverseitig zu öffnen)
---------------------------------------------------------------------------

local function stashId(mid) return ('immo_m%d'):format(mid) end

local function lagerRegistrieren(o, m)
    local k = KATALOG[m.key]
    if not k or not k.lager then return end
    -- Gruppe, die niemand hat: direktes Öffnen vom Client ist gesperrt, geöffnet wird mit forceOpenInventory
    exports.ox_inventory:RegisterStash(stashId(m.id), ('%s – %s'):format(k.label, o.name), k.lager.slots, k.lager.gewicht, false, { ['__ds_immo'] = 99 })
end

local function lagerLeer(mid)
    local items = exports.ox_inventory:GetInventoryItems(stashId(mid))
    return not items or next(items) == nil
end

---------------------------------------------------------------------------
-- Garage am Haus (qbx_garages)
---------------------------------------------------------------------------

local function garageRegistrieren(o)
    if not started('qbx_garages') then return end
    if not o.garage or not objekte[o.id] then -- entfernt: bei qbx_garages abmelden (Markierungen weg; Override)
        pcall(function() exports.qbx_garages:UnregisterGarage(('immo_%d'):format(o.id)) end)
        return
    end
    local g = o.garage
    exports.qbx_garages:RegisterGarage(('immo_%d'):format(o.id), {
        label = ('Garage: %s'):format(o.name),
        vehicleType = 'car',
        shared = true, -- Mitbewohner sehen die hier geparkten Fahrzeuge
        maxSlots = stellplaetze(o), -- Stellplatz-Limit (qbx_garages-Override)
        accessPoints = { { coords = v4(g.coords), spawn = v4(g.spawn or g.coords) } },
        canAccess = function(src) return objekte[o.id] ~= nil and hatSchluessel(src, objekte[o.id]) end,
    })
end

---------------------------------------------------------------------------
-- Laden
---------------------------------------------------------------------------

local geladen = false

local function laden()
    -- Grundstücksgrenze (Polygon) braucht mehr Platz; Tore und ausgeblendete Objekte
    MySQL.query.await('ALTER TABLE `ds_immobilien` MODIFY `garten` text DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `grundstueck` longtext DEFAULT NULL')
    -- Vermietung durch Eigentümer, Versorgung (Zähler, Licht, Internet), Hypothek (ds_kredite.id); Möbel gehören dem, der sie aufgestellt hat
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `vermietung` text DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `versorgung` text DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `hypothek` int(11) DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `upgrades` text DEFAULT NULL') -- Ausbauten (server/upgrades.lua)
    MySQL.query.await('ALTER TABLE `ds_immo_moebel` ADD COLUMN IF NOT EXISTS `von` varchar(50) DEFAULT NULL')
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_immobilien') or {}) do objekte[r.id] = zeileZuObjekt(r) end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_immo_schluessel') or {}) do
        schluessel[r.immo_id] = schluessel[r.immo_id] or {}
        schluessel[r.immo_id][r.citizenid] = r.name
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_immo_moebel') or {}) do
        moebel[r.immo_id] = moebel[r.immo_id] or {}
        moebel[r.immo_id][r.id] = { id = r.id, key = r.moebel, bereich = r.bereich, pos = { x = r.x, y = r.y, z = r.z }, rot = { x = r.rx, y = r.ry, z = r.rz }, daten = dec(r.daten), von = r.von }
    end
    MySQL.query.await('ALTER TABLE `ds_immo_vorlagen` ADD COLUMN IF NOT EXISTS `ausstattung` longtext DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immobilien` ADD COLUMN IF NOT EXISTS `stil` varchar(20) DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `ds_immo_vorlagen` MODIFY `ausgang` varchar(200) DEFAULT NULL')
    local aus = {}
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_immo_vorlagen') or {}) do
        ausgaenge[r.vorlage] = dec(r.ausgang)
        aus[r.vorlage] = dec(r.ausstattung)
    end
    -- Vorlagen mit Ausstattung aus der Config (Quasar-Shells), solange das Team nichts mit /ausstattung gesetzt hat
    for key, v in pairs(Config.Vorlagen) do
        if v.ausstattung and not aus[key] then
            local l = {}
            for i, e in ipairs(v.ausstattung) do
                l[#l + 1] = { id = i, typ = e[1], x = v.mitte.x + e[2].x, y = v.mitte.y + e[2].y, z = v.mitte.z + e[2].z, w = e[2].w }
            end
            aus[key] = l
        end
    end
    GlobalState.ds_immo_ausstattung = aus
    for id, o in pairs(objekte) do
        garageRegistrieren(o)
        for _, m in pairs(moebel[id] or {}) do lagerRegistrieren(o, m) end
    end
    geladen = true
end

CreateThread(function()
    while GetResourceState('oxmysql') ~= 'started' do Wait(100) end
    Wait(1500) -- Tabellen anlegen lassen
    laden()
end)

AddEventHandler('onResourceStart', function(res)
    if res == 'qbx_garages' and geladen then
        SetTimeout(2000, function() for _, o in pairs(objekte) do garageRegistrieren(o) end end)
    end
end)

lib.callback.register('ds_immo:server:liste', function()
    while not geladen do Wait(100) end
    local list = {}
    for _, o in pairs(objekte) do list[#list + 1] = oeffentlich(o) end
    return list
end)

---------------------------------------------------------------------------
-- Möbellager (gekaufte, nicht aufgestellte Möbel je Charakter)
---------------------------------------------------------------------------

local function lagerAendern(cid, key, delta)
    MySQL.query.await('INSERT INTO ds_immo_moebellager (citizenid, moebel, anzahl) VALUES (?, ?, GREATEST(0, ?)) ON DUPLICATE KEY UPDATE anzahl = GREATEST(0, anzahl + ?)', { cid, key, delta, delta })
end

local function lagerAnzahl(cid, key)
    return MySQL.scalar.await('SELECT anzahl FROM ds_immo_moebellager WHERE citizenid = ? AND moebel = ?', { cid, key }) or 0
end

---Alle Möbel eines Objekts zurück ins Möbellager dessen, der sie aufgestellt hat (ältere ohne Angabe: an `cid`).
---nur = citizenid → nur dessen Möbel (Auszug eines Mieters)
local function moebelZurueck(o, cid, nur)
    for mid, m in pairs(moebel[o.id] or {}) do
        if not nur or (m.von or cid) == nur then
            local an = m.von or cid
            if an then lagerAendern(an, m.key, 1) end
            moebel[o.id][mid] = nil
            if nur then MySQL.query.await('DELETE FROM ds_immo_moebel WHERE id = ?', { mid }) end
        end
    end
    if not nur then MySQL.query.await('DELETE FROM ds_immo_moebel WHERE immo_id = ?', { o.id }) end
    TriggerClientEvent('ds_immo:client:moebelNeu', -1, o.id)
end

---------------------------------------------------------------------------
-- Betreten / Verlassen (Instanz = Routing-Bucket)
---------------------------------------------------------------------------

local function eingangVon(o)
    local v = Config.Vorlagen[o.vorlage]
    local a = ausgaenge[o.vorlage]
    if a then return vec4(a.x, a.y, a.z, a.w or 0.0) end
    return vec4(v.mitte.x, v.mitte.y, v.mitte.z + (v.shell and 1.0 or 0.0), 0.0) -- Shell: Ursprung liegt am Boden
end

local function rausSetzen(src, id)
    drinnen[src] = nil
    if insassen[id] then insassen[id][src] = nil end
    SetPlayerRoutingBucket(src, 0)
    local p = getPlayer(src)
    if p then p.Functions.SetMetaData('ds_immo_drin', nil) end
end

lib.callback.register('ds_immo:server:betreten', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o or not o.vorlage or not Config.Vorlagen[o.vorlage] then return false, 'Dieses Objekt hat keinen Innenraum.' end
    if #(pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 4.0 then return false, 'Zu weit von der Tür entfernt.' end
    if not darfBetreten(src, o) then return false, 'Abgeschlossen. Klingeln oder Schlüssel nötig.' end
    local bucket = Config.BucketBasis + o.id
    SetRoutingBucketPopulationEnabled(bucket, false)
    SetPlayerRoutingBucket(src, bucket)
    drinnen[src] = o.id
    insassen[o.id] = insassen[o.id] or {}
    insassen[o.id][src] = true
    local p = getPlayer(src)
    if p then p.Functions.SetMetaData('ds_immo_drin', o.id) end
    local v = Config.Vorlagen[o.vorlage]
    return true, { id = o.id, name = o.name, vorlage = o.vorlage, eingang = eingangVon(o), mitte = v.mitte, radius = v.radius,
        einrichten = darfEinrichten(src, o), besitzer = istBesitzer(src, o), shell = v.shell, leer = v.shell ~= nil and not v.moebliert, stile = v.stile, stil = o.stil }
end)

lib.callback.register('ds_immo:server:verlassen', function(src)
    local id = drinnen[src]
    local o = id and objekte[id]
    if not o then SetPlayerRoutingBucket(src, 0) return false end
    rausSetzen(src, id)
    return true, o.tuer
end)

-- Nach Absturz/Disconnect im Objekt: beim nächsten Einloggen vor die Tür
AddEventHandler('QBCore:Server:PlayerLoaded', function(player)
    local src = player.PlayerData.source
    local id = player.PlayerData.metadata and player.PlayerData.metadata.ds_immo_drin
    if not id then return end
    player.Functions.SetMetaData('ds_immo_drin', nil)
    local o = objekte[id]
    if o then SetTimeout(3000, function() TriggerClientEvent('ds_immo:client:vorDieTuer', src, o.tuer) end) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local id = drinnen[src]
    if id and insassen[id] then insassen[id][src] = nil end
    drinnen[src] = nil
    for _, z in pairs(zugang) do z[src] = nil end
end)

---------------------------------------------------------------------------
-- Tür-Menü: Infos für den Spieler
---------------------------------------------------------------------------

local function anzahlObjekte(cid)
    local n = 0
    for _, o in pairs(objekte) do
        if o.besitzer == cid or (o.vermietung and o.vermietung.cid == cid) then n = n + 1 end
    end
    return n
end

local function nebenkosten(o) return (Config.Typen[o.typ] or {}).nebenkosten or 0 end
local function grundsteuer(o) return math.floor(o.preis * Config.Kosten.grundsteuer) end

lib.callback.register('ds_immo:server:tuer', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o then return end
    local cid = cidOf(src)
    local items = {}
    for item in pairs(Config.Einbruch.items) do
        if (exports.ox_inventory:Search(src, 'count', item) or 0) > 0 then items[#items + 1] = item end
    end
    return {
        objekt = oeffentlich(o),
        besitzer = istBesitzer(src, o), bewohner = istBewohner(src, o), schluessel = hatSchluessel(src, o), zugang = darfBetreten(src, o),
        verwaltung = VerwaltungInfo and VerwaltungInfo(src, o) or nil,
        makler = istMakler(src) or istAdmin(src), admin = istAdmin(src),
        besitzerName = o.besitzer and (hatSchluessel(src, o) or istMakler(src)) and o.besitzerName or nil,
        meineAnzahl = cid and anzahlObjekte(cid) or 0, max = Config.MaxObjekte,
        kosten = { nebenkosten = nebenkosten(o), grundsteuer = grundsteuer(o), grunderwerb = math.floor(o.preis * Config.Kosten.grunderwerbsteuer),
            kaution = o.miete * Config.Kosten.kautionWochen, faellig = o.faellig, rueckstand = o.rueckstand },
        dietrich = items, alarm = (function()
            for _, m in pairs(moebel[o.id] or {}) do if KATALOG[m.key] and KATALOG[m.key].alarm then return true end end
            return false
        end)(),
    }
end)

lib.callback.register('ds_immo:server:abschliessen', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o or not hatSchluessel(src, o) then return false, 'Dafür brauchst du einen Schlüssel.' end
    if o.tuerKaputt and not o.abgeschlossen then return false, 'Die Tür ist aufgebrochen – erst reparieren lassen (Verwaltung).' end
    o.abgeschlossen = not o.abgeschlossen
    speichern(o)
    senden(o)
    return true, o.abgeschlossen and 'Abgeschlossen.' or 'Aufgeschlossen.'
end)

---------------------------------------------------------------------------
-- Kauf / Miete / Verkauf
---------------------------------------------------------------------------

local function staatskasse(betrag, text, von)
    if betrag <= 0 or not started('Renewed-Banking') then return end
    local konto = Config.Kosten.staatskonto
    if not exports['Renewed-Banking']:GetJobAccount(konto) then exports['Renewed-Banking']:CreateJobAccount({ name = konto, label = 'Staatskasse' }, 0) end
    exports['Renewed-Banking']:addAccountMoney(konto, betrag)
    exports['Renewed-Banking']:handleTransaction(konto, text, betrag, text, von or 'Bürger', 'Staatskasse', 'deposit')
end

local function firmenkonto(betrag, text, von)
    if betrag <= 0 or not started('Renewed-Banking') then return end
    if not exports['Renewed-Banking']:GetJobAccount(Config.MaklerJob) then exports['Renewed-Banking']:CreateJobAccount({ name = Config.MaklerJob, label = 'Immobilien' }, 0) end
    exports['Renewed-Banking']:addAccountMoney(Config.MaklerJob, betrag)
    exports['Renewed-Banking']:handleTransaction(Config.MaklerJob, text, betrag, text, von or 'Kunde', 'Immobilien', 'deposit')
end

local function bankAbbuchen(src, betrag, grund)
    local p = getPlayer(src)
    if not p or p.Functions.GetMoney('bank') < betrag then return false end
    return p.Functions.RemoveMoney('bank', betrag, grund)
end

---Objekt übergeben (Kauf/Miete)
local function uebergeben(o, src, art, preis)
    o.besitzer, o.besitzerName, o.art = cidOf(src), charName(src), art
    if not o.vermietung then
        o.abgeschlossen = true
        if SchlossTauschen then SchlossTauschen(o) end -- neuer Eigentümer: alte Hausschlüssel ungültig
    end
    o.faellig = os.time() + Config.Kosten.intervallTage * 86400
    o.rueckstand = 0
    o.stil = nil -- neuer Besitzer wählt den Stil einmal kostenlos
    MySQL.update('UPDATE ds_immobilien SET stil = NULL WHERE id = ?', { o.id })
    if art == 'kauf' then o.preis = preis end
    if o.vermietung then
        -- Kauf bricht nicht Miete: Mietvertrag läuft mit dem neuen Eigentümer weiter, Mieter behält Schloss und Schlüssel
        notify(src, 'Das Objekt ist vermietet – der Mietvertrag läuft mit dir als neuem Vermieter weiter.', 'inform')
    else
        schluessel[o.id] = {}
        MySQL.query.await('DELETE FROM ds_immo_schluessel WHERE immo_id = ?', { o.id })
    end
    speichern(o)
    senden(o)
    TriggerClientEvent('ds_immo:client:meineNeu', src)
end

---Kauf-/Mietbedingungen prüfen und abbuchen. extra = { courtage }
local function abschliessen(src, o, art, preis, extra)
    local cid = cidOf(src)
    if not cid then return false, 'Fehler.' end
    if o.besitzer then return false, 'Das Objekt ist nicht mehr frei.' end
    if anzahlObjekte(cid) >= Config.MaxObjekte then return false, ('Du hast schon %d Immobilien (Maximum).'):format(Config.MaxObjekte) end
    if art == 'kauf' then
        local steuer = math.floor(preis * Config.Kosten.grunderwerbsteuer)
        local courtage = extra and extra.courtage or 0
        local gesamt = preis + steuer + courtage
        if not bankAbbuchen(src, gesamt, ('Kauf %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s inkl. Steuer).'):format(money(gesamt)) end
        staatskasse(steuer, ('Grunderwerbsteuer %s'):format(o.name), charName(src))
        firmenkonto(preis, ('Verkauf %s'):format(o.name), charName(src)) -- Erlös an die Immobilienfirma (Verkäufer)
        if courtage > 0 then
            if CourtageBuchen then CourtageBuchen(extra.makler, courtage, ('Courtage %s'):format(o.name), charName(src), o, 'kauf', preis)
            else firmenkonto(courtage, ('Courtage %s'):format(o.name), charName(src)) end
        end
        uebergeben(o, src, 'kauf', preis)
        log(('%s kauft %s (#%d) für %s (+%s Steuer, %s Courtage)'):format(charName(src), o.name, o.id, money(preis), money(steuer), money(courtage)), { source = src })
        return true, ('Glückwunsch! %s gehört jetzt dir. Bezahlt: %s (inkl. %s Grunderwerbsteuer%s).'):format(o.name, money(gesamt), money(steuer),
            courtage > 0 and (', ' .. money(courtage) .. ' Courtage') or '')
    end
    if o.miete <= 0 then return false, 'Dieses Objekt wird nicht vermietet.' end
    local kaution = o.miete * Config.Kosten.kautionWochen
    local gebuehr = extra and extra.courtage or 0 -- Vermittlungsgebühr über einen Makler
    local gesamt = preis + kaution + gebuehr
    if not bankAbbuchen(src, gesamt, ('Miete + Kaution %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s erste Miete + Kaution%s).'):format(money(gesamt), gebuehr > 0 and ' + Vermittlung' or '') end
    o.kaution = kaution
    o.miete = preis
    firmenkonto(preis, ('Miete %s'):format(o.name), charName(src)) -- erste Wochenmiete an die Immobilienfirma (Vermieter)
    if gebuehr > 0 and CourtageBuchen then CourtageBuchen(extra.makler, gebuehr, ('Vermittlung %s'):format(o.name), charName(src), o, 'miete', preis) end
    uebergeben(o, src, 'miete', o.preis)
    log(('%s mietet %s (#%d) für %s/Woche'):format(charName(src), o.name, o.id, money(preis)), { source = src })
    return true, ('Mietvertrag unterschrieben: %s/Woche (erste Woche + %s Kaution bezahlt).'):format(money(preis), money(kaution))
end

lib.callback.register('ds_immo:server:kaufen', function(src, id, art)
    local o = objekte[tonumber(id) or 0]
    if not o or (art ~= 'kauf' and art ~= 'miete') then return false, 'Nicht möglich.' end
    if #(pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 5.0 then return false, 'Zu weit entfernt.' end
    return abschliessen(src, o, art, art == 'kauf' and o.preis or o.miete)
end)

---Objekt freigeben (Kündigung, Verkauf an die Stadt, Zwangsversteigerung)
local function freigeben(o, grund)
    if o.vermietung and VermietungBeenden then VermietungBeenden(o, ('Objekt nicht mehr verfügbar: %s'):format(grund), true) end
    local alt = o.besitzer
    for src in pairs(insassen[o.id] or {}) do
        rausSetzen(src, o.id)
        TriggerClientEvent('ds_immo:client:vorDieTuer', src, o.tuer)
    end
    moebelZurueck(o, alt)
    o.besitzer, o.besitzerName, o.art, o.rueckstand, o.kaution, o.faellig = nil, nil, nil, 0, 0, 0
    o.abgeschlossen = true
    o.versorgung = { licht = false }
    schluessel[o.id] = {}
    MySQL.query.await('DELETE FROM ds_immo_schluessel WHERE immo_id = ?', { o.id })
    speichern(o)
    senden(o)
    log(('%s (#%d) ist wieder frei: %s'):format(o.name, o.id, grund))
end

lib.callback.register('ds_immo:server:kuendigen', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o or not istBesitzer(src, o) then return false, 'Nicht dein Objekt.' end
    if o.art == 'miete' then
        local kaution = o.rueckstand == 0 and o.kaution or 0
        freigeben(o, 'Kündigung durch Mieter')
        if kaution > 0 then getPlayer(src).Functions.AddMoney('bank', kaution, 'Mietkaution zurück') end
        TriggerClientEvent('ds_immo:client:meineNeu', src)
        return true, ('Mietvertrag gekündigt. Möbel sind in deinem Möbellager.%s'):format(kaution > 0 and (' Kaution zurück: ' .. money(kaution)) or '')
    end
    -- Eigentum: Verkauf an die Stadt (eine laufende Hypothek wird aus dem Erlös abgelöst)
    local erloes = math.floor(o.preis * Config.Kosten.stadtRueckkauf)
    local rest = HypothekRest and HypothekRest(o) or 0
    if rest > erloes then return false, ('Die Restschuld der Hypothek (%s) ist höher als der Erlös (%s). Erst tilgen oder an eine Person verkaufen.'):format(money(rest), money(erloes)) end
    -- Rückkauf zahlt die Immobilienfirma (kein Geld aus dem Nichts)
    if started('Renewed-Banking') and not exports['Renewed-Banking']:removeAccountMoney(Config.MaklerJob, erloes) then
        return false, ('Die Immobilienfirma kann gerade nicht zurückkaufen (Firmenkonto unter %s). Verkaufe an eine Person oder versuche es später.'):format(money(erloes))
    end
    pcall(function() exports['Renewed-Banking']:handleTransaction(Config.MaklerJob, ('Rückkauf %s'):format(o.name), erloes, ('Rückkauf %s'):format(o.name), 'Immobilien', o.besitzerName or 'Eigentümer', 'withdraw') end)
    if rest > 0 then HypothekAbloesen(o, rest, 'Ablösung aus Verkauf') end
    freigeben(o, 'Verkauf an die Immobilienfirma')
    if erloes - rest > 0 then getPlayer(src).Functions.AddMoney('bank', erloes - rest, ('Verkauf %s an die Stadt'):format(o.name)) end
    TriggerClientEvent('ds_immo:client:meineNeu', src)
    return true, ('An die Immobilienfirma verkauft für %s%s. Möbel sind in deinem Möbellager.'):format(money(erloes),
        rest > 0 and (' (davon %s Hypothek abgelöst)'):format(money(rest)) or '')
end)

-- Angebote (Weiterverkauf von Spieler zu Spieler, Makler-Angebote)
local function angebotSenden(von, an, a)
    angebotId = angebotId + 1
    a.id, a.von, a.an, a.ablauf = angebotId, von, an, os.time() + 120
    angebote[angebotId] = a
    TriggerClientEvent('ds_immo:client:angebot', an, { id = a.id, text = a.text })
    return angebotId
end

local function spielerInNaehe(src, ziel, dist)
    ziel = tonumber(ziel)
    return ziel and ziel ~= src and getPlayer(ziel) and #(pedPos(ziel) - pedPos(src)) <= (dist or 8.0) and ziel or nil
end

lib.callback.register('ds_immo:server:verkaufenAn', function(src, id, ziel, preis, mitMoebeln)
    local o = objekte[tonumber(id) or 0]
    if not o or not istBesitzer(src, o) or o.art ~= 'kauf' then return false, 'Nur Eigentümer können verkaufen.' end
    ziel = spielerInNaehe(src, ziel)
    if not ziel then return false, 'Käufer muss neben dir stehen.' end
    preis = math.floor(tonumber(preis) or 0)
    if preis < 1 or preis > 50000000 then return false, 'Ungültiger Preis.' end
    angebotSenden(src, ziel, { typ = 'privat', objekt = o.id, art = 'kauf', preis = preis, mitMoebeln = mitMoebeln == true,
        text = ('%s bietet dir **%s** zum Kauf an: **%s** (+%s Grunderwerbsteuer).%s'):format(charName(src), o.name, money(preis),
            money(preis * Config.Kosten.grunderwerbsteuer), mitMoebeln and '\n\nMöbel sind im Preis enthalten.' or '\n\nOhne Möbel.') })
    return true, 'Angebot gesendet – warte auf die Antwort.'
end)

lib.callback.register('ds_immo:server:maklerAngebot', function(src, id, ziel, art, preis)
    local o = objekte[tonumber(id) or 0]
    if not o or not (istMakler(src) or istAdmin(src)) or o.besitzer then return false, 'Nicht möglich.' end
    ziel = spielerInNaehe(src, ziel, 10.0)
    if not ziel then return false, 'Kunde muss in der Nähe sein.' end
    preis = math.floor(tonumber(preis) or 0)
    local liste = art == 'kauf' and o.preis or o.miete
    if liste <= 0 or preis < liste * 0.8 or preis > liste * 1.2 then return false, 'Preis darf höchstens 20 % vom Listenpreis abweichen.' end
    local courtage = art == 'kauf' and math.floor(preis * Config.Kosten.courtage) or math.floor(preis * Config.Agentur.mietVermittlungWochen)
    angebotSenden(src, ziel, { typ = 'makler', objekt = o.id, art = art, preis = preis, courtage = courtage,
        text = art == 'kauf'
            and ('Makler %s bietet dir **%s** zum Kauf an: **%s** + %s Grunderwerbsteuer + %s Courtage.'):format(charName(src), o.name, money(preis), money(preis * Config.Kosten.grunderwerbsteuer), money(courtage))
            or ('Makler %s bietet dir **%s** zur Miete an: **%s/Woche** + %s Kaution + %s Vermittlungsgebühr.'):format(charName(src), o.name, money(preis), money(o.miete * Config.Kosten.kautionWochen), money(courtage)) })
    return true, 'Angebot gesendet.'
end)

lib.callback.register('ds_immo:server:angebotAntwort', function(src, aid, ja)
    local a = angebote[tonumber(aid) or 0]
    angebote[tonumber(aid) or 0] = nil
    if not a or a.an ~= src or a.ablauf < os.time() then return false, 'Angebot abgelaufen.' end
    if not ja then notify(a.von, 'Das Angebot wurde abgelehnt.', 'error') return true, 'Abgelehnt.' end
    local o = objekte[a.objekt]
    if not o then return false, 'Objekt gibt es nicht mehr.' end
    if a.typ == 'vermietung' then return VermietungAngenommen(src, a, o) end
    if a.typ == 'auftrag' or a.typ == 'maklerPrivat' then return AgenturAngebot(src, a, o) end
    if a.typ == 'makler' then
        local ok, msg = abschliessen(src, o, a.art, a.preis, { courtage = a.courtage, makler = a.von })
        notify(a.von, ok and ('%s hat unterschrieben.'):format(charName(src)) or msg, ok and 'success' or 'error')
        return ok, msg
    end
    -- privat: Käufer zahlt Verkäufer + Steuer
    local verkaeufer = a.von
    if not getPlayer(verkaeufer) or not istBesitzer(verkaeufer, o) then return false, 'Der Verkäufer ist nicht mehr da.' end
    local cid = cidOf(src)
    if anzahlObjekte(cid) >= Config.MaxObjekte then return false, ('Du hast schon %d Immobilien (Maximum).'):format(Config.MaxObjekte) end
    local steuer = math.floor(a.preis * Config.Kosten.grunderwerbsteuer)
    local rest = HypothekRest and HypothekRest(o) or 0
    if rest > a.preis then
        notify(verkaeufer, ('Verkauf geplatzt: Die Restschuld der Hypothek (%s) ist höher als der Preis.'):format(money(rest)), 'error')
        return false, 'Auf dem Objekt liegt eine höhere Hypothek als der Preis – Verkauf nicht möglich.'
    end
    if not bankAbbuchen(src, a.preis + steuer, ('Kauf %s'):format(o.name)) then return false, 'Dein Konto reicht nicht.' end
    if rest > 0 then HypothekAbloesen(o, rest, 'Ablösung aus Verkauf') end
    if a.preis - rest > 0 then getPlayer(verkaeufer).Functions.AddMoney('bank', a.preis - rest, ('Verkauf %s'):format(o.name)) end
    staatskasse(steuer, ('Grunderwerbsteuer %s'):format(o.name), charName(src))
    if not a.mitMoebeln then moebelZurueck(o, o.besitzer, o.vermietung and o.besitzer or nil) end -- vermietet: Möbel des Mieters bleiben
    for s in pairs(insassen[o.id] or {}) do rausSetzen(s, o.id) TriggerClientEvent('ds_immo:client:vorDieTuer', s, o.tuer) end
    uebergeben(o, src, 'kauf', a.preis)
    TriggerClientEvent('ds_immo:client:meineNeu', verkaeufer)
    notify(verkaeufer, ('Verkauft an %s für %s.'):format(charName(src), money(a.preis)), 'success')
    log(('%s verkauft %s (#%d) an %s für %s'):format(charName(verkaeufer), o.name, o.id, charName(src), money(a.preis)), { source = src })
    return true, ('%s gehört jetzt dir.'):format(o.name)
end)

---------------------------------------------------------------------------
-- Schlüssel & Klingel
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:schluessel', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o or not istBewohner(src, o) then return end
    local list = {}
    for cid, name in pairs(schluessel[o.id] or {}) do list[#list + 1] = { cid = cid, name = name } end
    return list
end)

lib.callback.register('ds_immo:server:schluesselGeben', function(src, id, ziel)
    local o = objekte[tonumber(id) or 0]
    if not o or not istBewohner(src, o) then return false, 'Nur wer dort wohnt, vergibt Schlüssel.' end
    ziel = spielerInNaehe(src, ziel)
    if not ziel then return false, 'Die Person muss neben dir stehen.' end
    local cid, name = cidOf(ziel), charName(ziel)
    schluessel[o.id] = schluessel[o.id] or {}
    schluessel[o.id][cid] = name
    MySQL.insert.await('INSERT IGNORE INTO ds_immo_schluessel (immo_id, citizenid, name) VALUES (?, ?, ?)', { o.id, cid, name })
    notify(ziel, ('Du hast einen Schlüssel für %s bekommen.'):format(o.name), 'success')
    TriggerClientEvent('ds_immo:client:meineNeu', ziel)
    return true, ('Schlüssel an %s übergeben.'):format(name)
end)

lib.callback.register('ds_immo:server:schluesselNehmen', function(src, id, cid)
    local o = objekte[tonumber(id) or 0]
    if not o or not istBewohner(src, o) or not schluessel[o.id] then return false end
    schluessel[o.id][cid] = nil
    MySQL.query.await('DELETE FROM ds_immo_schluessel WHERE immo_id = ? AND citizenid = ?', { o.id, cid })
    local p = exports.qbx_core:GetPlayerByCitizenId(cid)
    if p then TriggerClientEvent('ds_immo:client:meineNeu', p.PlayerData.source) end
    return true, 'Schlüssel entzogen. (Tipp: Schloss tauschen ist inklusive.)'
end)

lib.callback.register('ds_immo:server:klingeln', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o then return false end
    local drin = insassen[o.id] or {}
    if next(drin) == nil then return false, 'Niemand macht auf.' end
    local ton = o.upgrades and o.upgrades.klingelton
    for s in pairs(drin) do TriggerClientEvent('ds_immo:client:klingel', s, o.id, src, charName(src), ton) end
    return true, 'Es klingelt …'
end)

lib.callback.register('ds_immo:server:einlassen', function(src, id, besucher)
    id = tonumber(id)
    if drinnen[src] ~= id or not getPlayer(tonumber(besucher) or 0) then return false end
    zugang[id] = zugang[id] or {}
    zugang[id][tonumber(besucher)] = os.time() + 120
    notify(tonumber(besucher), 'Die Tür wird geöffnet – du kannst jetzt rein.', 'success')
    return true
end)

lib.callback.register('ds_immo:server:meine', function(src)
    local cid = cidOf(src)
    local list = {}
    for _, o in pairs(objekte) do
        if o.besitzer == cid then list[#list + 1] = { id = o.id, rolle = o.art == 'miete' and 'Mieter' or (o.vermietung and 'Vermieter' or 'Eigentümer') }
        elseif o.vermietung and o.vermietung.cid == cid then list[#list + 1] = { id = o.id, rolle = 'Mieter' }
        elseif schluessel[o.id] and schluessel[o.id][cid] then list[#list + 1] = { id = o.id, rolle = 'Schlüssel' } end
    end
    return list
end)

---------------------------------------------------------------------------
-- Möbel
---------------------------------------------------------------------------

local function moebelOeffentlich(m)
    -- PIN (Hash) nie an Clients: nur, ob eine gesetzt ist
    local d = m.daten and { url = m.daten.url, pin = m.daten.pin ~= nil or nil } or nil
    return { id = m.id, key = m.key, bereich = m.bereich, pos = m.pos, rot = m.rot, daten = d }
end

lib.callback.register('ds_immo:server:moebel', function(src, id, bereich)
    local o = objekte[tonumber(id) or 0]
    if not o then return {} end
    if bereich == 'innen' and drinnen[src] ~= o.id then return {} end
    local list = {}
    for _, m in pairs(moebel[o.id] or {}) do
        if m.bereich == bereich then list[#list + 1] = moebelOeffentlich(m) end
    end
    return list
end)

local function moebelGeaendert(o, bereich)
    if bereich == 'innen' then
        for s in pairs(insassen[o.id] or {}) do TriggerClientEvent('ds_immo:client:moebelNeu', s, o.id, 'innen') end
    else
        TriggerClientEvent('ds_immo:client:moebelNeu', -1, o.id, 'garten')
    end
end

lib.callback.register('ds_immo:server:katalogKaufen', function(src, key, anzahl, liefern, immo)
    local k = KATALOG[key]
    anzahl = clamp(math.floor(tonumber(anzahl) or 1), 1, 20)
    if not k then return false, 'Unbekanntes Möbelstück.' end
    local p = getPlayer(src)
    if not p then return false end
    local npc = GlobalState.ds_moebelhaus or Config.Moebelhaus.npc.coords
    local imHaus = #(pedPos(src) - vec3(npc.x, npc.y, npc.z)) < 8.0
    if not imHaus and not liefern then return false, 'Im Möbelhaus kaufen oder mit Lieferung bestellen.' end
    local summe = k.preis * anzahl
    local gebuehr = imHaus and 0 or math.max(Config.Moebelhaus.liefergebuehrMin, math.floor(summe * Config.Moebelhaus.liefergebuehr))
    local gesamt = summe + gebuehr
    local konto = p.Functions.GetMoney('bank') >= gesamt and 'bank' or (p.Functions.GetMoney('cash') >= gesamt and 'cash' or nil)
    if not konto or not p.Functions.RemoveMoney(konto, gesamt, ('Möbel: %dx %s'):format(anzahl, k.label)) then return false, ('Nicht genug Geld (%s).'):format(money(gesamt)) end
    -- Bestellung für ein eigenes Objekt: kommt mit dem Lieferwagen an den Lieferpunkt (server/alltag.lua)
    local ziel = not imHaus and objekte[tonumber(immo) or 0]
    if ziel and hatSchluessel(src, ziel) and LieferungAnlegen then
        local minuten = LieferungAnlegen(src, ziel, key, anzahl)
        return true, ('%dx %s bestellt (%s inkl. %s Lieferung). Der Lieferwagen kommt in etwa %d Minuten zu %s.'):format(anzahl, k.label, money(gesamt), money(gebuehr), minuten, ziel.name)
    end
    lagerAendern(p.PlayerData.citizenid, key, anzahl)
    return true, ('%dx %s gekauft (%s%s). Liegt in „Meine Möbel“.'):format(anzahl, k.label, money(gesamt), gebuehr > 0 and (', inkl. ' .. money(gebuehr) .. ' Lieferung') or '')
end)

lib.callback.register('ds_immo:server:meinLager', function(src)
    local cid = cidOf(src)
    return MySQL.query.await('SELECT moebel AS `key`, anzahl FROM ds_immo_moebellager WHERE citizenid = ? AND anzahl > 0', { cid }) or {}
end)

---Liegt die Position im erlaubten Bereich?
local function imBereich(o, bereich, pos)
    if bereich == 'innen' then
        local v = Config.Vorlagen[o.vorlage]
        return v and #(vec3(pos.x, pos.y, pos.z) - v.mitte) <= v.radius + 2.0
    end
    return Grenze.enthaelt(o.garten, pos)
end

lib.callback.register('ds_immo:server:setzen', function(src, id, d)
    local o = objekte[tonumber(id) or 0]
    if not o or type(d) ~= 'table' or type(d.pos) ~= 'table' or type(d.rot) ~= 'table' then return false, 'Ungültig.' end
    if not darfEinrichten(src, o) then return false, 'Nur Bewohner mit Schlüssel dürfen einrichten.' end
    local bereich = d.bereich == 'garten' and 'garten' or 'innen'
    if bereich == 'innen' and drinnen[src] ~= o.id then return false, 'Du bist nicht im Objekt.' end
    if bereich == 'garten' and not Grenze.enthaelt(o.garten, pedPos(src), 15.0) then return false, 'Du bist nicht auf dem Grundstück.' end
    local pos = { x = tonumber(d.pos.x) or 0, y = tonumber(d.pos.y) or 0, z = tonumber(d.pos.z) or 0 }
    local rot = { x = clamp(tonumber(d.rot.x) or 0, -180, 180), y = clamp(tonumber(d.rot.y) or 0, -180, 180), z = (tonumber(d.rot.z) or 0) % 360 }
    if not imBereich(o, bereich, pos) then return false, bereich == 'garten' and 'Außerhalb des Grundstücks.' or 'Außerhalb der Wohnung.' end
    local mid = tonumber(d.id)
    if mid then
        -- verschieben
        local m = moebel[o.id] and moebel[o.id][mid]
        if not m then return false, 'Möbelstück nicht gefunden.' end
        if m.bereich ~= bereich then return false, 'Zwischen drinnen und draußen bitte über „Einlagern“.' end
        m.pos, m.rot = pos, rot
        MySQL.update.await('UPDATE ds_immo_moebel SET x = ?, y = ?, z = ?, rx = ?, ry = ?, rz = ? WHERE id = ?', { pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, mid })
        moebelGeaendert(o, bereich)
        return true, 'Verschoben.'
    end
    local k = KATALOG[d.key]
    if not k then return false, 'Unbekanntes Möbelstück.' end
    if bereich == 'garten' and not k.garten then return false, 'Das ist nichts für draußen.' end
    local v = Config.Vorlagen[o.vorlage]
    if bereich == 'innen' and v and not (v.shell and not v.moebliert) and not (Config.Moebliert.kategorien[k.kat] or Config.Moebliert.erlaubt[k.key]) then
        return false, 'Diese Wohnung ist möbliert – hier passen nur Deko und Kleinkram (Bilder, Pflanzen, Lampen, Technik, Tresor).'
    end
    local n = 0
    for _, m in pairs(moebel[o.id] or {}) do if m.bereich == bereich then n = n + 1 end end
    local max = Config.MaxMoebel[bereich] + (UpgradeMoebelBonus and UpgradeMoebelBonus(o, bereich) or 0)
    if n >= max then return false, ('Maximal %d Möbel %s (mehr Platz: Ausbau „Mehr Stellfläche“).'):format(max, bereich == 'innen' and 'drinnen' or 'im Garten') end
    local cid = cidOf(src)
    if lagerAnzahl(cid, k.key) < 1 then return false, 'Das hast du nicht in deinem Möbellager.' end
    lagerAendern(cid, k.key, -1)
    local newId = MySQL.insert.await('INSERT INTO ds_immo_moebel (immo_id, moebel, bereich, x, y, z, rx, ry, rz, von) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { o.id, k.key, bereich, pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, cid })
    moebel[o.id] = moebel[o.id] or {}
    local m = { id = newId, key = k.key, bereich = bereich, pos = pos, rot = rot, von = cid }
    moebel[o.id][newId] = m
    lagerRegistrieren(o, m)
    moebelGeaendert(o, bereich)
    return true, ('%s aufgestellt.'):format(k.label), newId
end)

lib.callback.register('ds_immo:server:einlagern', function(src, id, mid)
    local o = objekte[tonumber(id) or 0]
    local m = o and moebel[o.id] and moebel[o.id][tonumber(mid) or 0]
    if not m or not darfEinrichten(src, o) then return false, 'Nicht möglich.' end
    if KATALOG[m.key] and KATALOG[m.key].lager and not lagerLeer(m.id) then return false, 'Erst ausräumen – da ist noch etwas drin.' end
    moebel[o.id][m.id] = nil
    MySQL.query.await('DELETE FROM ds_immo_moebel WHERE id = ?', { m.id })
    local an = m.von or cidOf(src)
    lagerAendern(an, m.key, 1)
    moebelGeaendert(o, m.bereich)
    return true, an == cidOf(src) and 'In dein Möbellager gelegt.' or 'Ins Möbellager des Eigentümers gelegt.'
end)

---Bild-Link prüfen: nur https und Bilddateien bzw. bekannte Bilderdienste
local function bildOk(url)
    if type(url) ~= 'string' or #url > Config.Bild.maxLaenge or not url:match('^https://[%w%-%.]+%.[%a]+/') then return false end
    if url:find('[<>"\'%s]') then return false end
    local datei = url:lower():gsub('[%?#].*$', '')
    return datei:match('%.png$') or datei:match('%.jpe?g$') or datei:match('%.webp$') or datei:match('%.gif$')
        or url:match('^https://i%.imgur%.com/') or url:match('^https://cdn%.discordapp%.com/') or url:match('^https://media%.discordapp%.net/')
end

lib.callback.register('ds_immo:server:bild', function(src, id, mid, url)
    local o = objekte[tonumber(id) or 0]
    local m = o and moebel[o.id] and moebel[o.id][tonumber(mid) or 0]
    if not m or not darfEinrichten(src, o) or not (KATALOG[m.key] and KATALOG[m.key].bild) then return false, 'Nicht möglich.' end
    if url ~= '' and not bildOk(url) then return false, 'Bitte einen direkten https-Link zu einem Bild (.png, .jpg, .webp, .gif – z. B. i.imgur.com).' end
    m.daten = m.daten or {}
    m.daten.url = url ~= '' and url or nil -- PIN bleibt erhalten
    if not next(m.daten) then m.daten = nil end
    MySQL.update.await('UPDATE ds_immo_moebel SET daten = ? WHERE id = ?', { enc(m.daten), m.id })
    log(('%s setzt Bild in %s (#%d): %s'):format(charName(src), o.name, o.id, url ~= '' and url or '(leer)'), { source = src })
    moebelGeaendert(o, m.bereich)
    return true, url ~= '' and 'Bild aufgehängt.' or 'Bild entfernt.'
end)

lib.callback.register('ds_immo:server:lagerOeffnen', function(src, id, mid, pin)
    local o = objekte[tonumber(id) or 0]
    local m = o and moebel[o.id] and moebel[o.id][tonumber(mid) or 0]
    local k = m and KATALOG[m.key]
    if not k or not k.lager then return false end
    if m.bereich == 'innen' and drinnen[src] ~= o.id then return false end
    if m.bereich == 'garten' and #(pedPos(src) - vec3(m.pos.x, m.pos.y, m.pos.z)) > 4.0 then return false end
    if not (hatSchluessel(src, o) or tempZugang(src, o.id)) then return false, 'Das gehört dir nicht.' end
    if UpgradeLagerSperre then
        local ok, msg = UpgradeLagerSperre(src, o, m, pin)
        if not ok then return false, msg end
    end
    exports.ox_inventory:forceOpenInventory(src, 'stash', stashId(m.id))
    return true
end)

---------------------------------------------------------------------------
-- Makler / Admin: Objekte anlegen und bearbeiten
---------------------------------------------------------------------------

local function darfVerwalten(src) return istMakler(src) or istAdmin(src) end

lib.callback.register('ds_immo:server:anlegen', function(src, d)
    if not darfVerwalten(src) then return false, 'Nur Makler im Dienst.' end
    if type(d) ~= 'table' or not Config.Typen[d.typ] then return false, 'Typ wählen.' end
    if d.typ ~= 'garage' and not Config.Vorlagen[d.vorlage] then return false, 'Innenraum wählen.' end
    local name = type(d.name) == 'string' and d.name:sub(1, 100) or ''
    if #name < 3 then return false, 'Namen/Adresse angeben.' end
    local c = pedPos(src)
    local tuer = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    local preis, miete = math.max(0, math.floor(tonumber(d.preis) or 0)), math.max(0, math.floor(tonumber(d.miete) or 0))
    local garage = d.typ == 'garage' and { coords = tuer, spawn = tuer } or nil
    local id = MySQL.insert.await('INSERT INTO ds_immobilien (name, typ, vorlage, tuer, garage, preis, miete) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { name, d.typ, d.typ ~= 'garage' and d.vorlage or nil, enc(tuer), enc(garage), preis, miete })
    local o = zeileZuObjekt(MySQL.single.await('SELECT * FROM ds_immobilien WHERE id = ?', { id }))
    objekte[id] = o
    garageRegistrieren(o)
    senden(o)
    log(('%s legt Immobilie #%d an: %s (%s)'):format(charName(src), id, name, d.typ), { source = src })
    return true, ('Objekt #%d „%s“ angelegt. Tür = deine Position.'):format(id, name), id
end)

lib.callback.register('ds_immo:server:bearbeiten', function(src, id, feld, wert)
    local o = objekte[tonumber(id) or 0]
    if not o or not darfVerwalten(src) then return false, 'Nicht erlaubt.' end
    local c = pedPos(src)
    local hier = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    -- Garage/Ausparkplatz/Garten müssen zum Grundstück gehören (max. 150 m von der Tür)
    if (feld == 'garage' or feld == 'garagenSpawn' or feld == 'garten' or feld == 'schild') and o.tuer and feld ~= 'tuer'
        and #(vec3(c.x, c.y, c.z) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 150.0 and o.typ ~= 'garage' then
        return false, 'Zu weit von der Tür entfernt (max. 150 m).'
    end
    if feld == 'preis' or feld == 'miete' then
        o[feld] = math.max(0, math.floor(tonumber(wert) or 0))
    elseif feld == 'name' and type(wert) == 'string' and #wert >= 3 then
        o.name = wert:sub(1, 100)
    elseif feld == 'tuer' then
        o.tuer = hier
    elseif feld == 'garage' then
        o.garage = o.garage or {}
        o.garage.coords = hier
        o.garage.spawn = o.garage.spawn or hier
    elseif feld == 'garagenSpawn' then
        if not o.garage then return false, 'Erst den Garagen-Punkt setzen.' end
        local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
        if veh ~= 0 then local vc = GetEntityCoords(veh) hier = { x = vc.x, y = vc.y, z = vc.z, w = GetEntityHeading(veh) } end
        o.garage.spawn = hier
    elseif feld == 'stellplaetze' then
        if not o.garage then return false, 'Erst den Garagen-Punkt setzen.' end
        o.garage.plaetze = clamp(math.floor(tonumber(wert) or 1), 1, 20)
    elseif feld == 'garageEntfernen' then
        o.garage = nil
    elseif feld == 'schild' then
        -- „Zu verkaufen“-Schild (steht nur, solange das Objekt frei ist)
        o.grundstueck = o.grundstueck or {}
        o.grundstueck.schild = hier
    elseif feld == 'schildEntfernen' then
        if o.grundstueck then o.grundstueck.schild = nil end
    elseif feld == 'garten' then
        -- Grundstücksgrenze: wert = Liste der Ecken (server/grundstueck.lua prüft)
        local g, fehler = GrenzePruefen(o, wert)
        if not g then return false, fehler end
        o.garten = g
    elseif feld == 'gartenEntfernen' then
        if ImmoToreEntfernen then ImmoToreEntfernen(o) end -- Tore gehören zum Grundstück (ox_doorlock-Türen löschen)
        o.garten = nil
    else
        return false, 'Unbekanntes Feld.'
    end
    speichern(o)
    garageRegistrieren(o)
    senden(o)
    return true, 'Gespeichert.'
end)

lib.callback.register('ds_immo:server:loeschen', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o or not darfVerwalten(src) then return false, 'Nicht erlaubt.' end
    if o.besitzer then return false, 'Nur freie Objekte können gelöscht werden.' end
    if ImmoToreEntfernen then ImmoToreEntfernen(o) end
    objekte[o.id] = nil
    garageRegistrieren(o)
    MySQL.query.await('DELETE FROM ds_immobilien WHERE id = ?', { o.id })
    MySQL.query.await('DELETE FROM ds_immo_moebel WHERE immo_id = ?', { o.id })
    TriggerClientEvent('ds_immo:client:entfernt', -1, o.id)
    log(('%s löscht Immobilie #%d (%s)'):format(charName(src), o.id, o.name), { source = src })
    return true, 'Objekt gelöscht.'
end)

lib.callback.register('ds_immo:server:maklerListe', function(src)
    if not darfVerwalten(src) then return end
    local list = {}
    for _, o in pairs(objekte) do
        list[#list + 1] = { id = o.id, name = o.name, typ = o.typ, preis = o.preis, miete = o.miete, frei = o.besitzer == nil,
            besitzer = o.besitzerName, art = o.art, tuer = o.tuer, garage = o.garage ~= nil, garten = o.garten ~= nil, adresse = adresseVon(o) }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

-- Innen-Ausgang einer Vorlage setzen (Admin, im Objekt an der Innentür stehen)
lib.addCommand('immo_ausgang', { help = 'Immobilien: Eingang/Ausgang dieses Innenraums hier setzen (Admin)' }, function(src)
    if not istAdmin(src) then return notify(src, 'Nur für Admins.', 'error') end
    local id = drinnen[src]
    local o = id and objekte[id]
    if not o then return notify(src, 'Stell dich in einem Objekt an die Innentür.', 'error') end
    local c = pedPos(src)
    local a = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    ausgaenge[o.vorlage] = a
    MySQL.query.await('INSERT INTO ds_immo_vorlagen (vorlage, ausgang) VALUES (?, ?) ON DUPLICATE KEY UPDATE ausgang = VALUES(ausgang)', { o.vorlage, enc(a) })
    TriggerClientEvent('ds_immo:client:ausgang', -1, o.vorlage, a)
    notify(src, ('Ausgang für „%s“ gesetzt.'):format(Config.Vorlagen[o.vorlage].label), 'success')
end)

lib.callback.register('ds_immo:server:ausgaenge', function() return ausgaenge end)

---------------------------------------------------------------------------
-- Eingebaute Ausstattung je Innenraum-Vorlage (Kleiderschrank, Schrank, Kühlschrank)
---------------------------------------------------------------------------

local function ausstattungSpeichern(vorlage, liste)
    local alle = GlobalState.ds_immo_ausstattung or {}
    alle[vorlage] = liste
    GlobalState.ds_immo_ausstattung = alle
    MySQL.query.await('INSERT INTO ds_immo_vorlagen (vorlage, ausstattung) VALUES (?, ?) ON DUPLICATE KEY UPDATE ausstattung = VALUES(ausstattung)', { vorlage, enc(liste) })
end

-- Team: im Objekt vor das Möbelstück stellen, Typ wählen
lib.callback.register('ds_immo:server:ausstattung', function(src, aktion, wert)
    if not darfVerwalten(src) then return false, 'Nur Makler im Dienst oder Admins.' end
    local o = drinnen[src] and objekte[drinnen[src]]
    if not o or not o.vorlage then return false, 'Nur in einem Innenraum möglich.' end
    local liste = table.clone((GlobalState.ds_immo_ausstattung or {})[o.vorlage] or {})
    local c = pedPos(src)
    if aktion == 'setzen' then
        if not Config.Ausstattung[wert] then return false end
        local id = 1
        for _, p in ipairs(liste) do id = math.max(id, (p.id or 0) + 1) end
        liste[#liste + 1] = { id = id, typ = wert, x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
        ausstattungSpeichern(o.vorlage, liste)
        return true, ('%s für alle „%s“ gesetzt.'):format(Config.Ausstattung[wert].label, Config.Vorlagen[o.vorlage].label)
    elseif aktion == 'entfernen' then
        for i, p in ipairs(liste) do
            if p.id == tonumber(wert) then table.remove(liste, i) ausstattungSpeichern(o.vorlage, liste) return true, 'Entfernt.' end
        end
    end
    return false, 'Nicht gefunden.'
end)

-- Bewohner: Einbau-Schrank öffnen (eigenes Lager je Besitzer)
lib.callback.register('ds_immo:server:einbauOeffnen', function(src, pid)
    local o = drinnen[src] and objekte[drinnen[src]]
    if not o or not o.vorlage then return false end
    if not (hatSchluessel(src, o) or tempZugang(src, o.id)) then return false, 'Das gehört dir nicht.' end
    for _, p in ipairs(((GlobalState.ds_immo_ausstattung or {})[o.vorlage]) or {}) do
        if p.id == tonumber(pid) then
            local t = Config.Ausstattung[p.typ]
            if not t or not t.lager then return false end
            if #(pedPos(src) - vec3(p.x, p.y, p.z)) > 3.0 then return false, 'Zu weit entfernt.' end
            local stash = ('immo_e%d_%d_%s'):format(o.id, p.id, bewohnerCid(o) or 'frei')
            exports.ox_inventory:RegisterStash(stash, ('%s – %s'):format(t.label, o.name), t.lager.slots, t.lager.gewicht, false, { ['__ds_immo'] = 99 })
            exports.ox_inventory:forceOpenInventory(src, 'stash', stash)
            return true
        end
    end
    return false
end)

---------------------------------------------------------------------------
-- Innenarchitekt: Stil eines Penthauses ändern (erste Gestaltung kostenlos)
---------------------------------------------------------------------------

local STILE = {}
for _, st in ipairs(Config.Stile) do STILE[st.key] = st.label end

lib.callback.register('ds_immo:server:stilAendern', function(src, stil)
    local o = drinnen[src] and objekte[drinnen[src]]
    local v = o and Config.Vorlagen[o.vorlage]
    if not v or not v.stile then return false, 'Hier gibt es keine Stile.' end
    if not istBesitzer(src, o) then return false, 'Nur der Besitzer kann umgestalten.' end
    if not STILE[stil] then return false end
    if o.stil == stil then return false, 'Dieser Stil ist schon eingerichtet.' end
    local preis = o.stil and Config.Innenarchitekt.preis or 0
    if preis > 0 then
        if not bankAbbuchen(src, preis, ('Innenarchitekt %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(preis)) end
        firmenkonto(preis, ('Innenarchitekt %s'):format(o.name), charName(src))
    end
    o.stil = stil
    MySQL.update.await('UPDATE ds_immobilien SET stil = ? WHERE id = ?', { stil, o.id })
    for ziel in pairs(insassen[o.id] or {}) do TriggerClientEvent('ds_immo:client:stil', ziel, o.id, stil) end
    log(('%s gestaltet %s (#%d) um: %s (%s)'):format(charName(src), o.name, o.id, STILE[stil], money(preis)), { source = src })
    return true, preis > 0 and ('Umgestaltet: %s (%s).'):format(STILE[stil], money(preis)) or ('Eingerichtet im Stil „%s“.'):format(STILE[stil])
end)

---------------------------------------------------------------------------
-- Möbelhaus-Standort (Admin: /moebelhaus an der gewünschten Stelle)
---------------------------------------------------------------------------

do
    local ok, ort = pcall(json.decode, GetResourceKvpString('moebelhaus') or '')
    GlobalState.ds_moebelhaus = ok and type(ort) == 'table' and ort or nil
end

lib.addCommand('moebelhaus', { help = 'Immobilien: Möbelhaus-Verkäufer hier hinstellen (Admin)' }, function(src)
    if not istAdmin(src) then return notify(src, 'Nur für Admins.', 'error') end
    local c = pedPos(src)
    local ort = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
    SetResourceKvp('moebelhaus', json.encode(ort))
    GlobalState.ds_moebelhaus = ort
    notify(src, 'Möbelhaus-Verkäufer steht jetzt hier.', 'success')
end)

---------------------------------------------------------------------------
-- Einbruch
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:einbruchStart', function(src, id, item)
    local o = objekte[tonumber(id) or 0]
    if not o or not o.besitzer or not o.abgeschlossen or not Config.Einbruch.items[item] then return false end
    if (exports.ox_inventory:Search(src, 'count', item) or 0) < 1 then return false end
    if #(pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 3.0 then return false end
    einbruchStart[src] = { id = o.id, item = item, zeit = os.time() }
    return true, Config.Einbruch.items[item]
end)

local function alarmAusloesen(o, src, sicher)
    local hatAlarm = false
    for _, m in pairs(moebel[o.id] or {}) do if KATALOG[m.key] and KATALOG[m.key].alarm then hatAlarm = true break end end
    if not hatAlarm and not sicher and math.random() > Config.Einbruch.nachbarChance then return end
    if started('ds_police') then
        exports.ds_police:AddDispatch({
            type = 'einbruch',
            title = hatAlarm and 'Alarmanlage ausgelöst' or 'Verdächtige Person an Haustür',
            text = hatAlarm and 'Einbruchalarm' or 'Nachbar meldet einen Einbruchsversuch',
            caller = hatAlarm and 'Alarmanlage' or 'Nachbar', phone = '',
            street = adresseVon(o) or o.name, coords = vec3(o.tuer.x, o.tuer.y, o.tuer.z),
        })
    end
    local besitzer = o.besitzer and exports.qbx_core:GetPlayerByCitizenId(o.besitzer)
    if besitzer and hatAlarm then notify(besitzer.PlayerData.source, ('ALARM: Einbruch in %s!'):format(o.name), 'error', 'Alarmanlage') end
end
AlarmAusloesenExtern = alarmAusloesen -- server/einbruch.lua (Tresor aufbohren)

lib.callback.register('ds_immo:server:einbruch', function(src, erfolg)
    local e = einbruchStart[src]
    einbruchStart[src] = nil
    local o = e and objekte[e.id]
    if not o or os.time() - e.zeit < 4 then return false end
    if not erfolg then
        if math.random() < Config.Einbruch.bruchChance then
            exports.ox_inventory:RemoveItem(src, e.item, 1)
            alarmAusloesen(o, src, false)
            return false, 'Der Dietrich ist abgebrochen.'
        end
        return false, 'Das Schloss hält.'
    end
    zugang[o.id] = zugang[o.id] or {}
    zugang[o.id][src] = os.time() + Config.Einbruch.dauerSek
    alarmAusloesen(o, src, false)
    log(('%s bricht in %s (#%d) ein'):format(charName(src), o.name, o.id), { source = src })
    return true, 'Die Tür ist offen.'
end)

---------------------------------------------------------------------------
-- Laufende Kosten (wöchentlich): Grundsteuer + Nebenkosten bzw. Miete + Nebenkosten
---------------------------------------------------------------------------

---Gutschrift eines Kostenpostens an den Empfänger
local function postenBuchen(p, von)
    if p.an == 'firma' then firmenkonto(p.betrag, p.text, von) else staatskasse(p.betrag, p.text, von) end
end

---Eigentümer bzw. Firmenmieter: Grundsteuer oder Miete, dazu Grundgebühren und Versorgung, wenn er selbst dort wohnt
---(bei Vermietung zahlt der Mieter Grundgebühren und Versorgung in seinem eigenen Rhythmus, siehe server/verwaltung.lua)
local function abrechnen(o, jetzt)
    local posten = {}
    if o.art == 'miete' then posten[#posten + 1] = { text = ('Miete %s'):format(o.name), betrag = o.miete, an = 'firma' }
    else posten[#posten + 1] = { text = ('Grundsteuer %s'):format(o.name), betrag = grundsteuer(o), an = 'staat' } end
    if not o.vermietung then
        posten[#posten + 1] = { text = ('Grundgebühren %s'):format(o.name), betrag = nebenkosten(o), an = 'staat' }
        local v = VersorgungAbrechnen and VersorgungAbrechnen(o, jetzt)
        if v and v.betrag > 0 then posten[#posten + 1] = { text = v.text, betrag = v.betrag, an = 'staat' } end
    end
    local summe = 0
    for _, p in ipairs(posten) do summe = summe + p.betrag end
    local offen = (o.versorgung or {}).offen or 0
    local betrag = summe + offen
    local text = o.art == 'miete' and ('Miete + Nebenkosten %s'):format(o.name) or (o.vermietung and ('Grundsteuer %s'):format(o.name) or ('Grundsteuer + Nebenkosten %s'):format(o.name))
    local aufstellung = {}
    for _, p in ipairs(posten) do aufstellung[#aufstellung + 1] = ('- %s: %s'):format(p.text, money(p.betrag)) end
    if offen > 0 then aufstellung[#aufstellung + 1] = ('- Rückstand aus Vorwochen: %s'):format(money(offen)) end
    local absender = o.art == 'miete' and 'Hausverwaltung Los Santos' or 'Stadt Los Santos – Steueramt'
    local bank = exports.qbx_core:GetMoney(o.besitzer, 'bank') or 0
    local online = exports.qbx_core:GetPlayerByCitizenId(o.besitzer)
    o.faellig = o.faellig + Config.Kosten.intervallTage * 86400
    o.versorgung = o.versorgung or {}
    if betrag <= 0 or (bank >= betrag and exports.qbx_core:RemoveMoney(o.besitzer, 'bank', betrag, text)) then
        for _, p in ipairs(posten) do postenBuchen(p, o.besitzerName) end
        if offen > 0 then postenBuchen({ text = ('Rückstand %s'):format(o.name), betrag = offen, an = o.art == 'miete' and 'firma' or 'staat' }, o.besitzerName) end
        o.rueckstand, o.versorgung.offen = 0, 0
        if online then notify(online.PlayerData.source, ('%s abgebucht: %s'):format(text, money(betrag))) end
        mail(o.besitzer, absender, ('Abrechnung %s'):format(o.name),
            ('Guten Tag,\n\nfür %s wurden %s von Ihrem Konto abgebucht:\n\n%s\n\nNächste Abbuchung: %s\n\nMit freundlichen Grüßen'):format(o.name, money(betrag),
                table.concat(aufstellung, '\n'), os.date('%d.%m.%Y', o.faellig)))
        speichern(o)
        senden(o)
        return
    end
    o.rueckstand = o.rueckstand + 1
    o.versorgung.offen = offen + summe
    if online then notify(online.PlayerData.source, ('%s konnte nicht abgebucht werden (%s). Rückstand: %d Woche(n).'):format(text, money(betrag), o.rueckstand), 'error') end
    local grenze = o.art == 'miete' and Config.Kosten.rueckstandKuendigung or Config.Kosten.rueckstandPfaendung
    mail(o.besitzer, absender, ('Zahlungserinnerung %s'):format(o.name),
        ('Guten Tag,\n\n%s über %s konnte nicht von Ihrem Konto abgebucht werden:\n\n%s\n\nRückstand: %d Woche(n). Bitte sorgen Sie für ausreichende Deckung oder zahlen Sie über „Meine Immobilien“ nach. Ab %d Wochen Rückstand droht %s.%s\n\nMit freundlichen Grüßen'):format(
            text, money(betrag), table.concat(aufstellung, '\n'), o.rueckstand, grenze, o.art == 'miete' and 'die fristlose Kündigung' or 'die Zwangsversteigerung',
            not o.vermietung and o.rueckstand >= Config.Versorgung.sperreAb and '\n\nDie Stadtwerke haben Strom und Wasser gesperrt.' or ''))
    if o.art == 'miete' and o.rueckstand >= Config.Kosten.rueckstandKuendigung then
        mail(o.besitzer, 'Hausverwaltung Los Santos', ('Fristlose Kündigung %s'):format(o.name),
            ('Guten Tag,\n\nwegen eines Mietrückstands von %d Wochen kündigen wir das Mietverhältnis für %s fristlos.\n\nIhre Möbel wurden ins Möbellager gebracht.\n\nMit freundlichen Grüßen\nHausverwaltung Los Santos'):format(o.rueckstand, o.name))
        freigeben(o, 'Kündigung wegen Mietrückstand')
        if online then notify(online.PlayerData.source, ('Fristlose Kündigung: %s. Deine Möbel sind im Möbellager.'):format(o.name), 'error') end
    elseif o.art == 'kauf' and o.rueckstand >= Config.Kosten.rueckstandPfaendung then
        local alt = o.besitzer
        local erloes = math.max(0, math.floor(o.preis * 0.6) - o.versorgung.offen)
        local rest = HypothekRest and HypothekRest(o) or 0
        local abgeloest = math.min(rest, erloes)
        if rest > 0 then HypothekAbloesen(o, abgeloest, 'Zwangsversteigerung') end
        erloes = erloes - abgeloest
        mail(alt, 'Amtsgericht Los Santos', ('Zwangsversteigerung %s'):format(o.name),
            ('Guten Tag,\n\nwegen offener Grundsteuer und Nebenkosten (%d Wochen Rückstand) wurde %s zwangsversteigert.\n\nErlös nach Abzug der Rückstände%s: %s (wird Ihrem Konto gutgeschrieben).\n\nAmtsgericht Los Santos'):format(
                o.rueckstand, o.name, abgeloest > 0 and ' und der Hypothek' or '', money(erloes)))
        freigeben(o, 'Zwangsversteigerung')
        if erloes > 0 then exports.qbx_core:AddMoney(alt, 'bank', erloes, ('Erlös Zwangsversteigerung %s'):format(o.name)) end
    else
        speichern(o)
        senden(o) -- Sperre von Strom/Wasser an die Clients
    end
end

local function kostenPruefen()
    local jetzt = os.time()
    for _, o in pairs(objekte) do
        if o.vermietung and VermietungPruefen then VermietungPruefen(o, jetzt) end
        if objekte[o.id] and o.besitzer and o.hypothek and HypothekPruefen then HypothekPruefen(o) end
        if objekte[o.id] and o.besitzer and o.faellig > 0 and o.faellig <= jetzt then abrechnen(o, jetzt) end
    end
end

CreateThread(function()
    while not geladen do Wait(1000) end
    while true do
        kostenPruefen()
        Wait(30 * 60 * 1000)
    end
end)

-- Für ds_firmen (Firmensitz in einer Immobilie): in welchem Objekt ist der Spieler, wem gehört es
exports('Drinnen', function(src) return drinnen[src] end)
exports('Objekt', function(id)
    local o = objekte[tonumber(id) or 0]
    return o and { id = o.id, name = o.name, adresse = adresseVon(o), besitzer = o.besitzer, art = o.art } or nil
end)

-- Für ds_aufzug (Etage gehört zu einer Immobilie): Schlüssel/Besitzer des Spielers
exports('Zugang', function(src, id)
    local o = objekte[tonumber(id) or 0]
    if not o then return nil end
    return { name = o.name, schluessel = hatSchluessel(src, o), besitzer = istBesitzer(src, o) }
end)

exports('GetObjekte', function(citizenid)
    local list = {}
    for _, o in pairs(objekte) do if o.besitzer == citizenid then list[#list + 1] = oeffentlich(o) end end
    return list
end)

---------------------------------------------------------------------------
-- Möbelpakete aus [mlo]/[dlc] melden sich bei qs-housing an (exports['qs-housing']:AddFurniture). qs-housing läuft nicht,
-- daher beantwortet ds_immobilien diesen Export: Möbel kommen in den Katalog (Server + alle Clients über GlobalState).
-- Wichtig: ds_immobilien muss vor den Paketen starten (server.cfg).
---------------------------------------------------------------------------

local zusatz = {}

local function moebelHinzufuegen(liste)
    local neu = {}
    for _, e in ipairs(liste) do
        if not KATALOG[e.key] then
            KATALOG[e.key] = e
            Config.Moebel[#Config.Moebel + 1] = e
            zusatz[#zusatz + 1] = e
            neu[e.key] = true
        end
    end
    if not next(neu) then return end
    GlobalState.ds_immo_zusatz = zusatz
    -- schon aufgestellte Lager-Möbel dieser Pakete registrieren (beim Laden war der Katalogeintrag noch unbekannt)
    for id, list in pairs(moebel) do
        for _, m in pairs(list) do if neu[m.key] and objekte[id] then lagerRegistrieren(objekte[id], m) end end
    end
end

AddEventHandler('__cfx_export_qs-housing_AddFurniture', function(setCB)
    setCB(function(cat, item)
        local ok, err = pcall(function() moebelHinzufuegen(QuasarUmwandeln(cat, item, nil, QuasarBildPfad(item and item.img))) end)
        if not ok then print(('[ds_immobilien] AddFurniture (%s): %s'):format(tostring(cat), err)) end
    end)
end)

-- Weitere qs-housing-Aufrufe der Pakete ohne Wirkung beantworten
for _, name in ipairs({ 'GetFurniture', 'RemoveFurniture' }) do
    AddEventHandler(('__cfx_export_qs-housing_%s'):format(name), function(setCB) setCB(function() return nil end) end)
end

-- Für server/grundstueck.lua (Grenze, Tore, ausgeblendete Objekte)
ImmoIntern = {
    objekte = objekte, speichern = speichern, senden = senden, pedPos = pedPos, notify = notify, log = log, charName = charName,
    istBesitzer = istBesitzer, hatSchluessel = hatSchluessel, darfVerwalten = darfVerwalten,
    -- für server/verwaltung.lua
    schluessel = schluessel, insassen = insassen, drinnen = drinnen, cidOf = cidOf, getPlayer = getPlayer, money = money, mail = mail,
    istBewohner = istBewohner, bewohnerCid = bewohnerCid, anzahlObjekte = anzahlObjekte, angebotSenden = angebotSenden,
    spielerInNaehe = spielerInNaehe, bankAbbuchen = bankAbbuchen, staatskasse = staatskasse, firmenkonto = firmenkonto,
    moebelZurueck = moebelZurueck, rausSetzen = rausSetzen, nebenkosten = nebenkosten, grundsteuer = grundsteuer, adresseVon = adresseVon,
    started = started, uebergeben = uebergeben, freigeben = freigeben, istMakler = istMakler, istAdmin = istAdmin, moebelZurueckAlle = moebelZurueck, rausSetzenAlle = rausSetzen,
    moebel = moebel, KATALOG = KATALOG, moebelGeaendert = moebelGeaendert, lagerLeer = lagerLeer, lagerAendern = lagerAendern, stashId = stashId, tempZugang = tempZugang, darfBetreten = darfBetreten, firmenkontoBuchen = firmenkonto,
}
