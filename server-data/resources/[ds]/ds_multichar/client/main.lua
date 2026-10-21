local previewCam
local previewLocation

local DEFAULT_MODELS = { [0] = `mp_m_freemode_01`, [1] = `mp_f_freemode_01` }

local function notify(msg, kind)
    lib.notify({ title = 'Charakter', description = msg, type = kind or 'inform', duration = 7000 })
end

local function waitForFade(fadedOut)
    while (fadedOut and not IsScreenFadedOut()) or (not fadedOut and not IsScreenFadedIn()) do
        Wait(0)
    end
end

local function setModel(model)
    lib.requestModel(model, 30000)
    SetPlayerModel(cache.playerId, model)
    SetPedDefaultComponentVariation(PlayerPedId())
    SetModelAsNoLongerNeeded(model)
end

---@param citizenid? string
local function previewCharacter(citizenid)
    local skin, model
    if citizenid then
        skin, model = lib.callback.await('ds_multichar:server:getPreview', false, citizenid)
    end

    if model and skin then
        setModel(model)
        pcall(function() exports['illenium-appearance']:setPedAppearance(PlayerPedId(), json.decode(skin)) end)
    else
        setModel(DEFAULT_MODELS[math.random(0, 1)])
    end

    local ped = PlayerPedId()
    SetEntityCoords(ped, previewLocation.ped.x, previewLocation.ped.y, previewLocation.ped.z, false, false, false, false)
    SetEntityHeading(ped, previewLocation.ped.w)
    FreezeEntityPosition(ped, true)
end

local function createPreviewCam()
    local c = previewLocation.cam
    previewCam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c.x, c.y, c.z, -6.0, 0.0, c.w, 40.0, false, 0)
    SetCamActive(previewCam, true)
    RenderScriptCams(true, false, 1, true, true)
end

local function destroyPreviewCam()
    if not previewCam then return end
    SetCamActive(previewCam, false)
    DestroyCam(previewCam, true)
    RenderScriptCams(false, false, 1, true, true)
    previewCam = nil
end

---@param coords vector4
---@param isNew boolean
local function spawnAt(coords, isNew)
    DoScreenFadeOut(500)
    waitForFade(true)
    destroyPreviewCam()

    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)

    pcall(function()
        exports.spawnmanager:spawnPlayer({ x = coords.x, y = coords.y, z = coords.z, heading = coords.w, skipFade = true })
    end)

    TriggerServerEvent('QBCore:Server:OnPlayerLoaded')
    TriggerEvent('QBCore:Client:OnPlayerLoaded')
    DisplayRadar(true)

    -- Ohne ds_einreise übernimmt illenium-appearance die Erstgestaltung
    if isNew and GetResourceState('ds_einreise') ~= 'started' then
        TriggerEvent('qb-clothes:client:CreateFirstCharacter')
    end

    Wait(500)
    DoScreenFadeIn(500)
end

local function nationalityOptions()
    local options = {}
    for i, n in ipairs(Config.Nationalities) do options[i] = { value = n, label = n } end
    return options
end

local function birthdateBounds()
    local now = os.date('*t')
    return ('%04d-%02d-%02d'):format(now.year - Config.MaxAge, now.month, now.day),
        ('%04d-%02d-%02d'):format(now.year - Config.MinAge, now.month, now.day)
end

---@return boolean created
local function createCharacter()
    local minDate, maxDate = birthdateBounds()
    local fields = {
        { type = 'input', label = 'Vorname', required = true, icon = 'user-pen', min = Config.NameMinLength, max = Config.NameMaxLength },
        { type = 'input', label = 'Nachname', required = true, icon = 'user-pen', min = Config.NameMinLength, max = Config.NameMaxLength },
        { type = 'date', label = 'Geburtsdatum', required = true, icon = 'calendar-days', format = 'YYYY-MM-DD', returnString = true, min = minDate, max = maxDate, default = maxDate },
        { type = 'select', label = 'Geschlecht', required = true, icon = 'venus-mars', options = { { value = '0', label = 'Männlich' }, { value = '1', label = 'Weiblich' } } },
        { type = 'select', label = 'Nationalität', required = true, icon = 'flag', searchable = true, options = nationalityOptions() },
    }
    if Config.BackstoryMaxLength > 0 then
        fields[#fields + 1] = { type = 'textarea', label = 'Hintergrundgeschichte (optional)', icon = 'book', autosize = true, max = Config.BackstoryMaxLength }
    end

    local values = {}
    while true do
        -- Bei Fehlern das Formular mit den bisherigen Eingaben erneut öffnen
        for i = 1, #fields do fields[i].default = values[i] or fields[i].default end

        local input = lib.inputDialog('Neuer Charakter', fields, { allowCancel = true })
        if not input then return false end
        values = input

        local ok, result = lib.callback.await('ds_multichar:server:createCharacter', false, {
            firstname = input[1],
            lastname = input[2],
            birthdate = input[3],
            gender = tonumber(input[4]),
            nationality = input[5],
            backstory = input[6],
        })

        if ok then
            spawnAt(result, true)
            return true
        end
        notify(result or 'Unbekannter Fehler', 'error')
    end
end

local openSelection

---@param character table
local function openCharacterMenu(character)
    local name = ('%s %s'):format(character.firstname, character.lastname)
    local options = {
        {
            title = 'Spielen',
            description = ('Als %s einreisen'):format(name),
            icon = 'play',
            onSelect = function()
                DoScreenFadeOut(300)
                local spawn = lib.callback.await('ds_multichar:server:loadCharacter', false, character.citizenid)
                if not spawn then
                    DoScreenFadeIn(300)
                    notify('Charakter konnte nicht geladen werden', 'error')
                    return openSelection()
                end
                spawnAt(spawn, false)
            end,
        },
    }

    if Config.AllowDelete then
        options[#options + 1] = {
            title = 'Löschen',
            description = 'Unwiderruflich!',
            icon = 'trash',
            iconColor = 'red',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = ('%s löschen?'):format(name),
                    content = 'Der Charakter und alles, was er besitzt, wird **endgültig** gelöscht.',
                    centered = true,
                    cancel = true,
                    labels = { confirm = 'Löschen', cancel = 'Abbrechen' },
                })
                if confirm == 'confirm' then
                    local ok = lib.callback.await('ds_multichar:server:deleteCharacter', false, character.citizenid)
                    notify(ok and 'Charakter gelöscht' or 'Löschen fehlgeschlagen', ok and 'success' or 'error')
                end
                openSelection()
            end,
        }
    end

    lib.registerContext({
        id = 'ds_multichar_character',
        title = name,
        menu = 'ds_multichar_list',
        canClose = false,
        options = options,
    })
    lib.showContext('ds_multichar_character')
end

openSelection = function()
    local characters, slots = lib.callback.await('ds_multichar:server:getCharacters', false)
    previewCharacter(characters[1] and characters[1].citizenid)

    local options = {}
    for i = 1, slots do
        local character = characters[i]
        if character then
            options[#options + 1] = {
                title = ('%s %s'):format(character.firstname, character.lastname),
                description = character.einreiseOffen and 'Einreise nicht abgeschlossen' or character.job,
                icon = 'user',
                arrow = true,
                metadata = {
                    { label = 'Geburtsdatum', value = character.birthdate },
                    { label = 'Nationalität', value = character.nationality },
                    { label = 'Beruf', value = character.jobGrade and ('%s (%s)'):format(character.job, character.jobGrade) or character.job },
                    { label = 'Bargeld', value = ('$%s'):format(lib.math.groupdigits(character.cash, '.')) },
                    { label = 'Bank', value = ('$%s'):format(lib.math.groupdigits(character.bank, '.')) },
                },
                onSelect = function()
                    previewCharacter(character.citizenid)
                    openCharacterMenu(character)
                end,
            }
        else
            options[#options + 1] = {
                title = 'Freier Slot',
                description = 'Neuen Charakter erstellen',
                icon = 'plus',
                onSelect = function()
                    if not createCharacter() then openSelection() end
                end,
            }
        end
    end

    lib.registerContext({
        id = 'ds_multichar_list',
        title = 'Charakterauswahl',
        canClose = false,
        options = options,
    })
    lib.showContext('ds_multichar_list')
end

local function startSelection()
    DoScreenFadeOut(0)
    previewLocation = Config.PreviewLocations[math.random(1, #Config.PreviewLocations)]
    DisplayRadar(false)

    -- Spieler sehen sich während der Auswahl nicht gegenseitig
    NetworkStartSoloTutorialSession()
    while not NetworkIsInTutorialSession() do Wait(0) end

    -- Während der Auswahl unverwundbar (SetEntityInvincible ist unzuverlässig, daher in Schleife).
    -- qbx_core beendet die Tutorial-Session bei QBCore:Client:OnPlayerLoaded.
    CreateThread(function()
        while NetworkIsInTutorialSession() do
            SetEntityInvincible(PlayerPedId(), true)
            Wait(250)
        end
        SetEntityInvincible(PlayerPedId(), false)
    end)

    previewCharacter(nil)
    createPreviewCam()

    ShutdownLoadingScreen()
    ShutdownLoadingScreenNui()
    DoScreenFadeIn(1000)

    openSelection()
end

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(100) end
    pcall(function() exports.spawnmanager:setAutoSpawn(false) end)
    Wait(250)
    startSelection()
end)

-- /logout von qbx_core
RegisterNetEvent('qbx_core:client:playerLoggedOut', function()
    if GetInvokingResource() then return end
    startSelection()
end)
