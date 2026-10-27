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
    EndTextCommandSetBlipName(blip)    return blip
end

---[E]-Punkt, nur sichtbar wenn `visible()` true ist
local function interactionPoint(coords, label, icon, visible, onSelect)
    local shown = false
    return lib.points.new({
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

---Menüeintrag „Leistungen“ (Tuning, Abschleppen an/aus) – Stempeluhr und Inhaber-Menü
function leistungenEintrag(w, zurueck)
    local l = (GlobalState.ds_werkstatt_leistungen or {})[w.id] or {}
    local function an(art) return l[art] ~= false end
    return { title = 'Leistungen', icon = 'list-check', arrow = true,
        description = ('Tuning: %s · Abschleppen: %s'):format(an('tuning') and 'ja' or 'nein', an('abschleppen') and 'ja' or 'nein'),
        onSelect = function()
            local function schalter(art, label, text)
                return { title = ('%s: %s'):format(label, an(art) and 'angeboten' or 'nicht angeboten'), description = text,
                    icon = an(art) and 'toggle-on' or 'toggle-off', onSelect = function()
                        local ok, msg = lib.callback.await('ds_mechaniker:server:leistungSetzen', false, w.id, art, not an(art))
                        wNotify(msg, ok and 'success' or 'error')
                    end }
            end
            lib.registerContext({ id = 'ds_mech_leistungen', title = ('Leistungen · %s'):format(w.label), menu = zurueck, options = {
                schalter('tuning', 'Tuning', 'Aus: kein Tuning in dieser Halle, und eure Mechaniker tunen auch unterwegs nicht.'),
                schalter('abschleppen', 'Abschleppen', 'Aus: keine Abschlepp-Rufe an euch, kein Abschleppwagen aus dem Fuhrpark.'),
                { title = 'Reparatur und Pannenhilfe bietet jede Werkstatt an.', icon = 'circle-info', readOnly = true },
            } })
            lib.showContext('ds_mech_leistungen')
        end }
end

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
    if WerkstattToreDarf(w) then
        options[#options + 1] = leistungenEintrag(w, 'ds_mech_stempeluhr')
        options[#options + 1] = { title = 'Tore einrichten', description = 'Rolltore und Einfahrten eintragen – öffnen kann dann nur das Personal dieser Werkstatt',
            icon = 'warehouse', onSelect = function() WerkstattToreMenue(w, 'ds_mech_stempeluhr') end }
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

-- Blips und [E]-Punkte der Werkstätten; neu aufgebaut, wenn das Team Punkte setzt (/werkstattpunkt)
local aufgebaut = { blips = {}, punkte = {} }

local function werkstaettenAufbauen()
    for _, b in ipairs(aufgebaut.blips) do RemoveBlip(b) end
    for _, p in ipairs(aufgebaut.punkte) do p:remove() end
    aufgebaut = { blips = {}, punkte = {} }
    lib.hideTextUI()
    Config.PunkteAnwenden(GlobalState.ds_werkstatt_punkte)
    local P = aufgebaut.punkte
    for _, w in ipairs(Config.Aktive()) do
        aufgebaut.blips[#aufgebaut.blips + 1] = addBlip(w.coords, w.blip.sprite, w.blip.color, w.label)
        local imDienstHier = function() return IsMechanicOnDuty() and meineWerkstatt(w) end
        P[#P + 1] = interactionPoint(w.stempeluhr, 'Stempeluhr', 'clock', function() return darfStempeln(w) or imDienstHier() end, function() openStempeluhr(w) end)
        P[#P + 1] = interactionPoint(w.lager, 'Werkstatt-Lager', 'boxes-stacked', imDienstHier, function()
            exports.ox_inventory:openInventory('stash', Config.LagerId(w))
        end)
        P[#P + 1] = interactionPoint(w.fahrzeuge.point, 'Firmenfahrzeuge', 'truck-pickup', imDienstHier, openFahrzeuge)
        P[#P + 1] = interactionPoint(w.spind, 'Umkleide & Spind', 'shirt', function() return darfStempeln(w) or imDienstHier() end, function() openSpind(w) end)
        if w.buero then
            -- Büro-PC der Betreiber-Firma (nur in Firmenwerkstätten)
            P[#P + 1] = interactionPoint(w.buero, 'Büro-PC', 'computer', function() return betreiber(w) ~= nil and darfStempeln(w) end, function()
                local b = betreiber(w)
                if b and GetResourceState('ds_firmen') == 'started' then exports.ds_firmen:Oeffnen({ firma = b.firma }) end
            end)
        end
    end
end

werkstaettenAufbauen()
AddStateBagChangeHandler('ds_werkstatt_punkte', 'global', function() SetTimeout(0, werkstaettenAufbauen) end)

---------------------------------------------------------------------------
-- Team: Werkstatt-Punkte setzen (/werkstattpunkt)
---------------------------------------------------------------------------

local punktMenue
local function werkstattPunkte(w)
    local o = (GlobalState.ds_werkstatt_punkte or {})[w.id] or {}
    local options = {
        { title = Config.Bereit(w) and 'In Betrieb' or 'Aus – es fehlen noch Punkte', icon = Config.Bereit(w) and 'circle-check' or 'pen-ruler', readOnly = true,
          description = 'Ohne alle Punkte: kein Blip, keine Stempeluhr, nicht übernehmbar' },
    }
    for _, p in ipairs(Config.Punkte) do
        local gesetzt = p.key == 'fahrzeuge' and w.fahrzeuge.point or p.key == 'spawn' and w.fahrzeuge.spawn or w[p.key]
        options[#options + 1] = { title = ('%s hierher'):format(p.label), icon = p.icon,
            description = o[p.key] and 'ingame gesetzt' or gesetzt and 'Standard aus config.lua' or 'nicht gesetzt',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_mechaniker:server:punktSetzen', false, w.id, p.key)
                wNotify(msg, ok and 'success' or 'error')
                SetTimeout(300, function() werkstattPunkte(w) end)
            end }
    end
    options[#options + 1] = { title = ('Radius der Halle: %.0f m'):format(w.radius or 0), icon = 'circle-dot', description = 'Bereich, in dem Reparaturen als „in der Werkstatt“ gelten',
        onSelect = function()
            local i = lib.inputDialog('Radius der Halle', { { type = 'number', label = 'Meter', default = w.radius, min = 5, max = 60, required = true } })
            if not i then return end
            local ok, msg = lib.callback.await('ds_mechaniker:server:punktSetzen', false, w.id, 'radius', i[1])
            wNotify(msg, ok and 'success' or 'error')
        end }
    if o.coords and SetNewWaypoint then
        options[#options + 1] = { title = 'Wegpunkt zur Halle', icon = 'location-dot', onSelect = function() SetNewWaypoint(w.coords.x, w.coords.y) end }
    end
    if Config.Bereit(w) then
        options[#options + 1] = { title = 'Tore', icon = 'warehouse', arrow = true, description = 'Rolltore und Einfahrten dieser Werkstatt',
            onSelect = function() WerkstattToreMenue(w, 'ds_mech_punkte_w') end }
    end
    if next(o) then
        options[#options + 1] = { title = 'Alle ingame gesetzten Punkte zurücksetzen', icon = 'eraser', onSelect = function()
            if lib.alertDialog({ header = w.label, content = 'Alle ingame gesetzten Punkte dieser Werkstatt löschen?', cancel = true, centered = true }) ~= 'confirm' then return end
            local ok, msg = lib.callback.await('ds_mechaniker:server:punktZuruecksetzen', false, w.id, '*')
            wNotify(msg, ok and 'success' or 'error')
        end }
    end
    lib.registerContext({ id = 'ds_mech_punkte_w', title = w.label, menu = 'ds_mech_punkte', options = options })
    lib.showContext('ds_mech_punkte_w')
end

punktMenue = function()
    local options = {}
    for _, w in ipairs(Config.Werkstaetten) do
        options[#options + 1] = { title = w.label, description = Config.Bereit(w) and 'in Betrieb' or 'aus – Punkte fehlen', arrow = true,
            icon = Config.Bereit(w) and 'wrench' or 'pen-ruler', onSelect = function() werkstattPunkte(w) end }
    end
    lib.registerContext({ id = 'ds_mech_punkte', title = 'Werkstatt-Punkte (Team)', options = options })
    lib.showContext('ds_mech_punkte')
end
RegisterNetEvent('ds_mechaniker:client:punktMenue', function() punktMenue() end)

---------------------------------------------------------------------------
-- Inhaber / Werkstattleitung: eigene Werkstatt einrichten (über /firmenflaeche aus ds_firmen)
---------------------------------------------------------------------------

local function inhaberMenue(w)
    local hier = GetEntityCoords(cache.ped)
    local options = {
        { title = w.label, icon = 'circle-info', readOnly = true,
          description = 'An die neue Stelle stellen und den Punkt wählen (höchstens 30 m, in der Halle). Einstempeln an der Stempeluhr.' },
    }
    for _, p in ipairs(Config.Punkte) do
        if p.key ~= 'coords' then
            local da = p.key == 'fahrzeuge' and w.fahrzeuge.point or p.key == 'spawn' and w.fahrzeuge.spawn or w[p.key]
            options[#options + 1] = { title = ('%s hierher'):format(p.label), icon = p.icon,
                description = da and ('jetzt %.0f m entfernt'):format(#(hier - vec3(da.x, da.y, da.z))) or 'noch nicht gesetzt',
                onSelect = function()
                    local ok, msg = lib.callback.await('ds_mechaniker:server:punktSetzen', false, w.id, p.key)
                    wNotify(msg, ok and 'success' or 'error')
                    SetTimeout(400, function() inhaberMenue(w) end)
                end }
        end
    end
    options[#options + 1] = { title = 'Stempeluhr zeigen', icon = 'clock', description = 'Markiert die Stempeluhr 10 Sekunden lang', onSelect = function()
        local p, bis = w.stempeluhr, GetGameTimer() + 10000
        CreateThread(function()
            while GetGameTimer() < bis do
                DrawMarker(2, p.x, p.y, p.z + 0.4, 0, 0, 0, 0, 180.0, 0, 0.4, 0.4, 0.4, 255, 122, 69, 200, true, true, 2, false, nil, nil, false)
                Wait(0)
            end
        end)
    end }
    options[#options + 1] = leistungenEintrag(w, 'ds_mech_inhaber')
    options[#options + 1] = { title = 'Tore', icon = 'warehouse', arrow = true, description = 'Rolltore und Einfahrten', onSelect = function() WerkstattToreMenue(w, 'ds_mech_inhaber') end }
    lib.registerContext({ id = 'ds_mech_inhaber', title = 'Werkstatt einrichten', options = options })
    lib.showContext('ds_mech_inhaber')
end

---Für ds_firmen (/firmenflaeche): nächste eigene Werkstatt in der Nähe → Menü geöffnet (true) oder nicht gefunden (false)
exports('InhaberMenue', function()
    local c = GetEntityCoords(cache.ped)
    for _, w in ipairs(Config.Aktive()) do
        if #(c - w.coords) <= w.radius + 20.0 and WerkstattToreDarf(w) then inhaberMenue(w) return true end
    end
    return false
end)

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
