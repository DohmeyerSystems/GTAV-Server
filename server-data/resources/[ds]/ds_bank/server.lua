-- Fleeca Bank (Server): Kontonummern, Bankkarten mit eigener PIN, Sitzungen (Schalter, Geldautomat, Handy-App),
-- Buchungsjournal, Übersicht/Statistik/Bonität, Überweisung nur per Kontonummer, Einfrieren (MDT/Organisation).
-- Geld liegt weiter in Qbox (Privatkonto = money.bank) bzw. Renewed-Banking (Organisationskonten).
local B = Config.Bank
local I = B.items
local ox = exports.ox_inventory
local RB = exports['Renewed-Banking']

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function cidVon(src) local p = getPlayer(src) return p and p.PlayerData.citizenid end
local function nameVon(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
local function jetzt() return os.time() end
local function notify(src, msg, art) lib.notify(src, { title = B.voll, description = msg, type = art or 'inform' }) end
local function log(msg, opts) if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('bank', msg, opts) end end
local function geld(v) local s = tostring(math.floor(math.abs(v))):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return (v < 0 and '-$' or '$') .. s end
local function gruppiert(nr, n) return (tostring(nr):gsub(('(' .. ('%d'):rep(n) .. ')'), '%1 ')):gsub('%s$', '') end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ds_bank_konten` (
        `nr` char(12) NOT NULL, `ref` varchar(60) NOT NULL, `typ` varchar(8) NOT NULL, `name` varchar(100) DEFAULT NULL,
        `gefroren` tinyint(1) NOT NULL DEFAULT 0, `gefroren_von` varchar(10) DEFAULT NULL, `gefroren_grund` varchar(160) DEFAULT NULL,
        `gefroren_zeit` int(11) DEFAULT NULL, `gefroren_wer` varchar(100) DEFAULT NULL, `erstellt` int(11) NOT NULL,
        PRIMARY KEY (`nr`), UNIQUE KEY `ref` (`ref`))]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ds_bank_karten` (
        `id` int(11) NOT NULL AUTO_INCREMENT, `nummer` char(16) NOT NULL, `konto` char(12) NOT NULL,
        `inhaber` varchar(100) NOT NULL, `inhaber_cid` varchar(60) NOT NULL, `gueltig` varchar(5) NOT NULL, `pin` varchar(20) NOT NULL,
        `fehl` int(11) NOT NULL DEFAULT 0, `status` varchar(10) NOT NULL DEFAULT 'aktiv', `grund` varchar(60) DEFAULT NULL,
        `tag` int(11) NOT NULL DEFAULT 0, `tag_summe` int(11) NOT NULL DEFAULT 0, `erstellt` int(11) NOT NULL,
        PRIMARY KEY (`id`), UNIQUE KEY `nummer` (`nummer`), KEY `konto` (`konto`))]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ds_bank_buchungen` (
        `id` bigint(20) NOT NULL AUTO_INCREMENT, `konto` char(12) NOT NULL, `zeit` int(11) NOT NULL, `betrag` int(11) NOT NULL,
        `titel` varchar(100) NOT NULL, `kategorie` varchar(16) NOT NULL, `gegen_nr` char(12) DEFAULT NULL, `gegen_name` varchar(100) DEFAULT NULL,
        `zweck` varchar(120) DEFAULT NULL, PRIMARY KEY (`id`), KEY `konto_zeit` (`konto`, `zeit`))]])
end)

---------------------------------------------------------------------------
-- Konten: ref = Bürger-ID (Privatkonto) oder 'org:<Renewed-Konto>' (Firma, Behörde, Gang, Gemeinschaftskonto)
---------------------------------------------------------------------------

local kontoRef, kontoNr = {}, {}

local function merken(k) kontoRef[k.ref], kontoNr[k.nr] = k, k end

CreateThread(function()
    Wait(1500)
    for _, k in ipairs(MySQL.query.await('SELECT * FROM ds_bank_konten') or {}) do merken(k) end
end)

local function neueNummer(stellen, erste)
    for _ = 1, 50 do
        local s = tostring(erste or math.random(1, 9))
        for _ = 2, stellen do s = s .. math.random(0, 9) end
        if stellen ~= 12 or not kontoNr[s] then return s end
    end
end

---Konto zu einer Referenz holen oder anlegen → Konto, neu?
local function konto(ref, typ, name)
    if kontoRef[ref] then return kontoRef[ref], false end
    local k = { nr = neueNummer(12), ref = ref, typ = typ, name = name, gefroren = 0, erstellt = jetzt() }
    MySQL.insert.await('INSERT IGNORE INTO ds_bank_konten (nr, ref, typ, name, erstellt) VALUES (?, ?, ?, ?, ?)', { k.nr, ref, typ, name, k.erstellt })
    local row = MySQL.single.await('SELECT * FROM ds_bank_konten WHERE ref = ?', { ref })
    merken(row or k)
    return kontoRef[ref], true
end

local function privatKonto(cid, name) return konto(cid, 'privat', name) end
local function orgKonto(account, name) return konto('org:' .. account, 'firma', name) end

local function orgId(k) return k.typ == 'firma' and k.ref:sub(5) or nil end

local function gefroren(k) return k and (k.gefroren == 1 or k.gefroren == true) end

---Konten, über die der Spieler verfügen darf (Privat + Organisationen mit Berechtigung)
local function kontenVon(src)
    local cid = cidVon(src)
    local l = { (privatKonto(cid, nameVon(src))) }
    local ok, daten = pcall(function() return RB:GetBankData(src) end)
    for _, d in ipairs(ok and daten or {}) do
        if d.id ~= cid then l[#l + 1] = (orgKonto(d.id, d.name)) end
    end
    return l
end

local function darf(src, k)
    for _, x in ipairs(kontenVon(src)) do if x.nr == k.nr then return true end end
    return false
end

---------------------------------------------------------------------------
-- Geld (Privat: Qbox, auch offline; Organisation: Renewed-Banking)
---------------------------------------------------------------------------

local function saldo(k)
    if k.typ == 'privat' then
        local p = exports.qbx_core:GetPlayerByCitizenId(k.ref) or exports.qbx_core:GetOfflinePlayer(k.ref)
        return p and p.PlayerData.money.bank or 0
    end
    return RB:getAccountMoney(orgId(k)) or 0
end

local stumm = {} -- Bürger-ID → true, solange ds_bank selbst bucht (Journal schreibt ds_bank)

local function abbuchen(k, betrag, grund)
    if gefroren(k) then return false end
    if k.typ == 'privat' then
        if saldo(k) < betrag then return false end
        stumm[k.ref] = true
        local ok = exports.qbx_core:RemoveMoney(k.ref, 'bank', betrag, 'ds_bank: ' .. grund)
        stumm[k.ref] = nil
        return ok
    end
    return RB:removeAccountMoney(orgId(k), betrag)
end

local function gutschreiben(k, betrag, grund)
    if gefroren(k) then return false end
    if k.typ == 'privat' then
        stumm[k.ref] = true
        local ok = exports.qbx_core:AddMoney(k.ref, 'bank', betrag, 'ds_bank: ' .. grund)
        stumm[k.ref] = nil
        return ok
    end
    return RB:addAccountMoney(orgId(k), betrag)
end

---------------------------------------------------------------------------
-- Journal: Privatkonten eigenes Journal, Organisationskonten Renewed-Banking
---------------------------------------------------------------------------

local function kategorie(text)
    text = tostring(text or ''):lower()
    for _, k in ipairs(Config.Kategorien) do
        for _, w in ipairs(k[2]) do if text:find(w, 1, true) then return k[1] end end
    end
    return 'Sonstiges'
end

local function buchen(k, betrag, titel, kat, gegen, zweck)
    if k.typ == 'privat' then
        MySQL.insert('INSERT INTO ds_bank_buchungen (konto, zeit, betrag, titel, kategorie, gegen_nr, gegen_name, zweck) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { k.nr, jetzt(), betrag, titel:sub(1, 100), kat or kategorie(titel), gegen and gegen.nr, gegen and gegen.name, zweck and zweck:sub(1, 120) })
    else
        pcall(function()
            RB:handleTransaction(orgId(k), titel, math.abs(betrag), zweck or '', gegen and gegen.name or B.voll, k.name or orgId(k), betrag < 0 and 'withdraw' or 'deposit')
        end)
    end
end

-- Alle übrigen Bewegungen auf Privatkonten (Gehalt, Kartenzahlung, Rechnungen …) kommen über Qbox
AddEventHandler('QBCore:Server:OnMoneyChange', function(src, typ, betrag, aktion, grund)
    if typ ~= 'bank' or aktion == 'set' or not betrag or betrag == 0 then return end
    local cid = cidVon(src)
    if not cid or stumm[cid] or tostring(grund or ''):find('^ds_bank:') then return end
    local k = privatKonto(cid, nameVon(src))
    local text = (grund and grund ~= '' and grund ~= 'unknown') and grund or (aktion == 'add' and 'Gutschrift' or 'Lastschrift')
    buchen(k, aktion == 'remove' and -betrag or betrag, text, kategorie(text))
end)

local function buchungen(k)
    local seit = jetzt() - 60 * 86400
    if k.typ == 'privat' then
        return MySQL.query.await('SELECT zeit AS t, betrag, titel, kategorie AS kat, gegen_name AS gegen, zweck FROM ds_bank_buchungen WHERE konto = ? AND zeit >= ? ORDER BY id DESC LIMIT ?',
            { k.nr, seit, B.buchungenMax }) or {}
    end
    local ok, tr = pcall(function() return RB:getAccountTransactions(orgId(k)) end)
    local l = {}
    for _, t in ipairs(ok and tr or {}) do
        if #l >= B.buchungenMax or (t.time or 0) < seit then break end
        local titel = t.title or ''
        local plus = t.trans_type == 'deposit'
        l[#l + 1] = { t = t.time, betrag = plus and t.amount or -t.amount, titel = titel, kat = kategorie(titel .. ' ' .. (t.message or '')),
            gegen = plus and t.issuer or t.receiver, zweck = t.message }
    end
    return l
end

---------------------------------------------------------------------------
-- Karten und PIN
---------------------------------------------------------------------------

local function pinHash(id, pin) return tostring(GetHashKey(('ds_bank:%s:%s'):format(id, pin))) end

local function kartenZeile(id) return MySQL.single.await('SELECT * FROM ds_bank_karten WHERE id = ?', { tonumber(id) or 0 }) end

local function kartenMeta(c, k)
    return {
        karte = c.id, nummer = gruppiert(c.nummer, 4), inhaber = c.inhaber, konto = gruppiert(c.konto, 4), gueltig = c.gueltig, typ = k.typ,
        label = k.typ == 'privat' and 'Bankkarte · Privatkonto' or ('Bankkarte · %s'):format(k.name or 'Firmenkonto'),
        description = ('%s · Konto %s · gültig bis %s'):format(c.inhaber, gruppiert(c.konto, 4), c.gueltig),
    }
end

---Neue Karte für ein Konto ausgeben (Item + PIN-Brief) → Karte | nil, Grund
local function karteAusgeben(src, k, inhaber)
    if not ox:CanCarryItem(src, I.karte, 1) then return nil, 'Kein Platz im Inventar für die Karte.' end
    local pin = ('%04d'):format(math.random(0, 9999))
    local c = { nummer = neueNummer(16, k.typ == 'privat' and 4 or 2), konto = k.nr, inhaber = inhaber, inhaber_cid = cidVon(src),
        gueltig = os.date('%m/%y', jetzt() + B.gueltigJahre * 365 * 86400), erstellt = jetzt() }
    c.id = MySQL.insert.await('INSERT INTO ds_bank_karten (nummer, konto, inhaber, inhaber_cid, gueltig, pin, erstellt) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { c.nummer, c.konto, c.inhaber, c.inhaber_cid, c.gueltig, '-', c.erstellt })
    if not c.id then return nil, 'Karte konnte nicht angelegt werden.' end
    MySQL.update.await('UPDATE ds_bank_karten SET pin = ? WHERE id = ?', { pinHash(c.id, pin), c.id })
    ox:AddItem(src, I.karte, 1, kartenMeta(c, k))
    ox:AddItem(src, I.brief, 1, { konto = gruppiert(k.nr, 4), pin = pin, inhaber = inhaber, label = ('Brief der %s'):format(B.voll),
        description = ('Konto und PIN für die Karte ···· %s'):format(c.nummer:sub(-4)) })
    log(('Karte ···· %s für Konto %s ausgegeben (%s)'):format(c.nummer:sub(-4), k.nr, inhaber), { source = src })
    return c
end

---Karten im Inventar (für Schalter: nur eigene; Automat: alle) → Liste mit Konto
local function kartenImInventar(src, nurEigene)
    local cid = cidVon(src)
    local l = {}
    for _, s in pairs(ox:Search(src, 'slots', I.karte) or {}) do
        local m = s.metadata or {}
        local c = m.karte and kartenZeile(m.karte)
        local k = c and kontoNr[c.konto]
        if c and k and (not nurEigene or c.inhaber_cid == cid) then
            l[#l + 1] = { slot = s.slot, id = c.id, nummer = gruppiert(c.nummer, 4), inhaber = c.inhaber, gueltig = c.gueltig, status = c.status,
                typ = k.typ, konto = gruppiert(k.nr, 4), kontoKurz = k.nr:sub(-4), name = k.name }
        end
    end
    table.sort(l, function(a, b) return a.typ > b.typ end)
    return l
end

---------------------------------------------------------------------------
-- Sitzungen (Schalter/Automat: Karte + PIN; App: PIN einer eigenen Karte)
---------------------------------------------------------------------------

local sitzung = {} -- [src] = { nr, karte, quelle, t, pos }

local function amSchalter(src)
    local p = GetEntityCoords(GetPlayerPed(src))
    for _, c in ipairs(B.schalter) do if #(p - c) <= B.schalterRadius then return true end end
    return false
end

local function aktiv(src, erlaubt)
    local s = sitzung[src]
    if not s then return nil, 'Bitte neu anmelden.' end
    if erlaubt and not erlaubt[s.quelle] then return nil, 'Hier nicht möglich.' end
    if jetzt() - s.t > B.sitzungMin * 60 then sitzung[src] = nil return nil, 'Sitzung abgelaufen – bitte neu anmelden.' end
    if s.pos and #(GetEntityCoords(GetPlayerPed(src)) - s.pos) > 6.0 then sitzung[src] = nil return nil, 'Du hast den Schalter verlassen.' end
    s.t = jetzt()
    return s, kontoNr[s.nr]
end

local function pinPruefen(c, pin)
    if c.status ~= 'aktiv' then return false, c.grund == 'PIN' and 'Karte wegen falscher PIN gesperrt – Ersatzkarte am Schalter.' or 'Diese Karte ist gesperrt.' end
    if tostring(pin or ''):match('^%d%d%d%d$') and pinHash(c.id, pin) == c.pin then
        if c.fehl > 0 then MySQL.update('UPDATE ds_bank_karten SET fehl = 0 WHERE id = ?', { c.id }) end
        return true
    end
    local fehl = c.fehl + 1
    if fehl >= B.pinFehlversuche then
        MySQL.update.await("UPDATE ds_bank_karten SET fehl = ?, status = 'gesperrt', grund = 'PIN' WHERE id = ?", { fehl, c.id })
        return false, 'PIN zu oft falsch – die Karte wurde gesperrt.'
    end
    MySQL.update.await('UPDATE ds_bank_karten SET fehl = ? WHERE id = ?', { fehl, c.id })
    return false, ('Falsche PIN. Noch %d Versuch%s.'):format(B.pinFehlversuche - fehl, B.pinFehlversuche - fehl == 1 and '' or 'e')
end

---Schalter/Automat: Karten wählen
lib.callback.register('ds_bank:server:start', function(src, atm)
    local cid = cidVon(src)
    if not cid then return nil end
    local privat, neu = privatKonto(cid, nameVon(src))
    local geschaeft = {}
    if not atm then
        for _, k in ipairs(kontenVon(src)) do
            if k.typ == 'firma' then geschaeft[#geschaeft + 1] = { nr = gruppiert(k.nr, 4), name = k.name, gefroren = gefroren(k) } end
        end
    end
    return { karten = kartenImInventar(src, not atm), privat = gruppiert(privat.nr, 4), geschaeft = geschaeft, neu = neu,
        ausweis = (ox:Search(src, 'count', I.ausweis) or 0) > 0, bank = B.voll, betraege = B.automatBetraege }
end)

lib.callback.register('ds_bank:server:anmelden', function(src, slot, pin, atm)
    local item = ox:GetSlot(src, tonumber(slot) or 0)
    local c = item and item.name == I.karte and item.metadata and kartenZeile(item.metadata.karte)
    local k = c and kontoNr[c.konto]
    if not k then return false, 'Diese Karte kann nicht gelesen werden.' end
    if not atm then
        if not amSchalter(src) then return false, 'Nur am Bankschalter.' end
        if c.inhaber_cid ~= cidVon(src) then return false, 'Der Schalter bedient nur den Karteninhaber (Ausweis!).' end
        if k.typ == 'firma' and not darf(src, k) then return false, 'Keine Berechtigung mehr für dieses Firmenkonto.' end
    end
    local ok, grund = pinPruefen(c, pin)
    if not ok then
        log(('Falsche PIN an Karte ···· %s (Konto %s)'):format(c.nummer:sub(-4), k.nr), { source = src })
        return false, grund
    end
    sitzung[src] = { nr = k.nr, karte = c.id, quelle = atm and 'atm' or 'schalter', t = jetzt(), pos = GetEntityCoords(GetPlayerPed(src)) }
    if c.inhaber_cid ~= cidVon(src) then log(('Fremde Karte ···· %s am Automaten benutzt (Konto %s, Inhaber %s)'):format(c.nummer:sub(-4), k.nr, c.inhaber), { source = src }) end
    return true
end)

---Handy-App: PIN einer eigenen, aktiven Karte des Privatkontos
lib.callback.register('ds_bank:server:appAnmelden', function(src, pin)
    local cid = cidVon(src)
    local k = cid and privatKonto(cid, nameVon(src))
    if not k then return false end
    local karten = MySQL.query.await("SELECT * FROM ds_bank_karten WHERE konto = ? AND inhaber_cid = ? AND status = 'aktiv'", { k.nr, cid }) or {}
    if #karten == 0 then return false, 'Keine aktive Karte – am Bankschalter eine Karte holen.' end
    for _, c in ipairs(karten) do
        if pinHash(c.id, tostring(pin or '')) == c.pin then
            sitzung[src] = { nr = k.nr, karte = c.id, quelle = 'app', t = jetzt() }
            return true
        end
    end
    return false, 'Falsche PIN.'
end)

---App/Schalter: zu einem anderen eigenen Konto wechseln (Organisationen mit Berechtigung)
lib.callback.register('ds_bank:server:kontoWechseln', function(src, nr)
    local s = aktiv(src, { app = true, schalter = true })
    if not s then return false end
    local k = kontoNr[tostring(nr or ''):gsub('%s', '')]
    if not k or not darf(src, k) then return false, 'Kein Zugriff auf dieses Konto.' end
    if s.quelle == 'schalter' and k.typ == 'firma' then return false, 'Am Schalter: Firmenkonto mit seiner Karte öffnen.' end
    s.nr = k.nr
    return true
end)

lib.callback.register('ds_bank:server:abmelden', function(src) sitzung[src] = nil return true end)
AddEventHandler('playerDropped', function() sitzung[source] = nil end)

---------------------------------------------------------------------------
-- Übersicht
---------------------------------------------------------------------------

local letzterLohn = jetzt()
AddEventHandler('qbx_core:server:onPaycheck', function() letzterLohn = jetzt() end)

local function statistik(l)
    local t30, t60 = jetzt() - B.verlaufTage * 86400, jetzt() - 2 * B.verlaufTage * 86400
    local s = { ein = 0, aus = 0, einVor = 0, ausVor = 0, anzEin = 0, anzAus = 0, maxAus = 0, minAus = nil }
    for _, b in ipairs(l) do
        if b.t >= t30 then
            if b.betrag > 0 then s.ein, s.anzEin = s.ein + b.betrag, s.anzEin + 1
            else
                local a = -b.betrag
                s.aus, s.anzAus = s.aus + a, s.anzAus + 1
                s.maxAus = math.max(s.maxAus, a)
                s.minAus = math.min(s.minAus or a, a)
            end
        elseif b.t >= t60 then
            if b.betrag > 0 then s.einVor = s.einVor + b.betrag else s.ausVor = s.ausVor - b.betrag end
        end
    end
    s.avgAus = s.anzAus > 0 and math.floor(s.aus / s.anzAus + 0.5) or 0
    s.minAus = s.minAus or 0
    return s
end

-- Kontostand am Ende jedes Buchungstags (rückwärts aus dem aktuellen Stand)
local function verlauf(l, stand)
    local seit = jetzt() - B.verlaufTage * 86400
    local punkte = { { t = jetzt(), s = stand } }
    local tag = os.date('%Y%m%d')
    for _, b in ipairs(l) do
        if b.t < seit then break end
        local d = os.date('%Y%m%d', b.t)
        if d ~= tag then punkte[#punkte + 1] = { t = b.t, s = stand } tag = d end
        stand = stand - b.betrag
    end
    punkte[#punkte + 1] = { t = seit, s = stand }
    local r = {}
    for i = #punkte, 1, -1 do r[#r + 1] = punkte[i] end
    return r
end

local function offeneRechnungen(cid)
    local ok, l = pcall(function() return exports.ds_billing:GetOpenBills(cid) end)
    local r = { summe = 0, anzahl = 0, ueberfaellig = 0, liste = {} }
    for _, b in ipairs(ok and l or {}) do
        local t = b.erstellt_am
        local zeit = type(t) == 'number' and math.floor(t / (t > 1e11 and 1000 or 1)) or jetzt()
        local alt = math.floor((jetzt() - zeit) / 86400)
        r.summe, r.anzahl = r.summe + b.betrag, r.anzahl + 1
        if alt >= B.ueberfaelligTage then r.ueberfaellig = r.ueberfaellig + 1 end
        r.liste[#r.liste + 1] = { id = b.id, von = b.job_label, betrag = b.betrag, grund = b.grund, t = zeit, alt = alt, typ = b.typ }
    end
    return r
end

local function kredite(cid)
    local ok, l = pcall(function()
        return MySQL.query.await("SELECT id, betrag, wochen, zins, rate, rest, gezahlt, faellig, mahnstufe, status, zweck, UNIX_TIMESTAMP(erstellt) AS erstellt FROM ds_kredite WHERE schuldner_typ = 'person' AND schuldner = ? ORDER BY id DESC LIMIT 20", { cid })
    end)
    local r = { liste = ok and l or {}, rest = 0, anzahl = 0, ausfall = false }
    for _, k in ipairs(r.liste) do
        if k.status == 'aktiv' or k.status == 'inkasso' then r.rest, r.anzahl = r.rest + k.rest, r.anzahl + 1 end
        if k.status == 'inkasso' or k.status == 'ausgefallen' or (k.mahnstufe or 0) >= 2 then r.ausfall = true end
    end
    return r
end

-- Bonität 0–1000 aus Guthaben, regelmäßigem Einkommen, offenen Rechnungen, Krediten und Sperren
local function bonitaet(k, stand, st, offene, kr)
    local f = {}
    local function faktor(label, wert) f[#f + 1] = { label = label, wert = math.floor(wert + 0.5) } return wert end
    local p = 500
    p = p + faktor('Guthaben', math.min(200, math.max(-150, stand / 500)))
    p = p + faktor('Regelmäßige Einnahmen', math.min(150, st.anzEin * 8))
    p = p + faktor('Ausgaben im Verhältnis', st.ein > 0 and math.max(-80, math.min(60, (st.ein - st.aus) / st.ein * 60)) or -40)
    if offene.anzahl > 0 then p = p + faktor('Offene Rechnungen', -math.min(150, offene.anzahl * 25 + offene.ueberfaellig * 50)) end
    if kr.anzahl > 0 then p = p + faktor('Laufende Kredite', -math.min(150, kr.rest / 1000)) end
    if kr.ausfall then p = p + faktor('Zahlungsausfall / Mahnung', -300) end
    if gefroren(k) then p = p + faktor('Konto eingefroren', -200) end
    p = math.max(0, math.min(1000, math.floor(p + 0.5)))
    local stufe = p >= 800 and 'Sehr gut' or p >= 650 and 'Gut' or p >= 500 and 'Befriedigend' or p >= 350 and 'Ausreichend' or 'Mangelhaft'
    return { punkte = p, stufe = stufe, faktoren = f }
end

local function auszahlung(src, l)
    local p = getPlayer(src)
    local job = p and p.PlayerData.job
    local lohn = 0
    local ok, j = pcall(function() return exports.qbx_core:GetJob(job.name) end)
    if ok and j and j.grades and j.grades[job.grade.level] then lohn = j.grades[job.grade.level].payment or 0 end
    local intervall = B.lohnIntervallMin * 60
    local naechste = intervall - ((jetzt() - letzterLohn) % intervall)
    local heute, tag = 0, os.date('%Y%m%d')
    for _, b in ipairs(l) do
        if os.date('%Y%m%d', b.t) ~= tag then break end
        if b.kat == 'Gehalt' and b.betrag > 0 then heute = heute + b.betrag end
    end
    return { naechste = naechste, intervall = intervall, lohn = lohn, imDienst = job and (job.onduty or job.name == 'unemployed'), job = job and job.label, heute = heute }
end

local function kartenVonKonto(k, cid)
    local l = {}
    for _, c in ipairs(MySQL.query.await('SELECT * FROM ds_bank_karten WHERE konto = ? ORDER BY id DESC', { k.nr }) or {}) do
        if k.typ == 'firma' or c.inhaber_cid == cid then
            l[#l + 1] = { id = c.id, nummer = gruppiert(c.nummer, 4), inhaber = c.inhaber, gueltig = c.gueltig, status = c.status, grund = c.grund }
        end
    end
    return l
end

local function zuletzt(k)
    local l = MySQL.query.await("SELECT gegen_nr AS nr, MAX(gegen_name) AS name, MAX(zeit) AS t FROM ds_bank_buchungen WHERE konto = ? AND gegen_nr IS NOT NULL AND betrag < 0 GROUP BY gegen_nr ORDER BY t DESC LIMIT 5", { k.nr }) or {}
    for _, e in ipairs(l) do e.nr = gruppiert(e.nr, 4) e.typ = kontoNr[e.nr:gsub('%s', '')] and kontoNr[e.nr:gsub('%s', '')].typ or 'privat' end
    return l
end

lib.callback.register('ds_bank:server:daten', function(src)
    local s, k = aktiv(src)
    if not s then return nil, k end
    local cid = cidVon(src)
    local eigen = k.typ == 'firma' or k.ref == cid
    local stand = saldo(k)
    local l = buchungen(k)
    local st = statistik(l)
    local c = s.karte and kartenZeile(s.karte)
    local d = {
        quelle = s.quelle, bank = B.voll, eigen = eigen,
        konto = { nr = gruppiert(k.nr, 4), typ = k.typ, name = k.name, saldo = stand, gefroren = gefroren(k) and { von = k.gefroren_von, grund = k.gefroren_grund, zeit = k.gefroren_zeit } or nil },
        karte = c and { nummer = gruppiert(c.nummer, 4), inhaber = c.inhaber, gueltig = c.gueltig, status = c.status, typ = k.typ } or nil,
        buchungen = l, statistik = st, verlauf = verlauf(l, stand),
        schnell = B.schnellBetraege, betraege = B.automatBetraege,
        rechte = { ueberweisen = s.quelle ~= 'atm' and not gefroren(k), bargeld = s.quelle ~= 'app' and not gefroren(k),
            kredit = s.quelle == 'schalter' and k.typ == 'privat' and eigen, verwalten = s.quelle ~= 'atm' and eigen },
    }
    if s.quelle ~= 'atm' and eigen then
        d.zuletzt = zuletzt(k)
        d.konten = {}
        for _, x in ipairs(kontenVon(src)) do
            d.konten[#d.konten + 1] = { nr = gruppiert(x.nr, 4), typ = x.typ, name = x.name, saldo = saldo(x), gefroren = gefroren(x),
                gefroren_von = x.gefroren_von, aktiv = x.nr == k.nr, karten = kartenVonKonto(x, cid) }
        end
        if k.typ == 'privat' then
            d.auszahlung = auszahlung(src, l)
            d.offene = offeneRechnungen(cid)
            d.kredite = kredite(cid)
            d.bonitaet = bonitaet(k, stand, st, d.offene, d.kredite)
        end
    end
    if s.quelle == 'atm' then
        d.buchungen = { table.unpack(l, 1, math.min(#l, 6)) }
        local heute = c and c.tag == tonumber(os.date('%Y%m%d')) and c.tag_summe or 0
        d.limit = { rest = math.max(0, B.automatTageslimit - heute), max = B.automatTageslimit }
    end
    return d
end)

---------------------------------------------------------------------------
-- Überweisung (nur per Kontonummer), Bargeld
---------------------------------------------------------------------------

local function nrNorm(nr) return tostring(nr or ''):gsub('[%s%-]', '') end

lib.callback.register('ds_bank:server:empfaenger', function(src, nr)
    if not aktiv(src, { schalter = true, app = true }) then return nil end
    local k = kontoNr[nrNorm(nr)]
    if not k then return nil end
    return { name = k.name or 'Unbekannt', typ = k.typ, gefroren = gefroren(k) }
end)

local drossel = {}
lib.callback.register('ds_bank:server:ueberweisen', function(src, nr, betrag, zweck)
    local s, von = aktiv(src, { schalter = true, app = true })
    if not s then return false, von end
    if drossel[src] and GetGameTimer() - drossel[src] < 1500 then return false, 'Einen Moment …' end
    drossel[src] = GetGameTimer()
    if von.typ == 'privat' and von.ref ~= cidVon(src) then return false, 'Kein Zugriff.' end
    if von.typ == 'firma' and not darf(src, von) then return false, 'Keine Berechtigung für dieses Firmenkonto.' end
    local an = kontoNr[nrNorm(nr)]
    betrag = math.floor(tonumber(betrag) or 0)
    zweck = type(zweck) == 'string' and zweck:gsub('[%c]', ' '):sub(1, 120) or ''
    if not an then return false, 'Diese Kontonummer gibt es nicht.' end
    if an.nr == von.nr then return false, 'Überweisung an das gleiche Konto.' end
    if betrag < 1 or betrag > 10000000 then return false, 'Ungültiger Betrag.' end
    if gefroren(von) then return false, 'Dein Konto ist eingefroren.' end
    if gefroren(an) then return false, 'Das Empfängerkonto ist eingefroren.' end
    if saldo(von) < betrag then return false, 'Nicht genug Guthaben.' end
    local text = ('Überweisung an %s'):format(an.name or an.nr)
    if not abbuchen(von, betrag, text) then return false, 'Abbuchung fehlgeschlagen.' end
    if not gutschreiben(an, betrag, ('Überweisung von %s'):format(von.name or von.nr)) then
        gutschreiben(von, betrag, 'Rückbuchung')
        return false, 'Gutschrift fehlgeschlagen – Betrag zurückgebucht.'
    end
    buchen(von, -betrag, text, 'Überweisung', an, zweck)
    buchen(an, betrag, ('Überweisung von %s'):format(von.name or von.nr), 'Überweisung', von, zweck)
    if an.typ == 'privat' then
        local p = exports.qbx_core:GetPlayerByCitizenId(an.ref)
        if p then notify(p.PlayerData.source, ('Zahlungseingang: %s von %s%s'):format(geld(betrag), von.name or von.nr, zweck ~= '' and (' – ' .. zweck) or ''), 'success') end
    end
    log(('Überweisung %s von %s (%s) an %s (%s): %s'):format(geld(betrag), von.nr, von.name or '?', an.nr, an.name or '?', zweck), { source = src })
    return true, ('%s an %s überwiesen.'):format(geld(betrag), an.name or an.nr)
end)

lib.callback.register('ds_bank:server:bargeld', function(src, art, betrag)
    local s, k = aktiv(src, { schalter = true, atm = true })
    if not s then return false, k end
    betrag = math.floor(tonumber(betrag) or 0)
    if betrag < 1 or betrag > 1000000 then return false, 'Ungültiger Betrag.' end
    if gefroren(k) then return false, 'Das Konto ist eingefroren.' end
    if art == 'abheben' then
        local c = s.karte and kartenZeile(s.karte)
        if s.quelle == 'atm' and c then
            local tag = tonumber(os.date('%Y%m%d'))
            local heute = c.tag == tag and c.tag_summe or 0
            if heute + betrag > B.automatTageslimit then return false, ('Tageslimit am Automaten: noch %s.'):format(geld(B.automatTageslimit - heute)) end
            MySQL.update.await('UPDATE ds_bank_karten SET tag = ?, tag_summe = ? WHERE id = ?', { tag, heute + betrag, c.id })
        end
        if not abbuchen(k, betrag, 'Abhebung') then return false, 'Nicht genug Guthaben.' end
        exports.qbx_core:AddMoney(src, 'cash', betrag, 'Abhebung')
        buchen(k, -betrag, s.quelle == 'atm' and 'Abhebung am Geldautomaten' or 'Abhebung am Schalter', 'Bargeld')
    elseif art == 'einzahlen' then
        if not exports.qbx_core:RemoveMoney(src, 'cash', betrag, 'Einzahlung') then return false, 'Nicht genug Bargeld dabei.' end
        if not gutschreiben(k, betrag, 'Einzahlung') then exports.qbx_core:AddMoney(src, 'cash', betrag, 'Rückgabe') return false, 'Einzahlung nicht möglich.' end
        buchen(k, betrag, s.quelle == 'atm' and 'Einzahlung am Geldautomaten' or 'Einzahlung am Schalter', 'Bargeld')
    else
        return false
    end
    return true
end)

lib.callback.register('ds_bank:server:rechnungZahlen', function(src, id)
    local s, k = aktiv(src, { schalter = true, app = true })
    if not s then return false, k end
    if k.typ ~= 'privat' or k.ref ~= cidVon(src) then return false, 'Rechnungen zahlst du vom Privatkonto.' end
    if gefroren(k) then return false, 'Das Konto ist eingefroren.' end
    local ok, a, b = pcall(function() return exports.ds_billing:Bezahlen(src, id) end)
    if not ok then return false, 'Rechnungen gerade nicht verfügbar.' end
    return a, b or (a and 'Rechnung bezahlt.' or nil)
end)

---------------------------------------------------------------------------
-- Karten verwalten: sperren, Ersatzkarte, PIN ändern, Karte für Firmenkonto
---------------------------------------------------------------------------

lib.callback.register('ds_bank:server:karteSperren', function(src, id)
    local c = kartenZeile(id)
    local k = c and kontoNr[c.konto]
    if not k then return false end
    if c.inhaber_cid ~= cidVon(src) and not darf(src, k) then return false, 'Kein Zugriff auf diese Karte.' end
    MySQL.update.await("UPDATE ds_bank_karten SET status = 'gesperrt', grund = 'Inhaber' WHERE id = ?", { c.id })
    log(('Karte ···· %s gesperrt (Konto %s)'):format(c.nummer:sub(-4), k.nr), { source = src })
    return true, 'Karte gesperrt. Eine neue Karte gibt es am Schalter.'
end)

local function hatAusweis(src)
    local cid = cidVon(src)
    for _, s in pairs(ox:Search(src, 'slots', I.ausweis) or {}) do
        if s.metadata and s.metadata.citizenid == cid then return true end
    end
    return false
end

---Ersatzkarte am Schalter (ohne Karte, mit eigenem Ausweis): ref = 'privat' oder Firmen-Kontonummer
lib.callback.register('ds_bank:server:ersatzkarte', function(src, wofuer)
    if not amSchalter(src) then return false, 'Nur am Bankschalter.' end
    local cid = cidVon(src)
    if not cid then return false end
    if not hatAusweis(src) then return false, 'Bitte deinen Personalausweis vorlegen.' end
    local k
    if wofuer == 'privat' then k = privatKonto(cid, nameVon(src))
    else
        k = kontoNr[nrNorm(wofuer)]
        if not k or k.typ ~= 'firma' or not darf(src, k) then return false, 'Keine Berechtigung für dieses Konto.' end
    end
    if saldo(k) < B.ersatzkartePreis or not abbuchen(k, B.ersatzkartePreis, 'Gebühr Ersatzkarte') then
        return false, ('Die Ersatzkarte kostet %s – nicht genug Guthaben.'):format(geld(B.ersatzkartePreis))
    end
    buchen(k, -B.ersatzkartePreis, 'Gebühr Ersatzkarte', 'Gebühren')
    MySQL.update.await("UPDATE ds_bank_karten SET status = 'gesperrt', grund = 'Ersatzkarte' WHERE konto = ? AND inhaber_cid = ? AND status = 'aktiv'", { k.nr, cid })
    local c, grund = karteAusgeben(src, k, k.typ == 'privat' and nameVon(src) or (k.name or 'Firmenkonto'))
    if not c then
        gutschreiben(k, B.ersatzkartePreis, 'Erstattung Ersatzkarte')
        return false, grund
    end
    return true, ('Neue Karte ···· %s ausgegeben. PIN steht im Brief – bitte ändern!'):format(c.nummer:sub(-4))
end)

lib.callback.register('ds_bank:server:pinAendern', function(src, slot, alt, neu)
    if not amSchalter(src) then return false, 'Nur am Bankschalter.' end
    local item = ox:GetSlot(src, tonumber(slot) or 0)
    local c = item and item.name == I.karte and item.metadata and kartenZeile(item.metadata.karte)
    if not c then return false, 'Karte nicht gefunden.' end
    if c.inhaber_cid ~= cidVon(src) then return false, 'Nur der Karteninhaber kann die PIN ändern.' end
    if not tostring(neu or ''):match('^%d%d%d%d$') then return false, 'Die neue PIN muss vierstellig sein.' end
    if neu == '0000' or neu == '1234' then return false, 'Diese PIN ist zu einfach.' end
    local ok, grund = pinPruefen(c, alt)
    if not ok then return false, grund end
    MySQL.update.await('UPDATE ds_bank_karten SET pin = ?, fehl = 0 WHERE id = ?', { pinHash(c.id, neu), c.id })
    log(('PIN der Karte ···· %s geändert'):format(c.nummer:sub(-4)), { source = src })
    return true, 'PIN geändert.'
end)

---Firmenkonto einfrieren/freigeben durch die Organisation (nicht, wenn das MDT es eingefroren hat)
lib.callback.register('ds_bank:server:orgEinfrieren', function(src, nr, an)
    local k = kontoNr[nrNorm(nr)]
    if not k or k.typ ~= 'firma' or not darf(src, k) then return false, 'Keine Berechtigung.' end
    if not an and k.gefroren_von == 'mdt' then return false, 'Eingefroren über das MDT – nur die Polizei kann freigeben.' end
    return Bank.einfrieren(k, an, 'org', an and 'Durch die Organisation eingefroren' or nil, nameVon(src))
end)

---------------------------------------------------------------------------
-- Einfrieren (MDT, Organisation): keine Ein- und Ausgänge
---------------------------------------------------------------------------

Bank = {}

function Bank.einfrieren(k, an, von, grund, wer)
    k.gefroren, k.gefroren_von, k.gefroren_grund, k.gefroren_zeit, k.gefroren_wer = an and 1 or 0, an and von or nil, an and grund or nil, an and jetzt() or nil, an and wer or nil
    MySQL.update.await('UPDATE ds_bank_konten SET gefroren = ?, gefroren_von = ?, gefroren_grund = ?, gefroren_zeit = ?, gefroren_wer = ? WHERE nr = ?',
        { k.gefroren, k.gefroren_von, k.gefroren_grund, k.gefroren_zeit, k.gefroren_wer, k.nr })
    if k.typ == 'firma' then pcall(function() RB:SetFrozen(orgId(k), an == true) end) end
    if k.typ == 'privat' then
        local p = exports.qbx_core:GetPlayerByCitizenId(k.ref)
        if p then notify(p.PlayerData.source, an and 'Dein Bankkonto wurde eingefroren. Alle Ein- und Ausgänge sind gesperrt.' or 'Dein Bankkonto ist wieder freigegeben.', an and 'error' or 'success') end
    end
    log(('Konto %s (%s) %s (%s%s)'):format(k.nr, k.name or '?', an and 'eingefroren' or 'freigegeben', von or '?', grund and (': ' .. grund) or ''), {})
    return true, an and 'Konto eingefroren.' or 'Konto freigegeben.'
end

-- Privatkonten: Qbox-Bankbewegungen eingefrorener Konten blockieren (Gehalt, Kartenzahlung, Rechnungen …)
CreateThread(function()
    Wait(2000)
    local function sperre(p)
        if p.moneyType ~= 'bank' or not p.source then return end
        local cid = cidVon(p.source)
        local k = cid and kontoRef[cid]
        if gefroren(k) then return false end
    end
    exports.qbx_core:registerHook('removeMoney', sperre)
    exports.qbx_core:registerHook('addMoney', sperre)
end)

---------------------------------------------------------------------------
-- Neue Spieler: Privatkonto mit Karte und PIN-Brief
---------------------------------------------------------------------------

AddEventHandler('QBCore:Server:OnPlayerLoaded', function()
    local src = source
    SetTimeout(4000, function()
        local cid = cidVon(src)
        if not cid then return end
        local k = privatKonto(cid, nameVon(src))
        local vorhanden = MySQL.scalar.await('SELECT COUNT(*) FROM ds_bank_karten WHERE konto = ? AND inhaber_cid = ?', { k.nr, cid })
        if (tonumber(vorhanden) or 0) == 0 then
            local c = karteAusgeben(src, k, nameVon(src))
            if c then notify(src, ('Willkommen bei der %s! Deine Karte und der Brief mit der PIN liegen im Inventar.'):format(B.voll), 'success')
            else notify(src, 'Deine Bankkarte liegt am Bankschalter zur Abholung bereit (Ersatzkarte, mit Ausweis).') end
        end
    end)
end)

lib.callback.register('ds_bank:server:geschaeftKarte', function(src, nr)
    if not amSchalter(src) then return false, 'Nur am Bankschalter.' end
    if not hatAusweis(src) then return false, 'Bitte deinen Personalausweis vorlegen.' end
    local k = kontoNr[nrNorm(nr)]
    if not k or k.typ ~= 'firma' or not darf(src, k) then return false, 'Keine Berechtigung für dieses Konto.' end
    local c, grund = karteAusgeben(src, k, k.name or 'Firmenkonto')
    if not c then return false, grund end
    return true, ('Firmenkarte ···· %s ausgegeben. PIN steht im Brief.'):format(c.nummer:sub(-4))
end)

---------------------------------------------------------------------------
-- Für andere Resources
---------------------------------------------------------------------------

---Kontonummer eines Charakters (Privatkonto) oder Organisationskontos (Renewed-ID)
exports('Kontonummer', function(ref, org)
    local k = org and orgKonto(ref, RB:GetAccountName(ref)) or kontoRef[ref]
    return k and gruppiert(k.nr, 4) or nil
end)

exports('Gefroren', function(cid) return gefroren(kontoRef[cid]) end)

---Kartenzahlung erlaubt? (eigene aktive Karte des Privatkontos im Inventar)
exports('HatKarte', function(src)
    if not B.kartenzahlungNurMitKarte then return true end
    local cid = cidVon(src)
    local k = cid and kontoRef[cid]
    if not k then return false end
    for _, s in pairs(ox:Search(src, 'slots', I.karte) or {}) do
        local c = s.metadata and kartenZeile(s.metadata.karte)
        if c and c.konto == k.nr and c.status == 'aktiv' then return true end
    end
    return false
end)

---MDT: Kontoinfo einer Person
exports('KontoInfo', function(cid)
    local k = kontoRef[cid]
    if not k then return nil end
    return { nr = gruppiert(k.nr, 4), gefroren = gefroren(k), von = k.gefroren_von, grund = k.gefroren_grund, zeit = k.gefroren_zeit, wer = k.gefroren_wer }
end)

---MDT: Konto (Bürger-ID oder Kontonummer) einfrieren/freigeben
exports('Einfrieren', function(ziel, an, grund, wer)
    local k = kontoRef[ziel] or kontoNr[nrNorm(ziel)]
    if not k then return false, 'Konto nicht gefunden.' end
    if an and gefroren(k) then return false, 'Das Konto ist bereits eingefroren.' end
    return Bank.einfrieren(k, an == true, 'mdt', grund, wer)
end)
