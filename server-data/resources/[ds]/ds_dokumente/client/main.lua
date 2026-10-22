local DS = Config.DrivingSchool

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

local function runExam(exam)
    local data, err = lib.callback.await('ds_dokumente:server:startExam', false, exam)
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
        local nextStep = result.exam == 'theory' and '\n\nAls Nächstes: praktische Prüfung hier in der Fahrschule.'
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
-- Praktische Fahrprüfung
---------------------------------------------------------------------------

local testRunning = false

local function runPractical()
    if testRunning then return end
    local ok, netIdOrErr = lib.callback.await('ds_dokumente:server:startPractical', false)
    if not ok then return notify(netIdOrErr or 'Gerade nicht möglich.', 'error', 'Fahrprüfung') end

    testRunning = true
    local vehicle = 0
    local timeout = GetGameTimer() + 5000
    while vehicle == 0 and GetGameTimer() < timeout do vehicle = NetToVeh(netIdOrErr) Wait(50) end

    notify(('Fahre die markierten Punkte ab. Innerorts max. %d km/h, höchstens %d Fehler. Fahrzeug nicht beschädigen!'):format(DS.speedLimit, DS.maxErrors), 'inform', 'Fahrprüfung')

    CreateThread(function()
        local index, errors = 1, 0
        local speedingSince, outsideSince
        local blip

        local function setCheckpoint(i)
            if blip then RemoveBlip(blip) end
            local c = DS.route[i]
            blip = AddBlipForCoord(c.x, c.y, c.z)
            SetBlipColour(blip, 5)
            SetBlipRoute(blip, true)
            SetBlipRouteColour(blip, 5)
        end
        setCheckpoint(index)

        local function finish(passed)
            testRunning = false
            if blip then RemoveBlip(blip) end
            lib.hideTextUI()
            lib.callback.await('ds_dokumente:server:finishPractical', false, passed, errors)
        end

        while testRunning do
            local ped = cache.ped
            local target = DS.route[index]
            DrawMarker(1, target.x, target.y, target.z - 1.0, 0, 0, 0, 0, 0, 0, 4.0, 4.0, 1.5, 255, 200, 0, 120, false, false, 2, false, nil, nil, false)

            if not DoesEntityExist(vehicle) then
                finish(false) return
            end

            if cache.vehicle ~= vehicle then
                outsideSince = outsideSince or GetGameTimer()
                if GetGameTimer() - outsideSince > 15000 then
                    notify('Du hast das Prüfungsfahrzeug verlassen.', 'error', 'Fahrprüfung')
                    finish(false) return
                end
            else
                outsideSince = nil
                local kmh = GetEntitySpeed(vehicle) * 3.6
                if kmh > DS.speedLimit + 3 then
                    speedingSince = speedingSince or GetGameTimer()
                    if GetGameTimer() - speedingSince > DS.speedTolerance * 1000 then
                        errors = errors + 1
                        speedingSince = nil
                        notify(('Zu schnell! Fehler %d/%d'):format(errors, DS.maxErrors), 'error', 'Fahrprüfung')
                        Wait(3000)
                    end
                else
                    speedingSince = nil
                end

                if GetVehicleBodyHealth(vehicle) < 1000.0 - DS.maxDamage then
                    notify('Das Fahrzeug ist zu stark beschädigt.', 'error', 'Fahrprüfung')
                    finish(false) return
                end
                if errors >= DS.maxErrors then finish(false) return end

                lib.showTextUI(('Fahrprüfung · Punkt %d/%d · Fehler %d/%d · %d km/h'):format(index, #DS.route, errors, DS.maxErrors, math.floor(kmh)), { icon = 'car' })

                if #(GetEntityCoords(ped) - target) < 6.0 then
                    index = index + 1
                    if index > #DS.route then finish(true) return end
                    PlaySoundFrontend(-1, 'CHECKPOINT_NORMAL', 'HUD_MINI_GAME_SOUNDSET', false)
                    setCheckpoint(index)
                end
            end
            Wait(0)
        end
    end)
end

RegisterCommand('fahrpruefungabbrechen', function()
    if not testRunning then return end
    testRunning = false
    lib.hideTextUI()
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

---Fahrschule: Ablauf wie im echten Leben – erst Theorie, dann Praxis
local function openDrivingSchool()
    local status = lib.callback.await('ds_dokumente:server:schoolStatus', false)
    if not status then return end
    local options = {
        {
            title = 'Ablauf',
            description = '1. Theorieprüfung bestehen  →  2. Praktische Fahrprüfung  →  Führerschein ins Inventar',
            icon = 'circle-info',
            readOnly = true,
        },
    }
    if status.licence then
        options[#options + 1] = { title = 'Du hast bereits einen Führerschein.', icon = 'circle-check', readOnly = true }
    else
        local theoryText
        if status.theory then
            theoryText = 'Bestanden ✓'
        elseif status.theoryCooldown > 0 then
            theoryText = ('Neuer Versuch in %d Sekunden'):format(status.theoryCooldown)
        else
            theoryText = ('Gebühr %s · Fragen zu Verkehrsregeln'):format(formatMoney(Config.Fees.theory))
        end
        options[#options + 1] = {
            title = '1. Theorieprüfung',
            description = theoryText,
            icon = status.theory and 'circle-check' or 'book',
            disabled = status.theory or status.theoryCooldown > 0,
            onSelect = function() runExam('theory') end,
        }
        options[#options + 1] = {
            title = '2. Praktische Fahrprüfung',
            description = status.theory
                and ('Gebühr %s · Strecke abfahren, max. %d km/h, höchstens %d Fehler'):format(formatMoney(Config.Fees.practical), DS.speedLimit, DS.maxErrors)
                or 'Erst nach bestandener Theorieprüfung möglich',
            icon = status.theory and 'car' or 'lock',
            disabled = not status.theory or status.practicalRunning,
            onSelect = runPractical,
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

exports.ox_target:addSphereZone({
    coords = Config.WeaponOffice.coords,
    radius = 1.2,
    options = {
        { name = 'ds_dok_weapon', icon = 'fa-solid fa-gun', label = ('Waffenschein beantragen (%s)'):format(formatMoney(Config.Fees.weapon)), onSelect = function() runExam('weapon') end },
    },
})
