-- Für Mechaniker: Stempeluhr, Lager, Firmenfahrzeuge, Spind, Großhandel (Kauf und Abholung), Abschleppen.
-- Tablet und Diagnose: client/tablet.lua, Arbeitsschritte: client/arbeit.lua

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

-- Betreiber (ds_firmen, Phase 6b): Werkstätten können einer Firma gehören. Nur für die Anzeige – der Server prüft selbst.
local function betriebKey(w) return ('%s:%s'):format(Config.Job, w.id) end
local function betreiber(w) return (GlobalState.ds_betriebe or {})[betriebKey(w)] end

---Gehört die Werkstatt meinem Arbeitgeber im Dienst? (Firmendienst: nur diese; sonst nur Staatswerkstätten)
local function meineWerkstatt(w)
    if betreiber(w) then return LocalPlayer.state.ds_betrieb == betriebKey(w) end
    return LocalPlayer.state.ds_betrieb == nil
end

---Darf ich hier einstempeln? (Firmenwerkstatt: Firmenmitglied mit Recht; Staatswerkstatt: Qbox-Job)
local function darfStempeln(w)
    if betreiber(w) then
        for _, k in ipairs(LocalPlayer.state.ds_betriebe or {}) do if k == betriebKey(w) then return true end end
        return false
    end
    return isEmployee() and LocalPlayer.state.ds_betrieb == nil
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
-- Aufträge (im Tablet, Radialmenü als Abkürzung)
---------------------------------------------------------------------------

local function updateRadial()
    if IsMechanicOnDuty() then
        lib.addRadialItem({ id = 'ds_mech_auftraege', label = 'Werkstatt-Aufträge', icon = 'clipboard-list', onSelect = function()
            CreateThread(function() OpenWerkstattTablet('auftraege') end)
        end })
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

local function openStempeluhr(w)
    local j = job()
    local b = betreiber(w)
    local imDienst = b and LocalPlayer.state.ds_betrieb == betriebKey(w) or (not b and j.name == Config.Job and j.onduty)
    local options = {
        { title = imDienst and 'Dienst beenden' or 'Dienst beginnen', icon = imDienst and 'right-from-bracket' or 'right-to-bracket',
          description = b and ('Betrieb von „%s“'):format(b.name) or nil, onSelect = function()
            local ok, msg = lib.callback.await('ds_mechaniker:server:dienst', false)
            wNotify(msg, ok and 'success' or 'error')
        end },
    }
    if imDienst then
        options[#options + 1] = { title = 'Werkstatt-Tablet', description = ('Aufträge, Diagnose, Teile bestellen, Lager – auch mit [%s]'):format(Config.Tablet.taste),
            icon = 'tablet-screen-button', onSelect = function() OpenWerkstattTablet() end }
    end
    if j.isboss and j.name == Config.Job and not b then
        options[#options + 1] = { title = 'Verwaltung (Mitarbeiter, Ränge, Firmenkonto)', icon = 'briefcase', onSelect = function()
            exports.qbx_management:OpenBossMenu('job')
        end }
    end
    lib.registerContext({ id = 'ds_mech_stempeluhr', title = b and ('%s · %s'):format(w.label, b.name) or w.label, options = options })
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

local function openSpind(w)
    lib.registerContext({
        id = 'ds_mech_spind', title = 'Umkleide & Spind',
        options = {
            { title = 'Mein Spind', description = 'Persönliches Fach (nur du hast Zugriff)', icon = 'box-archive', onSelect = function()
                exports.ox_inventory:openInventory('stash', Config.SpindId(w))
            end },
            { title = 'Umziehen', description = 'Eigene gespeicherte Outfits (z. B. Arbeitskleidung) anziehen', icon = 'shirt', onSelect = function()
                TriggerEvent('illenium-appearance:client:openOutfitMenu')
            end },
            { title = 'Werkzeugausgabe', description = 'Werkzeugkasten und OBD-Diagnosegerät holen (Firmeneigentum)', icon = 'toolbox', disabled = not IsMechanicOnDuty(), onSelect = function()
                local ok, msg = lib.callback.await('ds_mechaniker:server:ausruestung', false)
                wNotify(msg, ok and 'success' or 'error')
            end },
        },
    })
    lib.showContext('ds_mech_spind')
end

for _, w in ipairs(Config.Werkstaetten) do
    addBlip(w.coords, w.blip.sprite, w.blip.color, w.label)
    local imDienstHier = function() return IsMechanicOnDuty() and meineWerkstatt(w) end
    interactionPoint(w.stempeluhr, 'Stempeluhr', 'clock', function() return darfStempeln(w) or imDienstHier() end, function() openStempeluhr(w) end)
    interactionPoint(w.lager, 'Werkstatt-Lager', 'boxes-stacked', imDienstHier, function()
        exports.ox_inventory:openInventory('stash', Config.LagerId(w))
    end)
    interactionPoint(w.fahrzeuge.point, 'Firmenfahrzeuge', 'truck-pickup', imDienstHier, openFahrzeuge)
    interactionPoint(w.spind, 'Umkleide & Spind', 'shirt', function() return darfStempeln(w) or imDienstHier() end, function() openSpind(w) end)
end

---------------------------------------------------------------------------
-- Großhandel
---------------------------------------------------------------------------

local function openGrosshandel()
    if not IsMechanicOnDuty() then return wNotify('Verkauf nur an Gewerbekunden (Mechaniker im Dienst).', 'error') end
    local options = {}
    local bereit = lib.callback.await('ds_mechaniker:server:abholbereit', false) or {}
    for _, b in ipairs(bereit) do
        options[#options + 1] = {
            title = ('Bestellung #%d abholen'):format(b.id), description = ('%s · bestellt von %s'):format(b.text, b.name), icon = 'box-open',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_mechaniker:server:abholen', false, b.id)
                wNotify(msg, ok and 'success' or 'error')
            end,
        }
    end
    local items = exports.ox_inventory:Items()
    local order = { 'motoroel', 'kuehlerteile', 'bremsbelaege', 'reifen', 'getriebeteile', 'motorteile', 'karosserieteile', 'werkzeugkasten', 'diagnosegeraet', 'notfallkit', 'repairkit', 'autoscheibe', 'autobatterie', 'starthilfekabel' }
    for _, item in ipairs(order) do
        local preis = Config.Grosshandel.preise[item]
        if preis then
            local label = items[item] and items[item].label or item
            options[#options + 1] = {
                title = label, description = ('Sofort kaufen: %s pro Stück (Firmenkonto)'):format(money(preis)), icon = 'cart-shopping',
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
        name = 'ds_mech_diagnose', icon = 'fa-solid fa-laptop-medical', label = 'Diagnosegerät anschließen', distance = 3.0,
        canInteract = function() return IsMechanicOnDuty() and not cache.vehicle and not ArbeitAktiv() end,
        onSelect = function(data) WerkstattDiagnose(data.entity) end,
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
    exports.ox_target:removeGlobalVehicle({ 'ds_mech_diagnose', 'ds_mech_aufladen' })
end)
