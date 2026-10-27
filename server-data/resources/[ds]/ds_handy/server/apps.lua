-- App Store und Apps: Laden/Löschen (Datenvolumen oder WLAN), Notizen, Kalender, Wecker, Datenverbrauch der Apps.
-- Nutzt die Hilfsfunktionen aus server/main.lua (globale Tabelle Handy).

local APPS = {}
for _, a in ipairs(Config.Apps) do APPS[a.key] = a end

---Installierte Apps des Geräts: { [key] = Installationszeit }
local function apps(g)
    if type(g.einstellungen.apps) ~= 'table' then g.einstellungen.apps = {} end
    return g.einstellungen.apps
end

---Entsperrtes Gerät mit installierter App (sonst nil + Grund)
local function mitApp(src, key)
    local item, meta, g = Handy.sitzung(src)
    if not item then return nil, 'Handy gesperrt.' end
    if key and not apps(g)[key] then return nil, ('%s ist nicht installiert.'):format(APPS[key] and APPS[key].name or key) end
    return item, meta, g
end

---Internet für eine App: WLAN kostenlos, sonst Netz + Datenvolumen. Verbraucht mb sofort.
---@return boolean, string?
local function internet(src, meta, g, mb, app)
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local stufe, wlan = Handy.netz(src)
    if wlan then return true end
    local s, fehler = Handy.simVon(meta)
    if not s then return false, fehler end
    if stufe == 0 then return false, 'Kein Netz.' end
    if not Handy.datenVerfuegbar(s, mb) then return false, 'Kein Datenvolumen. Buche ein Datenpaket unter Einstellungen → Mobilfunk.' end
    if mb > 0 then Handy.datenVerbrauchen(s, mb, app) end
    return true
end

---------------------------------------------------------------------------
-- App Store
---------------------------------------------------------------------------

-- Download-Geschwindigkeit in MB/s: WLAN, sonst nach Signalstufe 1–4 (LTE … 5G)
local TEMPO = { wlan = 20, [1] = 1, [2] = 3, [3] = 8, [4] = 15 }
local laden = {} -- [src] = { key, imei, ab, dauer }

lib.callback.register('ds_handy:server:appLaden', function(src, key)
    local item, meta, g = mitApp(src)
    local a = APPS[key]
    if not item or not a then return false, 'App nicht gefunden.' end
    if apps(g)[key] then return false, 'Bereits installiert.' end
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local stufe, wlan = Handy.netz(src)
    if not wlan then
        local s, fehler = Handy.simVon(meta)
        if not s then return false, fehler end
        if stufe == 0 then return false, 'Kein Netz.' end
        if not Handy.datenVerfuegbar(s, a.groesse) then
            return false, ('Nicht genug Datenvolumen für %s (%d MB). Lade die App zu Hause über WLAN oder buche ein Datenpaket.'):format(a.name, a.groesse)
        end
    end
    local dauer = math.max(1500, math.floor(a.groesse / (wlan and TEMPO.wlan or TEMPO[stufe]) * 1000))
    laden[src] = { key = key, imei = meta.imei, ab = GetGameTimer(), dauer = dauer }
    return true, dauer, wlan
end)

lib.callback.register('ds_handy:server:appFertig', function(src, key)
    local l = laden[src]
    laden[src] = nil
    local item, meta, g = mitApp(src)
    if not item or not l or l.key ~= key or l.imei ~= meta.imei then return false, 'Download abgebrochen.' end
    if GetGameTimer() < l.ab + l.dauer - 1000 then return false, 'Download abgebrochen.' end
    local a = APPS[key]
    local ok, fehler = internet(src, meta, g, a.groesse, 'App Store')
    if not ok then return false, ('Download abgebrochen: %s'):format(fehler) end
    apps(g)[key] = os.time()
    Handy.geraetSpeichern(g)
    local s = meta.sim and Handy.sims[meta.sim]
    return true, Handy.simInfo(s)
end)

lib.callback.register('ds_handy:server:appLoeschen', function(src, key)
    local item, meta, g = mitApp(src)
    if not item or not APPS[key] then return false end
    apps(g)[key] = nil
    if key == 'uhr' then g.einstellungen.wecker = nil end
    Handy.geraetSpeichern(g)
    return true
end)

-- Datenverbrauch einer App je Aufruf (Config.AppDaten), z. B. Wetter
lib.callback.register('ds_handy:server:appDaten', function(src, key)
    local item, meta, g = mitApp(src, key)
    if not item then return false, meta end
    return internet(src, meta, g, Config.AppDaten[key] or 0, APPS[key].name)
end)

AddEventHandler('playerDropped', function() laden[source] = nil end)

---------------------------------------------------------------------------
-- Datenbank: Notizen und Termine (im iFruit-Konto, bleiben beim Löschen der App erhalten)
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_notizen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `text` text NOT NULL,
            `geaendert` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_termine` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `titel` varchar(80) NOT NULL,
            `ort` varchar(80) DEFAULT NULL,
            `beginn` int(11) NOT NULL,
            `erinnerung` int(11) NOT NULL DEFAULT 0,
            `erinnert` tinyint(1) NOT NULL DEFAULT 0,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`),
            KEY `beginn` (`beginn`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

---------------------------------------------------------------------------
-- Notizen
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:notizen', function(src)
    local item, _, g = mitApp(src, 'notizen')
    if not item then return {} end
    return MySQL.query.await('SELECT id, text, geaendert FROM ds_handy_notizen WHERE konto = ? ORDER BY geaendert DESC LIMIT 200', { g.konto }) or {}
end)

lib.callback.register('ds_handy:server:notiz', function(src, d)
    local item, _, g = mitApp(src, 'notizen')
    if not item or type(d) ~= 'table' then return false end
    local id = tonumber(d.id)
    if d.loeschen then
        MySQL.update.await('DELETE FROM ds_handy_notizen WHERE id = ? AND konto = ?', { id, g.konto })
        return true
    end
    local text = tostring(d.text or ''):sub(1, 5000)
    local jetzt = os.time()
    if not text:find('%S') then
        if id then MySQL.update.await('DELETE FROM ds_handy_notizen WHERE id = ? AND konto = ?', { id, g.konto }) end
        return true
    end
    if id then
        MySQL.update.await('UPDATE ds_handy_notizen SET text = ?, geaendert = ? WHERE id = ? AND konto = ?', { text, jetzt, id, g.konto })
    else
        local anzahl = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_notizen WHERE konto = ?', { g.konto }) or 0
        if anzahl >= 200 then return false, 'Maximal 200 Notizen.' end
        id = MySQL.insert.await('INSERT INTO ds_handy_notizen (konto, text, geaendert) VALUES (?, ?, ?)', { g.konto, text, jetzt })
    end
    return true, id, jetzt
end)

---------------------------------------------------------------------------
-- Kalender (echte Uhrzeit, damit Termine wie „Gerichtstermin Samstag 20 Uhr“ planbar sind)
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:termine', function(src)
    local item, _, g = mitApp(src, 'kalender')
    if not item then return {} end
    return MySQL.query.await('SELECT id, titel, ort, beginn, erinnerung FROM ds_handy_termine WHERE konto = ? AND beginn > ? ORDER BY beginn LIMIT 300',
        { g.konto, os.time() - 60 * 86400 }) or {}
end)

local ERINNERUNG = { [0] = true, [5] = true, [15] = true, [30] = true, [60] = true, [120] = true, [1440] = true }

lib.callback.register('ds_handy:server:termin', function(src, d)
    local item, _, g = mitApp(src, 'kalender')
    if not item or type(d) ~= 'table' then return false end
    local id = tonumber(d.id)
    if d.loeschen then
        MySQL.update.await('DELETE FROM ds_handy_termine WHERE id = ? AND konto = ?', { id, g.konto })
        return true
    end
    local titel = tostring(d.titel or ''):sub(1, 80)
    local ort = d.ort and tostring(d.ort):sub(1, 80) or nil
    local beginn = math.floor(tonumber(d.beginn) or 0)
    local erinnerung = ERINNERUNG[tonumber(d.erinnerung)] and tonumber(d.erinnerung) or 0
    if not titel:find('%S') then return false, 'Titel fehlt.' end
    if beginn < os.time() - 86400 or beginn > os.time() + 2 * 365 * 86400 then return false, 'Ungültiges Datum.' end
    if id then
        MySQL.update.await('UPDATE ds_handy_termine SET titel = ?, ort = ?, beginn = ?, erinnerung = ?, erinnert = 0 WHERE id = ? AND konto = ?',
            { titel, ort, beginn, erinnerung, id, g.konto })
    else
        local anzahl = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_termine WHERE konto = ? AND beginn > ?', { g.konto, os.time() }) or 0
        if anzahl >= 100 then return false, 'Maximal 100 anstehende Termine.' end
        id = MySQL.insert.await('INSERT INTO ds_handy_termine (konto, titel, ort, beginn, erinnerung) VALUES (?, ?, ?, ?, ?)', { g.konto, titel, ort, beginn, erinnerung })
    end
    return true, id
end)

---Spieler mit eingeschaltetem Handy dieses iFruit-Kontos und installierter App
local function geraetMitApp(konto, key)
    local p = exports.qbx_core:GetPlayerByCitizenId(konto)
    if not p then return end
    local src = p.PlayerData.source
    for _, h in ipairs(Handy.handysVon(src)) do
        local g = Handy.geraet(h.metadata.imei)
        if g.konto == konto and apps(g)[key] and (h.metadata.akku or 100) > 0 then return src, g end
    end
end

-- Erinnerungen (alle 30 s)
CreateThread(function()
    while true do
        Wait(30000)
        local jetzt = os.time()
        local faellig = MySQL.query.await('SELECT id, konto, titel, ort, beginn, erinnerung FROM ds_handy_termine WHERE erinnert = 0 AND erinnerung > 0 AND beginn - erinnerung * 60 <= ? AND beginn > ?',
            { jetzt, jetzt - 3600 }) or {}
        for _, t in ipairs(faellig) do
            local src, g = geraetMitApp(t.konto, 'kalender')
            if src then
                local min = math.max(0, math.floor((t.beginn - jetzt) / 60 + 0.5))
                local wann = min == 0 and 'jetzt' or min < 60 and ('in %d Min.'):format(min) or min < 1440 and ('in %d Std.'):format(math.floor(min / 60 + 0.5)) or 'morgen'
                TriggerClientEvent('ds_handy:client:mitteilung', src, {
                    app = 'kalender', titel = t.titel, text = ('%s%s'):format(wann, t.ort and (' · ' .. t.ort) or ''),
                    stumm = g.einstellungen.lautlos or g.einstellungen.nichtStoeren,
                })
                MySQL.update('UPDATE ds_handy_termine SET erinnert = 1 WHERE id = ?', { t.id })
            elseif t.beginn <= jetzt then
                MySQL.update('UPDATE ds_handy_termine SET erinnert = 1 WHERE id = ?', { t.id }) -- verpasst (Handy aus oder offline)
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Uhr: Wecker (Spielzeit wie die Uhr im Handy), am Gerät gespeichert
---------------------------------------------------------------------------

local function weckerPruefen(liste)
    if type(liste) ~= 'table' then return {} end
    local out = {}
    for i = 1, math.min(10, #liste) do
        local w = liste[i]
        if type(w) == 'table' then
            out[#out + 1] = {
                h = math.max(0, math.min(23, math.floor(tonumber(w.h) or 0))), m = math.max(0, math.min(59, math.floor(tonumber(w.m) or 0))),
                an = w.an == true, taeglich = w.taeglich == true, name = tostring(w.name or 'Wecker'):sub(1, 30),
            }
        end
    end
    return out
end

lib.callback.register('ds_handy:server:wecker', function(src, liste)
    local item, _, g = mitApp(src, 'uhr')
    if not item then return false end
    g.einstellungen.wecker = weckerPruefen(liste)
    Handy.geraetSpeichern(g)
    return true, g.einstellungen.wecker
end)

-- Wecker des Handys im Inventar (für den Client, auch ohne das Handy zu öffnen)
lib.callback.register('ds_handy:server:weckerListe', function(src, imei)
    local liste = Handy.handysVon(src)
    table.sort(liste, function(a, b) return (a.metadata.imei == imei and 0 or 1) < (b.metadata.imei == imei and 0 or 1) end)
    for _, h in ipairs(liste) do
        local g = Handy.geraet(h.metadata.imei)
        if apps(g).uhr then return g.einstellungen.wecker or {}, h.metadata.imei end
    end
    return {}
end)

local weckerZuletzt = {}

RegisterNetEvent('ds_handy:server:weckerKlingeln', function()
    local src = source
    if weckerZuletzt[src] and os.time() - weckerZuletzt[src] < 20 then return end
    for _, h in ipairs(Handy.handysVon(src)) do
        local g = Handy.geraet(h.metadata.imei)
        if apps(g).uhr and (h.metadata.akku or 100) > 0 then
            weckerZuletzt[src] = os.time()
            Handy.klingelnAn(src, 5)
            return
        end
    end
end)

-- Einmaliger Wecker hat geläutet → ausschalten
RegisterNetEvent('ds_handy:server:weckerErledigt', function(imei, index)
    for _, h in ipairs(Handy.handysVon(source)) do
        if h.metadata.imei == imei then
            local g = Handy.geraet(imei)
            local w = type(g.einstellungen.wecker) == 'table' and g.einstellungen.wecker[tonumber(index) or 0]
            if w and not w.taeglich and w.an then
                w.an = false
                Handy.geraetSpeichern(g)
            end
            return
        end
    end
end)

RegisterNetEvent('ds_handy:server:weckerAus', function()
    TriggerEvent('ds_handy:server:klingelnAus', source)
end)

AddEventHandler('playerDropped', function() weckerZuletzt[source] = nil end)

---------------------------------------------------------------------------
-- Banking (Renewed-Banking; der Client ruft dessen Callbacks nach der Datenprüfung auf)
---------------------------------------------------------------------------

-- Empfänger einer Überweisung an eine Handynummer: Bürger-ID und Name des SIM-Inhabers
lib.callback.register('ds_handy:server:bankEmpfaenger', function(src, nummer)
    local item = mitApp(src, 'banking')
    if not item then return false end
    nummer = type(nummer) == 'string' and nummer:gsub('[^%d+]', '') or ''
    local iccid = Handy.nachNummer[nummer]
    local s = iccid and Handy.sims[iccid]
    if not s then return false, 'Zu dieser Nummer gibt es kein Konto.' end
    if s.citizenid == Handy.cidOf(src) then return false, 'Das ist deine eigene Nummer.' end
    if not exports.qbx_core:GetPlayerByCitizenId(s.citizenid) then return false, 'Empfänger ist nicht erreichbar (Überweisung nur an Personen in der Stadt).' end
    return true, s.citizenid, s.name
end)

---------------------------------------------------------------------------
-- Rechnungen (ds_billing): offene Rechnungen und Bußgelder des Spielers
---------------------------------------------------------------------------

lib.callback.register('ds_handy:server:rechnungen', function(src)
    local item, meta, g = mitApp(src, 'rechnungen')
    if not item then return false, meta end
    if GetResourceState('ds_billing') ~= 'started' then return false, 'Dienst nicht erreichbar.' end
    local ok, fehler = internet(src, meta, g, Config.AppDaten.rechnungen or 0, 'Rechnungen')
    if not ok then return false, fehler end
    local liste = {}
    for _, r in ipairs(exports.ds_billing:GetOpenBills(Handy.cidOf(src)) or {}) do
        local t = r.erstellt_am
        liste[#liste + 1] = {
            id = r.id, typ = r.typ, firma = r.job_label, aussteller = r.aussteller_name, betrag = r.betrag, grund = r.grund,
            zeit = type(t) == 'number' and math.floor(t > 1e11 and t / 1000 or t) or nil,
        }
    end
    table.sort(liste, function(a, b) return a.id > b.id end)
    return true, liste
end)

lib.callback.register('ds_handy:server:rechnungZahlen', function(src, id)
    local item, meta, g = mitApp(src, 'rechnungen')
    if not item then return false, meta end
    if GetResourceState('ds_billing') ~= 'started' then return false, 'Dienst nicht erreichbar.' end
    local ok, fehler = internet(src, meta, g, Config.AppDaten.rechnungen or 0, 'Rechnungen')
    if not ok then return false, fehler end
    return exports.ds_billing:Bezahlen(src, id)
end)

---------------------------------------------------------------------------
-- Mail: Postfach je iFruit-Konto (Bürger-ID), Adresse vorname.nachname@eyefind.ls
---------------------------------------------------------------------------

local DOMAIN = 'eyefind.ls'

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_mailadressen` (
            `konto` varchar(50) NOT NULL,
            `adresse` varchar(80) NOT NULL,
            PRIMARY KEY (`konto`),
            UNIQUE KEY `adresse` (`adresse`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_mails` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `ordner` varchar(10) NOT NULL DEFAULT 'eingang',
            `von_name` varchar(80) NOT NULL,
            `von_adresse` varchar(80) DEFAULT NULL,
            `an_adresse` varchar(80) DEFAULT NULL,
            `betreff` varchar(120) NOT NULL,
            `text` text NOT NULL,
            `gelesen` tinyint(1) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`, `ordner`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local UMLAUTE = { ['ä'] = 'ae', ['ö'] = 'oe', ['ü'] = 'ue', ['ß'] = 'ss', ['Ä'] = 'ae', ['Ö'] = 'oe', ['Ü'] = 'ue', ['é'] = 'e', ['è'] = 'e' }
local function teil(s)
    s = tostring(s or ''):gsub('[\195][\128-\191]', function(c) return UMLAUTE[c] or '' end)
    return s:lower():gsub('[^a-z0-9]', '')
end

---Mail-Adresse des Kontos (wird beim ersten Mal angelegt)
local function adresseVon(konto)
    local a = MySQL.scalar.await('SELECT adresse FROM ds_handy_mailadressen WHERE konto = ?', { konto })
    if a then return a end
    local ci = Handy.dec(MySQL.scalar.await('SELECT charinfo FROM players WHERE citizenid = ?', { konto }) or '') or {}
    local basis = ('%s.%s'):format(teil(ci.firstname), teil(ci.lastname)):gsub('^%.', ''):gsub('%.$', '')
    if basis == '' then basis = teil(konto) end
    for i = 0, 50 do
        local versuch = ('%s%s@%s'):format(basis, i == 0 and '' or tostring(i + 1), DOMAIN)
        if (MySQL.update.await('INSERT IGNORE INTO ds_handy_mailadressen (konto, adresse) VALUES (?, ?)', { konto, versuch }) or 0) > 0 then return versuch end
        a = MySQL.scalar.await('SELECT adresse FROM ds_handy_mailadressen WHERE konto = ?', { konto })
        if a then return a end
    end
end

---Mail ins Postfach legen und – falls das Handy an ist und Mail installiert – eine Mitteilung zeigen
local function zustellenMail(konto, d)
    local id = MySQL.insert.await('INSERT INTO ds_handy_mails (konto, ordner, von_name, von_adresse, an_adresse, betreff, text, gelesen, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        konto, d.ordner or 'eingang', tostring(d.vonName or 'Unbekannt'):sub(1, 80), d.vonAdresse and tostring(d.vonAdresse):sub(1, 80) or nil,
        d.anAdresse and tostring(d.anAdresse):sub(1, 80) or nil, tostring(d.betreff or '(Kein Betreff)'):sub(1, 120), tostring(d.text or ''):sub(1, 4000),
        d.ordner == 'gesendet' and 1 or 0, os.time(),
    })
    if d.ordner ~= 'gesendet' then
        local src, g = geraetMitApp(konto, 'mail')
        if src then
            TriggerClientEvent('ds_handy:client:mitteilung', src, {
                app = 'mail', titel = tostring(d.vonName or 'Mail'), text = tostring(d.betreff or ''), stumm = g.einstellungen.lautlos or g.einstellungen.nichtStoeren,
            })
        end
    end
    return id
end

lib.callback.register('ds_handy:server:mails', function(src, ordner)
    local item, meta, g = mitApp(src, 'mail')
    if not item then return false, meta end
    local ok, fehler = internet(src, meta, g, Config.AppDaten.mail or 0, 'Mail')
    if not ok then return false, fehler end
    ordner = ordner == 'gesendet' and 'gesendet' or 'eingang'
    local liste = MySQL.query.await('SELECT id, von_name, von_adresse, an_adresse, betreff, text, gelesen, zeit FROM ds_handy_mails WHERE konto = ? AND ordner = ? ORDER BY zeit DESC, id DESC LIMIT 100',
        { g.konto, ordner }) or {}
    return true, liste, adresseVon(g.konto)
end)

lib.callback.register('ds_handy:server:mailUngelesen', function(src)
    local item, _, g = mitApp(src, 'mail')
    if not item then return 0 end
    return MySQL.scalar.await("SELECT COUNT(*) FROM ds_handy_mails WHERE konto = ? AND ordner = 'eingang' AND gelesen = 0", { g.konto }) or 0
end)

lib.callback.register('ds_handy:server:mailAktion', function(src, id, aktion)
    local item, _, g = mitApp(src, 'mail')
    if not item then return false end
    if aktion == 'gelesen' then
        MySQL.update('UPDATE ds_handy_mails SET gelesen = 1 WHERE id = ? AND konto = ?', { tonumber(id), g.konto })
    elseif aktion == 'loeschen' then
        MySQL.update.await('DELETE FROM ds_handy_mails WHERE id = ? AND konto = ?', { tonumber(id), g.konto })
    end
    return true
end)

local letzteMail = {}

lib.callback.register('ds_handy:server:mailSenden', function(src, an, betreff, text)
    local item, meta, g = mitApp(src, 'mail')
    if not item then return false, meta end
    an = tostring(an or ''):lower():gsub('%s', ''):sub(1, 80)
    betreff = tostring(betreff or ''):sub(1, 120)
    text = tostring(text or ''):sub(1, 4000)
    if not an:match('^[%w%._%-]+@[%w%.%-]+%.%a+$') then return false, 'Ungültige Mail-Adresse.' end
    if not text:find('%S') and not betreff:find('%S') then return false, 'Die Mail ist leer.' end
    if letzteMail[src] and os.time() - letzteMail[src] < 10 then return false, 'Bitte kurz warten.' end
    local ok, fehler = internet(src, meta, g, Config.AppDaten.mail or 0, 'Mail')
    if not ok then return false, fehler end
    letzteMail[src] = os.time()
    local eigene = adresseVon(g.konto)
    local name = Handy.charName(src)
    if g.konto ~= Handy.cidOf(src) then
        local ci = Handy.dec(MySQL.scalar.await('SELECT charinfo FROM players WHERE citizenid = ?', { g.konto }) or '') or {}
        name = ('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', '')
    end
    if betreff == '' then betreff = '(Kein Betreff)' end
    zustellenMail(g.konto, { ordner = 'gesendet', vonName = name, vonAdresse = eigene, anAdresse = an, betreff = betreff, text = text })
    local ziel = MySQL.scalar.await('SELECT konto FROM ds_handy_mailadressen WHERE adresse = ?', { an })
    if ziel then
        zustellenMail(ziel, { vonName = name, vonAdresse = eigene, anAdresse = an, betreff = betreff, text = text })
    else
        -- unzustellbar: Rückläufer wie bei einem echten Mailserver
        SetTimeout(4000, function()
            zustellenMail(g.konto, { vonName = 'Mail Delivery System', vonAdresse = 'mailer-daemon@' .. DOMAIN, betreff = 'Unzustellbar: ' .. betreff,
                text = ('Ihre Nachricht an %s konnte nicht zugestellt werden: Die Adresse existiert nicht.\n\n--- Ursprüngliche Nachricht ---\n%s'):format(an, text) })
        end)
    end
    return true
end)

AddEventHandler('playerDropped', function() letzteMail[source] = nil end)

---Mail an einen Charakter (auch offline). Für andere Resources (Behörden, Arbeitgeber, Firmen).
---@param citizenid string
---@param von string|{ name: string, adresse?: string } Absender
---@param betreff string
---@param text string
exports('Mail', function(citizenid, von, betreff, text)
    if type(citizenid) ~= 'string' or citizenid == '' then return false end
    local vonName, vonAdresse = von, nil
    if type(von) == 'table' then vonName, vonAdresse = von.name, von.adresse end
    return zustellenMail(citizenid, { vonName = vonName or 'Unbekannt', vonAdresse = vonAdresse, betreff = betreff, text = text }) ~= nil
end)

---Mitteilung auf dem Handy (für andere Resources), nur wenn das Gerät an ist und die App installiert hat.
---@return boolean zugestellt
exports('Mitteilung', function(src, app, titel, text)
    local cid = Handy.cidOf(src)
    if not cid or not APPS[app] then return false end
    local ziel, g = geraetMitApp(cid, app)
    if not ziel then return false end
    TriggerClientEvent('ds_handy:client:mitteilung', ziel, { app = app, titel = tostring(titel or ''):sub(1, 60), text = tostring(text or ''):sub(1, 160),
        stumm = g.einstellungen.lautlos or g.einstellungen.nichtStoeren })
    return true
end)

-- Kompatibilität: Qbox-Resources, die noch qb-phone-Mails schicken (z. B. qbx_truckrobbery)
local function qbMail(citizenid, m)
    if type(m) ~= 'table' or not citizenid then return end
    local text = tostring(m.message or ''):gsub('<br%s*/?>', '\n'):gsub('<[^>]+>', '')
    zustellenMail(citizenid, { vonName = m.sender or 'Unbekannt', betreff = m.subject or '(Kein Betreff)', text = text })
end
RegisterNetEvent('qb-phone:server:sendNewMail', function(m)
    local cid = Handy.cidOf(source)
    if letzteMail['qb' .. source] and os.time() - letzteMail['qb' .. source] < 5 then return end
    letzteMail['qb' .. source] = os.time()
    qbMail(cid, m)
end)
AddEventHandler('qb-phone:server:sendNewMailToOffline', function(citizenid, m) qbMail(citizenid, m) end)

---------------------------------------------------------------------------
-- Kamera und Fotos: Aufnahme über screencapture (WebP, max. 1280 × 720), gespeichert im iFruit-Konto
---------------------------------------------------------------------------

local MAX_FOTOS = 200

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_fotos` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `bild` longtext NOT NULL,
            `vorschau` mediumtext DEFAULT NULL,
            `ort` varchar(120) DEFAULT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`, `zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function istBild(d, max) return type(d) == 'string' and d:sub(1, 11) == 'data:image/' and #d <= max end
local letztesFoto = {}

lib.callback.register('ds_handy:server:fotoAufnehmen', function(src, ort)
    local item, meta, g = mitApp(src, 'kamera')
    if not item then return false, meta end
    if GetResourceState('screencapture') ~= 'started' then return false, 'Kamera nicht verfügbar.' end
    if letztesFoto[src] and GetGameTimer() - letztesFoto[src] < 1500 then return false end
    letztesFoto[src] = GetGameTimer()
    local anzahl = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_fotos WHERE konto = ?', { g.konto }) or 0
    if anzahl >= MAX_FOTOS then return false, ('Speicher voll (%d Fotos). Lösche alte Fotos.'):format(MAX_FOTOS) end
    local p, fertig = promise.new(), false
    local function ende(data) if not fertig then fertig = true p:resolve(data) end end
    exports.screencapture:serverCapture(src, { encoding = 'webp', maxWidth = 1280, maxHeight = 720 }, ende)
    SetTimeout(15000, function() ende(nil) end)
    local data = Citizen.Await(p)
    if not istBild(data, 3 * 1024 * 1024) then return false, 'Foto konnte nicht gespeichert werden.' end
    local id = MySQL.insert.await('INSERT INTO ds_handy_fotos (konto, bild, ort, zeit) VALUES (?, ?, ?, ?)',
        { g.konto, data, type(ort) == 'string' and ort:sub(1, 120) or nil, os.time() })
    return id ~= nil, id
end)

lib.callback.register('ds_handy:server:fotos', function(src)
    local item, _, g = mitApp(src, 'fotos')
    if not item then return {} end
    return MySQL.query.await('SELECT id, vorschau, ort, zeit FROM ds_handy_fotos WHERE konto = ? ORDER BY zeit DESC, id DESC LIMIT ?', { g.konto, MAX_FOTOS }) or {}
end)

---Darf das Gerät das Foto sehen? (eigenes Konto oder per Nachricht an/von der eigenen Nummer bekommen)
local function fotoZugriff(src, id)
    local item, meta, g = Handy.sitzung(src)
    if not item then return end
    local f = MySQL.single.await('SELECT id, konto, bild, ort, zeit FROM ds_handy_fotos WHERE id = ?', { tonumber(id) })
    if not f then return end
    if f.konto == g.konto then return f, true, g end
    local s = Handy.simVon(meta)
    if s and MySQL.scalar.await('SELECT id FROM ds_handy_nachrichten WHERE text = ? AND (an = ? OR von = ?) LIMIT 1', { ('[foto:%d]'):format(f.id), s.nummer, s.nummer }) then
        return f, false, g
    end
end

lib.callback.register('ds_handy:server:fotoBild', function(src, id)
    local f, eigen = fotoZugriff(src, id)
    if not f then return false end
    return true, f.bild, eigen, f.ort, f.zeit
end)

lib.callback.register('ds_handy:server:fotoVorschau', function(src, id, data)
    local item, _, g = mitApp(src, 'fotos')
    if not item or not istBild(data, 80000) then return false end
    MySQL.update('UPDATE ds_handy_fotos SET vorschau = ? WHERE id = ? AND konto = ?', { data, tonumber(id), g.konto })
    return true
end)

lib.callback.register('ds_handy:server:fotoLoeschen', function(src, id)
    local item, _, g = mitApp(src, 'fotos')
    if not item then return false end
    MySQL.update.await('DELETE FROM ds_handy_fotos WHERE id = ? AND konto = ?', { tonumber(id), g.konto })
    if g.einstellungen.hintergrundFoto == tonumber(id) then g.einstellungen.hintergrundFoto = 0 Handy.geraetSpeichern(g) end
    return true
end)

-- Empfangenes Foto in die eigene Mediathek übernehmen
lib.callback.register('ds_handy:server:fotoSichern', function(src, id)
    local f, eigen, g = fotoZugriff(src, id)
    if not f or eigen then return false end
    if not apps(g).fotos then return false, 'Fotos ist nicht installiert – im App Store laden.' end
    local anzahl = MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_fotos WHERE konto = ?', { g.konto }) or 0
    if anzahl >= MAX_FOTOS then return false, 'Speicher voll.' end
    MySQL.insert.await('INSERT INTO ds_handy_fotos (konto, bild, ort, zeit) VALUES (?, ?, ?, ?)', { g.konto, f.bild, f.ort, os.time() })
    return true
end)

-- Foto per iMessage senden (nur mit mobilen Daten oder WLAN – per SMS geht kein Foto)
lib.callback.register('ds_handy:server:fotoSenden', function(src, id, an)
    local f, eigen = fotoZugriff(src, id)
    local item, meta, g = Handy.sitzung(src)
    if not f or not eigen or not item then return false end
    if g.einstellungen.flugmodus then return false, 'Flugmodus ist an.' end
    local s, fehler = Handy.simVon(meta)
    if not s then return false, fehler end
    an = Handy.nummerFormat(an)
    if #an < 3 or Config.Notruf[an] then return false, 'Ungültige Nummer.' end
    local ok, grund = internet(src, meta, g, Config.AppDaten.foto or 1, 'Nachrichten')
    if not ok then return false, ('Fotos gehen nur per iMessage: %s'):format(grund) end
    local zeit = os.time()
    local text = ('[foto:%d]'):format(f.id)
    local mid = MySQL.insert.await("INSERT INTO ds_handy_nachrichten (von, an, text, art, zeit) VALUES (?, ?, ?, 'imsg', ?)", { s.nummer, an, text, zeit })
    local n = { id = mid, von = s.nummer, an = an, text = text, art = 'imsg', zeit = zeit }
    Handy.zustellen(an, n)
    return true, n
end)

AddEventHandler('playerDropped', function() letztesFoto[source] = nil end)

---------------------------------------------------------------------------
-- Karten: gemerkte Orte (Zuhause, Arbeit, Favoriten) im iFruit-Konto
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_handy_orte` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `konto` varchar(50) NOT NULL,
            `name` varchar(40) NOT NULL,
            `x` float NOT NULL,
            `y` float NOT NULL,
            PRIMARY KEY (`id`),
            KEY `konto` (`konto`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

lib.callback.register('ds_handy:server:orte', function(src)
    local item, _, g = mitApp(src, 'karten')
    if not item then return {} end
    return MySQL.query.await('SELECT id, name, x, y FROM ds_handy_orte WHERE konto = ? ORDER BY (name = "Zuhause") DESC, (name = "Arbeit") DESC, name', { g.konto }) or {}
end)

lib.callback.register('ds_handy:server:ortMerken', function(src, name, x, y)
    local item, _, g = mitApp(src, 'karten')
    x, y = tonumber(x), tonumber(y)
    name = tostring(name or ''):sub(1, 40)
    if not item or not x or not y or not name:find('%S') then return false end
    if name == 'Zuhause' or name == 'Arbeit' then MySQL.update.await('DELETE FROM ds_handy_orte WHERE konto = ? AND name = ?', { g.konto, name }) end
    if (MySQL.scalar.await('SELECT COUNT(*) FROM ds_handy_orte WHERE konto = ?', { g.konto }) or 0) >= 30 then return false, 'Maximal 30 gemerkte Orte.' end
    return true, MySQL.insert.await('INSERT INTO ds_handy_orte (konto, name, x, y) VALUES (?, ?, ?, ?)', { g.konto, name, x, y })
end)

lib.callback.register('ds_handy:server:ortLoeschen', function(src, id)
    local item, _, g = mitApp(src, 'karten')
    if not item then return false end
    MySQL.update('DELETE FROM ds_handy_orte WHERE id = ? AND konto = ?', { tonumber(id), g.konto })
    return true
end)

-- Für server/stadt.lua (Apps aus Phase 3)
Handy.mitApp, Handy.internet = mitApp, internet
