-- Lizenzen stehen in metadata.licences (id, driver, weapon) – die Dokument-Items sind nur der "Ausdruck".
-- Ist eine Lizenz eingezogen, wird das Dokument beim Vorzeigen als UNGÜLTIG angezeigt.
-- Führerscheinklassen: metadata.fahrerlaubnis = { B = '01.02.2026', ... } (gültig nur, solange licences.driver = true)
-- Fahrschul-Fortschritt: metadata.ds_fahrschule = { [Klasse] = 'theorie' } (Theorie bestanden)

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

local KLASSEN = {}
for _, k in ipairs(Config.Klassen) do KLASSEN[k.key] = k end

---Gültige Führerscheinklassen aus den Metadaten eines Charakters
local function klassenAus(metadata)
    local l = metadata and metadata.licences or {}
    if l.driver ~= true then return {} end
    local fe = metadata.fahrerlaubnis
    if type(fe) ~= 'table' or not next(fe) then return { B = '–' } end -- Führerscheine von vor den Klassen = B
    return fe
end

local function klassen(src) return klassenAus(getPlayer(src).PlayerData.metadata) end

local function klassenText(list)
    local keys = {}
    for _, k in ipairs(Config.Klassen) do
        if list[k.key] then keys[#keys + 1] = k.key end
    end
    return #keys > 0 and table.concat(keys, ', ') or 'keine'
end

---Fahrschul-Fortschritt je Klasse
local function fahrschule(src)
    local v = getPlayer(src).PlayerData.metadata.ds_fahrschule
    if v == 'theorie' then return { B = 'theorie' } end -- Stand von vor den Klassen
    return type(v) == 'table' and table.clone(v) or {}
end

local function setFahrschule(src, klasse, value)
    local f = fahrschule(src)
    f[klasse] = value
    exports.qbx_core:SetMetadata(src, 'ds_fahrschule', next(f) and f or nil)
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

---Führerscheinklasse erteilen; der alte Führerschein wird gegen einen neuen mit allen Klassen getauscht
local function grantKlasse(src, klasse, reason)
    local md = getPlayer(src).PlayerData.metadata
    local fe = (md.licences or {}).driver == true and table.clone(klassenAus(md)) or {}
    fe[klasse] = os.date('%d.%m.%Y')
    exports.qbx_core:SetMetadata(src, 'fahrerlaubnis', fe)
    setLicence(src, 'driver', true)
    local count = exports.ox_inventory:Search(src, 'count', 'driver_license') or 0
    if count > 0 then exports.ox_inventory:RemoveItem(src, 'driver_license', count) end
    giveDocument(src, 'driver_license')
    log('charakter', ('Führerschein Klasse %s erteilt (%s) – jetzt: %s'):format(klasse, reason or '-', klassenText(fe)), { source = src })
end

local function removeKlasse(src, klasse)
    local md = getPlayer(src).PlayerData.metadata
    local fe = table.clone(klassenAus(md))
    fe[klasse] = nil
    exports.qbx_core:SetMetadata(src, 'fahrerlaubnis', fe)
    if not next(fe) then setLicence(src, 'driver', false) end
end

exports('HasKlasse', function(src, klasse)
    local player = getPlayer(src)
    return player ~= nil and klassenAus(player.PlayerData.metadata)[klasse] ~= nil
end)
exports('GetKlassen', function(src)
    local player = getPlayer(src)
    return player and klassenAus(player.PlayerData.metadata) or {}
end)
exports('KlassenText', function(metadata) return klassenText(klassenAus(metadata)) end)

-- Neue Charaktere: Startlizenzen (ohne Führerschein)
AddEventHandler('ds_multichar:server:characterCreated', function(src)
    local start = {}
    for k, v in pairs(Config.StartLicences) do start[k] = v end
    exports.qbx_core:SetMetadata(src, 'licences', start)
end)

---------------------------------------------------------------------------
-- Vorzeigen (Item benutzen)
---------------------------------------------------------------------------

---Ist die Lizenz des Dokument-Inhabers aktuell gültig? Gibt zusätzlich seine Metadaten zurück.
local function isValid(metadata, docType)
    local licence = Config.Documents[docType].licence
    if not metadata or not metadata.citizenid then return false end
    local owner = exports.qbx_core:GetPlayerByCitizenId(metadata.citizenid)
    local md
    if owner then
        md = owner.PlayerData.metadata
    else
        local row = MySQL.single.await('SELECT metadata FROM players WHERE citizenid = ?', { metadata.citizenid })
        if not row then return false end -- Charakter existiert nicht mehr
        md = json.decode(row.metadata) or {}
    end
    local l = md.licences or {}
    if licence == 'id' then return l.id ~= false, md end
    return l[licence] == true, md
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
    }
    local valid, ownerMeta = isValid(m, docType)
    payload.valid = valid
    if docType == 'driver_license' then payload.extra = klassenText(klassenAus(ownerMeta)) end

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

---Fragen mischen; Antworten in zufälliger Reihenfolge (Wert = Nummer der Antwort im Pool)
local function buildQuestions(entries)
    local questions, correct = {}, {}
    local order = shuffled(#entries)
    for i, n in ipairs(order) do
        local e = entries[n]
        local options = {}
        for _, a in ipairs(shuffled(#e.q.answers)) do options[#options + 1] = { value = tostring(a), label = e.q.answers[a] } end
        questions[i] = { id = e.id, question = e.q.question, options = options }
        correct[e.id] = e.q.correct
    end
    return questions, correct
end

lib.callback.register('ds_dokumente:server:startExam', function(src, exam, klasse)
    local cfg = ServerConfig.Exams[exam]
    local player = getPlayer(src)
    if not cfg or not player then return nil end
    local l = licences(src)
    local k = exam == 'theory' and KLASSEN[klasse]

    if exam == 'theory' then
        if not k or not near(src, Config.DrivingSchool.npc.coords, 5.0) then return nil end
        local own = klassen(src)
        if own[klasse] then return nil, ('Du hast %s bereits.'):format(k.label) end
        if k.voraussetzung and not own[k.voraussetzung] then return nil, ('Für %s brauchst du zuerst Klasse %s.'):format(k.label, k.voraussetzung) end
        if fahrschule(src)[klasse] == 'theorie' then return nil, 'Theorie bereits bestanden – jetzt fehlt die praktische Prüfung.' end
    elseif exam == 'weapon' then
        if not near(src, Config.WeaponOffice.coords, 5.0) then return nil end
        if l.weapon then return nil, 'Du hast bereits einen Waffenschein.' end
        local ok, err = weaponChecks(src)
        if not ok then return nil, err end
    end

    local key = player.PlayerData.citizenid .. exam .. (klasse or '')
    if cooldowns[key] and cooldowns[key] > os.time() then
        return nil, ('Neuer Versuch in %d Sekunden möglich.'):format(cooldowns[key] - os.time())
    end

    -- Fragen: Grundstoff (Waffenschein bzw. erster Führerschein) + Zusatzstoff der Klasse
    local entries, erlaubt = {}, 0
    local label = cfg.label
    if exam == 'weapon' or not next(klassen(src)) then
        local order = shuffled(#cfg.pool)
        local count = math.min(cfg.questions, #order)
        for i = 1, count do entries[#entries + 1] = { id = 'g' .. order[i], q = cfg.pool[order[i]] } end
        erlaubt = count - math.min(cfg.required, count)
    end
    if k then
        local extra = ServerConfig.KlassenFragen[klasse]
        for i, q in ipairs(extra and extra.pool or {}) do entries[#entries + 1] = { id = 'k' .. i, q = q } end
        erlaubt = erlaubt + (extra and extra.fehler or 0)
        label = ('Theorieprüfung %s'):format(k.label)
    end

    local fee = k and k.gebuehr.theorie or Config.Fees.weapon
    if not pay(src, fee, label) then return nil, ('Nicht genug Geld auf dem Konto (%s).'):format(formatMoney(fee)) end

    local questions, correct = buildQuestions(entries)
    issued[src] = { exam = exam, klasse = klasse, correct = correct, required = #entries - erlaubt, key = key }
    return { label = label, questions = questions }
end)

lib.callback.register('ds_dokumente:server:submitExam', function(src, answers)
    local current = issued[src]
    issued[src] = nil
    if not current or type(answers) ~= 'table' then return nil end
    local cfg = ServerConfig.Exams[current.exam]

    local total, correct = 0, 0
    for id, right in pairs(current.correct) do
        total = total + 1
        if tonumber(answers[id]) == right then correct = correct + 1 end
    end
    local required = current.required
    local passed = correct >= required

    if not passed then
        cooldowns[current.key] = os.time() + cfg.cooldown
    elseif current.exam == 'theory' then
        setFahrschule(src, current.klasse, 'theorie')
        log('charakter', ('Führerschein Klasse %s: Theorie bestanden'):format(current.klasse), { source = src })
    elseif current.exam == 'weapon' then
        grantLicence(src, 'weapon', 'Sachkundeprüfung bestanden')
    end
    return { passed = passed, correct = correct, total = total, required = required, cooldown = cfg.cooldown, exam = current.exam, klasse = current.klasse }
end)

---------------------------------------------------------------------------
-- Praktische Fahrprüfung
---------------------------------------------------------------------------

local function endPractical(src)
    local test = practical[src]
    practical[src] = nil
    if test and DoesEntityExist(test.vehicle) then DeleteEntity(test.vehicle) end
    if test and test.trailer and DoesEntityExist(test.trailer) then DeleteEntity(test.trailer) end
    return test
end

local function spawnFor(k)
    return k.spawn or Config.DrivingSchool.vehicle.spawn
end

-- Stand der Fahrschule für das Menü (je Klasse: Theorie -> Praxis)
lib.callback.register('ds_dokumente:server:schoolStatus', function(src)
    local player = getPlayer(src)
    if not player then return nil end
    local own, schule, list = klassen(src), fahrschule(src), {}
    for _, k in ipairs(Config.Klassen) do
        local wait = cooldowns[player.PlayerData.citizenid .. 'theory' .. k.key]
        list[#list + 1] = {
            key = k.key, has = own[k.key] ~= nil, seit = own[k.key],
            theory = schule[k.key] == 'theorie',
            theoryCooldown = wait and wait > os.time() and (wait - os.time()) or 0,
            voraussetzungOk = not k.voraussetzung or own[k.voraussetzung] ~= nil,
        }
    end
    return { klassen = list, grundstoff = next(own) == nil, practicalRunning = practical[src] ~= nil }
end)

lib.callback.register('ds_dokumente:server:startPractical', function(src, klasse)
    local player = getPlayer(src)
    local k = KLASSEN[klasse]
    if not player or not k or practical[src] or not near(src, Config.DrivingSchool.npc.coords, 5.0) then return false end
    if klassen(src)[klasse] then return false, ('Du hast %s bereits.'):format(k.label) end
    if fahrschule(src)[klasse] ~= 'theorie' then return false, 'Zuerst die Theorieprüfung bestehen.' end
    local fee = k.gebuehr.praxis
    if not pay(src, fee, ('Praktische Fahrprüfung %s'):format(k.label)) then
        return false, ('Nicht genug Geld auf dem Konto (%s).'):format(formatMoney(fee))
    end

    local spawn = spawnFor(k)
    local ok, _, vehicle = pcall(qbx.spawnVehicle, {
        model = k.fahrzeug, spawnSource = spawn, props = { plate = ('FAHR%04d'):format(math.random(0, 9999)) },
        warp = GetPlayerPed(src),
    })
    if not ok or not vehicle then
        exports.qbx_core:AddMoney(src, 'bank', fee, 'Erstattung Fahrprüfung')
        return false, 'Prüfungsfahrzeug konnte nicht bereitgestellt werden.'
    end
    Entity(vehicle).state:set('ds_init', true, true)
    exports.ds_vehiclekeys:GiveTempKey(src, GetVehicleNumberPlateText(vehicle))
    local test = { vehicle = vehicle, started = os.time(), klasse = klasse }

    if k.anhaenger then
        local h = math.rad(spawn.w)
        local behind = vec4(spawn.x + math.sin(h) * 11.0, spawn.y - math.cos(h) * 11.0, spawn.z, spawn.w)
        local okT, _, trailer = pcall(qbx.spawnVehicle, { model = k.anhaenger, spawnSource = behind })
        if okT and trailer then test.trailer = trailer end
    end
    practical[src] = test
    return true, NetworkGetNetworkIdFromEntity(vehicle), test.trailer and NetworkGetNetworkIdFromEntity(test.trailer) or nil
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
    elseif not near(src, spawnFor(KLASSEN[test.klasse]), KLASSEN[test.klasse].parkRadius + 12.0) then
        reason = 'Du hast nicht an der Fahrschule eingeparkt.'
    end

    endPractical(src)
    if reason then
        notify(src, ('Nicht bestanden: %s Die Theorie bleibt gültig.'):format(reason), 'error', 'Fahrprüfung')
        log('charakter', ('Führerschein Klasse %s: Praxis nicht bestanden (%s)'):format(test.klasse, reason), { source = src })
        return false, reason
    end

    setFahrschule(src, test.klasse, nil)
    grantKlasse(src, test.klasse, ('Fahrprüfung bestanden (Fehler: %s)'):format(type(summary) == 'string' and summary:sub(1, 200) or '-'))
    notify(src, ('Bestanden! Dein Führerschein (jetzt mit Klasse %s) ist in deinem Inventar.'):format(test.klasse), 'success', 'Fahrprüfung')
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
        { name = 'klasse', type = 'string', help = 'Führerscheinklasse (AM, A, B, C, CE, D) – ohne Angabe: geben = B, nehmen = alle', optional = true },
    },
}, function(src, args)
    local allowed = src == 0 or IsPlayerAceAllowed(src, 'command')
    if not allowed and GetResourceState('ds_police') == 'started' and exports.ds_police:IsCop(src) then
        local job = getPlayer(src).PlayerData.job
        allowed = (job.grade and job.grade.level or 0) >= Config.ManualGrantPoliceGrade
    end
    if not allowed then return notify(src, 'Keine Berechtigung.', 'error') end
    if args.lizenz ~= 'driver' and args.lizenz ~= 'weapon' then return notify(src, 'Lizenz: driver oder weapon', 'error') end

    local klasse = args.klasse and args.klasse:upper()
    if klasse and args.lizenz == 'driver' and not KLASSEN[klasse] then return notify(src, 'Klasse: AM, A, B, C, CE oder D', 'error') end

    if args.aktion == 'geben' then
        local reason = ('manuell durch %s'):format(src == 0 and 'Konsole' or GetPlayerName(src))
        if args.lizenz == 'driver' then grantKlasse(args.id, klasse or 'B', reason) else grantLicence(args.id, args.lizenz, reason) end
        notify(args.id, 'Dir wurde eine Lizenz erteilt – das Dokument ist im Inventar.', 'success')
    elseif args.aktion == 'nehmen' and args.lizenz == 'driver' and klasse then
        removeKlasse(args.id, klasse)
        notify(args.id, ('Deine Fahrerlaubnis der Klasse %s wurde entzogen.'):format(klasse), 'error')
        log('team', ('Führerschein Klasse %s entzogen'):format(klasse), { source = src ~= 0 and src or nil, target = args.id })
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
