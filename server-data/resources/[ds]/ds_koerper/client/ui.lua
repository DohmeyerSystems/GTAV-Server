-- Körper-Ansicht (NUI): eigene Kleidung und Verletzungen, oder ein Patient (Erste Hilfe / Arzt).

local isOpen, patient = false, nil
local FEMALE = joaat('mp_f_freemode_01')
local MALE = joaat('mp_m_freemode_01')

local function notify(msg, kind)
    lib.notify({ title = 'Körper', description = msg, type = kind or 'inform', duration = 6000 })
end

local function geschlecht()
    local model = GetEntityModel(cache.ped)
    if model == FEMALE then return 'f' end
    if model == MALE then return 'm' end
end

local function kleidung()
    local g = geschlecht()
    if not g then return nil end
    local list = {}
    for _, s in ipairs(Config.Kleidung) do
        local an
        if s.prop then
            an = GetPedPropIndex(cache.ped, s.prop) >= 0
        else
            an = GetPedDrawableVariation(cache.ped, s.comp) ~= s.nackt[g]
        end
        list[#list + 1] = { key = s.key, label = s.label, gruppe = s.gruppe, an = an }
    end
    return list
end

local function vitals()
    local pd = exports.qbx_core:GetPlayerData() or {}
    local md = pd.metadata or {}
    local ped = cache.ped
    return {
        gesundheit = math.max(0, math.floor((GetEntityHealth(ped) - 100) / (GetEntityMaxHealth(ped) - 100) * 100)),
        weste = GetPedArmour(ped),
        hunger = math.floor(md.hunger or 100),
        durst = math.floor(md.thirst or 100),
    }
end

local function laden(target)
    return lib.callback.await('ds_koerper:server:ansicht', false, target)
end

local function senden(data, initial)
    SendNUIMessage({
        action = initial and 'open' or 'update',
        zustand = data.zustand, behandlungen = data.behandlungen, patient = data.patient, krankenhaus = data.krankenhaus,
        kleidung = not data.patient and kleidung() or nil,
        vitals = not data.patient and vitals() or nil,
        zonen = Config.Zonen, arten = Config.Arten, jetzt = GetCloudTimeAsInt(),
    })
end

local function open(target)
    if isOpen then return end
    local data = laden(target)
    if not data then return notify('Niemand in der Nähe.', 'error') end
    isOpen, patient = true, target
    SetNuiFocus(true, true)
    senden(data, true)
end

local function close()
    if not isOpen then return end
    isOpen, patient = false, nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function refresh()
    if not isOpen then return end
    local data = laden(patient)
    if data then senden(data, false) else close() end
end

RegisterNUICallback('close', function(_, cb) close() cb(true) end)

RegisterNUICallback('ausziehen', function(data, cb)
    cb(true)
    if patient then return end
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
    lib.progressBar({ duration = 1500, label = 'Ausziehen …', disable = { move = true, combat = true },
        anim = { dict = 'clothingshirt', clip = 'try_shirt_positive_d', flag = 49 } })
    local ok, msg = lib.callback.await('ds_koerper:server:ausziehen', false, data.key)
    if not ok then notify(msg or 'Nicht möglich.', 'error') end
    Wait(200)
    if isOpen then
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'show' })
        refresh()
    end
end)

RegisterNUICallback('behandeln', function(data, cb)
    cb(true)
    local b
    for _, x in ipairs(Config.Behandlungen) do if x.key == data.key then b = x break end end
    if not b then return end
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
    local done = lib.progressBar({ duration = b.dauer or 5000, label = ('%s …'):format(b.label), canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = patient and { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 1 } or { dict = 'clothingtie', clip = 'try_tie_neutral_a', flag = 49 } })
    if done then
        local ok, msg = lib.callback.await('ds_koerper:server:behandeln', false, patient, data.key, data.zone, data.index)
        notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
    end
    Wait(300)
    if isOpen then
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'show' })
        refresh()
    end
end)

-- Kleidung wurde geändert (vom Server bestätigt)
RegisterNetEvent('ds_koerper:client:kleidung', function(changes)
    if GetInvokingResource() then return end
    local ped = cache.ped
    for _, c in ipairs(changes or {}) do
        if c.prop then
            if c.drawable < 0 then ClearPedProp(ped, c.prop) else SetPedPropIndex(ped, c.prop, c.drawable, c.texture, true) end
        else
            SetPedComponentVariation(ped, c.comp, c.drawable, c.texture, 0)
        end
    end
end)

lib.addKeybind({ name = 'ds_koerper', description = 'Körper: Kleidung & Verletzungen', defaultKey = Config.Taste, onPressed = function()
    if isOpen then close() elseif not IsPauseMenuActive() then open() end
end })
RegisterCommand(Config.Befehl, function() open() end, false)

-- Andere Person untersuchen (Erste Hilfe für alle, Fachbehandlung für Personal)
exports.ox_target:addGlobalPlayer({
    {
        name = 'ds_koerper_untersuchen', icon = 'fa-solid fa-user-doctor', label = 'Untersuchen / Erste Hilfe', distance = 2.5,
        onSelect = function(data)
            open(GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity)))
        end,
    },
})

-- Notaufnahme (NPC) am Empfang, wenn kein Personal im Dienst ist
for _, k in ipairs(Config.Krankenhaeuser) do
    if k.empfang then
        local shown = false
        lib.points.new({
            coords = k.empfang.xyz, distance = 3.0,
            nearby = function(self)
                local show = self.currentDistance < 2.0 and not cache.vehicle
                if show and not shown then lib.showTextUI('[E] Notaufnahme', { icon = 'hospital' }) shown = true end
                if not show and shown then lib.hideTextUI() shown = false end
                if show and IsControlJustReleased(0, 38) then
                    CreateThread(function()
                        local ok, info = lib.callback.await('ds_koerper:server:notaufnahme', false)
                        if not ok then return notify(info, 'inform') end
                        local answer = lib.alertDialog({
                            header = 'Notaufnahme', centered = true, cancel = true,
                            content = ('Gerade ist kein Arzt der Stadt im Dienst. Der diensthabende Notaufnahme-Arzt behandelt dich (%d Verletzung(en)).\n\n**Kosten: $%d**'):format(info.anzahl, info.preis),
                            labels = { confirm = 'Behandeln lassen', cancel = 'Abbrechen' },
                        })
                        if answer ~= 'confirm' then return end
                        local done = lib.progressBar({ duration = info.dauer, label = 'Untersuchung und Behandlung …', canCancel = true,
                            disable = { move = true, car = true, combat = true }, anim = { scenario = 'WORLD_HUMAN_STAND_IMPATIENT' } })
                        if not done then return notify('Behandlung abgebrochen.', 'error') end
                        local fin, msg = lib.callback.await('ds_koerper:server:notaufnahmeFertig', false)
                        notify(msg, fin and 'success' or 'error')
                    end)
                end
            end,
            onExit = function() if shown then lib.hideTextUI() shown = false end end,
        })
    end
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then SetNuiFocus(false, false) end
end)

-- Medizin-Items im Inventar benutzen → Körper-Ansicht öffnen (dort Zone wählen und behandeln)
exports('oeffnen', function() CreateThread(function() open() end) end)

---------------------------------------------------------------------------
-- Körper-Panel im Inventar (ox_inventory, Override): Daten liefern und Aktionen ausführen
---------------------------------------------------------------------------

local function inventarRefresh() TriggerEvent('ds_koerper:client:inventarRefresh') end

exports('InventarDaten', function()
    local data = laden()
    if not data then return false end
    return {
        zustand = data.zustand, behandlungen = data.behandlungen, kleidung = kleidung(),
        zonen = Config.Zonen, arten = Config.Arten, jetzt = GetCloudTimeAsInt(),
    }
end)

AddEventHandler('ds_koerper:client:inventarAktion', function(data)
    if type(data) ~= 'table' then return end
    CreateThread(function()
        if data.typ == 'ausziehen' then
            lib.requestAnimDict('clothingshirt')
            TaskPlayAnim(cache.ped, 'clothingshirt', 'try_shirt_positive_d', 8.0, -8.0, 1500, 49, 0, false, false, false)
            local ok, msg = lib.callback.await('ds_koerper:server:ausziehen', false, data.key)
            if not ok then notify(msg or 'Nicht möglich.', 'error') end
        elseif data.typ == 'anziehen' then
            lib.requestAnimDict('clothingshirt')
            TaskPlayAnim(cache.ped, 'clothingshirt', 'try_shirt_positive_d', 8.0, -8.0, 1500, 49, 0, false, false, false)
            local ok, msg = lib.callback.await('ds_koerper:server:anziehenSlot', false, data.slot)
            if not ok then notify(msg or 'Nicht möglich.', 'error') end
        elseif data.typ == 'behandeln' or data.typ == 'itemAufZone' then
            local key, zone, index = data.key, data.zone, data.index
            if data.typ == 'itemAufZone' then
                -- passende Selbstbehandlung zum Item suchen und auf die erste passende Verletzung der Zone anwenden
                local liste = Zustand and Zustand.z and Zustand.z[zone] or {}
                for _, b in ipairs(Config.Behandlungen) do
                    if b.wer == 'selbst' and b.item == data.name then
                        if b.global then key, index = b.key, nil break end
                        for i, v in ipairs(liste) do
                            if b.arten[v.a] then key, index = b.key, i break end
                        end
                        if key then break end
                    end
                end
                if not key then return notify('Damit lässt sich hier nichts behandeln.', 'error') end
            end
            local b
            for _, x in ipairs(Config.Behandlungen) do if x.key == key then b = x break end end
            if not b then return end
            if lib.progressBar({ duration = b.dauer or 4000, label = ('%s …'):format(b.label), canCancel = true,
                disable = { move = true, car = true, combat = true }, anim = { dict = 'clothingtie', clip = 'try_tie_neutral_a', flag = 49 } }) then
                local ok, msg = lib.callback.await('ds_koerper:server:behandeln', false, nil, key, zone, index)
                notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
            end
        end
        Wait(300)
        inventarRefresh()
    end)
end)

AddStateBagChangeHandler('ds_koerper', ('player:%s'):format(cache.serverId), function() SetTimeout(100, inventarRefresh) end)
RegisterNetEvent('ds_koerper:client:kleidung', function() SetTimeout(200, inventarRefresh) end)
