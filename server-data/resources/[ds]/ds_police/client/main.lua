local ARREST_DICT = 'mp_arrest_paired'
local CUFF_DICT, CUFF_CLIP = 'mp_arresting', 'idle' -- ox_inventory erlaubt bei dieser Animation das Durchsuchen
local dutyBlips = {}

local function notify(msg, kind)
    lib.notify({ title = 'Polizei', description = msg, type = kind or 'inform', duration = 7000 })
end

local function isCopOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == Config.JobType and job.onduty == true
end

local function serverIdOf(ped)
    return GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped))
end

local function targetState(ped)
    return Player(serverIdOf(ped)).state
end

local function currentStreet()
    -- Adresse mit PLZ (ds_karte), z. B. „Strawberry Ave / Davis Ave · 20095 Strawberry“
    if GetResourceState('ds_karte') == 'started' then return exports.ds_karte:Adresse().kurz end
    local c = GetEntityCoords(cache.ped)
    local street, crossing = GetStreetNameAtCoord(c.x, c.y, c.z)
    local name = GetStreetNameFromHashKey(street)
    if crossing ~= 0 then name = ('%s / %s'):format(name, GetStreetNameFromHashKey(crossing)) end
    return name
end

---------------------------------------------------------------------------
-- Gefesselt sein (eigener Spieler)
---------------------------------------------------------------------------

local cuffLoopRunning = false

local function startCuffLoop()
    if cuffLoopRunning then return end
    cuffLoopRunning = true
    CreateThread(function()
        lib.requestAnimDict(CUFF_DICT)
        LocalPlayer.state.invBusy = true
        local lastAnimCheck = 0
        while LocalPlayer.state.ds_cuffed do
            local ped = cache.ped
            SetEnableHandcuffs(ped, true)
            SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
            for _, control in ipairs({ 21, 22, 23, 24, 25, 37, 44, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264 }) do
                DisableControlAction(0, control, true)
            end
            if GetGameTimer() - lastAnimCheck > 500 then
                lastAnimCheck = GetGameTimer()
                if not IsEntityPlayingAnim(ped, CUFF_DICT, CUFF_CLIP, 3) and not IsPedRagdoll(ped) then
                    TaskPlayAnim(ped, CUFF_DICT, CUFF_CLIP, 8.0, -8.0, -1, 49, 0, false, false, false)
                end
            end
            Wait(0)
        end
        SetEnableHandcuffs(cache.ped, false)
        StopAnimTask(cache.ped, CUFF_DICT, CUFF_CLIP, 1.0)
        LocalPlayer.state.invBusy = false
        cuffLoopRunning = false
    end)
end

AddStateBagChangeHandler('ds_cuffed', ('player:%s'):format(cache.serverId), function(_, _, value)
    if value then
        notify('Dir wurden Handschellen angelegt.', 'error')
        Wait(0) -- State lokal übernehmen lassen
        startCuffLoop()
    end
end)

-- Festnahme-Animation (Beamter steht hinter dem Ziel)
RegisterNetEvent('ds_police:client:getCuffed', function(officer)
    if GetInvokingResource() then return end
    local officerPed = GetPlayerPed(GetPlayerFromServerId(officer))
    if officerPed == 0 then return end
    lib.requestAnimDict(ARREST_DICT)
    local ped = cache.ped
    AttachEntityToEntity(ped, officerPed, 11816, -0.1, 0.45, 0.0, 0.0, 0.0, 20.0, false, false, false, false, 20, false)
    TaskPlayAnim(ped, ARREST_DICT, 'crook_p2_back_left', 8.0, -8.0, 3750, 2, 0, false, false, false)
    Wait(Config.Cuffs.duration)
    DetachEntity(ped, true, false)
    RemoveAnimDict(ARREST_DICT)
end)

-- Eskortieren: an den Beamten anhängen
AddStateBagChangeHandler('ds_escortedBy', ('player:%s'):format(cache.serverId), function(_, _, officer)
    local ped = cache.ped
    if not officer then
        DetachEntity(ped, true, false)
        return
    end
    CreateThread(function()
        Wait(0) -- State lokal übernehmen lassen (Handler läuft vor dem Setzen)
        while LocalPlayer.state.ds_escortedBy == officer do
            local officerPed = GetPlayerPed(GetPlayerFromServerId(officer))
            if officerPed == 0 or IsPedInAnyVehicle(officerPed, false) then break end
            if not IsEntityAttachedToEntity(cache.ped, officerPed) then
                AttachEntityToEntity(cache.ped, officerPed, 11816, 0.54, 0.54, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
            end
            Wait(250)
        end
        DetachEntity(cache.ped, true, false)
    end)
end)

RegisterNetEvent('ds_police:client:putInVehicle', function(netId)
    if GetInvokingResource() then return end
    local vehicle = NetToVeh(netId)
    if vehicle == 0 then return end
    DetachEntity(cache.ped, true, false)
    for _, seat in ipairs({ 1, 2, 0 }) do
        if IsVehicleSeatFree(vehicle, seat) then
            TaskWarpPedIntoVehicle(cache.ped, vehicle, seat)
            return
        end
    end
end)

RegisterNetEvent('ds_police:client:leaveVehicle', function()
    if GetInvokingResource() then return end
    if cache.vehicle then TaskLeaveVehicle(cache.ped, cache.vehicle, 16) end
end)

---------------------------------------------------------------------------
-- Aktionen am Spieler (ox_target)
---------------------------------------------------------------------------

local function call(name, ...)
    local ok, err = lib.callback.await(name, false, ...)
    if not ok and err then notify(err, 'error') end
    return ok
end

local function cuff(entity)
    local target = serverIdOf(entity)
    if not call('ds_police:server:cuff', target) then return end
    lib.requestAnimDict(ARREST_DICT)
    TaskPlayAnim(cache.ped, ARREST_DICT, 'cop_p2_back_left', 8.0, -8.0, 3750, 48, 0, false, false, false)
    Wait(Config.Cuffs.duration)
    RemoveAnimDict(ARREST_DICT)
end

local function showIdCheck(entity)
    local info = lib.callback.await('ds_police:server:checkId', false, serverIdOf(entity))
    if not info then return end
    local function lic(key) return info.licences[key] and '✅ gültig' or '❌ keine' end
    local warrant = info.warrant and ('\n\n**⚠ FAHNDUNG AKTIV:** %s'):format(info.warrant.grund) or ''
    lib.alertDialog({
        header = 'Personenkontrolle',
        content = ('**%s**  \nGeburtsdatum: %s  \nNationalität: %s  \nBürger-ID: %s\n\nFührerschein: %s  \nWaffenschein: %s%s')
            :format(info.name, info.birthdate, info.nationality, info.citizenid,
                info.licences.driver and info.klassen and ('✅ Klassen %s'):format(info.klassen) or lic('driver'), lic('weapon'), warrant),
        centered = true,
    })
end

local function revokeLicence(entity)
    local input = lib.inputDialog('Lizenz einziehen', {
        { type = 'select', label = 'Lizenz', required = true, options = { { value = 'driver', label = 'Führerschein' }, { value = 'weapon', label = 'Waffenschein' } } },
    })
    if not input then return end
    if call('ds_police:server:revokeLicence', serverIdOf(entity), input[1]) then notify('Lizenz eingezogen.', 'success') end
end

local function jail(entity)
    local input = lib.inputDialog('Inhaftieren', {
        { type = 'number', label = ('Haftzeit in Minuten (max. %d)'):format(Config.MaxJailMinutes), required = true, min = 1, max = Config.MaxJailMinutes, icon = 'clock' },
        { type = 'input', label = 'Grund', required = true, min = 3, max = 200, icon = 'gavel' },
    })
    if not input then return end
    if call('ds_police:server:jail', serverIdOf(entity), input[1], input[2]) then notify('Person inhaftiert.', 'success') end
end

local function cuffedOrDowned(entity)
    local state = targetState(entity)
    return state.ds_cuffed == true or state.dead == true
end

exports.ox_target:addGlobalPlayer({
    { name = 'ds_police_cuff', icon = 'fa-solid fa-handcuffs', label = 'Handschellen anlegen', distance = 1.5, groups = nil,
      canInteract = function(e) return isCopOnDuty() and not targetState(e).ds_cuffed end, onSelect = function(d) cuff(d.entity) end },
    { name = 'ds_police_uncuff', icon = 'fa-solid fa-unlock', label = 'Handschellen abnehmen', distance = 1.5,
      canInteract = function(e) return isCopOnDuty() and targetState(e).ds_cuffed == true end,
      onSelect = function(d) call('ds_police:server:uncuff', serverIdOf(d.entity)) end },
    { name = 'ds_police_escort', icon = 'fa-solid fa-person-walking-arrow-right', label = 'Eskortieren / Loslassen', distance = 2.0,
      canInteract = function(e) return isCopOnDuty() and cuffedOrDowned(e) end,
      onSelect = function(d) call('ds_police:server:escort', serverIdOf(d.entity)) end },
    { name = 'ds_police_search', icon = 'fa-solid fa-magnifying-glass', label = 'Durchsuchen', distance = 2.0,
      canInteract = function(e) return isCopOnDuty() and cuffedOrDowned(e) end,
      onSelect = function() exports.ox_inventory:openNearbyInventory() end },
    { name = 'ds_police_vehicle', icon = 'fa-solid fa-car-side', label = 'In Fahrzeug setzen', distance = 2.0,
      canInteract = function(e) return isCopOnDuty() and cuffedOrDowned(e) and lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false) ~= nil end,
      onSelect = function(d)
          local vehicle = lib.getClosestVehicle(GetEntityCoords(cache.ped), 6.0, false)
          if vehicle then call('ds_police:server:putInVehicle', serverIdOf(d.entity), VehToNet(vehicle)) end
      end },
    { name = 'ds_police_id', icon = 'fa-solid fa-id-card', label = 'Ausweis kontrollieren', distance = 2.0,
      canInteract = isCopOnDuty, onSelect = function(d) showIdCheck(d.entity) end },
    { name = 'ds_police_licence', icon = 'fa-solid fa-ban', label = 'Lizenz einziehen', distance = 2.0,
      canInteract = isCopOnDuty, onSelect = function(d) revokeLicence(d.entity) end },
    { name = 'ds_police_jail', icon = 'fa-solid fa-building-shield', label = 'Inhaftieren', distance = 2.0,
      canInteract = function(e) return isCopOnDuty() and targetState(e).ds_cuffed == true end, onSelect = function(d) jail(d.entity) end },
})

---------------------------------------------------------------------------
-- Aktionen am Fahrzeug
---------------------------------------------------------------------------

local function occupantsToTakeOut(vehicle)
    for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
        local ped = GetPedInVehicleSeat(vehicle, seat)
        if ped ~= 0 and IsPedAPlayer(ped) and cuffedOrDowned(ped) then return ped end
    end
end

exports.ox_target:addGlobalVehicle({
    { name = 'ds_police_takeout', icon = 'fa-solid fa-person-walking-arrow-loop-left', label = 'Person herausholen', distance = 2.5,
      canInteract = function(e) return isCopOnDuty() and occupantsToTakeOut(e) ~= nil end,
      onSelect = function(d)
          local ped = occupantsToTakeOut(d.entity)
          if ped then call('ds_police:server:takeOutOfVehicle', serverIdOf(ped)) end
      end },
    { name = 'ds_police_owner', icon = 'fa-solid fa-address-card', label = 'Halter abfragen', distance = 4.0,
      canInteract = isCopOnDuty,
      onSelect = function(d)
          local info = lib.callback.await('ds_police:server:vehicleOwner', false, VehToNet(d.entity))
          if not info then return end
          local text = info.owner and ('**%s**  \nHalter: %s (%s)'):format(info.owner.vehicle, info.owner.name, info.owner.citizenid)
              or 'Kein zugelassenes Fahrzeug (vermutlich gestohlen/NPC).'
          if info.warrant then text = text .. ('\n\n**⚠ FAHNDUNG AKTIV:** %s'):format(info.warrant.grund) end
          lib.alertDialog({ header = ('Kennzeichen %s'):format(info.plate), content = text, centered = true })
      end },
    { name = 'ds_police_impound', icon = 'fa-solid fa-truck-pickup', label = 'Abschleppen lassen', distance = 3.0,
      canInteract = function(e) return isCopOnDuty() and not Entity(e).state.ds_dutyVehicle end,
      onSelect = function(d)
          local finished = lib.progressBar({
              duration = Config.Impound.duration, label = 'Abschleppdienst wird gerufen …', canCancel = true,
              disable = { move = true, car = true, combat = true },
              anim = { dict = 'random@arrests', clip = 'generic_radio_chatter', flag = 49 },
          })
          if not finished then return end
          local ok, owned = lib.callback.await('ds_police:server:impound', false, VehToNet(d.entity))
          if ok then notify(owned and 'Fahrzeug zum Abschlepphof gebracht.' or 'Fahrzeug entfernt.', 'success') end
      end },
})

---------------------------------------------------------------------------
-- Revier: Dienst, Umkleide, Fahrzeuge, Laptop
---------------------------------------------------------------------------

local function openGarage(index)
    local myGrade = exports.qbx_core:GetPlayerData().job.grade.level or 0
    local options = {}
    for _, v in ipairs(Config.Vehicles) do
        options[#options + 1] = {
            title = v.label,
            description = myGrade < v.grade and ('Ab Rang %d'):format(v.grade) or nil,
            icon = 'car',
            disabled = myGrade < v.grade,
            onSelect = function()
                local ok, result = lib.callback.await('ds_police:server:spawnVehicle', false, index, v.model)
                notify(ok and ('%s steht bereit.'):format(result) or result, ok and 'success' or 'error')
            end,
        }
    end
    options[#options + 1] = {
        title = 'Dienstfahrzeug zurückgeben', icon = 'rotate-left',
        onSelect = function()
            local ok, msg = lib.callback.await('ds_police:server:returnVehicle', false, index)
            notify(ok and 'Fahrzeug zurückgegeben.' or msg or 'Kein Dienstfahrzeug in der Nähe.', ok and 'success' or 'error')
        end,
    }
    lib.registerContext({ id = 'ds_police_garage', title = 'Fuhrpark', options = options })
    lib.showContext('ds_police_garage')
end

local function openCloakroom()
    lib.registerContext({
        id = 'ds_police_cloakroom',
        title = 'Umkleide',
        options = {
            { title = 'Dienstkleidung', icon = 'shirt', onSelect = function() TriggerEvent('illenium-apearance:client:outfitsCommand', true) end },
            { title = 'Gespeicherte Outfits', icon = 'shirt', onSelect = function() TriggerEvent('illenium-appearance:client:openOutfitMenu') end },
            { title = 'Zivilkleidung anziehen', icon = 'user', onSelect = function() TriggerEvent('illenium-appearance:client:reloadSkin', true) end },
        },
    })
    lib.showContext('ds_police_cloakroom')
end

local function isCopAny()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == Config.JobType
end

---[E]-Interaktion zusätzlich zu ox_target (Alt). `visible` optional.
local function interactionPoint(coords, label, icon, onSelect, visible)
    local shown = false
    return lib.points.new({
        coords = coords,
        distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.2 and not cache.vehicle and (not visible or visible())
            if show and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(onSelect) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

local function openArmory()
    exports.ox_inventory:openInventory('shop', { type = 'PoliceArmoury' })
end
local function openLocker() exports.ox_inventory:openInventory('stash', 'policelocker') end
local function openEvidence() exports.ox_inventory:openInventory('policeevidence') end

-- Revier-Punkte (änderbar per /pdpunkt): bei jeder Änderung neu aufbauen
local stationPunkte, stationZonen = {}, {}

local function stationenAufbauen()
    for _, p in ipairs(stationPunkte) do p:remove() end
    for _, z in ipairs(stationZonen) do exports.ox_target:removeZone(z) end
    stationPunkte, stationZonen = {}, {}
    lib.hideTextUI()
    local function punkt(...) stationPunkte[#stationPunkte + 1] = interactionPoint(...) end
    local function zone(coords, radius, option)
        stationZonen[#stationZonen + 1] = exports.ox_target:addSphereZone({ coords = coords, radius = radius, options = { option } })
    end
    for index, station in ipairs(Config.Stations) do
        local dienst = function() TriggerServerEvent('ds_police:server:toggleDuty', index) end
        local garage = function() openGarage(index) end
        local mdt = function() TriggerEvent('ds_mdt:client:open') end
        punkt(station.duty, 'Dienst an/aus', 'clipboard-user', dienst, isCopAny)
        punkt(station.cloakroom, 'Umkleide', 'shirt', openCloakroom, isCopAny)
        punkt(station.garage.menu, 'Fuhrpark', 'warehouse', garage, isCopOnDuty)
        punkt(station.laptop, 'Polizei-Computer (MDT)', 'laptop', mdt, isCopOnDuty)
        if station.waffenkammer then punkt(station.waffenkammer, 'Waffenkammer', 'gun', openArmory, isCopOnDuty) end
        if station.spind then punkt(station.spind, 'Spind', 'box-archive', openLocker, isCopAny) end
        if station.asservaten then punkt(station.asservaten, 'Asservatenkammer', 'boxes-stacked', openEvidence, isCopOnDuty) end
        zone(station.duty, 1.2, { name = 'ds_police_duty', icon = 'fa-solid fa-clipboard-user', label = 'Dienst an/aus', canInteract = isCopAny, onSelect = dienst })
        zone(station.cloakroom, 1.5, { name = 'ds_police_cloakroom', icon = 'fa-solid fa-shirt', label = 'Umkleide', canInteract = isCopAny, onSelect = openCloakroom })
        zone(station.garage.menu, 1.5, { name = 'ds_police_garage', icon = 'fa-solid fa-warehouse', label = 'Fuhrpark', canInteract = isCopOnDuty, onSelect = garage })
        zone(station.laptop, 1.0, { name = 'ds_police_laptop', icon = 'fa-solid fa-laptop', label = 'Polizei-Computer (MDT)', canInteract = isCopOnDuty, onSelect = mdt })
        if station.waffenkammer then
            zone(station.waffenkammer, 1.2, { name = 'ds_police_armory', icon = 'fa-solid fa-gun', label = 'Waffenkammer', canInteract = isCopOnDuty, onSelect = openArmory })
        end
        if station.spind then
            zone(station.spind, 1.5, { name = 'ds_police_locker', icon = 'fa-solid fa-box-archive', label = 'Spind öffnen', canInteract = isCopAny, onSelect = openLocker })
        end
        if station.asservaten then
            zone(station.asservaten, 1.5, { name = 'ds_police_evidence', icon = 'fa-solid fa-boxes-stacked', label = 'Asservatenkammer', canInteract = isCopOnDuty, onSelect = openEvidence })
        end
    end
end

PunkteAnwenden(GlobalState.ds_pd_punkte)
stationenAufbauen()

AddStateBagChangeHandler('ds_pd_punkte', 'global', function(_, _, value)
    PunkteAnwenden(value)
    SetTimeout(0, stationenAufbauen)
end)

-- /pdpunkt (Team): Punkte an der eigenen Position setzen
RegisterNetEvent('ds_police:client:punktMenue', function(index)
    if GetInvokingResource() then return end
    index = index or 1
    local station = Config.Stations[index]
    local options = {}
    for _, p in ipairs(Config.Punkte) do
        local c = p.key == 'garage' and station.garage.menu or p.key == 'garagenSpawn' and station.garage.spawn or station[p.key]
        options[#options + 1] = {
            title = p.label, icon = p.icon, arrow = true,
            description = c and ('Jetzt: %.1f, %.1f, %.1f'):format(c.x, c.y, c.z) or 'nicht gesetzt',
            onSelect = function()
                local sub = {
                    { title = 'Hier setzen', description = p.key == 'garagenSpawn' and 'Im Fahrzeug sitzen, Fahrzeug so ausrichten, wie es ausparken soll' or 'Dort stehen, wo die Interaktion sein soll', icon = 'location-crosshairs',
                      onSelect = function()
                          local ok = lib.callback.await('ds_police:server:punktSetzen', false, index, p.key)
                          lib.notify({ title = 'Revier', description = ok and ('„%s“ gesetzt.'):format(p.label) or 'Nicht erlaubt.', type = ok and 'success' or 'error' })
                      end },
                }
                if c then sub[#sub + 1] = { title = 'Wegpunkt dorthin', icon = 'route', onSelect = function() SetNewWaypoint(c.x, c.y) end } end
                sub[#sub + 1] = { title = 'Auf Standard zurücksetzen', description = 'Wert aus der Config (altes Revier)', icon = 'rotate-left', onSelect = function()
                    local ok = lib.callback.await('ds_police:server:punktZuruecksetzen', false, index, p.key)
                    lib.notify({ title = 'Revier', description = ok and ('„%s“ zurückgesetzt.'):format(p.label) or 'Nicht erlaubt.', type = ok and 'success' or 'error' })
                end }
                lib.registerContext({ id = 'ds_police_punkt', title = p.label, menu = 'ds_police_punkte', options = sub })
                lib.showContext('ds_police_punkt')
            end,
        }
    end
    options[#options + 1] = { title = 'Alle Punkte auf Standard zurücksetzen', icon = 'rotate-left', onSelect = function()
        if lib.alertDialog({ header = 'Zurücksetzen', content = 'Alle gesetzten Revier-Punkte löschen und die Standardwerte aus der Config verwenden?', centered = true, cancel = true }) ~= 'confirm' then return end
        local ok = lib.callback.await('ds_police:server:punktZuruecksetzen', false, index, '*')
        lib.notify({ title = 'Revier', description = ok and 'Alle Punkte zurückgesetzt.' or 'Nicht erlaubt.', type = ok and 'success' or 'error' })
    end }
    lib.registerContext({ id = 'ds_police_punkte', title = ('Revier-Punkte: %s'):format(station.label), options = options })
    lib.showContext('ds_police_punkte')
end)

---------------------------------------------------------------------------
-- Leitstelle: Notruf, Notfallknopf, Dispatch-Empfang
---------------------------------------------------------------------------

RegisterCommand(Config.Dispatch.command, function(_, args)
    local text = table.concat(args, ' ')
    if #text < 3 then return notify(('Benutzung: /%s <Was ist passiert?>'):format(Config.Dispatch.command), 'error') end
    TriggerServerEvent('ds_police:server:citizenCall', text, currentStreet())
end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.Dispatch.command, 'Notruf an die Polizei', { { name = 'text', help = 'Was ist passiert?' } })

lib.addKeybind({
    name = 'ds_police_panic',
    description = 'Polizei: Notfallknopf',
    defaultKey = Config.PanicKey,
    onPressed = function()
        if not isCopOnDuty() then return end
        TriggerServerEvent('ds_police:server:panic', currentStreet())
        notify('Notfallknopf ausgelöst!', 'error')
    end,
})

RegisterNetEvent('ds_police:client:dispatch', function(data)
    if GetInvokingResource() then return end
    local panic = data.type == 'panik'
    local kontrolle = data.type == 'kontrolle' -- Verkehrskontrolle (ds_streife): Eigensicherung, keine Alarmierung
    if data.von ~= cache.serverId then
        lib.notify({
            title = ('#%d %s'):format(data.id, data.title),
            description = ('%s%s%s'):format(data.text, kontrolle and data.caller and ('\n👮 ' .. data.caller) or '', data.street ~= '' and ('\n📍 ' .. data.street) or ''),
            type = panic and 'error' or kontrolle and 'inform' or 'warning',
            duration = panic and 20000 or kontrolle and 7000 or 12000,
        })
        if not kontrolle then PlaySoundFrontend(-1, panic and 'TIMER_STOP' or 'Event_Start_Text', panic and 'HUD_MINI_GAME_SOUNDSET' or 'GTAO_FM_Events_Soundset', false) end
    end

    local blip = AddBlipForCoord(data.coords.x, data.coords.y, data.coords.z)
    SetBlipSprite(blip, panic and 161 or kontrolle and 56 or 526)
    SetBlipColour(blip, panic and 1 or kontrolle and 38 or 3)
    SetBlipScale(blip, 1.1)
    SetBlipFlashes(blip, panic)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(('#%d %s'):format(data.id, data.title))
    EndTextCommandSetBlipName(blip)
    if panic then SetNewWaypoint(data.coords.x, data.coords.y) end
    SetTimeout(Config.Dispatch.blipDuration * 1000, function()
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end)
end)

-- Kollegen auf der Karte
RegisterNetEvent('ds_police:client:dutyBlips', function(list)
    if GetInvokingResource() then return end
    local seen = {}
    for _, cop in ipairs(list) do
        if cop.source ~= cache.serverId then
            seen[cop.source] = true
            local blip = dutyBlips[cop.source]
            if not blip or not DoesBlipExist(blip) then
                blip = AddBlipForCoord(cop.coords.x, cop.coords.y, cop.coords.z)
                SetBlipColour(blip, 38)
                SetBlipScale(blip, 0.8)
                SetBlipCategory(blip, 7)
                ShowHeadingIndicatorOnBlip(blip, true)
                dutyBlips[cop.source] = blip
            end
            SetBlipCoords(blip, cop.coords.x, cop.coords.y, cop.coords.z)
            SetBlipRotation(blip, math.floor(cop.heading))
            SetBlipSprite(blip, cop.inVehicle and 56 or 1)
            ShowHeadingIndicatorOnBlip(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(cop.label)
            EndTextCommandSetBlipName(blip)
        end
    end
    for src, blip in pairs(dutyBlips) do
        if not seen[src] then
            RemoveBlip(blip)
            dutyBlips[src] = nil
        end
    end
end)

-- Dienstende/Logout: Kollegen-Blips entfernen
local function clearDutyBlips()
    for src, blip in pairs(dutyBlips) do
        RemoveBlip(blip)
        dutyBlips[src] = nil
    end
end

RegisterNetEvent('QBCore:Client:SetDuty', function(onDuty) if not onDuty then clearDutyBlips() end end)
RegisterNetEvent('qbx_core:client:playerLoggedOut', clearDutyBlips)
