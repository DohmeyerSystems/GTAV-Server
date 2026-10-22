local DS = Config.DrivingSchool
local KLASSEN = {}
for _, k in ipairs(Config.Klassen) do KLASSEN[k.key] = k end

local function notify(msg, kind, title)
    lib.notify({ title = title or 'Dokumente', description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(v) return ('$%s'):format(lib.math.groupdigits(v, '.')) end

---------------------------------------------------------------------------
-- Dokument anzeigen (NUI-Karte mit Foto)
---------------------------------------------------------------------------

local showToken = 0

RegisterNetEvent('ds_dokumente:client:show', function(doc, shower, photoOfShower)
    if GetInvokingResource() then return end
    showToken = showToken + 1
    local token = showToken

    local headshot, txd
    if photoOfShower then
        local ped = shower == cache.serverId and cache.ped or GetPlayerPed(GetPlayerFromServerId(shower))
        if ped ~= 0 then
            headshot = RegisterPedheadshot(ped)
            local timeout = GetGameTimer() + 1500
            while not IsPedheadshotReady(headshot) and GetGameTimer() < timeout do Wait(10) end
            if IsPedheadshotReady(headshot) and IsPedheadshotValid(headshot) then txd = GetPedheadshotTxdString(headshot) end
        end
    end

    if shower ~= cache.serverId then
        -- bewusst ohne Spielernamen (wäre OOC-Information)
        notify(('Dir wird ein %s gezeigt.'):format(doc.label), 'inform')
    end
    SendNUIMessage({ action = 'show', doc = doc, photo = txd })

    SetTimeout(Config.ShowDuration, function()
        if token == showToken then SendNUIMessage({ action = 'hide' }) end
        if headshot then UnregisterPedheadshot(headshot) end
    end)
end)

---------------------------------------------------------------------------
-- Prüfungen
---------------------------------------------------------------------------

local function runExam(exam, klasse)
    local data, err = lib.callback.await('ds_dokumente:server:startExam', false, exam, klasse)
    if not data then return notify(err or 'Prüfung gerade nicht möglich.', 'error') end

    local fields = {}
    for i, q in ipairs(data.questions) do
        fields[i] = { type = 'select', label = ('%d. %s'):format(i, q.question), options = q.options, required = true }
    end
    local input = lib.inputDialog(data.label, fields, { allowCancel = false, size = 'lg' })
    local answers = {}
    for i, q in ipairs(data.questions) do answers[q.id] = input and input[i] end

    local result = lib.callback.await('ds_dokumente:server:submitExam', false, answers)
    if not result then return end
    if result.passed then
        local nextStep = result.exam == 'theory' and ('\n\nAls Nächstes: praktische Prüfung Klasse %s hier in der Fahrschule.'):format(result.klasse)
            or '\n\nDein Waffenschein ist in deinem Inventar. Registrierte Waffen gibt es bei Ammu-Nation.'
        lib.alertDialog({ header = 'Bestanden!', content = ('%d von %d richtig.%s'):format(result.correct, result.total, nextStep), centered = true })
    else
        lib.alertDialog({
            header = 'Nicht bestanden',
            content = ('%d von %d richtig, benötigt: %d. Neuer Versuch in %d Sekunden möglich.'):format(result.correct, result.total, result.required, result.cooldown),
            centered = true,
        })
    end
end

---------------------------------------------------------------------------
-- Praktische Fahrprüfung (realistisch: Prüfer, Fahraufträge, Fehlerpunkte)
---------------------------------------------------------------------------

local exam = nil

-- Statuszeile nur bei Änderung und höchstens alle 250 ms an die Oberfläche schicken
local lastStatus, lastStatusAt = nil, 0
local function status(text, icon)
    local now = GetGameTimer()
    if text == lastStatus or now - lastStatusAt < 250 then return end
    lastStatus, lastStatusAt = text, now
    lib.showTextUI(text, { icon = icon or 'car' })
end


local function say(text)
    BeginTextCommandPrint('STRING')
    AddTextComponentSubstringPlayerName(('~b~Prüfer%s:~s~ %s'):format(exam and not exam.klasse.pruefer and ' (Funk)' or '', text))
    EndTextCommandPrint(6000, true)
end

local function isHighway(pos)
    local name = GetStreetNameFromHashKey(GetStreetNameAtCoord(pos.x, pos.y, pos.z)):lower()
    for _, part in ipairs({ 'fwy', 'freeway', 'hwy', 'highway', 'route ', 'interstate', 'tunnel' }) do
        if name:find(part, 1, true) then return true end
    end
    return false
end

---Ziel auf die nächste normale Straße legen (keine Autobahn)
local function snapToStreet(coords)
    for n = 1, 20 do
        local found, pos = GetNthClosestVehicleNode(coords.x, coords.y, coords.z, n, 0, 0, 0)
        if found and not isHighway(pos) then return pos end
    end
    return nil
end

local function setRoute(coords, label)
    if exam.blip then RemoveBlip(exam.blip) end
    exam.blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipColour(exam.blip, 5)
    SetBlipRoute(exam.blip, true)
    SetBlipRouteColour(exam.blip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(exam.blip)
end

local function cleanupExam()
    if not exam then return end
    if exam.blip then RemoveBlip(exam.blip) end
    if exam.examiner and DoesEntityExist(exam.examiner) then DeleteEntity(exam.examiner) end
    lib.hideTextUI()
    lastStatus = nil
    exam = nil
end

local function finishExam(passed, reason)
    if not exam then return end
    local data = exam
    data.running = false
    local summary = #data.mistakes > 0 and table.concat(data.mistakes, ', ') or 'keine'
    if passed then
        say('Glückwunsch, Sie haben bestanden! Steigen Sie bitte aus.')
    else
        say(('Das reicht leider nicht. %s'):format(reason or ''))
    end
    Wait(2500)
    cleanupExam()
    lib.callback.await('ds_dokumente:server:finishPractical', false, passed, #data.mistakes, reason, summary)
end

local function mistake(text, severe)
    if not exam or not exam.running then return end
    exam.mistakes[#exam.mistakes + 1] = text
    PlaySoundFrontend(-1, 'CHECKPOINT_MISSED', 'HUD_MINI_GAME_SOUNDSET', true)
    if severe then
        exam.failReason = text
    elseif #exam.mistakes >= DS.maxErrors then
        exam.failReason = ('%d Fehlerpunkte (%s)'):format(#exam.mistakes, table.concat(exam.mistakes, ', '))
    else
        say(('%s – das ist ein Fehlerpunkt (%d/%d).'):format(text, #exam.mistakes, DS.maxErrors))
    end
end

local function nextTask()
    exam.task = exam.task + 1
    exam.stopSince, exam.target, exam.snapped = nil, nil, false
    if exam.task > #exam.tasks then
        exam.parking = true
        local p = exam.klasse.spawn or DS.vehicle.spawn
        exam.target = vec3(p.x, p.y, p.z)
        exam.snapped = true
        setRoute(exam.target, 'Fahrschule: Einparken')
        say('Sehr gut. Fahren Sie bitte zurück zur Fahrschule und parken Sie auf dem markierten Platz ein.')
        return
    end
    local destination = exam.tasks[exam.task]
    exam.target = destination.coords
    setRoute(destination.coords, destination.label)
    say(('Fahren Sie bitte zum Ziel: %s. Folgen Sie der Route auf dem Navi.'):format(destination.label))
end

local function pickTasks()
    local pool = {}
    for _, d in ipairs(DS.destinations) do pool[#pool + 1] = d end
    local tasks = {}
    for _ = 1, math.min(DS.tasks, #pool) do
        tasks[#tasks + 1] = table.remove(pool, math.random(#pool))
    end
    return tasks
end

-- Codes von GENERATE_DIRECTIONS_TO_COORD: 4 = links abbiegen, 5 = rechts abbiegen
local DIRECTIONS = { [4] = 'Bitte gleich links abbiegen.', [5] = 'Bitte gleich rechts abbiegen.' }

local function examLoop(vehicle)
    local headings = {}           -- { t, heading } der letzten Sekunden (Abbiege-Erkennung)
    local lastTurn, lastBlink = 0, { 0, 0 }
    local overSince, lastSpeedError, lastDamageCheck = nil, 0, GetGameTimer()
    local body = GetVehicleBodyHealth(vehicle)
    local outsideSince, lastDirection, lastDirectionAt = nil, nil, 0
    local hasBlinker = GetResourceState('ds_fahrzeug') == 'started'

    while exam and exam.running do
        local now = GetGameTimer()
        if not DoesEntityExist(vehicle) then return finishExam(false, 'Das Prüfungsfahrzeug ist weg.') end
        if exam.failReason then return finishExam(false, exam.failReason) end
        if now - exam.started > DS.timeLimit * 1000 then return finishExam(false, 'Zeit überschritten.') end

        if cache.vehicle ~= vehicle then
            outsideSince = outsideSince or now
            if now - outsideSince > 15000 then return finishExam(false, 'Sie haben das Fahrzeug verlassen.') end
            status('Zurück ins Prüfungsfahrzeug!', 'triangle-exclamation')
            Wait(250)
        else
            outsideSince = nil
            local coords = GetEntityCoords(vehicle)
            local kmh = GetEntitySpeed(vehicle) * 3.6

            -- Gurt
            if hasBlinker and not exam.beltChecked and kmh > 10 and not exam.bike then
                exam.beltChecked = true
                if LocalPlayer.state.seatbelt ~= true then mistake('Nicht angeschnallt') end
            end

            -- Geschwindigkeit
            if kmh > DS.speedLimit + DS.severeOverspeed then
                mistake(('Viel zu schnell (%d km/h)'):format(math.floor(kmh)), true)
            elseif kmh > DS.speedLimit + DS.speedTolerance then
                overSince = overSince or now
                if now - overSince > DS.speedGraceSeconds * 1000 and now - lastSpeedError > 10000 then
                    lastSpeedError, overSince = now, nil
                    mistake(('Zu schnell (%d statt %d km/h)'):format(math.floor(kmh), DS.speedLimit))
                end
            else
                overSince = nil
            end

            -- Sattelzug: Auflieger muss angekuppelt bleiben
            if exam.trailer and now - exam.started > 20000 and not IsVehicleAttachedToTrailer(vehicle) then
                mistake('Auflieger verloren', true)
            end

            -- Schaden / Kollision
            if now - lastDamageCheck > 500 then
                lastDamageCheck = now
                local current = GetVehicleBodyHealth(vehicle)
                if 1000.0 - current > DS.maxDamage then
                    mistake('Fahrzeug schwer beschädigt', true)
                elseif body - current > 10.0 then
                    mistake('Kollision')
                end
                body = current
            end

            -- Blinker merken (Zustand aus ds_fahrzeug)
            local blinker = Entity(vehicle).state.ds_blinker
            if blinker == 1 then lastBlink[1] = now elseif blinker == 2 then lastBlink[2] = now end

            -- Abbiegen erkennen: Richtungsänderung > 60° in 3 Sekunden bei Fahrt
            headings[#headings + 1] = { t = now, h = GetEntityHeading(vehicle) }
            while headings[1] and now - headings[1].t > 3000 do table.remove(headings, 1) end
            if hasBlinker and kmh > 8 and now - lastTurn > 6000 and #headings > 5 then
                local diff = (headings[#headings].h - headings[1].h + 540.0) % 360.0 - 180.0
                if math.abs(diff) > 60.0 then
                    lastTurn = now
                    local side = diff > 0 and 1 or 2 -- GTA: Heading steigt bei Linkskurve
                    if now - lastBlink[side] > 9000 then
                        mistake(side == 1 and 'Links abgebogen ohne zu blinken' or 'Rechts abgebogen ohne zu blinken')
                    end
                end
            end

            -- Ziel nah: auf die Straße legen
            if exam.target and not exam.snapped and #(coords - exam.target) < 300.0 then
                local street = snapToStreet(exam.target)
                if street then exam.target = street end
                exam.snapped = true
                setRoute(exam.target, exam.parking and 'Einparken' or exam.tasks[exam.task].label)
            end

            -- Navi-Ansagen des Prüfers
            if exam.target and now - lastDirectionAt > 1500 then
                local _, direction, _, distance = GenerateDirectionsToCoord(exam.target.x, exam.target.y, exam.target.z, true)
                if DIRECTIONS[direction] and distance < 90.0 and (direction ~= lastDirection or now - lastDirectionAt > 15000) then
                    say(DIRECTIONS[direction])
                    lastDirection, lastDirectionAt = direction, now
                elseif not DIRECTIONS[direction] then
                    lastDirection = nil
                end
            end

            -- Fahraufgabe am Ziel
            local dist = exam.target and #(coords - exam.target) or 9999.0
            if exam.parking then
                if dist < exam.klasse.parkRadius then
                    if kmh < 1.0 then
                        if GetIsVehicleEngineRunning(vehicle) then
                            status('Eingeparkt – jetzt Motor aus ([G])', 'square-parking')
                        else
                            return finishExam(true)
                        end
                    end
                end
                if exam.target then
                    DrawMarker(30, exam.target.x, exam.target.y, exam.target.z, 0, 0, 0, 90.0, 0, 0, 2.0, 1.0, 4.0, 46, 204, 113, 100, false, false, 2, false, nil, nil, false)
                end
            elseif exam.snapped and dist < 25.0 then
                if kmh < 1.0 then
                    exam.stopSince = exam.stopSince or now
                    if now - exam.stopSince > 2000 then
                        PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
                        nextTask()
                    end
                else
                    exam.stopSince = nil
                    if not exam.stopAnnounced then
                        exam.stopAnnounced = exam.task
                        say('Halten Sie bitte hier vorne am Straßenrand an.')
                    end
                end
            end
            if exam.stopAnnounced and exam.stopAnnounced ~= exam.task then exam.stopAnnounced = nil end

            local limitColor = kmh > DS.speedLimit + DS.speedTolerance and '⚠ ' or ''
            if not (exam.parking and dist < exam.klasse.parkRadius and kmh < 1.0) then
                status(('Fahrprüfung %s · Auftrag %d/%d · Fehler %d/%d · %s%d/%d km/h'):format(
                    exam.klasse.key, math.min(exam.task, #exam.tasks), #exam.tasks, #exam.mistakes, DS.maxErrors, limitColor, math.floor(kmh), DS.speedLimit))
            end
            Wait(0)
        end
    end
end

local function waitForNet(netId)
    local entity, timeout = 0, GetGameTimer() + 5000
    while entity == 0 and GetGameTimer() < timeout do
        if NetworkDoesEntityExistWithNetworkId(netId) then entity = NetToVeh(netId) end
        Wait(50)
    end
    return entity
end

local function runPractical(klasse)
    if exam then return end
    local k = KLASSEN[klasse]
    local ok, netIdOrErr, trailerNet = lib.callback.await('ds_dokumente:server:startPractical', false, klasse)
    if not ok then return notify(netIdOrErr or 'Gerade nicht möglich.', 'error', 'Fahrprüfung') end

    local vehicle = waitForNet(netIdOrErr)
    if vehicle == 0 then return notify('Prüfungsfahrzeug nicht gefunden.', 'error', 'Fahrprüfung') end

    -- GetGameTimer statt os.time: die os-Bibliothek gibt es auf dem FiveM-Client nicht
    exam = { running = true, started = GetGameTimer(), task = 0, tasks = pickTasks(), mistakes = {}, klasse = k,
        bike = IsThisModelABike(GetEntityModel(vehicle)) }

    -- Sattelzug: Auflieger ankuppeln
    if trailerNet then
        local trailer = waitForNet(trailerNet)
        if trailer ~= 0 then
            exam.trailer = trailer
            AttachVehicleToTrailer(vehicle, trailer, 1.0)
        end
    end

    -- Prüfer auf den Beifahrersitz (Motorrad/Roller: Anweisungen per Funk)
    if k.pruefer then
        local hash = lib.requestModel(DS.examiner)
        exam.examiner = CreatePedInsideVehicle(vehicle, 26, hash, 0, true, false)
        SetModelAsNoLongerNeeded(hash)
        SetBlockingOfNonTemporaryEvents(exam.examiner, true)
        SetEntityInvincible(exam.examiner, true)
        SetPedCanBeDraggedOut(exam.examiner, false)
    end

    local start = exam.bike and 'Setzen Sie den Helm auf' or ('Bitte schnallen Sie sich an%s'):format(GetResourceState('ds_fahrzeug') == 'started' and ' ([B])' or '')
    say(('Guten Tag! Prüfung %s. %s, stellen Sie den Motor an und fahren Sie los. Innerorts gilt %d km/h.'):format(k.label, start, DS.speedLimit))
    nextTask()
    CreateThread(function() examLoop(vehicle) end)
end

RegisterCommand('fahrpruefungabbrechen', function()
    if not exam then return end
    cleanupExam()
    TriggerServerEvent('ds_dokumente:server:abortPractical')
end, false)

---------------------------------------------------------------------------
-- Bürgeramt
---------------------------------------------------------------------------

local function openCitizenOffice()
    local list = lib.callback.await('ds_dokumente:server:getDuplicates', false)
    if not list then return end
    local options = {}
    for _, d in ipairs(list) do
        options[#options + 1] = {
            title = ('%s neu ausstellen'):format(d.label),
            description = d.allowed and ('Gebühr %s'):format(formatMoney(d.fee)) or 'Keine gültige Lizenz vorhanden',
            icon = 'id-card',
            disabled = not d.allowed,
            onSelect = function()
                local ok, err = lib.callback.await('ds_dokumente:server:duplicate', false, d.type)
                notify(ok and ('%s ist in deinem Inventar.'):format(d.label) or err, ok and 'success' or 'error')
            end,
        }
    end
    lib.registerContext({ id = 'ds_dokumente_buergeramt', title = Config.CitizenOffice.label, options = options })
    lib.showContext('ds_dokumente_buergeramt')
end

---------------------------------------------------------------------------
-- NPCs, Zonen, Blips
---------------------------------------------------------------------------

---NPC mit ox_target-Optionen; zusätzlich "[E] …" in der Nähe (falls man ox_target nicht kennt)
local function spawnNpc(npc, options, interact)
    local ped
    local point = lib.points.new({ coords = npc.coords.xyz, distance = 50.0 })
    function point:onEnter()
        local model = joaat(npc.model)
        lib.requestModel(model, 10000)
        ped = CreatePed(4, model, npc.coords.x, npc.coords.y, npc.coords.z - 1.0, npc.coords.w, false, true)
        SetModelAsNoLongerNeeded(model)
        FreezeEntityPosition(ped, true)
        SetEntityInvincible(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        exports.ox_target:addLocalEntity(ped, options)
    end
    function point:onExit()
        if ped and DoesEntityExist(ped) then
            exports.ox_target:removeLocalEntity(ped)
            DeleteEntity(ped)
        end
        ped = nil
    end
    AddEventHandler('onResourceStop', function(resource)
        if resource == cache.resource and ped and DoesEntityExist(ped) then DeleteEntity(ped) end
    end)

    if not interact then return end
    local shown = false
    lib.points.new({
        coords = npc.coords.xyz,
        distance = 3.5,
        nearby = function()
            if cache.vehicle then
                if shown then lib.hideTextUI() shown = false end
                return
            end
            if not shown then
                lib.showTextUI(('[E] %s'):format(interact.label), { icon = interact.icon })
                shown = true
            end
            if IsControlJustReleased(0, 38) then CreateThread(interact.onSelect) end
        end,
        onExit = function()
            if shown then lib.hideTextUI() shown = false end
        end,
    })
end

local function addBlip(coords, sprite, color, label)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    SetBlipColour(blip, color)
    SetBlipScale(blip, 0.8)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(blip)
end

---Fahrschule: je Klasse wie im echten Leben – erst Theorie, dann Praxis
local function openKlasse(k, st, grundstoff)
    local options = {}
    if st.has then
        options[1] = { title = ('%s bestanden (seit %s)'):format(k.label, st.seit or '–'), icon = 'circle-check', readOnly = true }
    elseif not st.voraussetzungOk then
        options[1] = { title = ('Voraussetzung: Klasse %s'):format(k.voraussetzung), description = 'Mach zuerst diese Klasse.', icon = 'lock', readOnly = true }
    else
        local theoryText
        if st.theory then
            theoryText = 'Bestanden ✓'
        elseif st.theoryCooldown > 0 then
            theoryText = ('Neuer Versuch in %d Sekunden'):format(st.theoryCooldown)
        else
            theoryText = ('Gebühr %s · %s'):format(formatMoney(k.gebuehr.theorie), grundstoff and 'Grundstoff (Verkehrsregeln) + Fragen zur Klasse' or 'Fragen zur Klasse')
        end
        options[#options + 1] = {
            title = '1. Theorieprüfung', description = theoryText,
            icon = st.theory and 'circle-check' or 'book',
            disabled = st.theory or st.theoryCooldown > 0,
            onSelect = function() runExam('theory', k.key) end,
        }
        options[#options + 1] = {
            title = '2. Praktische Prüfung',
            description = st.theory
                and ('Gebühr %s · Fahrzeug: %s · Fahraufträge, max. %d km/h, höchstens %d Fehler'):format(formatMoney(k.gebuehr.praxis),
                    GetLabelText(GetDisplayNameFromVehicleModel(joaat(k.fahrzeug))), DS.speedLimit, DS.maxErrors)
                or 'Erst nach bestandener Theorieprüfung möglich',
            icon = st.theory and 'car' or 'lock',
            disabled = not st.theory,
            onSelect = function() runPractical(k.key) end,
        }
    end
    lib.registerContext({ id = 'ds_dokumente_klasse', title = ('%s – %s'):format(k.label, k.beschreibung), menu = 'ds_dokumente_fahrschule', options = options })
    lib.showContext('ds_dokumente_klasse')
end

local function openDrivingSchool()
    local status = lib.callback.await('ds_dokumente:server:schoolStatus', false)
    if not status then return end
    local options = {
        {
            title = 'Ablauf',
            description = 'Klasse wählen → Theorieprüfung → Praktische Prüfung → neuer Führerschein mit allen Klassen ins Inventar',
            icon = 'circle-info',
            readOnly = true,
        },
    }
    if status.practicalRunning then
        options[#options + 1] = { title = 'Eine Prüfungsfahrt läuft gerade', description = 'Abbrechen mit /fahrpruefungabbrechen', icon = 'road', readOnly = true }
    end
    for _, st in ipairs(status.klassen) do
        local k = KLASSEN[st.key]
        local state
        if st.has then state = '✓ vorhanden'
        elseif not st.voraussetzungOk then state = ('erst nach Klasse %s'):format(k.voraussetzung)
        elseif st.theory then state = 'Theorie bestanden – Praxis offen'
        else state = ('Theorie %s · Praxis %s'):format(formatMoney(k.gebuehr.theorie), formatMoney(k.gebuehr.praxis)) end
        options[#options + 1] = {
            title = ('%s – %s'):format(k.label, k.beschreibung), description = state,
            icon = st.has and 'circle-check' or (st.voraussetzungOk and 'id-card' or 'lock'),
            arrow = not st.has and st.voraussetzungOk and not status.practicalRunning,
            disabled = status.practicalRunning and not st.has,
            onSelect = function() openKlasse(k, st, status.grundstoff) end,
        }
    end
    lib.registerContext({ id = 'ds_dokumente_fahrschule', title = DS.label, options = options })
    lib.showContext('ds_dokumente_fahrschule')
end

spawnNpc(DS.npc, {
    { name = 'ds_dok_school', icon = 'fa-solid fa-car', label = 'Fahrschule', distance = 3.0, onSelect = openDrivingSchool },
}, { label = 'Fahrschule', icon = 'car', onSelect = openDrivingSchool })
addBlip(DS.npc.coords, DS.blip.sprite, DS.blip.color, DS.label)

spawnNpc(Config.CitizenOffice.npc, {
    { name = 'ds_dok_office', icon = 'fa-solid fa-id-card', label = 'Bürgeramt: Ersatzdokumente', distance = 3.0, onSelect = openCitizenOffice },
}, { label = 'Bürgeramt', icon = 'id-card', onSelect = openCitizenOffice })

local waffenPunkt, waffenZone
local function waffenbehoerdeAufbauen()
    if waffenPunkt then waffenPunkt:remove() end
    if waffenZone then exports.ox_target:removeZone(waffenZone) end
    local shown = false
    waffenPunkt = lib.points.new({
        coords = WaffenbehoerdeOrt(),
        distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.2 and not cache.vehicle
            if show and not shown then lib.showTextUI(('[E] Waffenschein beantragen (%s)'):format(formatMoney(Config.Fees.weapon)), { icon = 'gun' }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(function() runExam('weapon') end) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
    waffenZone = exports.ox_target:addSphereZone({
        coords = WaffenbehoerdeOrt(),
        radius = 1.2,
        options = {
            { name = 'ds_dok_weapon', icon = 'fa-solid fa-gun', label = ('Waffenschein beantragen (%s)'):format(formatMoney(Config.Fees.weapon)), onSelect = function() runExam('weapon') end },
        },
    })
end

waffenbehoerdeAufbauen()
AddStateBagChangeHandler('ds_pd_punkte', 'global', function() SetTimeout(0, waffenbehoerdeAufbauen) end)
