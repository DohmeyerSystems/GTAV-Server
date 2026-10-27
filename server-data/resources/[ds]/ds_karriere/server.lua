-- Karriere: Bewerbungen, Dienstzeit/Aufgaben, Theorie- und Praxisprüfungen, Beförderungen.
-- Akte je Charakter und Beruf: ds_karriere (minuten, aufgaben, pruefungen).

local akten = {}       -- "citizenid:job" -> { minuten, aufgaben, pruefungen, dirty }
local laufend = {}     -- source -> { job, rang, correct }
local cooldown = {}    -- "citizenid:job:rang" -> os.time()

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function now() return os.time() end
local function datum() return os.date('%d.%m.%Y') end

local function log(message, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('arbeit', message, opts) else print(('[karriere] %s'):format(message)) end
end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Karriere', description = msg, type = kind or 'inform', duration = 9000 })
end

local function charName(pd)
    return ('%s %s'):format(pd.charinfo.firstname, pd.charinfo.lastname)
end

---Nachricht an den Charakter: als Mail ins Postfach (ds_handy, kommt auch offline an), sonst npwd-Mail
local function mail(citizenid, sender, subject, message)
    if GetResourceState('ds_handy') == 'started' then
        exports.ds_handy:Mail(citizenid, sender, subject, message)
        return
    end
    if GetResourceState('npwd_qbx_mail') ~= 'started' then return end
    TriggerEvent('qb-phone:server:sendNewMailToOffline', citizenid, { sender = sender, subject = subject, message = message })
end

local function gradeName(job, grade)
    local j = exports.qbx_core:GetJobs()[job]
    return j and j.grades[grade] and j.grades[grade].name or ('Rang %d'):format(grade)
end

local function jobLabel(job)
    local cfg = Config.Laufbahnen[job]
    if cfg then return cfg.label end
    local j = exports.qbx_core:GetJobs()[job]
    return j and j.label or job
end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_karriere` (
            `citizenid` varchar(50) NOT NULL,
            `job` varchar(50) NOT NULL,
            `minuten` int(11) NOT NULL DEFAULT 0,
            `aufgaben` longtext NOT NULL DEFAULT '{}',
            `pruefungen` longtext NOT NULL DEFAULT '{}',
            PRIMARY KEY (`citizenid`, `job`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_bewerbungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `job` varchar(50) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `telefon` varchar(20) DEFAULT NULL,
            `text` text NOT NULL,
            `status` varchar(20) NOT NULL DEFAULT 'offen',
            `antwort` text DEFAULT NULL,
            `bearbeiter` varchar(100) DEFAULT NULL,
            `datum` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `job` (`job`, `status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_stellen` (
            `job` varchar(50) NOT NULL,
            `text` text NOT NULL,
            `offen` tinyint(1) NOT NULL DEFAULT 1,
            PRIMARY KEY (`job`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function akte(citizenid, job)
    local key = citizenid .. ':' .. job
    if akten[key] then return akten[key] end
    local row = MySQL.single.await('SELECT minuten, aufgaben, pruefungen FROM ds_karriere WHERE citizenid = ? AND job = ?', { citizenid, job })
    local a = {
        citizenid = citizenid, job = job,
        minuten = row and row.minuten or 0,
        aufgaben = row and json.decode(row.aufgaben) or {},
        pruefungen = row and json.decode(row.pruefungen) or {},
    }
    akten[key] = a
    return a
end

local function speichern(a)
    MySQL.prepare('INSERT INTO ds_karriere (citizenid, job, minuten, aufgaben, pruefungen) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE minuten = VALUES(minuten), aufgaben = VALUES(aufgaben), pruefungen = VALUES(pruefungen)',
        { a.citizenid, a.job, a.minuten, json.encode(a.aufgaben), json.encode(a.pruefungen) })
    a.dirty = false
end

local function flush()
    for _, a in pairs(akten) do
        if a.dirty then speichern(a) end
    end
end

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then flush() end end)

---------------------------------------------------------------------------
-- Dienstzeit und Aufgaben
---------------------------------------------------------------------------

---Firmenpersonal in einem übernommenen Betrieb (ds_firmen, Job auf Zeit): Ränge bestimmt die Firma, keine Laufbahn
local function imFirmenbetrieb(src)
    return GetResourceState('ds_firmen') == 'started' and exports.ds_firmen:BetriebsDienst(src) ~= nil
end

CreateThread(function()
    local tick = 0
    while true do
        Wait(60000)
        tick = tick + 1
        for _, id in ipairs(GetPlayers()) do
            local p = getPlayer(tonumber(id))
            local job = p and p.PlayerData.job
            if job and job.onduty and Config.Laufbahnen[job.name] and not imFirmenbetrieb(tonumber(id)) then
                local a = akte(p.PlayerData.citizenid, job.name)
                a.minuten = a.minuten + 1
                a.dirty = true
            end
        end
        if tick % 5 == 0 then flush() end
    end
end)

---Erledigte Arbeit zählen (von Job-Scripts aufgerufen), nur im Dienst
exports('Aufgabe', function(src, key, anzahl)
    local p = getPlayer(src)
    local job = p and p.PlayerData.job
    if not job or not job.onduty or not Config.Laufbahnen[job.name] or imFirmenbetrieb(src) then return end
    local a = akte(p.PlayerData.citizenid, job.name)
    a.aufgaben[key] = (a.aufgaben[key] or 0) + (anzahl or 1)
    a.dirty = true
end)

---------------------------------------------------------------------------
-- Anforderungen
---------------------------------------------------------------------------

---Stand für den nächsten Rang
local function fortschritt(citizenid, job, grade)
    local cfg = Config.Laufbahnen[job]
    if not cfg then return nil end
    local ziel = grade + 1
    local req = cfg.raenge[ziel]
    local a = akte(citizenid, job)
    local result = { job = job, rang = grade, rangName = gradeName(job, grade), stunden = math.floor(a.minuten / 6) / 10 }
    if not req then result.max = true return result end
    result.ziel = ziel
    result.zielName = gradeName(job, ziel)
    result.nurChef = req.nurChef == true
    local p = a.pruefungen[tostring(ziel)] or {}
    local liste, erfuellt = {}, true
    if req.stunden then
        local ok = a.minuten >= req.stunden * 60
        erfuellt = erfuellt and ok
        liste[#liste + 1] = { label = 'Dienststunden', ist = result.stunden, soll = req.stunden, ok = ok }
    end
    for key, soll in pairs(req.aufgaben or {}) do
        local ist = a.aufgaben[key] or 0
        erfuellt = erfuellt and ist >= soll
        liste[#liste + 1] = { label = (cfg.aufgabenLabel or {})[key] or key, ist = ist, soll = soll, ok = ist >= soll }
    end
    result.anforderungen = liste
    result.basisErfuellt = erfuellt and not req.nurChef
    if req.theorie then
        result.theorie = { label = Config.Pruefungen[req.theorie].label, bestanden = p.theorie }
        erfuellt = erfuellt and p.theorie ~= nil
    end
    if req.praxis then
        result.praxis = { bestanden = p.praxis, pruefer = p.pruefer, prueferRang = gradeName(job, req.prueferRang) }
        erfuellt = erfuellt and p.praxis ~= nil
    end
    result.mitPruefung = req.theorie ~= nil or req.praxis == true
    result.befoerderbar = erfuellt and not req.nurChef
    return result
end

local function setRang(citizenid, job, grade)
    local ok = exports.qbx_core:AddPlayerToJob(citizenid, job, grade)
    if not ok then return false end
    local p = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    if p then notify(p.PlayerData.source, ('Befördert! Du bist jetzt %s.'):format(gradeName(job, grade)), 'success') end
    mail(citizenid, jobLabel(job), 'Beförderung', ('Herzlichen Glückwunsch! Mit sofortiger Wirkung sind Sie %s bei %s.'):format(gradeName(job, grade), jobLabel(job)))
    log(('Beförderung: %s → %s (%s)'):format(citizenid, gradeName(job, grade), job))
    return true
end

---Nach einer bestandenen Prüfung automatisch befördern, wenn alles erfüllt ist
local function pruefeAutoBefoerderung(citizenid, job, grade)
    local f = fortschritt(citizenid, job, grade)
    if f and f.mitPruefung and f.befoerderbar then setRang(citizenid, job, f.ziel) end
end

---Für qbx_management: Beförderung nur mit erfüllten Anforderungen
exports('DarfRang', function(citizenid, job, newGrade, oldGrade)
    if not Config.Laufbahnen[job] or newGrade <= oldGrade then return true end
    if newGrade > oldGrade + 1 then return false end
    local f = fortschritt(citizenid, job, oldGrade)
    return f ~= nil and (f.befoerderbar or f.nurChef)
end)

---------------------------------------------------------------------------
-- Rechte
---------------------------------------------------------------------------

local function istPersonal(pd, job)
    local cfg = Config.Laufbahnen[job]
    return cfg and pd.job.name == job and (pd.job.isboss or pd.job.grade.level >= cfg.personalRang)
end

---------------------------------------------------------------------------
-- Übersicht für das Tablet
---------------------------------------------------------------------------

lib.callback.register('ds_karriere:server:daten', function(src)
    local p = getPlayer(src)
    if not p then return end
    local pd = p.PlayerData
    local stellen = {}
    local texte = {}
    for _, row in ipairs(MySQL.query.await('SELECT job, text, offen FROM ds_stellen') or {}) do texte[row.job] = row end
    for job, cfg in pairs(Config.Laufbahnen) do
        local t = texte[job]
        stellen[#stellen + 1] = {
            job = job, label = cfg.label, beruf = cfg.beruf,
            text = t and t.text or ('Wir suchen Verstärkung! Ausbildung zum/zur %s – bewirb dich mit ein paar Sätzen über dich.'):format(cfg.beruf),
            offen = not t or t.offen == 1 or t.offen == true,
            meinJob = pd.job.name == job,
        }
    end
    table.sort(stellen, function(a, b) return a.label < b.label end)

    local bewerbungen = MySQL.query.await('SELECT id, job, status, antwort, DATE_FORMAT(datum, "%d.%m.%Y") AS datum FROM ds_bewerbungen WHERE citizenid = ? ORDER BY id DESC LIMIT 10', { pd.citizenid }) or {}
    for _, b in ipairs(bewerbungen) do b.label = jobLabel(b.job) end

    local laufbahn = Config.Laufbahnen[pd.job.name] and fortschritt(pd.citizenid, pd.job.name, pd.job.grade.level) or nil
    if laufbahn then
        laufbahn.label = jobLabel(pd.job.name)
        laufbahn.dienstImTablet = Config.Laufbahnen[pd.job.name].dienstImTablet == true
        laufbahn.imDienst = pd.job.onduty == true
        laufbahn.leiter = {}
        local maxRang = 0
        for r in pairs(Config.Laufbahnen[pd.job.name].raenge) do maxRang = math.max(maxRang, r) end
        for r = 0, maxRang do laufbahn.leiter[r + 1] = gradeName(pd.job.name, r) end
        local a = akte(pd.citizenid, pd.job.name)
        local zeugnisse = {}
        for rang, pr in pairs(a.pruefungen) do
            if pr.theorie or pr.praxis then
                zeugnisse[#zeugnisse + 1] = { rang = gradeName(pd.job.name, tonumber(rang)), theorie = pr.theorie, praxis = pr.praxis, pruefer = pr.pruefer }
            end
        end
        laufbahn.zeugnisse = zeugnisse
        local wait = cooldown[pd.citizenid .. ':' .. pd.job.name .. ':' .. tostring(laufbahn.ziel)]
        laufbahn.cooldown = wait and wait > now() and (wait - now()) or 0
    end

    return { stellen = stellen, bewerbungen = bewerbungen, laufbahn = laufbahn, personal = istPersonal(pd, pd.job.name) and pd.job.name or nil, name = charName(pd) }
end)

---------------------------------------------------------------------------
-- Bewerbung
---------------------------------------------------------------------------

lib.callback.register('ds_karriere:server:bewerben', function(src, job, text)
    local p = getPlayer(src)
    local cfg = Config.Laufbahnen[job]
    if not p or not cfg or type(text) ~= 'string' then return false end
    local pd = p.PlayerData
    text = text:gsub('^%s+', ''):gsub('%s+$', '')
    if #text < Config.Bewerbung.minLaenge then return false, ('Schreib bitte etwas mehr über dich (mind. %d Zeichen).'):format(Config.Bewerbung.minLaenge) end
    text = text:sub(1, Config.Bewerbung.maxLaenge)
    if pd.job.name == job then return false, 'Du arbeitest bereits dort.' end
    local stelle = MySQL.single.await('SELECT offen FROM ds_stellen WHERE job = ?', { job })
    if stelle and stelle.offen == 0 then return false, 'Dort werden gerade keine Bewerbungen angenommen.' end
    local offen = MySQL.scalar.await('SELECT COUNT(*) FROM ds_bewerbungen WHERE citizenid = ? AND status IN ("offen", "gespraech")', { pd.citizenid }) or 0
    if offen >= Config.Bewerbung.maxOffen then return false, ('Du hast schon %d offene Bewerbungen.'):format(offen) end
    if MySQL.scalar.await('SELECT 1 FROM ds_bewerbungen WHERE citizenid = ? AND job = ? AND status IN ("offen", "gespraech")', { pd.citizenid, job }) then
        return false, 'Bei dieser Firma läuft schon eine Bewerbung von dir.'
    end
    local id = MySQL.insert.await('INSERT INTO ds_bewerbungen (job, citizenid, name, telefon, text) VALUES (?, ?, ?, ?, ?)',
        { job, pd.citizenid, charName(pd), pd.charinfo.phone, text })
    for _, other in ipairs(GetPlayers()) do
        local op = getPlayer(tonumber(other))
        if op and istPersonal(op.PlayerData, job) then
            notify(op.PlayerData.source, ('Neue Bewerbung von %s – Karriere-Tablet → Personal.'):format(charName(pd)), 'warning')
        end
    end
    log(('Bewerbung #%d bei %s von %s'):format(id, cfg.label, charName(pd)), { source = src })
    return true, ('Bewerbung an %s verschickt. Die Antwort kommt per Handy-Mail.'):format(cfg.label)
end)

lib.callback.register('ds_karriere:server:zurueckziehen', function(src, id)
    local p = getPlayer(src)
    if not p then return false end
    MySQL.update.await('UPDATE ds_bewerbungen SET status = "zurueckgezogen" WHERE id = ? AND citizenid = ? AND status IN ("offen", "gespraech")', { tonumber(id), p.PlayerData.citizenid })
    return true
end)

---------------------------------------------------------------------------
-- Personal: Bewerbungen, Mitarbeiter, Prüfungen, Beförderung, Stellenanzeige
---------------------------------------------------------------------------

local function personalJob(src)
    local p = getPlayer(src)
    if not p then return end
    local job = p.PlayerData.job.name
    if istPersonal(p.PlayerData, job) then return job, p.PlayerData end
end

local function prueferFuer(pd, job, req)
    if pd.job.name ~= job or not req or not req.praxis then return false end
    return pd.job.isboss or pd.job.grade.level >= (req.prueferRang or 99)
end

lib.callback.register('ds_karriere:server:personal', function(src)
    local p = getPlayer(src)
    if not p then return end
    local pd = p.PlayerData
    local job = pd.job.name
    local cfg = Config.Laufbahnen[job]
    if not cfg then return end
    local personal = istPersonal(pd, job)

    local mitarbeiter = {}
    for _, m in ipairs(exports.qbx_core:GetGroupMembers(job, 'job') or {}) do
        local online = exports.qbx_core:GetPlayerByCitizenId(m.citizenid)
        local member = online or exports.qbx_core:GetOfflinePlayer(m.citizenid)
        if member then
            local f = fortschritt(m.citizenid, job, m.grade)
            local req = cfg.raenge[m.grade + 1]
            local apr = f and not f.max and f.praxis and not f.praxis.bestanden and f.theorie and f.theorie.bestanden
            mitarbeiter[#mitarbeiter + 1] = {
                citizenid = m.citizenid, name = charName(member.PlayerData), online = online ~= nil,
                rang = m.grade, rangName = gradeName(job, m.grade), fortschritt = f,
                ich = m.citizenid == pd.citizenid,
                praxisAbnehmen = apr and online ~= nil and m.citizenid ~= pd.citizenid and prueferFuer(pd, job, req) or false,
                befoerdern = personal and f and not f.max and not f.mitPruefung and f.befoerderbar and m.citizenid ~= pd.citizenid or false,
            }
        end
    end
    table.sort(mitarbeiter, function(a, b) return a.rang > b.rang end)

    local bewerbungen, stelle = nil, nil
    if personal then
        bewerbungen = MySQL.query.await('SELECT id, name, telefon, text, status, DATE_FORMAT(datum, "%d.%m.%Y %H:%i") AS datum FROM ds_bewerbungen WHERE job = ? AND status IN ("offen", "gespraech") ORDER BY id', { job }) or {}
        stelle = MySQL.single.await('SELECT text, offen FROM ds_stellen WHERE job = ?', { job })
    end
    return { job = job, label = cfg.label, personal = personal, mitarbeiter = mitarbeiter, bewerbungen = bewerbungen,
        stelle = stelle and { text = stelle.text, offen = stelle.offen == 1 } or { text = '', offen = true } }
end)

lib.callback.register('ds_karriere:server:bewerbungAntwort', function(src, id, aktion, text)
    local job, pd = personalJob(src)
    if not job then return false, 'Keine Berechtigung.' end
    local b = MySQL.single.await('SELECT * FROM ds_bewerbungen WHERE id = ? AND job = ?', { tonumber(id), job })
    if not b or (b.status ~= 'offen' and b.status ~= 'gespraech') then return false, 'Bewerbung nicht mehr offen.' end
    text = type(text) == 'string' and text:sub(1, 500) or ''
    local label = jobLabel(job)
    if aktion == 'gespraech' then
        MySQL.update.await('UPDATE ds_bewerbungen SET status = "gespraech", antwort = ?, bearbeiter = ? WHERE id = ?', { text, charName(pd), b.id })
        mail(b.citizenid, label, 'Einladung zum Vorstellungsgespräch',
            ('Guten Tag %s,\n\nvielen Dank für Ihre Bewerbung. Wir möchten Sie gern kennenlernen.\n\n%s\n\nAnsprechpartner: %s'):format(b.name, text ~= '' and text or 'Bitte melden Sie sich bei uns vor Ort.', charName(pd)))
        return true, 'Einladung verschickt (Handy-Mail).'
    elseif aktion == 'einstellen' then
        local ok = exports.qbx_core:SetJob(b.citizenid, job, 0)
        if not ok then return false, 'Einstellung fehlgeschlagen.' end
        MySQL.update.await('UPDATE ds_bewerbungen SET status = "angenommen", antwort = ?, bearbeiter = ? WHERE id = ?', { text, charName(pd), b.id })
        mail(b.citizenid, label, 'Zusage – willkommen im Team!',
            ('Guten Tag %s,\n\nwir freuen uns, Ihnen eine Stelle als %s anbieten zu können. Sie beginnen als %s.\n\n%s\n\nIhr Ansprechpartner: %s'):format(
                b.name, Config.Laufbahnen[job].beruf, gradeName(job, 0), text, charName(pd)))
        local online = exports.qbx_core:GetPlayerByCitizenId(b.citizenid)
        if online then notify(online.PlayerData.source, ('Du wurdest bei %s eingestellt (%s).'):format(label, gradeName(job, 0)), 'success') end
        log(('%s stellt %s ein (%s)'):format(charName(pd), b.name, label), { source = src })
        return true, ('%s eingestellt.'):format(b.name)
    elseif aktion == 'ablehnen' then
        MySQL.update.await('UPDATE ds_bewerbungen SET status = "abgelehnt", antwort = ?, bearbeiter = ? WHERE id = ?', { text, charName(pd), b.id })
        mail(b.citizenid, label, 'Ihre Bewerbung',
            ('Guten Tag %s,\n\nleider können wir Ihnen derzeit keine Stelle anbieten.%s\n\nWir wünschen Ihnen alles Gute.'):format(b.name, text ~= '' and ('\n\n' .. text) or ''))
        return true, 'Absage verschickt.'
    end
    return false
end)

lib.callback.register('ds_karriere:server:stelle', function(src, text, offen)
    local job = personalJob(src)
    if not job then return false end
    text = type(text) == 'string' and text:sub(1, 1000) or ''
    MySQL.prepare.await('INSERT INTO ds_stellen (job, text, offen) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE text = VALUES(text), offen = VALUES(offen)', { job, text, offen and 1 or 0 })
    return true, 'Stellenanzeige gespeichert.'
end)

lib.callback.register('ds_karriere:server:praxis', function(src, citizenid, bestanden, bemerkung)
    local p = getPlayer(src)
    if not p then return false end
    local pd = p.PlayerData
    local job = pd.job.name
    local cfg = Config.Laufbahnen[job]
    local kandidat = exports.qbx_core:GetPlayerByCitizenId(citizenid or '')
    if not cfg or not kandidat or citizenid == pd.citizenid or kandidat.PlayerData.job.name ~= job then return false, 'Kandidat nicht gefunden (muss online sein).' end
    local grade = kandidat.PlayerData.job.grade.level
    local req = cfg.raenge[grade + 1]
    if not prueferFuer(pd, job, req) then return false, ('Prüfen dürfen nur %s und höher.'):format(gradeName(job, req and req.prueferRang or 4)) end
    local a = akte(citizenid, job)
    local pr = a.pruefungen[tostring(grade + 1)] or {}
    if req.theorie and not pr.theorie then return false, 'Erst muss die Theorie bestanden sein.' end
    bemerkung = type(bemerkung) == 'string' and bemerkung:sub(1, 200) or ''
    if bestanden then
        pr.praxis, pr.pruefer = datum(), charName(pd)
        a.pruefungen[tostring(grade + 1)] = pr
        a.dirty = true
        speichern(a)
        notify(kandidat.PlayerData.source, ('Praktische Prüfung bestanden (Prüfer: %s).'):format(charName(pd)), 'success')
        pruefeAutoBefoerderung(citizenid, job, grade)
    else
        notify(kandidat.PlayerData.source, ('Praktische Prüfung nicht bestanden. %s'):format(bemerkung), 'error')
    end
    log(('Praxisprüfung %s: %s bei %s (Prüfer %s) %s'):format(bestanden and 'bestanden' or 'nicht bestanden', charName(kandidat.PlayerData), cfg.label, charName(pd), bemerkung), { source = src })
    return true, bestanden and 'Bestanden eingetragen.' or 'Nicht bestanden eingetragen.'
end)

lib.callback.register('ds_karriere:server:befoerdern', function(src, citizenid)
    local job, pd = personalJob(src)
    if not job or citizenid == pd.citizenid then return false, 'Keine Berechtigung.' end
    local member
    for _, m in ipairs(exports.qbx_core:GetGroupMembers(job, 'job') or {}) do
        if m.citizenid == citizenid then member = m break end
    end
    if not member then return false, 'Mitarbeiter nicht gefunden.' end
    if member.grade + 1 >= pd.job.grade.level and not pd.job.isboss then return false, 'Du kannst nur bis unter deinen eigenen Rang befördern.' end
    local f = fortschritt(citizenid, job, member.grade)
    if not f or f.max or f.mitPruefung or not f.befoerderbar then return false, 'Anforderungen noch nicht erfüllt.' end
    if not setRang(citizenid, job, f.ziel) then return false, 'Beförderung fehlgeschlagen.' end
    return true, ('Befördert zu %s.'):format(f.zielName)
end)

---------------------------------------------------------------------------
-- Theorieprüfung
---------------------------------------------------------------------------

local function shuffled(n)
    local list = {}
    for i = 1, n do list[i] = i end
    for i = n, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

lib.callback.register('ds_karriere:server:theorieStart', function(src)
    local p = getPlayer(src)
    if not p then return false end
    local pd = p.PlayerData
    local job, grade = pd.job.name, pd.job.grade.level
    local cfg = Config.Laufbahnen[job]
    local req = cfg and cfg.raenge[grade + 1]
    if not req or not req.theorie then return false, 'Für deinen nächsten Rang gibt es keine Theorieprüfung.' end
    local f = fortschritt(pd.citizenid, job, grade)
    if not f.basisErfuellt then return false, 'Erst Dienststunden und Aufgaben erfüllen.' end
    if f.theorie.bestanden then return false, 'Theorie bereits bestanden.' end
    local key = pd.citizenid .. ':' .. job .. ':' .. tostring(grade + 1)
    if cooldown[key] and cooldown[key] > now() then return false, ('Neuer Versuch in %d Minuten.'):format(math.ceil((cooldown[key] - now()) / 60)) end

    local exam = Config.Pruefungen[req.theorie]
    local fragen, correct = {}, {}
    for i, n in ipairs(shuffled(#exam.fragen)) do
        local q = exam.fragen[n]
        local optionen = {}
        for _, a in ipairs(shuffled(#q[2])) do optionen[#optionen + 1] = { wert = a, text = q[2][a] } end
        fragen[i] = { id = n, frage = q[1], optionen = optionen }
        correct[n] = q[3]
    end
    laufend[src] = { job = job, rang = grade + 1, correct = correct, required = exam.required, key = key }
    return true, { label = exam.label, fragen = fragen, required = exam.required }
end)

lib.callback.register('ds_karriere:server:theorieAbgeben', function(src, antworten)
    local l = laufend[src]
    laufend[src] = nil
    local p = getPlayer(src)
    if not l or not p or type(antworten) ~= 'table' then return false end
    local richtig, gesamt = 0, 0
    for id, right in pairs(l.correct) do
        gesamt = gesamt + 1
        if tonumber(antworten[tostring(id)] or antworten[id]) == right then richtig = richtig + 1 end
    end
    local bestanden = richtig >= l.required
    local pd = p.PlayerData
    if bestanden then
        local a = akte(pd.citizenid, l.job)
        local pr = a.pruefungen[tostring(l.rang)] or {}
        pr.theorie = datum()
        a.pruefungen[tostring(l.rang)] = pr
        a.dirty = true
        speichern(a)
        pruefeAutoBefoerderung(pd.citizenid, l.job, l.rang - 1)
    else
        cooldown[l.key] = now() + Config.Pruefung.cooldown
    end
    log(('Theorieprüfung %s → %s: %d/%d %s'):format(l.job, gradeName(l.job, l.rang), richtig, gesamt, bestanden and 'bestanden' or 'nicht bestanden'), { source = src })
    return true, { bestanden = bestanden, richtig = richtig, gesamt = gesamt, required = l.required }
end)

lib.callback.register('ds_karriere:server:dienst', function(src)
    local p = getPlayer(src)
    local cfg = p and Config.Laufbahnen[p.PlayerData.job.name]
    if not cfg or not cfg.dienstImTablet then return false, 'Dein Dienst läuft über die Stempeluhr deiner Firma.' end
    local onduty = not p.PlayerData.job.onduty
    exports.qbx_core:SetJobDuty(src, onduty)
    return true, onduty and 'Dienst begonnen.' or 'Dienst beendet.'
end)

AddEventHandler('playerDropped', function() laufend[source] = nil end)
