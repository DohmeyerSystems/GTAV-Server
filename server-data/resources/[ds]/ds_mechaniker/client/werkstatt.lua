-- Für Mechaniker: Stempeluhr, Lager, Firmenfahrzeuge, Großhandel, Diagnosegerät (NUI), Abschleppen, Aufträge

local TEILE = {}
for _, t in ipairs(Config.Teile) do TEILE[t.key] = t end
local FLATBEDS = {}
for model in pairs(Config.Abschleppen.modelle) do FLATBEDS[joaat(model)] = true end

local function job()
    local data = exports.qbx_core:GetPlayerData()
    return data and data.job
end

local function isEmployee()
    local j = job()
    return j and j.name == Config.Job
end

function IsMechanicOnDuty()
    local j = job()
    return j and j.name == Config.Job and j.onduty
end

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function wNotify(msg, kind) Notify(msg, kind, 'Werkstatt') end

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

---[E]-Punkt, nur sichtbar wenn `visible()` true ist
local function interactionPoint(coords, label, icon, visible, onSelect)
    local shown = false
    lib.points.new({
        coords = coords,
        distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.0 and not cache.vehicle and visible()
            if show and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(onSelect) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

---------------------------------------------------------------------------
-- Aufträge
---------------------------------------------------------------------------

local auftragBlip

local function openAuftraege()
    local list = lib.callback.await('ds_mechaniker:server:auftraege', false)
    if not list then return end
    local options = {}
    if #list == 0 then options[1] = { title = 'Keine offenen Aufträge', icon = 'check', readOnly = true } end
    for _, a in ipairs(list) do
        options[#options + 1] = {
            title = ('#%d %s – %s'):format(a.id, a.art == 'abschleppen' and 'Abschleppen' or 'Pannenhilfe', a.name),
            description = ('%s%s · vor %d Min.%s'):format(a.strasse ~= '' and a.strasse or 'Unbekannt', a.text ~= '' and (' · ' .. a.text) or '', a.minuten,
                a.mechaniker and (' · übernommen: ' .. a.mechaniker) or ''),
            icon = a.art == 'abschleppen' and 'truck-pickup' or 'wrench',
            onSelect = function()
                local sub = {
                    { title = 'Annehmen & Route setzen', icon = 'route', onSelect = function()
                        local ok, coords = lib.callback.await('ds_mechaniker:server:annehmen', false, a.id)
                        if not ok then return wNotify(coords or 'Nicht möglich.', 'error') end
                        if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
                        auftragBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
                        SetBlipSprite(auftragBlip, 446)
                        SetBlipColour(auftragBlip, 5)
                        SetBlipRoute(auftragBlip, true)
                        wNotify(('Auftrag #%d angenommen. Kunde: %s (Tel. %s)'):format(a.id, a.name, a.telefon or '-'), 'success')
                    end },
                    { title = 'Als erledigt markieren', icon = 'check', onSelect = function()
                        lib.callback.await('ds_mechaniker:server:erledigt', false, a.id)
                        if auftragBlip and DoesBlipExist(auftragBlip) then RemoveBlip(auftragBlip) end
                        auftragBlip = nil
                        wNotify(('Auftrag #%d erledigt.'):format(a.id), 'success')
                    end },
                }
                lib.registerContext({ id = 'ds_mech_auftrag', title = ('Auftrag #%d'):format(a.id), menu = 'ds_mech_auftraege', options = sub })
                lib.showContext('ds_mech_auftrag')
            end,
        }
    end
    lib.registerContext({ id = 'ds_mech_auftraege', title = 'Werkstatt-Aufträge', options = options })
    lib.showContext('ds_mech_auftraege')
end

RegisterNetEvent('ds_mechaniker:client:neuerAuftrag', function(a)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    wNotify(('Neuer Auftrag #%d: %s – %s (%s). Radialmenü [Z] → Werkstatt-Aufträge'):format(a.id,
        a.art == 'abschleppen' and 'Abschleppen' or 'Pannenhilfe', a.name, a.strasse ~= '' and a.strasse or 'Unbekannt'), 'warning')
end)

local function updateRadial()
    if IsMechanicOnDuty() then
        lib.addRadialItem({ id = 'ds_mech_auftraege', label = 'Werkstatt-Aufträge', icon = 'clipboard-list', onSelect = function() CreateThread(openAuftraege) end })
    else
        lib.removeRadialItem('ds_mech_auftraege')
    end
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(1000, updateRadial) end)
RegisterNetEvent('QBCore:Client:OnJobUpdate', function() SetTimeout(500, updateRadial) end)
RegisterNetEvent('QBCore:Client:SetDuty', function() SetTimeout(500, updateRadial) end)
CreateThread(function() Wait(2000) updateRadial() end)

---------------------------------------------------------------------------
-- Stempeluhr, Lager, Fahrzeuge
---------------------------------------------------------------------------

local function openStempeluhr()
    local j = job()
    local options = {
        { title = j.onduty and 'Dienst beenden' or 'Dienst beginnen', icon = j.onduty and 'right-from-bracket' or 'right-to-bracket', onSelect = function()
            local ok, msg = lib.callback.await('ds_mechaniker:server:dienst', false)
            wNotify(msg, ok and 'success' or 'error')
        end },
    }
    if j.onduty then
        options[#options + 1] = { title = 'Offene Aufträge', icon = 'clipboard-list', onSelect = openAuftraege }
    end
    if j.isboss then
        options[#options + 1] = { title = 'Verwaltung (Mitarbeiter, Ränge, Firmenkonto)', icon = 'briefcase', onSelect = function()
            exports.qbx_management:OpenBossMenu('job')
        end }
    end
    lib.registerContext({ id = 'ds_mech_stempeluhr', title = Config.Werkstatt.label, options = options })
    lib.showContext('ds_mech_stempeluhr')
end

local function openFahrzeuge()
    local options = {}
    for i, f in ipairs(Config.Fahrzeuge) do
        options[#options + 1] = { title = f.label, icon = f.icon, onSelect = function()
            local ok, msg = lib.callback.await('ds_mechaniker:server:fahrzeug', false, i)
            wNotify(msg or 'Nicht möglich.', ok and 'success' or 'error')
        end }
    end
    options[#options + 1] = { title = 'Firmenfahrzeug zurückgeben', icon = 'square-parking', onSelect = function()
        local ok, msg = lib.callback.await('ds_mechaniker:server:fahrzeugZurueck', false)
        wNotify(msg, ok and 'success' or 'error')
    end }
    lib.registerContext({ id = 'ds_mech_fahrzeuge', title = 'Firmenfahrzeuge', options = options })
    lib.showContext('ds_mech_fahrzeuge')
end

addBlip(Config.Werkstatt.coords, Config.Werkstatt.blip.sprite, Config.Werkstatt.blip.color, Config.Werkstatt.label)
interactionPoint(Config.Werkstatt.stempeluhr, 'Stempeluhr', 'clock', isEmployee, openStempeluhr)
interactionPoint(Config.Werkstatt.lager, 'Werkstatt-Lager', 'boxes-stacked', IsMechanicOnDuty, function()
    exports.ox_inventory:openInventory('stash', 'ds_werkstatt_lager')
end)
interactionPoint(Config.Werkstatt.fahrzeuge.point, 'Firmenfahrzeuge', 'truck-pickup', IsMechanicOnDuty, openFahrzeuge)

local function openSpind()
    lib.registerContext({
        id = 'ds_mech_spind', title = 'Umkleide & Spind',
        options = {
            { title = 'Mein Spind', description = 'Persönliches Fach (nur du hast Zugriff)', icon = 'box-archive', onSelect = function()
                exports.ox_inventory:openInventory('stash', 'ds_werkstatt_spind')
            end },
            { title = 'Umziehen', description = 'Eigene gespeicherte Outfits (z. B. Arbeitskleidung) anziehen', icon = 'shirt', onSelect = function()
                TriggerEvent('illenium-appearance:client:openOutfitMenu')
            end },
            { title = 'Werkzeugausgabe', description = 'Werkzeugkasten holen (Firmeneigentum)', icon = 'toolbox', disabled = not IsMechanicOnDuty(), onSelect = function()
                local ok, msg = lib.callback.await('ds_mechaniker:server:ausruestung', false)
                wNotify(msg, ok and 'success' or 'error')
            end },
        },
    })
    lib.showContext('ds_mech_spind')
end
interactionPoint(Config.Werkstatt.spind, 'Umkleide & Spind', 'shirt', isEmployee, openSpind)

---------------------------------------------------------------------------
-- Großhandel
---------------------------------------------------------------------------

local function openGrosshandel()
    if not IsMechanicOnDuty() then return wNotify('Verkauf nur an Gewerbekunden (Mechaniker im Dienst).', 'error') end
    local options = {}
    local items = exports.ox_inventory:Items()
    local order = { 'motoroel', 'kuehlerteile', 'bremsbelaege', 'reifen', 'getriebeteile', 'motorteile', 'karosserieteile', 'werkzeugkasten', 'notfallkit' }
    for _, item in ipairs(order) do
        local preis = Config.Grosshandel.preise[item]
        if preis then
            local label = items[item] and items[item].label or item
            options[#options + 1] = {
                title = label, description = ('%s pro Stück (Firmenkonto)'):format(money(preis)), icon = 'cart-shopping',
                onSelect = function()
                    local input = lib.inputDialog(label, { { type = 'number', label = 'Menge', default = 1, min = 1, max = 50, required = true } })
                    if not input then return end
                    local ok, msg = lib.callback.await('ds_mechaniker:server:kaufen', false, item, input[1])
                    wNotify(msg, ok and 'success' or 'error')
                end,
            }
        end
    end
    lib.registerContext({ id = 'ds_mech_grosshandel', title = Config.Grosshandel.label, options = options })
    lib.showContext('ds_mech_grosshandel')
end

do
    local npc = Config.Grosshandel.npc
    local ped
    lib.points.new({
        coords = npc.coords.xyz,
        distance = 60.0,
        onEnter = function()
            local hash = lib.requestModel(npc.model)
            local z = npc.coords.z
            local found, ground = GetGroundZFor_3dCoord(npc.coords.x, npc.coords.y, npc.coords.z + 2.0, false)
            if found and math.abs(ground - z) < 3.0 then z = ground + 1.0 end
            ped = CreatePed(4, hash, npc.coords.x, npc.coords.y, z - 1.0, npc.coords.w, false, true)
            SetModelAsNoLongerNeeded(hash)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
            exports.ox_target:addLocalEntity(ped, { { name = 'ds_mech_grosshandel', icon = 'fa-solid fa-boxes-stacked', label = Config.Grosshandel.label, distance = 3.0, onSelect = openGrosshandel } })
        end,
        onExit = function()
            if ped and DoesEntityExist(ped) then exports.ox_target:removeLocalEntity(ped) DeleteEntity(ped) end
            ped = nil
        end,
    })
    interactionPoint(npc.coords.xyz, Config.Grosshandel.label, 'boxes-stacked', isEmployee, openGrosshandel)
    addBlip(npc.coords, Config.Grosshandel.blip.sprite, Config.Grosshandel.blip.color, Config.Grosshandel.label)
end

---------------------------------------------------------------------------
-- Diagnosegerät (NUI)
---------------------------------------------------------------------------

local diag = nil -- { veh, netId, raeder }

local function vehicleName(veh)
    local model = GetEntityModel(veh)
    local make = GetLabelText(GetMakeNameFromVehicleModel(model))
    local name = GetLabelText(GetDisplayNameFromVehicleModel(model))
    if make == 'NULL' then make = '' end
    if name == 'NULL' then name = GetDisplayNameFromVehicleModel(model) end
    return (make ~= '' and (make .. ' ') or '') .. name
end

local function loadDiagnose()
    if not diag or not DoesEntityExist(diag.veh) then return end
    return lib.callback.await('ds_mechaniker:server:diagnose', false, diag.netId, diag.raeder)
end

local function showDiagnose(data)
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'open',
        fahrzeug = { name = vehicleName(diag.veh), kennzeichen = GetVehicleNumberPlateText(diag.veh), elektro = diag.elektro },
        daten = data,
    })
end

local function openDiagnose(veh)
    if not IsMechanicOnDuty() or not NetworkGetEntityIsNetworked(veh) then return end
    diag = { veh = veh, netId = VehToNet(veh), raeder = GetVehicleNumberOfWheels(veh), elektro = GetIsVehicleElectric(GetEntityModel(veh)) }
    if not lib.progressBar({ duration = 4000, label = 'Diagnosegerät wird angeschlossen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 } }) then
        diag = nil
        return
    end
    local data = loadDiagnose()
    if not data then diag = nil return wNotify('Diagnose nicht möglich.', 'error') end
    showDiagnose(data)
end

local function closeDiagnose()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNUICallback('close', function(_, cb)
    closeDiagnose()
    diag = nil
    cb(true)
end)

RegisterNUICallback('reparieren', function(data, cb)
    cb(true)
    local key = data and data.key
    local teil = diag and (TEILE[key] or (key == 'tank' and Config.TankAbpumpen))
    if not teil then return end
    closeDiagnose()
    CreateThread(function()
        if WorkOnVehicle(diag.veh, teil.anim, teil.dauer, ('%s wird repariert …'):format(teil.label)) then
            local ok, msg = lib.callback.await('ds_mechaniker:server:reparieren', false, diag.netId, teil.key, diag.raeder)
            wNotify(msg, ok and 'success' or 'error')
            Wait(800) -- Owner-Client setzt Motor-/Karosseriewerte
        end
        local fresh = loadDiagnose()
        if fresh then showDiagnose(fresh) else diag = nil end
    end)
end)

RegisterNUICallback('hu', function(_, cb)
    cb(true)
    if not diag then return end
    closeDiagnose()
    CreateThread(function()
        if lib.progressBar({ duration = Config.HU.dauer, label = 'Hauptuntersuchung: Bremsen, Licht, Fahrwerk, Abgase …', canCancel = true,
            disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 } }) then
            local ok, msg = lib.callback.await('ds_mechaniker:server:hu', false, diag.netId)
            lib.notify({ title = 'Hauptuntersuchung', description = msg, type = ok and 'success' or 'error', duration = 12000 })
        end
        local fresh = loadDiagnose()
        if fresh then showDiagnose(fresh) else diag = nil end
    end)
end)

RegisterNUICallback('rechnungDaten', function(_, cb)
    cb(lib.callback.await('ds_mechaniker:server:rechnungDaten', false) or { arbeiten = {}, leute = {} })
end)

RegisterNUICallback('rechnung', function(data, cb)
    local ok, msg = lib.callback.await('ds_mechaniker:server:rechnung', false, data.target, data.amount, data.reason)
    cb({ ok = ok, message = msg })
end)

---------------------------------------------------------------------------
-- Abschleppen
---------------------------------------------------------------------------

local function findFlatbed(coords)
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if FLATBEDS[GetEntityModel(veh)] and not Entity(veh).state.ds_ladung and #(GetEntityCoords(veh) - coords) < 15.0 then
            return veh
        end
    end
end

local NOT_TOWABLE = { [10] = true, [14] = true, [15] = true, [16] = true, [20] = true, [21] = true }

local function canTow(veh)
    if not IsMechanicOnDuty() or FLATBEDS[GetEntityModel(veh)] or IsEntityAttached(veh) then return false end
    if NOT_TOWABLE[GetVehicleClass(veh)] or not IsVehicleSeatFree(veh, -1) then return false end
    return findFlatbed(GetEntityCoords(veh)) ~= nil
end

local function loadOnFlatbed(veh)
    local flatbed = findFlatbed(GetEntityCoords(veh))
    if not flatbed then return end
    if not lib.progressBar({ duration = 8000, label = 'Fahrzeug wird aufgeladen und gesichert …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 } }) then return end
    if not RequestVehicleControl(veh) then return wNotify('Das Fahrzeug lässt sich gerade nicht bewegen.', 'error') end
    local off = Config.Abschleppen.offset
    AttachEntityToEntity(veh, flatbed, GetEntityBoneIndexByName(flatbed, 'bodyshell'), off.x, off.y, off.z, 0.0, 0.0, 0.0, false, false, false, false, 20, true)
    TriggerServerEvent('ds_mechaniker:server:ladung', VehToNet(flatbed), VehToNet(veh))
    wNotify('Fahrzeug aufgeladen.', 'success')
end

local function unloadFlatbed(flatbed)
    local carNet = Entity(flatbed).state.ds_ladung
    if not carNet then return end
    local car = NetworkDoesEntityExistWithNetworkId(carNet) and NetToVeh(carNet) or 0
    if car ~= 0 then
        if not lib.progressBar({ duration = 6000, label = 'Fahrzeug wird abgeladen …', canCancel = true,
            disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 } }) then return end
        if not RequestVehicleControl(car) then return wNotify('Das Fahrzeug lässt sich gerade nicht bewegen.', 'error') end
        DetachEntity(car, true, true)
        local o = Config.Abschleppen.abladen
        local pos = GetOffsetFromEntityInWorldCoords(flatbed, o.x, o.y, o.z)
        SetEntityCoords(car, pos.x, pos.y, pos.z, false, false, false, false)
        SetEntityHeading(car, GetEntityHeading(flatbed))
        SetVehicleOnGroundProperly(car)
    end
    TriggerServerEvent('ds_mechaniker:server:ladung', VehToNet(flatbed), nil)
    wNotify('Fahrzeug abgeladen.', 'success')
end

exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_mech_diagnose', icon = 'fa-solid fa-laptop-medical', label = 'Diagnose / Reparatur', distance = 3.0,
        canInteract = function() return IsMechanicOnDuty() and not cache.vehicle end,
        onSelect = function(data) openDiagnose(data.entity) end,
    },
    {
        name = 'ds_mech_aufladen', icon = 'fa-solid fa-truck-ramp-box', label = 'Auf Abschleppwagen laden', distance = 3.0,
        canInteract = function(entity) return not cache.vehicle and canTow(entity) end,
        onSelect = function(data) loadOnFlatbed(data.entity) end,
    },
})

exports.ox_target:addModel((function()
    local list = {}
    for model in pairs(Config.Abschleppen.modelle) do list[#list + 1] = model end
    return list
end)(), {
    {
        name = 'ds_mech_abladen', icon = 'fa-solid fa-truck-ramp-box', label = 'Fahrzeug abladen', distance = 4.0,
        canInteract = function(entity) return IsMechanicOnDuty() and not cache.vehicle and Entity(entity).state.ds_ladung ~= nil end,
        onSelect = function(data) unloadFlatbed(data.entity) end,
    },
})

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    lib.removeRadialItem('ds_mech_auftraege')
    if diag then SetNuiFocus(false, false) end
    exports.ox_target:removeGlobalVehicle({ 'ds_mech_diagnose', 'ds_mech_aufladen' })
end)
