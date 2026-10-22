local loggedIn = false
local downed = false
local respawnAt = 0          -- GetGameTimer()-Zeitpunkt, ab dem Respawn möglich ist
local respawnRequested = false

local DEAD_DICT, DEAD_ANIM = 'dead', 'dead_a' -- ox_inventory erlaubt bei dieser Animation das Durchsuchen
local VEH_DICT, VEH_ANIM = 'veh@low@front_ps@idle_duck', 'sit'
local CPR_DICT, CPR_ANIM = 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest'

local KEY_E, KEY_G = 38, 47
local ALLOWED_CONTROLS = { 1, 2, 199, 200, 245, 249, KEY_E, KEY_G } -- Kamera, Pause, Chat, Funk/Sprechen, E, G

local function notify(msg, kind)
    lib.notify({ title = 'Medizin', description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatTime(ms)
    local s = math.max(0, math.ceil(ms / 1000))
    return ('%02d:%02d'):format(s // 60, s % 60)
end

local function currentStreet()
    -- Adresse mit PLZ (ds_karte), z. B. „Strawberry Ave / Davis Ave · 20095 Strawberry“
    if GetResourceState('ds_karte') == 'started' then return exports.ds_karte:Adresse().kurz end
    local c = GetEntityCoords(PlayerPedId())
    local street, crossing = GetStreetNameAtCoord(c.x, c.y, c.z)
    local name = GetStreetNameFromHashKey(street)
    if crossing ~= 0 then name = ('%s / %s'):format(name, GetStreetNameFromHashKey(crossing)) end
    return name
end

local function isEmsOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == Config.EmsJobType and job.onduty == true
end

---------------------------------------------------------------------------
-- Bewusstlos
---------------------------------------------------------------------------

local function playDownedAnim(ped)
    -- getragen oder auf der Trage: Animation kommt aus client/rettung.lua
    if LocalPlayer.state.ds_getragen or LocalPlayer.state.ds_aufTrage then return end
    local inVehicle = IsPedInAnyVehicle(ped, false)
    local dict, anim = DEAD_DICT, DEAD_ANIM
    if inVehicle then dict, anim = VEH_DICT, VEH_ANIM end
    if not IsEntityPlayingAnim(ped, dict, anim, 3) then
        lib.requestAnimDict(dict)
        TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, 1, 0, false, false, false)
    end
end

local function sendDispatch()
    local ok, info = lib.callback.await('ds_medical:server:dispatch', false, currentStreet())
    if ok then
        notify(info > 0 and Config.Text.dispatchSent or Config.Text.noEmsOnline, info > 0 and 'success' or 'warning')
    elseif info then
        notify(Config.Text.dispatchCooldown:format(info), 'error')
    end
end

local function downedLoop()
    -- Steuerung sperren (jeden Frame)
    CreateThread(function()
        while downed do
            DisableAllControlActions(0)
            for i = 1, #ALLOWED_CONTROLS do EnableControlAction(0, ALLOWED_CONTROLS[i], true) end
            Wait(0)
        end
    end)

    -- Animation, Anzeige, Tasten
    CreateThread(function()
        local holdStart
        local lastText
        while downed do
            local ped = PlayerPedId()
            playDownedAnim(ped)

            local remaining = respawnAt - GetGameTimer()
            local text
            if remaining > 0 then
                text = Config.Text.downed:format(formatTime(remaining))
            elseif Config.AutoRespawn then
                text = Config.Text.downed:format('00:00')
                if not respawnRequested then
                    respawnRequested = true
                    TriggerServerEvent('ds_medical:server:respawn')
                    SetTimeout(5000, function() respawnRequested = false end) -- erneut versuchen, falls abgelehnt
                end
            else
                text = Config.Text.downedReady
                if IsControlPressed(0, KEY_E) then
                    holdStart = holdStart or GetGameTimer()
                    if GetGameTimer() - holdStart > 3000 and not respawnRequested then
                        respawnRequested = true
                        TriggerServerEvent('ds_medical:server:respawn')
                        SetTimeout(5000, function() respawnRequested = false end)
                    end
                else
                    holdStart = nil
                end
            end

            if text ~= lastText then
                lib.showTextUI(text, { icon = 'heart-crack', position = 'left-center' })
                lastText = text
            end

            if IsControlJustPressed(0, KEY_G) then sendDispatch() end
            Wait(0)
        end
        lib.hideTextUI()
    end)
end

---@param seconds integer Restzeit bis zum Krankenhaus
---@param resurrect boolean Ped ist tot und muss wiederbelebt werden
local function setDowned(seconds, resurrect)
    if downed then return end
    downed = true
    respawnRequested = false
    respawnAt = GetGameTimer() + seconds * 1000

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    local seat
    if vehicle ~= 0 then
        for i = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
            if GetPedInVehicleSeat(vehicle, i) == ped then seat = i break end
        end
    end

    if resurrect then
        -- Ragdoll ausrollen lassen, dann an derselben Stelle wiederherstellen
        local timeout = GetGameTimer() + 3000
        while GetEntitySpeed(ped) > 0.5 and GetGameTimer() < timeout do Wait(100) end
        local c = GetEntityCoords(ped)
        NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
        ped = PlayerPedId()
    end

    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetEntityInvincible(ped, true)
    ClearPedBloodDamage(ped)
    if vehicle ~= 0 and seat and DoesEntityExist(vehicle) then
        SetPedIntoVehicle(ped, vehicle, seat)
    end

    downedLoop()
end

-- Tod erkennen
CreateThread(function()
    while true do
        Wait(250)
        if loggedIn and not downed then
            local ped = PlayerPedId()
            if IsEntityDead(ped) then
                local killerEntity = GetPedSourceOfDeath(ped)
                local killer
                if killerEntity ~= 0 and IsEntityAPed(killerEntity) and IsPedAPlayer(killerEntity) then
                    killer = GetPlayerServerId(NetworkGetPlayerIndexFromPed(killerEntity))
                end
                TriggerServerEvent('ds_medical:server:downed', { cause = GetPedCauseOfDeath(ped), killer = killer })
                setDowned(Config.RespawnTime, true)
            end
        end
    end
end)

RegisterNetEvent('ds_medical:client:revive', function(coords)
    if GetInvokingResource() then return end
    local wasDowned = downed
    downed = false
    lib.hideTextUI()

    if coords then
        DoScreenFadeOut(500)
        while not IsScreenFadedOut() do Wait(0) end
        NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, coords.w, true, false)
    elseif IsEntityDead(PlayerPedId()) then
        local c = GetEntityCoords(PlayerPedId())
        NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(PlayerPedId()), true, false)
    end

    local ped = PlayerPedId()
    if wasDowned and not IsPedInAnyVehicle(ped, false) then ClearPedTasksImmediately(ped) end
    SetEntityInvincible(ped, false)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)

    if coords then
        Wait(500)
        DoScreenFadeIn(500)
    end
end)

---------------------------------------------------------------------------
-- Login / Logout
---------------------------------------------------------------------------

-- War der Charakter beim letzten Ausloggen bewusstlos? Dann mit Restzeit fortsetzen.
local function restoreState()
    loggedIn = true
    local remaining = lib.callback.await('ds_medical:server:getState', false)
    if remaining then
        Wait(2000) -- Spawn abwarten
        setDowned(remaining, IsEntityDead(PlayerPedId()))
    end
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', restoreState)

RegisterNetEvent('qbx_core:client:playerLoggedOut', function()
    loggedIn = false
    downed = false
    lib.hideTextUI()
    SetEntityInvincible(PlayerPedId(), false)
end)

-- Neustart der Resource während man eingeloggt ist
AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= cache.resource or not LocalPlayer.state.isLoggedIn then return end
    CreateThread(restoreState)
end)

---------------------------------------------------------------------------
-- Rettungsdienst
---------------------------------------------------------------------------

exports.ox_target:addGlobalPlayer({
    {
        name = 'ds_medical_revive',
        icon = 'fa-solid fa-heart-pulse',
        label = 'Wiederbeleben',
        distance = Config.Revive.maxDistance,
        items = Config.Revive.item,
        canInteract = function(entity)
            local serverId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(entity))
            return Player(serverId).state.dead == true and isEmsOnDuty()
        end,
        onSelect = function(data)
            local targetId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity))
            local ok, err = lib.callback.await('ds_medical:server:startRevive', false, targetId)
            if not ok then
                return notify(err == 'missing_item' and 'Dir fehlt ein Erste-Hilfe-Kasten.' or 'Wiederbelebung nicht möglich.', 'error')
            end

            TaskTurnPedToFaceEntity(cache.ped, data.entity, 1000)
            Wait(1000)
            local finished = lib.progressCircle({
                duration = Config.Revive.duration,
                label = 'Wiederbelebung …',
                position = 'bottom',
                canCancel = true,
                disable = { move = true, car = true, combat = true },
                anim = { dict = CPR_DICT, clip = CPR_ANIM, flag = 1 },
            })
            if finished then
                TriggerServerEvent('ds_medical:server:finishRevive', targetId)
            end
        end,
    },
})

RegisterNetEvent('ds_medical:client:dispatch', function(coords, location, info)
    if GetInvokingResource() then return end
    local text = info and ('%s\n%s\n%s'):format(info.titel, location, info.text) or Config.Text.dispatchReceived:format(location)
    lib.notify({ title = 'Rettungsdienst', description = text, type = 'warning', duration = info and 25000 or 15000 })
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', false)

    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, 153)
    SetBlipColour(blip, 1)
    SetBlipScale(blip, 1.1)
    SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(info and 'Notruf 112' or 'Notruf: bewusstlose Person')
    EndTextCommandSetBlipName(blip)
    SetNewWaypoint(coords.x, coords.y)

    SetTimeout(Config.Dispatch.blipDuration * 1000, function()
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end)
end)

-- Dienst an/aus an den Krankenhäusern
for index, hospital in ipairs(Config.Hospitals) do
    local point = lib.points.new({ coords = hospital.duty, distance = 2.0 })

    function point:onEnter()
        if exports.qbx_core:GetPlayerData()?.job?.type == Config.EmsJobType then
            lib.showTextUI('[E] Dienst an/aus', { icon = 'user-doctor' })
        end
    end

    function point:onExit()
        lib.hideTextUI()
    end

    function point:nearby()
        if IsControlJustReleased(0, KEY_E) and exports.qbx_core:GetPlayerData()?.job?.type == Config.EmsJobType then
            TriggerServerEvent('ds_medical:server:toggleDuty', index)
        end
    end
end
