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
end)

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

    local id = MySQL.insert.await([[
        INSERT INTO ds_rechnungen (typ, empfaenger, empfaenger_name, aussteller, aussteller_name, job, job_label, betrag, grund)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], { jobConfig.typ, recipient, charName(target), issuer.PlayerData.citizenid, charName(issuer), job.name, job.label, amount, reason })

    local label = Config.Labels[jobConfig.typ]
    notify(targetId, ('%s von %s über %s: %s\nBezahlen mit /%s'):format(label, job.label, formatMoney(amount), reason, Config.Command), 'warning')
    mail(recipient, job.label, ('%s #%d über %s'):format(label, id, formatMoney(amount)),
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
    ]], { job.name, STATUS_OPEN }), player.PlayerData.citizenid, job.isboss == true
end)

lib.callback.register('ds_billing:server:cancel', function(src, id)
    local player = getPlayer(src)
    id = tonumber(id)
    local job = player and player.PlayerData.job
    if not id or not job then return false end

    local bill = MySQL.single.await('SELECT aussteller, job, empfaenger, typ FROM ds_rechnungen WHERE id = ? AND status = ?', { id, STATUS_OPEN })
    if not bill or bill.job ~= job.name then return false end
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
---@param data { recipient: string, recipientName: string, issuer: string, issuerName: string, job: string, jobLabel: string, typ: 'rechnung'|'bussgeld', amount: integer, reason: string }
---@return integer? id
exports('CreateBill', function(data)
    local amount = math.floor(tonumber(data.amount) or 0)
    local reason = trimText(data.reason, 255)
    if amount < 1 or not reason or not Config.Labels[data.typ] then return nil end

    local id = MySQL.insert.await([[
        INSERT INTO ds_rechnungen (typ, empfaenger, empfaenger_name, aussteller, aussteller_name, job, job_label, betrag, grund)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], { data.typ, data.recipient, data.recipientName, data.issuer, data.issuerName, data.job, data.jobLabel, amount, reason })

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
