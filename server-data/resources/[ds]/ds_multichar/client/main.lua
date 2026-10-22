local previewCam
local previewLocation
local dateBounds -- { min = 'YYYY-MM-DD', max = 'YYYY-MM-DD' } vom Server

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
---@param gender? integer 0/1 für einen neuen Charakter
local function previewCharacter(citizenid, gender)
    local skin, model
    if citizenid then
        skin, model = lib.callback.await('ds_multichar:server:getPreview', false, citizenid)
    end

    if model and skin then
        setModel(model)
        pcall(function() exports['illenium-appearance']:setPedAppearance(PlayerPedId(), json.decode(skin)) end)
    else
        setModel(DEFAULT_MODELS[gender or math.random(0, 1)])
    end

    local ped = PlayerPedId()
    local pos = previewLocation.ped
    FreezeEntityPosition(ped, false)
    SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
    SetEntityHeading(ped, pos.w)

    -- Kollision laden und den Ped kurz fallen lassen, damit er auf dem Boden steht
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do Wait(0) end
    Wait(500)
    FreezeEntityPosition(ped, true)
end

-- Kamera vor dem Ped, auf den Kopf gerichtet (unabhängig von der Höhe des Spawnpunkts)
local function updatePreviewCam()
    local ped = PlayerPedId()
    local camPos = GetOffsetFromEntityInWorldCoords(ped, 0.0, 2.2, 0.35)
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0) -- SKEL_Head

    if not previewCam then
        previewCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        SetCamFov(previewCam, 45.0)
    end
    SetCamCoord(previewCam, camPos.x, camPos.y, camPos.z)
    PointCamAtCoord(previewCam, head.x, head.y, head.z - 0.35) -- Kopf bis Hüfte im Bild
    SetCamActive(previewCam, true)
    RenderScriptCams(true, false, 0, true, true)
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

---------------------------------------------------------------------------
-- Auswahl-Oberfläche (NUI, "Glass & Motion")
---------------------------------------------------------------------------

local uiOpen = false

local function closeUi()
    uiOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function openSelection()
    local characters, slots
    characters, slots, dateBounds = lib.callback.await('ds_multichar:server:getCharacters', false)
    previewCharacter(characters[1] and characters[1].citizenid)
    updatePreviewCam()
    uiOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'open',
        data = {
            serverName = GetConvar('sv_projectName', GetConvar('sv_hostname', 'Los Santos')),
            characters = characters,
            slots = slots,
            dateBounds = dateBounds,
            nationalities = Config.Nationalities,
            allowDelete = Config.AllowDelete,
            nameMin = Config.NameMinLength,
            nameMax = Config.NameMaxLength,
            backstoryMax = Config.BackstoryMaxLength,
        },
    })
end

RegisterNUICallback('select', function(data, cb)
    cb(true)
    if type(data) == 'table' and type(data.citizenid) == 'string' then
        previewCharacter(data.citizenid)
        updatePreviewCam()
    end
end)

RegisterNUICallback('previewNew', function(data, cb)
    cb(true)
    previewCharacter(nil, type(data) == 'table' and tonumber(data.gender) == 1 and 1 or 0)
    updatePreviewCam()
end)

RegisterNUICallback('rotate', function(data, cb)
    cb(true)
    local delta = type(data) == 'table' and tonumber(data.delta) or 0
    local ped = PlayerPedId()
    SetEntityHeading(ped, (GetEntityHeading(ped) + math.max(-30.0, math.min(30.0, delta))) % 360.0)
end)

RegisterNUICallback('play', function(data, cb)
    local spawn = type(data) == 'table' and lib.callback.await('ds_multichar:server:loadCharacter', false, data.citizenid)
    if not spawn then return cb({ ok = false, message = 'Charakter konnte nicht geladen werden.' }) end
    cb({ ok = true })
    closeUi()
    spawnAt(spawn, false)
end)

RegisterNUICallback('create', function(data, cb)
    if type(data) ~= 'table' then return cb({ ok = false }) end
    local ok, result = lib.callback.await('ds_multichar:server:createCharacter', false, {
        firstname = data.firstname,
        lastname = data.lastname,
        birthdate = data.birthdate,
        gender = tonumber(data.gender),
        nationality = data.nationality,
        backstory = data.backstory,
    })
    if not ok then return cb({ ok = false, message = result or 'Unbekannter Fehler' }) end
    cb({ ok = true })
    closeUi()
    spawnAt(result, true)
end)

RegisterNUICallback('delete', function(data, cb)
    if type(data) ~= 'table' then return cb({ ok = false }) end
    local ok, err = lib.callback.await('ds_multichar:server:deleteCharacter', false, data.citizenid, data.name)
    if not ok then return cb({ ok = false, message = err or 'Löschen fehlgeschlagen.' }) end
    local characters, slots = lib.callback.await('ds_multichar:server:getCharacters', false)
    previewCharacter(characters[1] and characters[1].citizenid)
    updatePreviewCam()
    cb({ ok = true, characters = characters, slots = slots })
end)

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
    updatePreviewCam()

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


AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and uiOpen then SetNuiFocus(false, false) end
end)
