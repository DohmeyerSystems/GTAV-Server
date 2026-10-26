-- Arbeitsamt (Job annehmen/kündigen) und Schichten der vier Jobs.
-- Ablauf je Ziel: Server gibt ein Gebiet vor -> in der Nähe sucht der Client einen echten Straßenpunkt
-- -> Arbeit erledigen -> Server prüft und zahlt.

local shift = nil
local routeBlip = nil
local carryProp, binProp = nil, nil
local hint = nil

local function notify(msg, kind) lib.notify({ title = 'Arbeit', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function showHint(text)
    if hint == text then return end
    hint = text
    if text then lib.showTextUI(text, { position = 'left-center' }) else lib.hideTextUI() end
end

local function jobName()
    local data = exports.qbx_core:GetPlayerData()
    return data and data.job and data.job.name
end

local function getVehicle(netId)
    if netId and NetworkDoesEntityExistWithNetworkId(netId) then return NetToVeh(netId) end
    return 0
end

local function clearBlip()
    if routeBlip and DoesBlipExist(routeBlip) then RemoveBlip(routeBlip) end
    routeBlip = nil
end

local function setBlip(coords, label, entity)
    clearBlip()
    routeBlip = entity and AddBlipForEntity(entity) or AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipColour(routeBlip, 5)
    SetBlipRoute(routeBlip, true)
    SetBlipRouteColour(routeBlip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(routeBlip)
end

local function deleteObj(obj) if obj and DoesEntityExist(obj) then DeleteEntity(obj) end end

local function clearCarry()
    deleteObj(carryProp)
    carryProp = nil
    ClearPedTasks(cache.ped)
end

local function carry(model, dict, clip, bone, pos, rot)
    clearCarry()
    lib.requestAnimDict(dict)
    TaskPlayAnim(cache.ped, dict, clip, 8.0, -8.0, -1, 49, 0, false, false, false)
    local hash = lib.requestModel(model)
    local c = GetEntityCoords(cache.ped)
    carryProp = CreateObject(hash, c.x, c.y, c.z + 0.2, true, true, false)
    AttachEntityToEntity(carryProp, cache.ped, GetPedBoneIndex(cache.ped, bone), pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
end

local function vehicleRear(vehicle)
    local min = GetModelDimensions(GetEntityModel(vehicle))
    return GetOffsetFromEntityInWorldCoords(vehicle, 0.0, min.y - 0.6, 0.0)
end

local function cleanup()
    clearBlip()
    clearCarry()
    deleteObj(binProp)
    binProp = nil
    showHint(nil)
end

---------------------------------------------------------------------------
-- Ziele
---------------------------------------------------------------------------

local requestNext

local function onStopDone()
    local ok, result = lib.callback.await('ds_arbeitsamt:server:completeStop', false)
    if not ok then return notify(result or 'Nicht geschafft.', 'error') end
    PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    notify(('+%s%s'):format(money(result.earned), result.text and (' · ' .. result.text) or ''), 'success')
    deleteObj(binProp)
    binProp = nil
    shift.stop = nil
    requestNext()
end

function requestNext()
    if not shift then return end
    shift.area, shift.stop, shift.waitReload = nil, nil, false
    local data = lib.callback.await('ds_arbeitsamt:server:nextStop', false)
    if not data or not shift then return end
    if data.reload then
        shift.waitReload = true
        setBlip(data.coords, 'Depot: Pakete laden')
        return notify('Alle Pakete zugestellt. Zurück zum Depot und neu beladen.')
    elseif data.pickup then
        shift.phase = 'pickup'
        local trailer = getVehicle(shift.trailerNetId)
        setBlip(GetEntityCoords(trailer), 'Auflieger', trailer ~= 0 and trailer or nil)
        return notify('Fahre rückwärts an den Auflieger, um ihn anzukuppeln.')
    elseif data.fixed then
        shift.phase = 'return'
        shift.stop = { coords = data.coords, radius = 30.0 }
        return setBlip(data.coords, data.label)
    end
    if shift.job == 'trucker' then shift.phase = 'deliver' end
    shift.area = data
    setBlip(data.coords, ('Gebiet: %s'):format(data.label))
end

---Im Zielgebiet einen echten Straßenpunkt wählen und beim Server anmelden
local function pickPoint()
    local area = shift.area
    for attempt = 1, 12 do
        local n = shift.job == 'bus' and attempt or math.random(3, 60)
        local found, pos = GetNthClosestVehicleNode(area.coords.x, area.coords.y, area.coords.z, n, 0, 0, 0)
        if found then
            local point = pos
            if shift.job == 'garbage' or shift.job == 'paketdienst' then
                local ok, safe = GetSafeCoordForPed(pos.x, pos.y, pos.z, true, 16)
                if ok and #(safe - pos) < 15.0 then point = safe end
            end
            local ok, radius = lib.callback.await('ds_arbeitsamt:server:setStop', false, { x = point.x, y = point.y, z = point.z })
            if ok then
                shift.stop = { coords = point, radius = radius or 15.0, bags = area.bags }
                shift.bagsLeft = area.bags
                shift.area = nil
                setBlip(point, Config.Jobs[shift.job].label .. ': Ziel')
                if shift.job == 'garbage' then
                    local hash = lib.requestModel('prop_bin_01a')
                    binProp = CreateObject(hash, point.x, point.y, point.z, false, false, false)
                    PlaceObjectOnGroundProperly(binProp)
                    FreezeEntityPosition(binProp, true)
                    SetModelAsNoLongerNeeded(hash)
                end
                return
            end
        end
    end
    requestNext() -- kein passender Punkt -> anderes Gebiet
end

---------------------------------------------------------------------------
-- Ablauf je Job (läuft jeden Frame, solange die Schicht aktiv ist)
---------------------------------------------------------------------------

local function pressed() return IsControlJustReleased(0, 38) end

local function tickGarbage(me, vehicle)
    local stop = shift.stop
    if not stop or cache.vehicle then return showHint(nil) end
    if not carryProp and binProp and #(me - GetEntityCoords(binProp)) < 2.0 then
        showHint(('[E] Müllsack aus der Tonne holen (%d übrig)'):format(shift.bagsLeft))
        if pressed() then
            showHint(nil)
            if lib.progressBar({ duration = 2500, label = 'Müllsack herausholen …', disable = { move = true, combat = true },
                anim = { dict = 'mini@repair', clip = 'fixing_a_ped' } }) then
                carry('prop_cs_rub_binbag_01', 'missfbi4prepp1', '_bag_walk_garbage_man', 57005, vec3(0.12, 0.0, -0.05), vec3(220.0, 120.0, 0.0))
            end
        end
    elseif carryProp and vehicle ~= 0 and #(me - vehicleRear(vehicle)) < 2.5 then
        showHint('[E] In den Müllwagen werfen')
        if pressed() then
            showHint(nil)
            lib.requestAnimDict('anim@heists@narcotics@trash')
            TaskPlayAnim(cache.ped, 'anim@heists@narcotics@trash', 'throw_b', 8.0, -8.0, 1200, 0, 0, false, false, false)
            Wait(800)
            clearCarry()
            shift.bagsLeft = shift.bagsLeft - 1
            if shift.bagsLeft <= 0 then onStopDone() end
        end
    elseif carryProp then
        showHint('Müllsack zum Heck des Müllwagens bringen')
    else
        showHint(nil)
    end
end

local function tickParcel(me, vehicle)
    local stop = shift.stop
    if cache.vehicle then return showHint(nil) end
    if not carryProp and stop and vehicle ~= 0 and #(me - vehicleRear(vehicle)) < 2.5 then
        showHint('[E] Paket aus dem Transporter nehmen')
        if pressed() then
            showHint(nil)
            carry('prop_cs_cardbox_01', 'anim@heists@box_carry@', 'idle', 60309, vec3(0.025, 0.08, 0.255), vec3(-145.0, 290.0, 0.0))
        end
    elseif carryProp and stop and #(me - stop.coords) < 2.0 then
        showHint('[E] Paket zustellen')
        if pressed() then
            showHint(nil)
            if lib.progressBar({ duration = 2000, label = 'Paket abgeben …', disable = { move = true, combat = true } }) then
                clearCarry()
                onStopDone()
            end
        end
    elseif carryProp then
        showHint('Paket zur markierten Haustür bringen')
    else
        showHint(nil)
    end
end

local function tickBus(me, vehicle)
    local stop = shift.stop
    if not stop or cache.vehicle ~= vehicle or cache.seat ~= -1 then return showHint(nil) end
    if #(me - stop.coords) < 12.0 then
        if GetEntitySpeed(vehicle) > 0.5 then return showHint('Anhalten – Fahrgäste warten') end
        showHint(nil)
        local job = Config.Jobs.bus
        SetVehicleDoorOpen(vehicle, 0, false, false)
        SetVehicleDoorOpen(vehicle, 1, false, false)
        local ok = lib.progressBar({ duration = job.waitSeconds * 1000, label = 'Fahrgäste steigen ein und aus …', disable = { car = true } })
        SetVehicleDoorsShut(vehicle, false)
        if ok then onStopDone() end
    else
        showHint(nil)
    end
end

local function tickTrucker(me, vehicle)
    if cache.vehicle ~= vehicle or cache.seat ~= -1 then return showHint(nil) end
    if shift.phase == 'pickup' then
        showHint('Rückwärts an den Auflieger fahren')
        if IsVehicleAttachedToTrailer(vehicle) then
            showHint(nil)
            if lib.callback.await('ds_arbeitsamt:server:trailerHitched', false) then
                notify('Auflieger angekuppelt. Ab zum Lieferziel!', 'success')
                requestNext()
            end
        end
        return
    end
    local stop = shift.stop
    if not stop or #(me - stop.coords) > 25.0 then return showHint(nil) end
    if shift.phase == 'deliver' then
        showHint('[E] Auflieger abstellen')
        if pressed() then
            showHint(nil)
            DetachVehicleFromTrailer(vehicle)
            Wait(1000)
            onStopDone()
        end
    elseif shift.phase == 'return' then
        showHint('[E] Am Depot zurückmelden')
        if pressed() then showHint(nil) onStopDone() end
    end
end

local ticks = { garbage = tickGarbage, paketdienst = tickParcel, bus = tickBus, trucker = tickTrucker }

local function shiftLoop()
    while shift do
        local sleep = 300
        local me = GetEntityCoords(cache.ped)
        local vehicle = getVehicle(shift.netId)
        if shift.area and #(me - shift.area.coords) < 300.0 then
            pickPoint()
        end
        local stop = shift.stop
        if stop and #(me - stop.coords) < 80.0 then
            sleep = 0
            DrawMarker(1, stop.coords.x, stop.coords.y, stop.coords.z - 1.0, 0, 0, 0, 0, 0, 0, 2.5, 2.5, 0.6, 46, 204, 113, 120, false, false, 2, false, nil, nil, false)
        end
        if carryProp or (stop and #(me - stop.coords) < 40.0) or (shift.job == 'trucker' and shift.phase == 'pickup') or (vehicle ~= 0 and #(me - GetEntityCoords(vehicle)) < 8.0) then
            sleep = 0
            ticks[shift.job](me, vehicle)
        elseif hint then
            showHint(nil)
        end
        Wait(sleep)
    end
    cleanup()
end

RegisterNetEvent('ds_arbeitsamt:client:shiftEnded', function()
    shift = nil
    cleanup()
end)

RegisterNetEvent('ds_arbeitsamt:client:newTrailer', function(netId)
    if shift then shift.trailerNetId = netId end
end)

---------------------------------------------------------------------------
-- Depots
---------------------------------------------------------------------------

local function openDepot(name)
    local job = Config.Jobs[name]
    local options = {}
    if jobName() ~= name then
        options[1] = { title = ('Du arbeitest nicht bei der %s.'):format(job.label), description = 'Job zuerst im Arbeitsamt annehmen (Rathaus Rockford Hills).', icon = 'circle-info', readOnly = true }
    elseif not shift then
        options[1] = {
            title = 'Schicht starten', icon = 'play',
            description = ('Firmenfahrzeug gegen %s Kaution (zurück bei Schichtende hier).'):format(money(Config.Deposit)),
            onSelect = function()
                local ok, result = lib.callback.await('ds_arbeitsamt:server:startShift', false, name)
                if not ok then return notify(result, 'error') end
                shift = { job = name, netId = result.netId, trailerNetId = result.trailerNetId, packages = result.packages }
                notify(('Schicht gestartet. Steig ins Fahrzeug – das erste Ziel ist auf der Karte. %s'):format(job.description), 'success')
                CreateThread(shiftLoop)
                requestNext()
            end,
        }
    else
        if name == 'paketdienst' then
            options[#options + 1] = {
                title = 'Pakete laden', icon = 'boxes-stacked', description = 'Transporter muss am Depot stehen.',
                onSelect = function()
                    local ok, result = lib.callback.await('ds_arbeitsamt:server:reload', false)
                    if not ok then return notify(result or 'Nicht möglich.', 'error') end
                    notify(('%d Pakete geladen.'):format(result), 'success')
                    requestNext()
                end,
            }
        end
        options[#options + 1] = {
            title = 'Schicht beenden', icon = 'stop',
            description = 'Fahrzeug hier abstellen, dann gibt es die Kaution zurück.',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_arbeitsamt:server:endShift', false)
                notify(msg, ok and 'success' or 'error')
            end,
        }
    end
    lib.registerContext({ id = 'ds_arbeitsamt_depot', title = job.label .. ' – Depot', options = options })
    lib.showContext('ds_arbeitsamt_depot')
end

local function addBlip(coords, sprite, color, label)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    SetBlipColour(blip, color)
    SetBlipScale(blip, 0.75)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(blip)
end

local function interactionPoint(coords, label, icon, onSelect, marker)
    local shown = false
    return lib.points.new({
        coords = coords,
        distance = marker and 20.0 or 3.0,
        nearby = function(self)
            if marker then
                DrawMarker(1, coords.x, coords.y, coords.z - 1.0, 0, 0, 0, 0, 0, 0, 1.5, 1.5, 0.5, 46, 204, 113, 120, false, false, 2, false, nil, nil, false)
            end
            local close = self.currentDistance < 2.5 and not cache.vehicle
            if close and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if not close and shown then lib.hideTextUI() shown = false end
            if close and IsControlJustReleased(0, 38) then CreateThread(onSelect) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

for name, job in pairs(Config.Jobs) do
    addBlip(job.depot.coords, job.blip.sprite, job.blip.color, job.label .. ' (Depot)')
    interactionPoint(job.depot.coords, job.label .. '-Depot', job.icon, function() openDepot(name) end, true)
end

---------------------------------------------------------------------------
-- Arbeitsamt
---------------------------------------------------------------------------

local function openOffice()
    local data = lib.callback.await('ds_arbeitsamt:server:office', false)
    if not data then return end
    local options = {
        { title = ('Aktueller Job: %s'):format(data.current.label), icon = 'id-badge', readOnly = true },
    }
    for _, job in ipairs(data.jobs) do
        local cfg = Config.Jobs[job.name]
        options[#options + 1] = {
            title = job.label .. (data.current.name == job.name and ' (dein Job)' or ''),
            description = job.licenceOk and ('%s (Klasse %s)'):format(job.description, job.klasse) or ('Nur mit Führerschein Klasse %s (Fahrschule in Strawberry).'):format(job.klasse),
            icon = job.icon,
            disabled = not job.licenceOk or data.current.name == job.name,
            onSelect = function()
                local answer = lib.alertDialog({
                    header = ('%s anfangen?'):format(job.label),
                    content = ('%s\n\nGrundlohn $100 alle 10 Minuten während der Schicht + Lohn pro Tour. Dein bisheriger Job wird ersetzt.'):format(job.description),
                    centered = true, cancel = true, labels = { confirm = 'Anfangen', cancel = 'Abbrechen' },
                })
                if answer ~= 'confirm' then return end
                local ok, msg = lib.callback.await('ds_arbeitsamt:server:take', false, job.name)
                notify(msg, ok and 'success' or 'error')
                if ok then SetNewWaypoint(cfg.depot.coords.x, cfg.depot.coords.y) end
            end,
        }
    end
    if Config.Jobs[data.current.name] then
        options[#options + 1] = {
            title = 'Depot auf der Karte markieren', icon = 'location-dot',
            onSelect = function()
                local depot = Config.Jobs[data.current.name].depot.coords
                SetNewWaypoint(depot.x, depot.y)
            end,
        }
        options[#options + 1] = {
            title = 'Kündigen', icon = 'door-open', description = 'Du wirst wieder arbeitslos (Bürgergeld).',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_arbeitsamt:server:quit', false)
                notify(msg, ok and 'success' or 'error')
            end,
        }
    end
    lib.registerContext({ id = 'ds_arbeitsamt', title = Config.Office.label, options = options })
    lib.showContext('ds_arbeitsamt')
end

-- Arbeitsamt: Ort aus GlobalState (ingame per /arbeitsamtsetzen), sonst aus der Config
local amt = { punkte = {}, ped = nil, blip = nil }

local function amtBauen()
    for _, p in ipairs(amt.punkte) do p:remove() end
    amt.punkte = {}
    if amt.ped and DoesEntityExist(amt.ped) then exports.ox_target:removeLocalEntity(amt.ped) DeleteEntity(amt.ped) end
    amt.ped = nil
    if amt.blip then RemoveBlip(amt.blip) end
    lib.hideTextUI()
    local o = GlobalState.ds_arbeitsamt_ort
    local c = o and vec4(o.x, o.y, o.z, o.w or 0.0) or Config.Office.npc.coords
    local model = Config.Office.npc.model
    amt.punkte[1] = lib.points.new({
        coords = c.xyz,
        distance = 50.0,
        onEnter = function()
            local hash = lib.requestModel(model)
            amt.ped = CreatePed(4, hash, c.x, c.y, c.z - 1.0, c.w, false, true)
            SetModelAsNoLongerNeeded(hash)
            FreezeEntityPosition(amt.ped, true)
            SetEntityInvincible(amt.ped, true)
            SetBlockingOfNonTemporaryEvents(amt.ped, true)
            exports.ox_target:addLocalEntity(amt.ped, { { name = 'ds_arbeitsamt', icon = 'fa-solid fa-briefcase', label = 'Arbeitsamt', distance = 3.0, onSelect = openOffice } })
        end,
        onExit = function()
            if amt.ped and DoesEntityExist(amt.ped) then exports.ox_target:removeLocalEntity(amt.ped) DeleteEntity(amt.ped) end
            amt.ped = nil
        end,
    })
    amt.punkte[2] = interactionPoint(c.xyz, 'Arbeitsamt', 'briefcase', openOffice, false)
    local b = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(b, Config.Office.blip.sprite)
    SetBlipColour(b, Config.Office.blip.color)
    SetBlipScale(b, 0.75)
    SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Office.label)
    EndTextCommandSetBlipName(b)
    amt.blip = b
end

amtBauen()
AddStateBagChangeHandler('ds_arbeitsamt_ort', 'global', function() SetTimeout(200, amtBauen) end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        cleanup()
        if amt.ped and DoesEntityExist(amt.ped) then DeleteEntity(amt.ped) end
    end
end)
