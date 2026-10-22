-- Lizenzen stehen in metadata.licences (id, driver, weapon) – die Dokument-Items sind nur der "Ausdruck".
-- Ist eine Lizenz eingezogen, wird das Dokument beim Vorzeigen als UNGÜLTIG angezeigt.
-- Fahrschul-Fortschritt: metadata.ds_fahrschule = 'theorie' (Theorie bestanden)

local issued = {}      -- source -> { exam = 'theory'|'weapon', questions = { [index] = true } }
local cooldowns = {}   -- citizenid .. exam -> os.time()
local practical = {}   -- source -> { vehicle, started }

local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

local function notify(src, msg, kind, title)
    lib.notify(src, { title = title or 'Dokumente', description = msg, type = kind or 'inform', duration = 9000 })
end

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

local function formatMoney(v) return ('$%s'):format(lib.math.groupdigits(v, '.')) end

local function licences(src)
    local l = getPlayer(src).PlayerData.metadata.licences or {}
    return { id = l.id ~= false, driver = l.driver == true, weapon = l.weapon == true, business = l.business }
end

local function setLicence(src, name, value)
    local l = getPlayer(src).PlayerData.metadata.licences or {}
    l[name] = value
    exports.qbx_core:SetMetadata(src, 'licences', l)
end

local function pay(src, amount, reason)
    if amount <= 0 then return true end
    if exports.qbx_core:GetMoney(src, 'bank') < amount then return false end
    return exports.qbx_core:RemoveMoney(src, 'bank', amount, reason)
end

local function near(src, coords, maxDist)
    return #(GetEntityCoords(GetPlayerPed(src)) - vec3(coords.x, coords.y, coords.z)) <= maxDist
end

---------------------------------------------------------------------------
-- Dokumente ausstellen
---------------------------------------------------------------------------

---@param src number
---@param docType string id_card | driver_license | weaponlicense
local function giveDocument(src, docType)
    local doc = Config.Documents[docType]
    local pd = getPlayer(src).PlayerData
    local c = pd.charinfo
    local issuedOn = os.date('%d.%m.%Y')
    return exports.ox_inventory:AddItem(src, docType, 1, {
        citizenid = pd.citizenid,
        firstname = c.firstname,
        lastname = c.lastname,
        birthdate = c.birthdate,
        nationality = c.nationality,
        gender = c.gender,
        ausgestellt = issuedOn,
        description = ('%s %s  \nGeb. %s  \nAusgestellt: %s'):format(c.firstname, c.lastname, c.birthdate, issuedOn),
        label = ('%s – %s %s'):format(doc.label, c.firstname, c.lastname),
    })
end

exports('GiveDocument', giveDocument)

---Lizenz erteilen und Dokument aushändigen
local function grantLicence(src, name, reason)
    setLicence(src, name, true)
    for docType, doc in pairs(Config.Documents) do
        if doc.licence == name then giveDocument(src, docType) end
    end
    log('charakter', ('Lizenz erteilt: %s (%s)'):format(name, reason or '-'), { source = src })
end

-- Neue Charaktere: Startlizenzen (ohne Führerschein)
AddEventHandler('ds_multichar:server:characterCreated', function(src)
    local start = {}
    for k, v in pairs(Config.StartLicences) do start[k] = v end
    exports.qbx_core:SetMetadata(src, 'licences', start)
end)

---------------------------------------------------------------------------
-- Vorzeigen (Item benutzen)
---------------------------------------------------------------------------

---Ist die Lizenz des Dokument-Inhabers aktuell gültig?
local function isValid(metadata, docType)
    local licence = Config.Documents[docType].licence
    if not metadata or not metadata.citizenid then return false end
    local owner = exports.qbx_core:GetPlayerByCitizenId(metadata.citizenid)
    local l
    if owner then
        l = owner.PlayerData.metadata.licences or {}
    else
        local row = MySQL.single.await('SELECT metadata FROM players WHERE citizenid = ?', { metadata.citizenid })
        if not row then return false end -- Charakter existiert nicht mehr
        l = (json.decode(row.metadata) or {}).licences or {}
    end
    if licence == 'id' then return l.id ~= false end
    return l[licence] == true
end

local function showDocument(src, docType, item)
    local doc = Config.Documents[docType]
    local m = item and item.metadata or {}
    if not m.citizenid then
        return notify(src, 'Dieses Dokument ist unleserlich (keine Daten).', 'error')
    end

    local isOwner = getPlayer(src).PlayerData.citizenid == m.citizenid
    local payload = {
        type = docType, label = doc.label, color = doc.color, extra = doc.extra,
        name = ('%s %s'):format(m.firstname or '?', m.lastname or '?'),
        birthdate = m.birthdate, nationality = m.nationality,
        gender = m.gender == 1 and 'W' or 'M',
        citizenid = m.citizenid, issued = m.ausgestellt,
        valid = isValid(m, docType),
    }

    local myCoords = GetEntityCoords(GetPlayerPed(src))
    local count = 0
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id) --[[@as number]]
        if target == src or #(GetEntityCoords(GetPlayerPed(target)) - myCoords) <= Config.ShowDistance then
            TriggerClientEvent('ds_dokumente:client:show', target, payload, src, isOwner)
            if target ~= src then count = count + 1 end
        end
    end
    if count == 0 then notify(src, 'Niemand in der Nähe – du siehst dir dein Dokument selbst an.') end
end

for docType in pairs(Config.Documents) do
    exports.qbx_core:CreateUseableItem(docType, function(src, item)
        showDocument(src, docType, item)
    end)
end

---------------------------------------------------------------------------
-- Prüfungen (Theorie Führerschein, Sachkunde Waffenschein)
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

---Voraussetzungen für den Waffenschein prüfen
local function weaponChecks(src)
    local pd = getPlayer(src).PlayerData
    if GetResourceState('ds_mdt') == 'started' then
        if exports.ds_mdt:GetActiveWarrant('person', pd.citizenid) then
            return false, 'Gegen dich liegt eine Fahndung vor.'
        end
        local rows = MySQL.query.await('SELECT delikte FROM ds_mdt_strafregister WHERE citizenid = ? AND datum >= NOW() - INTERVAL ? DAY',
            { pd.citizenid, Config.WeaponOffice.recordDays })
        for _, r in ipairs(rows or {}) do
            for _, charge in ipairs(json.decode(r.delikte) or {}) do
                if charge.id and Config.WeaponOffice.blockingCategories[charge.id:sub(1, 1)] then
                    return false, ('Wegen Einträgen im Strafregister (letzte %d Tage) ist kein Waffenschein möglich.'):format(Config.WeaponOffice.recordDays)
                end
            end
        end
    end
    return true
end

lib.callback.register('ds_dokumente:server:startExam', function(src, exam)
    local cfg = ServerConfig.Exams[exam]
    local player = getPlayer(src)
    if not cfg or not player then return nil end
    local l = licences(src)

    if exam == 'theory' then
        if not near(src, Config.DrivingSchool.npc.coords, 5.0) then return nil end
        if l.driver then return nil, 'Du hast bereits einen Führerschein.' end
        if player.PlayerData.metadata.ds_fahrschule == 'theorie' then return nil, 'Theorie bereits bestanden – jetzt fehlt die praktische Prüfung.' end
    elseif exam == 'weapon' then
        if not near(src, Config.WeaponOffice.coords, 5.0) then return nil end
        if l.weapon then return nil, 'Du hast bereits einen Waffenschein.' end
        local ok, err = weaponChecks(src)
        if not ok then return nil, err end
    end

    local key = player.PlayerData.citizenid .. exam
    if cooldowns[key] and cooldowns[key] > os.time() then
        return nil, ('Neuer Versuch in %d Sekunden möglich.'):format(cooldowns[key] - os.time())
    end

    local fee = exam == 'theory' and Config.Fees.theory or Config.Fees.weapon
    if not pay(src, fee, cfg.label) then return nil, ('Nicht genug Geld auf dem Konto (%s).'):format(formatMoney(fee)) end

    local order = shuffled(#cfg.pool)
    local questions, set = {}, {}
    for i = 1, math.min(cfg.questions, #order) do
        local idx = order[i]
        local q = cfg.pool[idx]
        local options = {}
        for a = 1, #q.answers do options[a] = { value = tostring(a), label = q.answers[a] } end
        set[idx] = true
        questions[i] = { id = idx, question = q.question, options = options }
    end
    issued[src] = { exam = exam, questions = set }
    return { label = cfg.label, questions = questions }
end)

lib.callback.register('ds_dokumente:server:submitExam', function(src, answers)
    local current = issued[src]
    issued[src] = nil
    if not current or type(answers) ~= 'table' then return nil end
    local cfg = ServerConfig.Exams[current.exam]

    local total, correct = 0, 0
    for idx in pairs(current.questions) do
        total = total + 1
        local given = answers[idx] or answers[tostring(idx)]
        if tonumber(given) == cfg.pool[idx].correct then correct = correct + 1 end
    end
    local required = math.min(cfg.required, total)
    local passed = correct >= required
    local player = getPlayer(src)

    if not passed then
        cooldowns[player.PlayerData.citizenid .. current.exam] = os.time() + cfg.cooldown
    elseif current.exam == 'theory' then
        exports.qbx_core:SetMetadata(src, 'ds_fahrschule', 'theorie')
        log('charakter', 'Führerschein: Theorie bestanden', { source = src })
    elseif current.exam == 'weapon' then
        grantLicence(src, 'weapon', 'Sachkundeprüfung bestanden')
    end
    return { passed = passed, correct = correct, total = total, required = required, cooldown = cfg.cooldown, exam = current.exam }
end)

---------------------------------------------------------------------------
-- Praktische Fahrprüfung
---------------------------------------------------------------------------

local function endPractical(src)
    local test = practical[src]
    practical[src] = nil
    if test and DoesEntityExist(test.vehicle) then DeleteEntity(test.vehicle) end
    return test
end

-- Stand der Fahrschule für das Menü (Theorie -> Praxis)
lib.callback.register('ds_dokumente:server:schoolStatus', function(src)
    local player = getPlayer(src)
    if not player then return nil end
    local wait = cooldowns[player.PlayerData.citizenid .. 'theory']
    return {
        licence = licences(src).driver == true,
        theory = player.PlayerData.metadata.ds_fahrschule == 'theorie',
        theoryCooldown = wait and wait > os.time() and (wait - os.time()) or 0,
        practicalRunning = practical[src] ~= nil,
    }
end)

lib.callback.register('ds_dokumente:server:startPractical', function(src)
    local player = getPlayer(src)
    if not player or practical[src] or not near(src, Config.DrivingSchool.npc.coords, 5.0) then return false end
    if licences(src).driver then return false, 'Du hast bereits einen Führerschein.' end
    if player.PlayerData.metadata.ds_fahrschule ~= 'theorie' then return false, 'Zuerst die Theorieprüfung bestehen.' end
    if not pay(src, Config.Fees.practical, 'Praktische Fahrprüfung') then
        return false, ('Nicht genug Geld auf dem Konto (%s).'):format(formatMoney(Config.Fees.practical))
    end

    local v = Config.DrivingSchool.vehicle
    local ok, _, vehicle = pcall(qbx.spawnVehicle, {
        model = v.model, spawnSource = v.spawn, props = { plate = ('FAHR%04d'):format(math.random(0, 9999)) },
        warp = GetPlayerPed(src),
    })
    if not ok or not vehicle then
        exports.qbx_core:AddMoney(src, 'bank', Config.Fees.practical, 'Erstattung Fahrprüfung')
        return false, 'Prüfungsfahrzeug konnte nicht bereitgestellt werden.'
    end
    exports.ds_vehiclekeys:GiveTempKey(src, GetVehicleNumberPlateText(vehicle))
    practical[src] = { vehicle = vehicle, started = os.time() }
    return true, NetworkGetNetworkIdFromEntity(vehicle)
end)

lib.callback.register('ds_dokumente:server:finishPractical', function(src, clientPassed, errors, clientReason, summary)
    local test = practical[src]
    if not test then return false end

    local reason
    local vehicle = test.vehicle
    if not clientPassed then
        reason = type(clientReason) == 'string' and clientReason:sub(1, 200) or ('Zu viele Fehler (%d).'):format(tonumber(errors) or 0)
    elseif os.time() - test.started < Config.DrivingSchool.minDuration then
        reason = 'Prüfung ungültig (zu schnell beendet).'
    elseif not DoesEntityExist(vehicle) or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= vehicle then
        reason = 'Du musst die Prüfung im Prüfungsfahrzeug beenden.'
    elseif GetVehicleBodyHealth(vehicle) < 1000.0 - Config.DrivingSchool.maxDamage then
        reason = 'Das Fahrzeug ist beschädigt.'
    elseif not near(src, Config.DrivingSchool.vehicle.spawn, 15.0) then
        reason = 'Du hast nicht an der Fahrschule eingeparkt.'
    end

    endPractical(src)
    if reason then
        notify(src, ('Nicht bestanden: %s Die Theorie bleibt gültig.'):format(reason), 'error', 'Fahrprüfung')
        log('charakter', ('Führerschein: Praxis nicht bestanden (%s)'):format(reason), { source = src })
        return false, reason
    end

    exports.qbx_core:SetMetadata(src, 'ds_fahrschule', nil)
    grantLicence(src, 'driver', ('Fahrprüfung bestanden (Fehler: %s)'):format(type(summary) == 'string' and summary:sub(1, 200) or '-'))
    notify(src, 'Bestanden! Dein Führerschein ist in deinem Inventar.', 'success', 'Fahrprüfung')
    return true
end)

RegisterNetEvent('ds_dokumente:server:abortPractical', function()
    if endPractical(source) then notify(source, 'Fahrprüfung abgebrochen.', 'error', 'Fahrprüfung') end
end)

---------------------------------------------------------------------------
-- Bürgeramt: Ersatzdokumente
---------------------------------------------------------------------------

lib.callback.register('ds_dokumente:server:getDuplicates', function(src)
    if not near(src, Config.CitizenOffice.npc.coords, 5.0) then return nil end
    local l = licences(src)
    local list = {}
    for docType, doc in pairs(Config.Documents) do
        list[#list + 1] = { type = docType, label = doc.label, fee = Config.Fees.duplicate[docType], allowed = l[doc.licence] == true }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end)

lib.callback.register('ds_dokumente:server:duplicate', function(src, docType)
    local doc = Config.Documents[docType]
    if not doc or not near(src, Config.CitizenOffice.npc.coords, 5.0) then return false end
    if not licences(src)[doc.licence] then return false, ('Du besitzt keinen gültigen %s.'):format(doc.label) end
    if not pay(src, Config.Fees.duplicate[docType], ('Ersatz %s'):format(doc.label)) then return false, 'Nicht genug Geld auf dem Konto.' end
    if not giveDocument(src, docType) then
        exports.qbx_core:AddMoney(src, 'bank', Config.Fees.duplicate[docType], 'Erstattung Ersatzdokument')
        return false, 'Kein Platz im Inventar.'
    end
    return true
end)

---------------------------------------------------------------------------
-- Polizei/Team: Lizenzen manuell
---------------------------------------------------------------------------

lib.addCommand('lizenz', {
    help = 'Lizenz erteilen/entziehen (Polizei ab Rang 3 im Dienst, Admins)',
    params = {
        { name = 'id', type = 'playerId', help = 'Spieler-ID' },
        { name = 'lizenz', type = 'string', help = 'driver | weapon' },
        { name = 'aktion', type = 'string', help = 'geben | nehmen' },
    },
}, function(src, args)
    local allowed = src == 0 or IsPlayerAceAllowed(src, 'command')
    if not allowed and GetResourceState('ds_police') == 'started' and exports.ds_police:IsCop(src) then
        local job = getPlayer(src).PlayerData.job
        allowed = (job.grade and job.grade.level or 0) >= Config.ManualGrantPoliceGrade
    end
    if not allowed then return notify(src, 'Keine Berechtigung.', 'error') end
    if args.lizenz ~= 'driver' and args.lizenz ~= 'weapon' then return notify(src, 'Lizenz: driver oder weapon', 'error') end

    if args.aktion == 'geben' then
        grantLicence(args.id, args.lizenz, ('manuell durch %s'):format(src == 0 and 'Konsole' or GetPlayerName(src)))
        notify(args.id, 'Dir wurde eine Lizenz erteilt – das Dokument ist im Inventar.', 'success')
    elseif args.aktion == 'nehmen' then
        setLicence(args.id, args.lizenz, false)
        notify(args.id, 'Eine deiner Lizenzen wurde entzogen.', 'error')
        log('team', ('Lizenz entzogen: %s'):format(args.lizenz), { source = src ~= 0 and src or nil, target = args.id })
    else
        return notify(src, 'Aktion: geben oder nehmen', 'error')
    end
    if src ~= 0 then notify(src, 'Erledigt.', 'success') end
end)

AddEventHandler('playerDropped', function()
    local src = source
    issued[src] = nil
    endPractical(src)
end)
