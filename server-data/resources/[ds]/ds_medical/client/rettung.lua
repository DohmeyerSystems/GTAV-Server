-- Rettungsdienst/Krankenhaus: Wache (Umkleide, Lager, Material, Fuhrpark), Personen tragen, Trage

local KEY_E, KEY_G = 38, 47

local function notify(msg, kind) lib.notify({ title = 'Rettungsdienst', description = msg, type = kind or 'inform', duration = 7000 }) end

local function jobDaten() return exports.qbx_core:GetPlayerData()?.job end

local function istEms()
    local j = jobDaten()
    return j ~= nil and j.type == Config.EmsJobType
end

local function imDienst()
    local j = jobDaten()
    return j ~= nil and j.type == Config.EmsJobType and j.onduty == true
end

local function serverIdVon(ped) return GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)) end

local function kontrolle(entity)
    local bis = GetGameTimer() + 2000
    NetworkRequestControlOfEntity(entity)
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < bis do
        Wait(50)
        NetworkRequestControlOfEntity(entity)
    end
    return NetworkHasControlOfEntity(entity)
end

local function animSpielen(ped, a, flag)
    if not IsEntityPlayingAnim(ped, a.dict, a.clip, 3) then
        lib.requestAnimDict(a.dict)
        TaskPlayAnim(ped, a.dict, a.clip, 8.0, -8.0, -1, flag, 0, false, false, false)
    end
end

---------------------------------------------------------------------------
-- Zustimmung (wach): Anfrage mit Zeitlimit
---------------------------------------------------------------------------

lib.callback.register('ds_medical:client:zustimmung', function(frage, sekunden)
    SetTimeout((sekunden or 15) * 1000, function() lib.closeAlertDialog() end)
    return lib.alertDialog({ header = 'Anfrage', content = frage, centered = true, cancel = true,
        labels = { confirm = 'Einverstanden', cancel = 'Ablehnen' } }) == 'confirm'
end)

---------------------------------------------------------------------------
-- Wache: Umkleide, Lager, Materialschrank, Fuhrpark
---------------------------------------------------------------------------

local function umkleide()
    lib.registerContext({ id = 'ds_ems_umkleide', title = 'Umkleide', options = {
        { title = 'Dienstkleidung', icon = 'shirt', onSelect = function() TriggerEvent('illenium-appearance:client:openJobOutfitsMenu') end },
        { title = 'Gespeicherte Outfits', icon = 'shirt', onSelect = function() TriggerEvent('illenium-appearance:client:openOutfitMenu') end },
        { title = 'Zivilkleidung anziehen', icon = 'user', onSelect = function() TriggerEvent('illenium-appearance:client:reloadSkin', true) end },
    } })
    lib.showContext('ds_ems_umkleide')
end

local function fuhrpark(wacheIndex, heli)
    local j = jobDaten()
    local options = {}
    for i, f in ipairs(Config.Fahrzeuge) do
        local min = j and f.jobs[j.name]
        if min ~= nil and (f.heli == true) == (heli == true) then
            local ok = j.grade.level >= min
            options[#options + 1] = {
                title = f.label, icon = f.heli and 'helicopter' or 'truck-medical', disabled = not ok,
                description = not ok and ('Ab Rang %d'):format(min) or (f.trage and 'Mit Trage' or nil),
                onSelect = function()
                    local erfolg, info = lib.callback.await('ds_medical:server:fahrzeug', false, wacheIndex, i)
                    notify(erfolg and ('%s steht bereit.'):format(info) or info, erfolg and 'success' or 'error')
                end,
            }
        end
    end
    options[#options + 1] = { title = 'Dienstfahrzeug zurückgeben', icon = 'rotate-left', onSelect = function()
        local ok = lib.callback.await('ds_medical:server:fahrzeugZurueck', false, wacheIndex)
        notify(ok and 'Fahrzeug zurückgegeben.' or 'Kein eigenes Dienstfahrzeug in der Nähe.', ok and 'success' or 'error')
    end }
    lib.registerContext({ id = 'ds_ems_fuhrpark', title = heli and 'Hubschrauberlandeplatz' or 'Fuhrpark', options = options })
    lib.showContext('ds_ems_fuhrpark')
end

---[E]-Interaktion zusätzlich zu ox_target
local function punkt(coords, label, icon, onSelect, sichtbar, ohneTarget)
    local shown = false
    lib.points.new({
        coords = coords, distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.0 and not cache.vehicle and sichtbar()
            if show and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, KEY_E) then CreateThread(onSelect) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
    if ohneTarget then return end -- z. B. Materialschrank: ox_inventory hat dort schon ein Target
    exports.ox_target:addSphereZone({ coords = coords, radius = 1.2, options = {
        { name = 'ds_ems_' .. label, icon = 'fa-solid fa-' .. icon, label = label, canInteract = sichtbar, onSelect = function() CreateThread(onSelect) end },
    } })
end

for i, w in ipairs(Config.Wachen) do
    punkt(w.umkleide, 'Umkleide', 'shirt', umkleide, istEms)
    punkt(w.lager, 'Lager', 'boxes-stacked', function() exports.ox_inventory:openInventory('stash', ('ems_lager_%d'):format(i)) end, imDienst)
    if w.material then
        punkt(w.material, 'Materialschrank', 'kit-medical', function() exports.ox_inventory:openInventory('shop', { type = 'Medicine', id = i }) end, imDienst, true)
    end
    punkt(w.fuhrpark.menu, 'Fuhrpark', 'truck-medical', function() fuhrpark(i, false) end, imDienst)
    if w.heli then punkt(w.heli.menu, 'Hubschrauber', 'helicopter', function() fuhrpark(i, true) end, imDienst) end
end

---------------------------------------------------------------------------
-- Personen tragen (Feuerwehrgriff)
---------------------------------------------------------------------------

exports.ox_target:addGlobalPlayer({
    {
        name = 'ds_medical_tragen', icon = 'fa-solid fa-person-carry-box', label = 'Tragen', distance = 2.0,
        canInteract = function(entity)
            local id = serverIdVon(entity)
            local st = Player(id).state
            return not cache.vehicle and not LocalPlayer.state.ds_traegt and not st.ds_getragen and not st.ds_aufTrage and not IsPedInAnyVehicle(entity, false)
        end,
        onSelect = function(d)
            local ok, err = lib.callback.await('ds_medical:server:tragen', false, serverIdVon(d.entity))
            if not ok and err then notify(err, 'error') end
        end,
    },
})

-- Ich trage jemanden
AddStateBagChangeHandler('ds_traegt', ('player:%s'):format(cache.serverId), function(_, _, ziel)
    if not ziel then
        ClearPedSecondaryTask(cache.ped)
        StopAnimTask(cache.ped, Config.Tragen.traeger.dict, Config.Tragen.traeger.clip, 1.0)
        return lib.hideTextUI()
    end
    CreateThread(function()
        Wait(0)
        lib.showTextUI('[G] Absetzen', { icon = 'person-arrow-down-to-line' })
        while LocalPlayer.state.ds_traegt == ziel do
            animSpielen(cache.ped, Config.Tragen.traeger, 49)
            DisableControlAction(0, 23, true) -- nicht ins Fahrzeug
            DisableControlAction(0, 21, true) -- nicht sprinten
            DisableControlAction(0, 24, true) DisableControlAction(0, 25, true) -- nicht schießen/zielen
            if IsDisabledControlJustPressed(0, KEY_G) or IsControlJustPressed(0, KEY_G) then TriggerServerEvent('ds_medical:server:absetzen') end
            Wait(0)
        end
        StopAnimTask(cache.ped, Config.Tragen.traeger.dict, Config.Tragen.traeger.clip, 1.0)
        lib.hideTextUI()
    end)
end)

-- Ich werde getragen
AddStateBagChangeHandler('ds_getragen', ('player:%s'):format(cache.serverId), function(_, _, traeger)
    if not traeger then
        DetachEntity(cache.ped, true, false)
        StopAnimTask(cache.ped, Config.Tragen.getragen.dict, Config.Tragen.getragen.clip, 1.0)
        return
    end
    CreateThread(function()
        Wait(0)
        local g = Config.Tragen.getragen
        local hinweis = false
        while LocalPlayer.state.ds_getragen == traeger do
            local tp = GetPlayerPed(GetPlayerFromServerId(traeger))
            if tp == 0 then break end
            if not IsEntityAttachedToEntity(cache.ped, tp) then
                AttachEntityToEntity(cache.ped, tp, 0, g.pos.x, g.pos.y, g.pos.z, g.rot.x, g.rot.y, g.rot.z, false, false, false, false, 2, false)
            end
            animSpielen(cache.ped, g, 33)
            local wach = not LocalPlayer.state.dead and not LocalPlayer.state.ds_cuffed
            if wach and not hinweis then lib.showTextUI('[G] Losreißen', { icon = 'hand' }) hinweis = true end
            if wach and IsControlJustPressed(0, KEY_G) then TriggerServerEvent('ds_medical:server:absetzen') end
            Wait(0)
        end
        if hinweis then lib.hideTextUI() end
        DetachEntity(cache.ped, true, false)
        StopAnimTask(cache.ped, g.dict, g.clip, 1.0)
    end)
end)

---------------------------------------------------------------------------
-- Trage
---------------------------------------------------------------------------

local trageModell
for _, m in ipairs(Config.Trage.modelle) do
    if IsModelInCdimage(joaat(m)) then trageModell = joaat(m) break end
end

local schiebe = nil -- Netz-ID der Trage, die ich schiebe

local function trageVon(net)
    if not net or not NetworkDoesNetworkIdExist(net) then return end
    local e = NetToObj(net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

local function trageState(entity) return Entity(entity).state.ds_trage or {} end

local function vonHinten(veh, abstand)
    return GetOffsetFromEntityInWorldCoords(veh, 0.0, -(abstand or 4.2), 0.0)
end

local function abstellen()
    local net = schiebe
    schiebe = nil
    local e = trageVon(net)
    if e and kontrolle(e) then
        DetachEntity(e, true, true)
        local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.4, 0.0)
        SetEntityCoords(e, c.x, c.y, c.z, false, false, false, false)
        SetEntityHeading(e, GetEntityHeading(cache.ped) + Config.Trage.schieben.rot.z)
        PlaceObjectOnGroundProperly(e)
        FreezeEntityPosition(e, true)
    end
    StopAnimTask(cache.ped, Config.Trage.schiebAnim.dict, Config.Trage.schiebAnim.clip, 1.0)
    SendNUIMessage({ aktion = 'hinweis' })
    TrageGeschoben = nil
    if net then lib.callback.await('ds_medical:server:trageSchieben', false, net, false) end
end

local function schieben(net)
    local e = trageVon(net)
    if not e then return end
    local ok, err = lib.callback.await('ds_medical:server:trageSchieben', false, net, true)
    if not ok then return err and notify(err, 'error') end
    if not kontrolle(e) then
        lib.callback.await('ds_medical:server:trageSchieben', false, net, false)
        return notify('Die Trage reagiert nicht – nochmal versuchen.', 'error')
    end
    schiebe = net
    local s = Config.Trage.schieben
    FreezeEntityPosition(e, false)
    SetEntityCollision(e, false, false)
    AttachEntityToEntity(e, cache.ped, GetPedBoneIndex(cache.ped, 11816), s.pos.x, s.pos.y, s.pos.z, s.rot.x, s.rot.y, s.rot.z, false, false, false, false, 2, true)
    TrageGeschoben = net -- für andere Teile (z. B. [E] Notfallversorgung bleibt aus)
    SendNUIMessage({ aktion = 'hinweis', titel = 'Trage', icon = 'tragen', tasten = { { taste = 'E', label = 'Anhalten' }, { taste = 'G', label = 'Zusammenklappen', rot = true } } })
    CreateThread(function()
        while schiebe == net do
            animSpielen(cache.ped, Config.Trage.schiebAnim, 49)
            DisableControlAction(0, 23, true) -- nicht einsteigen
            DisableControlAction(0, 21, true) -- nicht sprinten
            DisableControlAction(0, 22, true) -- nicht springen
            DisableControlAction(0, KEY_E, true)
            if IsDisabledControlJustPressed(0, KEY_E) or IsEntityDead(cache.ped) or not DoesEntityExist(e) then abstellen() break end
            if IsControlJustPressed(0, KEY_G) then
                local st = trageState(e)
                if st.patient then
                    notify('Erst den Patienten herunternehmen.', 'error')
                else
                    abstellen()
                    local veh = lib.getClosestVehicle(GetEntityCoords(e), 7.0, false)
                    local ok, msg = lib.callback.await('ds_medical:server:trageVerstauen', false, net, veh and VehToNet(veh) or nil)
                    notify(msg or (ok and 'Trage verstaut.' or 'Nicht möglich.'), ok and 'success' or 'error')
                end
                break
            end
            Wait(0)
        end
    end)
end

local function trageFahrzeug(veh)
    return veh ~= 0 and Entity(veh).state.ds_trageDrin ~= nil
end

-- Fahrzeug: Trage herausnehmen / ausladen
exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_trage_holen', icon = 'fa-solid fa-bed-pulse', label = 'Trage herausnehmen', distance = 3.5,
        canInteract = function(veh) return imDienst() and not schiebe and Entity(veh).state.ds_trageDrin == true end,
        onSelect = function(d)
            if not trageModell then return notify('Kein Trage-Modell gefunden (Config.Trage.modelle).', 'error') end
            local vehNet = VehToNet(d.entity)
            local ok, err = lib.callback.await('ds_medical:server:trageHolen', false, vehNet)
            if not ok then return notify(err or 'Nicht möglich.', 'error') end
            lib.requestModel(trageModell)
            local c = vonHinten(d.entity)
            local e = CreateObject(trageModell, c.x, c.y, c.z, true, true, false)
            SetModelAsNoLongerNeeded(trageModell)
            local bis = GetGameTimer() + 3000
            while not NetworkGetEntityIsNetworked(e) and GetGameTimer() < bis do Wait(50) end
            local net = ObjToNet(e)
            SetNetworkIdCanMigrate(net, true)
            if not lib.callback.await('ds_medical:server:trageAnmelden', false, net, vehNet) then
                DeleteEntity(e)
                return notify('Trage konnte nicht angemeldet werden.', 'error')
            end
            schieben(net)
        end,
    },
    {
        name = 'ds_trage_ausladen', icon = 'fa-solid fa-bed-pulse', label = 'Trage ausladen', distance = 3.5,
        canInteract = function(veh)
            if not imDienst() or schiebe then return false end
            local e = trageVon(Entity(veh).state.ds_trageNet)
            return e ~= nil and trageState(e).fahrzeug ~= nil
        end,
        onSelect = function(d)
            local ok, net = lib.callback.await('ds_medical:server:trageAusladen', false, VehToNet(d.entity))
            if not ok then return notify('Nicht möglich.', 'error') end
            local e = trageVon(net)
            if e and kontrolle(e) then
                DetachEntity(e, true, true)
                local c = vonHinten(d.entity, 3.5)
                SetEntityCoords(e, c.x, c.y, c.z, false, false, false, false)
                PlaceObjectOnGroundProperly(e)
            end
            schieben(net)
        end,
    },
})

-- Trage selbst
local function naechstesTrageFahrzeug(e)
    local veh = lib.getClosestVehicle(GetEntityCoords(e), 7.0, false)
    return veh and trageFahrzeug(veh) and veh or nil
end

if trageModell then
    exports.ox_target:addModel(trageModell, {
        {
            name = 'ds_trage_schieben', icon = 'fa-solid fa-hand', label = 'Trage schieben', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and not schiebe and Entity(e).state.ds_trage ~= nil and not s.schieber and not s.fahrzeug end,
            onSelect = function(d) schieben(ObjToNet(d.entity)) end,
        },
        {
            name = 'ds_trage_auflegen', icon = 'fa-solid fa-bed', label = 'Patient auflegen', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and Entity(e).state.ds_trage ~= nil and not s.patient and not s.fahrzeug end,
            onSelect = function(d)
                local spieler = lib.getNearbyPlayers(GetEntityCoords(d.entity), 4.0, false)
                local optionen = {}
                for _, p in ipairs(spieler) do
                    optionen[#optionen + 1] = { value = GetPlayerServerId(p.id), label = ('Person %d (%.1f m)'):format(GetPlayerServerId(p.id), #(p.coords - GetEntityCoords(d.entity))) }
                end
                if #optionen == 0 then return notify('Niemand neben der Trage.', 'error') end
                local ziel = optionen[1].value
                if #optionen > 1 then
                    local input = lib.inputDialog('Patient auflegen', { { type = 'select', label = 'Person', options = optionen, required = true } })
                    if not input then return end
                    ziel = input[1]
                end
                local ok, err = lib.callback.await('ds_medical:server:patientAuflegen', false, ObjToNet(d.entity), ziel)
                if not ok then notify(err or 'Nicht möglich.', 'error') end
            end,
        },
        {
            name = 'ds_trage_runter', icon = 'fa-solid fa-person-arrow-down-to-line', label = 'Patient herunternehmen', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and s.patient and not s.fahrzeug end,
            onSelect = function(d)
                local ok, err = lib.callback.await('ds_medical:server:patientRunter', false, ObjToNet(d.entity))
                if not ok and err then notify(err, 'error') end
            end,
        },
        {
            name = 'ds_trage_einladen', icon = 'fa-solid fa-truck-medical', label = 'In den Rettungswagen laden', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and Entity(e).state.ds_trage ~= nil and not s.fahrzeug and naechstesTrageFahrzeug(e) ~= nil end,
            onSelect = function(d)
                local e = d.entity
                local veh = naechstesTrageFahrzeug(e)
                if not veh then return end
                local net = ObjToNet(e)
                if schiebe == net then abstellen() end
                local ok, err = lib.callback.await('ds_medical:server:trageEinladen', false, net, VehToNet(veh))
                if not ok then return notify(err or 'Nicht möglich.', 'error') end
                if kontrolle(e) then
                    local f = Config.Trage.fahrzeug
                    FreezeEntityPosition(e, false)
                    SetEntityCollision(e, false, false)
                    AttachEntityToEntity(e, veh, 0, f.pos.x, f.pos.y, f.pos.z, f.rot.x, f.rot.y, f.rot.z, false, false, false, false, 2, true)
                end
                notify('Trage eingeladen.', 'success')
            end,
        },
        {
            name = 'ds_trage_platz', icon = 'fa-solid fa-bed-pulse', label = 'Auf Behandlungsplatz umlagern', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and s.patient and not s.fahrzeug and Klinik and Klinik.freierPlatz(GetEntityCoords(e)) ~= nil end,
            onSelect = function(d)
                local s = trageState(d.entity)
                local pl = Klinik.freierPlatz(GetEntityCoords(d.entity))
                if not pl or not s.patient then return end
                local ok, err = lib.callback.await('ds_medical:server:lagern', false, pl.id, 'p:' .. s.patient)
                notify(ok and ('Auf %s umgelagert.'):format(pl.label) or err or 'Nicht möglich.', ok and 'success' or 'error')
            end,
        },
        {
            name = 'ds_trage_verstauen', icon = 'fa-solid fa-box-archive', label = 'Trage zusammenklappen', distance = 2.5,
            canInteract = function(e) local s = trageState(e) return imDienst() and Entity(e).state.ds_trage ~= nil and not s.patient and not s.fahrzeug end,
            onSelect = function(d)
                local net = ObjToNet(d.entity)
                if schiebe == net then abstellen() end
                local veh = lib.getClosestVehicle(GetEntityCoords(d.entity), 7.0, false)
                local ok, msg = lib.callback.await('ds_medical:server:trageVerstauen', false, net, veh and VehToNet(veh) or nil)
                notify(msg or (ok and 'Trage verstaut.' or 'Nicht möglich.'), ok and 'success' or 'error')
            end,
        },
    })
end

-- Item „Trage“ (zusammengeklappt) aufstellen und gleich schieben
exports('trage', function()
    if not imDienst() then return notify('Nur im Dienst.', 'error') end
    if schiebe or cache.vehicle or not trageModell then return end
    exports.ox_inventory:closeInventory()
    lib.requestModel(trageModell)
    local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.4, 0.0)
    local e = CreateObject(trageModell, c.x, c.y, c.z, true, true, false)
    SetModelAsNoLongerNeeded(trageModell)
    local bis = GetGameTimer() + 3000
    while not NetworkGetEntityIsNetworked(e) and GetGameTimer() < bis do Wait(50) end
    local net = ObjToNet(e)
    SetNetworkIdCanMigrate(net, true)
    local ok, err = lib.callback.await('ds_medical:server:trageAufstellen', false, net)
    if not ok then
        if DoesEntityExist(e) then DeleteEntity(e) end
        return notify(err or 'Nicht möglich.', 'error')
    end
    schieben(net)
end)

-- Ich liege auf einer Trage
AddStateBagChangeHandler('ds_aufTrage', ('player:%s'):format(cache.serverId), function(_, _, net)
    if not net then
        DetachEntity(cache.ped, true, false)
        StopAnimTask(cache.ped, Config.Trage.liegen.dict, Config.Trage.liegen.clip, 1.0)
        local c = GetOffsetFromEntityInWorldCoords(cache.ped, 1.0, 0.0, 0.0)
        SetEntityCoords(cache.ped, c.x, c.y, c.z, false, false, false, false)
        return
    end
    CreateThread(function()
        Wait(0)
        local p = Config.Trage.patient
        local hinweis = false
        while LocalPlayer.state.ds_aufTrage == net do
            local e = trageVon(net)
            if e then
                if not IsEntityAttachedToEntity(cache.ped, e) then
                    AttachEntityToEntity(cache.ped, e, 0, p.pos.x, p.pos.y, p.pos.z, p.rot.x, p.rot.y, p.rot.z, false, false, false, false, 2, true)
                end
                animSpielen(cache.ped, Config.Trage.liegen, 1)
            end
            local wach = not LocalPlayer.state.dead and not LocalPlayer.state.ds_cuffed
            if wach and not hinweis then lib.showTextUI('[G] Aufstehen', { icon = 'person' }) hinweis = true end
            if not wach and hinweis then lib.hideTextUI() hinweis = false end
            if wach and IsControlJustPressed(0, KEY_G) then TriggerServerEvent('ds_medical:server:aufstehen') end
            Wait(0)
        end
        if hinweis then lib.hideTextUI() end
    end)
end)

---------------------------------------------------------------------------
-- Testhilfe
---------------------------------------------------------------------------

RegisterNetEvent('ds_medical:client:testBewusstlos', function()
    if GetInvokingResource() then return end
    SetEntityHealth(cache.ped, 0)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if schiebe then
        local e = trageVon(schiebe)
        if e then DetachEntity(e, true, true) end
    end
    DetachEntity(cache.ped, true, false)
end)
