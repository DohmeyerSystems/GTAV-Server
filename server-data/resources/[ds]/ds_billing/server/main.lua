-- Logs: Konsole + Discord über ds_logs (falls gestartet)
---Mail ins Handy-Postfach (ds_handy), kommt auch offline an
local function mail(citizenid, von, betreff, text)
    if citizenid and GetResourceState('ds_handy') == 'started' then exports.ds_handy:Mail(citizenid, von, betreff, text) end
end

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

local STATUS_OPEN, STATUS_PAID, STATUS_CANCELLED = 'offen', 'bezahlt', 'storniert'

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_rechnungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `typ` varchar(20) NOT NULL,
            `empfaenger` varchar(50) NOT NULL,
            `empfaenger_name` varchar(100) NOT NULL,
            `aussteller` varchar(50) NOT NULL,
            `aussteller_name` varchar(100) NOT NULL,
            `job` varchar(50) NOT NULL,
            `job_label` varchar(100) NOT NULL,
            `betrag` int(11) NOT NULL,
            `grund` varchar(255) NOT NULL,
            `status` varchar(20) NOT NULL DEFAULT 'offen',
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            `erledigt_am` timestamp NULL DEFAULT NULL,
            `erledigt_von` varchar(100) DEFAULT NULL,
            PRIMARY KEY (`id`),
            KEY `empfaenger_status` (`empfaenger`, `status`),
            KEY `job_status` (`job`, `status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    -- Firmen (ds_firmen): ausstellende Firma, Auftrag, Positionen. Nur hinzufügen, wenn die Spalte fehlt.
    local function spalte(name, def)
        local da = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { 'ds_rechnungen', name })
        if (da or 0) == 0 then MySQL.query.await(('ALTER TABLE `ds_rechnungen` ADD COLUMN `%s` %s'):format(name, def)) end
    end
    spalte('firma', 'int(11) DEFAULT NULL')
    spalte('auftrag', 'int(11) DEFAULT NULL')
    spalte('positionen', 'longtext DEFAULT NULL')
    local idx = MySQL.scalar.await("SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'ds_rechnungen' AND INDEX_NAME = 'firma_status'")
    if (idx or 0) == 0 then MySQL.query.await('ALTER TABLE `ds_rechnungen` ADD KEY `firma_status` (`firma`, `status`)') end
end)

---Empfänger ist eine Firma (ds_firmen): „firma:<id>“ – kein Charakter, keine Mail/Benachrichtigung von hier
local function istFirma(empfaenger) return type(empfaenger) == 'string' and empfaenger:sub(1, 6) == 'firma:' end

local function getPlayer(src)
    return exports.qbx_core:GetPlayer(src)
end

local function charName(player)
    local c = player.PlayerData.charinfo
    return ('%s %s'):format(c.firstname, c.lastname)
end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Rechnungen', description = msg, type = kind or 'inform', duration = 10000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

---Job-Konfiguration des Spielers, wenn er im Dienst ist und ausstellen darf
---@return table? jobConfig, table? job
local function getBillingJob(player)
    local job = player and player.PlayerData.job
    local jobConfig = job and Config.Jobs[job.name]
    if not jobConfig or not job.onduty then return nil end
    return jobConfig, job
end

---Konto, für das der Spieler ausstellt: Job-Konto oder – im übernommenen Betrieb (ds_firmen) – das Firmenkonto
---@return string konto, string label, integer? firma
local function ausstellerKonto(src, job)
    if GetResourceState('ds_firmen') == 'started' then
        local ok, bd = pcall(function() return exports.ds_firmen:BetriebsDienst(src) end)
        if ok and bd then return bd.konto, bd.name, bd.firma end
    end
    return job.name, job.label, nil
end

local function trimText(value, maxLength)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    if value == '' or #value > maxLength then return nil end
    return value
end

---------------------------------------------------------------------------
-- Ausstellen
---------------------------------------------------------------------------

lib.callback.register('ds_billing:server:create', function(src, targetId, data)
    local issuer = getPlayer(src)
    local jobConfig, job = getBillingJob(issuer)
    if not jobConfig then return false, 'Du darfst gerade keine Rechnungen ausstellen (nicht im Dienst?).' end

    targetId = tonumber(targetId)
    local target = targetId and getPlayer(targetId)
    if not target or targetId == src then return false, 'Ungültiger Empfänger.' end

    local dist = #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(targetId)))
    if dist > Config.Distance + 2.0 then return false, 'Empfänger ist zu weit entfernt.' end

    local amount = type(data) == 'table' and tonumber(data.amount)
    if not amount or amount ~= math.floor(amount) or amount < 1 or amount > jobConfig.maxAmount then
        return false, ('Betrag muss zwischen 1 und %s liegen.'):format(formatMoney(jobConfig.maxAmount))
    end

    local reason = trimText(data.reason, 200)
    if not reason or #reason < 3 then return false, 'Bitte einen Grund angeben (3–200 Zeichen).' end

    local recipient = target.PlayerData.citizenid
    local openCount = MySQL.scalar.await('SELECT COUNT(*) FROM ds_rechnungen WHERE empfaenger = ? AND status = ?', { recipient, STATUS_OPEN })
    if openCount >= Config.MaxOpenPerPlayer then
        return false, 'Der Empfänger hat zu viele offene Rechnungen.'
    end

    local konto, kontoLabel, firma = ausstellerKonto(src, job)
    local id = MySQL.insert.await([[
        INSERT INTO ds_rechnungen (typ, empfaenger, empfaenger_name, aussteller, aussteller_name, job, job_label, betrag, grund, firma)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULLIF(?, 0))
    ]], { jobConfig.typ, recipient, charName(target), issuer.PlayerData.citizenid, charName(issuer), konto, kontoLabel, amount, reason, firma or 0 })

    local label = Config.Labels[jobConfig.typ]
    notify(targetId, ('%s von %s über %s: %s\nBezahlen mit /%s'):format(label, kontoLabel, formatMoney(amount), reason, Config.Command), 'warning')
    mail(recipient, kontoLabel, ('%s #%d über %s'):format(label, id, formatMoney(amount)),
        ('%s #%d\n\nBetrag: %s\nGrund: %s\nAusgestellt von: %s\n\nBezahlen mit /%s, im Tablet oder in der Rechnungen-App.'):format(label, id, formatMoney(amount), reason, charName(issuer), Config.Command))
    if jobConfig.typ == 'bussgeld' and amount >= 100 then if GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'bussgeld') end end
    log('rechnung', ('%s #%d über %s ausgestellt (%s)'):format(label, id, formatMoney(amount), job.label), {
        source = src, target = targetId, fields = { { name = 'Grund', value = reason } },
    })
    return true
end)

---------------------------------------------------------------------------
-- Eigene Rechnungen
---------------------------------------------------------------------------

lib.callback.register('ds_billing:server:getMine', function(src)
    local player = getPlayer(src)
    if not player then return {} end
    return MySQL.query.await([[
        SELECT id, typ, job_label, aussteller_name, betrag, grund, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_rechnungen WHERE empfaenger = ? AND status = ? ORDER BY id DESC
    ]], { player.PlayerData.citizenid, STATUS_OPEN })
end)

---Rechnung vom Bankkonto des Spielers bezahlen (Menü, Tablet, Handy-App)
local function bezahlen(src, id)
    local player = getPlayer(src)
    id = tonumber(id)
    if not player or not id then return false, 'Ungültige Rechnung.' end

    local citizenid = player.PlayerData.citizenid
    local bill = MySQL.single.await('SELECT * FROM ds_rechnungen WHERE id = ? AND empfaenger = ? AND status = ?', { id, citizenid, STATUS_OPEN })
    if not bill then return false, 'Rechnung nicht gefunden oder bereits erledigt.' end

    if exports.qbx_core:GetMoney(src, 'bank') < bill.betrag then
        return false, 'Nicht genug Geld auf dem Bankkonto.'
    end

    -- Status atomar umsetzen: verhindert doppeltes Bezahlen bei schnellem Klicken
    local changed = MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NOW(), erledigt_von = ? WHERE id = ? AND status = ?',
        { STATUS_PAID, charName(player), id, STATUS_OPEN })
    if changed ~= 1 then return false, 'Rechnung wurde bereits erledigt.' end

    local label = Config.Labels[bill.typ] or 'Rechnung'
    if not exports.qbx_core:RemoveMoney(src, 'bank', bill.betrag, ('%s #%d %s'):format(label, id, bill.job_label)) then
        MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NULL, erledigt_von = NULL WHERE id = ?', { STATUS_OPEN, id })
        return false, 'Zahlung fehlgeschlagen.'
    end

    -- Firmenrechnung: ds_firmen bucht ins Firmenjournal (Umsatzsteuer, Auftrag „bezahlt“). Geht das nicht, wie bisher aufs Konto.
    if bill.firma and GetResourceState('ds_firmen') == 'started' then
        local ok, erledigt = pcall(function() return exports.ds_firmen:RechnungBezahlt(bill, charName(player)) end)
        if ok and erledigt == true then
            log('rechnung', ('%s #%d über %s an %s bezahlt'):format(label, id, formatMoney(bill.betrag), bill.job_label), { source = src })
            return true
        end
        log('rechnung', ('Rechnung #%d: ds_firmen hat die Zahlung nicht verbucht – Gutschrift direkt aufs Konto %s'):format(id, bill.job), { source = src })
    end

    local jobConfig = Config.Jobs[bill.job]
    -- keine Provision auf die eigene Rechnung (z. B. Mechaniker repariert sein eigenes Auto)
    local commission = bill.aussteller == bill.empfaenger and 0 or math.floor(bill.betrag * (jobConfig and jobConfig.commission or 0))
    local toCompany = bill.betrag - commission

    -- Zielkonto: Firmenkonto des Jobs oder abweichendes Konto (z. B. Bußgelder -> Staatskasse)
    local target = Config.TargetAccounts[bill.job]
    local account = target and target.account or bill.job
    if not exports['Renewed-Banking']:GetJobAccount(account) then
        exports['Renewed-Banking']:CreateJobAccount({ name = account, label = target and target.label or bill.job_label }, 0)
    end
    exports['Renewed-Banking']:addAccountMoney(account, toCompany)
    pcall(function()
        exports['Renewed-Banking']:handleTransaction(account, ('%s #%d'):format(label, id), toCompany, bill.grund,
            charName(player), bill.job_label, 'deposit')
    end)

    if commission > 0 then
        -- funktioniert auch, wenn der Aussteller offline ist
        exports.qbx_core:AddMoney(bill.aussteller, 'bank', commission, ('Provision %s #%d'):format(label, id))
    end

    local issuerPlayer = exports.qbx_core:GetPlayerByCitizenId(bill.aussteller)
    if issuerPlayer then
        notify(issuerPlayer.PlayerData.source, ('%s #%d über %s wurde von %s bezahlt.'):format(label, id, formatMoney(bill.betrag), charName(player)), 'success')
    end
    log('rechnung', ('%s #%d über %s bezahlt'):format(label, id, formatMoney(bill.betrag)), {
        source = src,
        fields = {
            { name = 'An Firma', value = ('%s: %s'):format(bill.job_label, formatMoney(toCompany)), inline = true },
            { name = 'Provision', value = ('%s an %s'):format(formatMoney(commission), bill.aussteller_name), inline = true },
        },
    })
    return true
end

lib.callback.register('ds_billing:server:pay', bezahlen)
exports('Bezahlen', bezahlen)

---------------------------------------------------------------------------
-- Ausgestellte Rechnungen der Firma
---------------------------------------------------------------------------

lib.callback.register('ds_billing:server:getIssued', function(src)
    local player = getPlayer(src)
    local job = player and player.PlayerData.job
    if not job or not Config.Jobs[job.name] then return nil end

    return MySQL.query.await([[
        SELECT id, typ, empfaenger_name, aussteller, aussteller_name, betrag, grund, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_rechnungen WHERE job = ? AND status = ? ORDER BY id DESC LIMIT 100
    ]], { (ausstellerKonto(src, job)), STATUS_OPEN }), player.PlayerData.citizenid, job.isboss == true
end)

lib.callback.register('ds_billing:server:cancel', function(src, id)
    local player = getPlayer(src)
    id = tonumber(id)
    local job = player and player.PlayerData.job
    if not id or not job then return false end

    local bill = MySQL.single.await('SELECT aussteller, job, empfaenger, typ FROM ds_rechnungen WHERE id = ? AND status = ?', { id, STATUS_OPEN })
    if not bill or bill.job ~= (ausstellerKonto(src, job)) then return false end
    if bill.aussteller ~= player.PlayerData.citizenid and not job.isboss then return false end

    local changed = MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NOW(), erledigt_von = ? WHERE id = ? AND status = ?',
        { STATUS_CANCELLED, charName(player), id, STATUS_OPEN })
    if changed ~= 1 then return false end

    mail(bill.empfaenger, job.label, ('Storno: %s #%d'):format(Config.Labels[bill.typ] or 'Rechnung', id),
        ('%s #%d wurde storniert. Sie müssen nichts mehr bezahlen.'):format(Config.Labels[bill.typ] or 'Rechnung', id))
    local recipient = exports.qbx_core:GetPlayerByCitizenId(bill.empfaenger)
    if recipient then
        notify(recipient.PlayerData.source, ('%s #%d wurde storniert.'):format(Config.Labels[bill.typ] or 'Rechnung', id), 'inform')
    end
    log('rechnung', ('Rechnung #%d storniert'):format(id), { source = src })
    return true
end)

---Rechnung/Bußgeld ohne Nähe-Prüfung anlegen (für andere Resources, z. B. ds_mdt).
---Empfänger kann offline sein. Geld geht beim Bezahlen an das Firmenkonto von `job`.
---Firmen (ds_firmen) geben zusätzlich firma, auftrag und positionen mit; recipient kann „firma:<id>“ sein.
---@param data { recipient: string, recipientName: string, issuer: string, issuerName: string, job: string, jobLabel: string, typ: 'rechnung'|'bussgeld', amount: integer, reason: string, firma?: integer, auftrag?: integer, positionen?: table }
---@return integer? id
exports('CreateBill', function(data)
    local amount = math.floor(tonumber(data.amount) or 0)
    local reason = trimText(data.reason, 255)
    if amount < 1 or not reason or not Config.Labels[data.typ] then return nil end
    -- Firmenrechnungen höchstens so groß, wie ds_firmen buchen kann (Config.Finanzen.maxBetrag), sonst ginge die Zahlung ohne Journal und Umsatzsteuer aufs Konto
    if tonumber(data.firma) and amount > 10000000 then return nil end

    local id = MySQL.insert.await([[
        INSERT INTO ds_rechnungen (typ, empfaenger, empfaenger_name, aussteller, aussteller_name, job, job_label, betrag, grund, firma, auftrag, positionen)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], { data.typ, data.recipient, data.recipientName, data.issuer, data.issuerName, data.job, data.jobLabel, amount, reason,
          tonumber(data.firma), tonumber(data.auftrag), type(data.positionen) == 'table' and json.encode(data.positionen) or nil })
    if not id then return nil end
    if istFirma(data.recipient) then
        log('rechnung', ('%s #%d über %s an Firma %s (%s)'):format(Config.Labels[data.typ], id, formatMoney(amount), data.recipientName, data.jobLabel))
        return id
    end

    mail(data.recipient, data.jobLabel, ('%s #%d über %s'):format(Config.Labels[data.typ], id, formatMoney(amount)),
        ('%s #%d\n\nBetrag: %s\nGrund: %s\nAusgestellt von: %s\n\nBezahlen mit /%s, im Tablet oder in der Rechnungen-App.'):format(
            Config.Labels[data.typ], id, formatMoney(amount), reason, data.issuerName or data.jobLabel, Config.Command))
    local target = exports.qbx_core:GetPlayerByCitizenId(data.recipient)
    if target then
        notify(target.PlayerData.source, ('%s von %s über %s: %s\nBezahlen mit /%s oder im Tablet (F6)'):format(
            Config.Labels[data.typ], data.jobLabel, formatMoney(amount), reason, Config.Command), 'warning')
    end
    log('rechnung', ('%s #%d über %s ausgestellt (%s, über %s)'):format(Config.Labels[data.typ], id, formatMoney(amount), data.jobLabel, GetInvokingResource() or '?'), {
        fields = { { name = 'Empfänger', value = data.recipientName, inline = true }, { name = 'Aussteller', value = data.issuerName, inline = true }, { name = 'Grund', value = reason } },
    })
    return id
end)

-- Für andere Resources (z. B. späteres MDT oder Handy-App)
exports('GetOpenBills', function(citizenid)
    return MySQL.query.await('SELECT * FROM ds_rechnungen WHERE empfaenger = ? AND status = ?', { citizenid, STATUS_OPEN })
end)

---------------------------------------------------------------------------
-- Firmen (ds_firmen): Listen, Storno, Eingangsrechnungen
---------------------------------------------------------------------------

local FELDER = "id, typ, empfaenger, empfaenger_name, aussteller_name, job, job_label, betrag, grund, status, firma, auftrag, positionen, UNIX_TIMESTAMP(erstellt_am) AS erstellt, UNIX_TIMESTAMP(erledigt_am) AS erledigt, erledigt_von"

---Ausgang (von der Firma gestellt) und Eingang (an die Firma), neueste zuerst
exports('FirmaRechnungen', function(firmaId, limit)
    firmaId = tonumber(firmaId)
    if not firmaId then return { ausgang = {}, eingang = {} } end
    limit = math.min(tonumber(limit) or 100, 200)
    return {
        ausgang = MySQL.query.await(('SELECT %s FROM ds_rechnungen WHERE firma = ? ORDER BY id DESC LIMIT %d'):format(FELDER, limit), { firmaId }) or {},
        eingang = MySQL.query.await(('SELECT %s FROM ds_rechnungen WHERE empfaenger = ? ORDER BY id DESC LIMIT %d'):format(FELDER, limit), { 'firma:' .. firmaId }) or {},
    }
end)

---Eine Rechnung lesen (für Prüfungen in ds_firmen)
exports('Rechnung', function(id) return MySQL.single.await(('SELECT %s, aussteller FROM ds_rechnungen WHERE id = ?'):format(FELDER), { tonumber(id) }) end)

---Offene Firmenrechnung stornieren (nur die ausstellende Firma). → Rechnung oder nil
exports('FirmaStornieren', function(id, firmaId, von)
    id, firmaId = tonumber(id), tonumber(firmaId)
    local bill = id and MySQL.single.await('SELECT * FROM ds_rechnungen WHERE id = ? AND firma = ? AND status = ?', { id, firmaId, STATUS_OPEN })
    if not bill then return nil end
    local changed = MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NOW(), erledigt_von = ? WHERE id = ? AND status = ?',
        { STATUS_CANCELLED, tostring(von or ''):sub(1, 100), id, STATUS_OPEN })
    if changed ~= 1 then return nil end
    if not istFirma(bill.empfaenger) then
        local label = Config.Labels[bill.typ] or 'Rechnung'
        mail(bill.empfaenger, bill.job_label, ('Storno: %s #%d'):format(label, id), ('%s #%d wurde storniert. Sie müssen nichts mehr bezahlen.'):format(label, id))
        local p = exports.qbx_core:GetPlayerByCitizenId(bill.empfaenger)
        if p then notify(p.PlayerData.source, ('%s #%d von %s wurde storniert.'):format(label, id, bill.job_label), 'inform') end
    end
    log('rechnung', ('Rechnung #%d (%s) storniert von %s'):format(id, bill.job_label, tostring(von)))
    return bill
end)

---Eingangsrechnung einer Firma als bezahlt markieren (atomar). ds_firmen bucht danach das Geld; scheitert das → FirmaZuruecksetzen.
exports('FirmaErledigen', function(id, firmaId, von)
    id, firmaId = tonumber(id), tonumber(firmaId)
    local bill = id and MySQL.single.await('SELECT * FROM ds_rechnungen WHERE id = ? AND empfaenger = ? AND status = ?', { id, 'firma:' .. tostring(firmaId), STATUS_OPEN })
    if not bill then return nil end
    local changed = MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NOW(), erledigt_von = ? WHERE id = ? AND status = ?',
        { STATUS_PAID, tostring(von or ''):sub(1, 100), id, STATUS_OPEN })
    return changed == 1 and bill or nil
end)

exports('FirmaZuruecksetzen', function(id)
    return MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NULL, erledigt_von = NULL WHERE id = ? AND status = ?', { STATUS_OPEN, tonumber(id), STATUS_PAID }) == 1
end)

---Firma aufgelöst: alle offenen Rechnungen von ihr und an sie stornieren
exports('FirmaAlleStornieren', function(firmaId, grund)
    firmaId = tonumber(firmaId)
    if not firmaId then return 0 end
    return MySQL.update.await('UPDATE ds_rechnungen SET status = ?, erledigt_am = NOW(), erledigt_von = ? WHERE status = ? AND (firma = ? OR empfaenger = ?)',
        { STATUS_CANCELLED, tostring(grund or 'Firma aufgelöst'):sub(1, 100), STATUS_OPEN, firmaId, 'firma:' .. firmaId }) or 0
end)
