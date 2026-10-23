-- Drogen (Client): Pflanzen anzeigen und pflegen, Samen einpflanzen, Feinwaage (Abpacken), Straßenverkauf an Passanten

local P = Config.Pflanzen
local objekte = {} -- [id] = { obj, stufe }

local function istPolizei()
    local pd = exports.qbx_core:GetPlayerData()
    return pd and pd.job and pd.job.type == 'leo' and pd.job.onduty
end

local function pflanzeAktion(id, aktion)
    if aktion == 'giessen' or aktion == 'duengen' or aktion == 'ernten' or aktion == 'ausreissen' then
        if not lib.progressBar({ duration = aktion == 'ernten' and 8000 or 4000, label = ({ giessen = 'Gießen …', duengen = 'Düngen …', ernten = 'Ernten …', ausreissen = 'Ausreißen …' })[aktion],
            canCancel = true, disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base' } }) then return end
    end
    local ok, r = lib.callback.await('ds_krimi:server:pflanze', false, id, aktion)
    if aktion == 'info' and ok then
        return lib.alertDialog({ header = 'Cannabis-Pflanze', centered = true, content = ('Wachstum: **%d %%**%s\n\nWasser: **%d %%**%s\n\nDünger: %s'):format(
            r.wachstum, r.wachstum >= 100 and ' – erntereif' or (' – noch ca. %d Min.'):format(r.restMin), r.wasser,
            r.wasser <= 0 and (' – vertrocknet in %d Min.!'):format(math.max(0, P.vertrocknetMin - r.trocken)) or '', r.duenger and 'ja' or 'nein') })
    end
    Krimi.notify(r or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
end

local function zielOptionen(id)
    return {
        { name = 'ds_krimi_pf_info', icon = 'fa-solid fa-seedling', label = 'Pflanze ansehen', distance = 2.0, onSelect = function() pflanzeAktion(id, 'info') end },
        { name = 'ds_krimi_pf_giessen', icon = 'fa-solid fa-droplet', label = 'Gießen (Wasser)', distance = 2.0,
            canInteract = function() return (exports.ox_inventory:Search('count', P.wasserItem) or 0) > 0 end, onSelect = function() pflanzeAktion(id, 'giessen') end },
        { name = 'ds_krimi_pf_duengen', icon = 'fa-solid fa-flask', label = 'Düngen', distance = 2.0,
            canInteract = function() return (exports.ox_inventory:Search('count', 'duenger') or 0) > 0 end, onSelect = function() pflanzeAktion(id, 'duengen') end },
        { name = 'ds_krimi_pf_ernten', icon = 'fa-solid fa-scissors', label = 'Ernten', distance = 2.0,
            canInteract = function() local o = objekte[id] return o and o.reif end, onSelect = function() pflanzeAktion(id, 'ernten') end },
        { name = 'ds_krimi_pf_weg', icon = 'fa-solid fa-trash', label = 'Ausreißen / sicherstellen', distance = 2.0, onSelect = function()
            if lib.alertDialog({ header = istPolizei() and 'Pflanze sicherstellen?' or 'Pflanze ausreißen?', content = 'Die Pflanze ist danach weg.', cancel = true, centered = true }) == 'confirm' then
                pflanzeAktion(id, 'ausreissen')
            end
        end },
    }
end

local function objektWeg(id)
    local o = objekte[id]
    if o and DoesEntityExist(o.obj) then exports.ox_target:removeLocalEntity(o.obj) DeleteEntity(o.obj) end
    objekte[id] = nil
end

local function objektSetzen(p)
    local model = joaat(P.props[p.stufe] or P.props[1])
    if not IsModelInCdimage(model) or not pcall(lib.requestModel, model, 3000) then return end
    local obj = CreateObjectNoOffset(model, p.x, p.y, p.z - (p.stufe == 1 and 0.0 or 0.1), false, false, false)
    FreezeEntityPosition(obj, true)
    SetEntityAsMissionEntity(obj, true, true)
    SetModelAsNoLongerNeeded(model)
    exports.ox_target:addLocalEntity(obj, zielOptionen(p.id))
    objekte[p.id] = { obj = obj, stufe = p.stufe, reif = p.reif }
end

-- Nur Pflanzen in der Nähe als Objekte erzeugen
CreateThread(function()
    while true do
        local hier = GetEntityCoords(cache.ped)
        local da = {}
        for _, p in ipairs(GlobalState.ds_krimi_pflanzen or {}) do
            if #(hier - vec3(p.x, p.y, p.z)) < 120.0 then
                da[p.id] = true
                local o = objekte[p.id]
                if o and o.stufe ~= p.stufe then objektWeg(p.id) o = nil end
                if not o then objektSetzen(p) else o.reif = p.reif end
            end
        end
        for id in pairs(objekte) do if not da[id] then objektWeg(id) end end
        Wait(3000)
    end
end)

-- Samen einpflanzen (Item benutzen)
exports('samen', function()
    if cache.vehicle then return Krimi.notify('Steig erst aus.', 'error') end
    if GetInteriorFromEntity(cache.ped) ~= 0 then return Krimi.notify('Cannabis braucht Sonne – nur draußen pflanzen.', 'error') end
    local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 0.7, 0.0)
    local ok, z = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.0, false)
    if not ok or math.abs(z - (GetEntityCoords(cache.ped).z - 1.0)) > 1.2 then return Krimi.notify('Hier ist kein geeigneter Boden.', 'error') end
    if not lib.progressBar({ duration = 6000, label = 'Einpflanzen …', canCancel = true, disable = { move = true, car = true, combat = true },
        anim = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base' } }) then return end
    local ok2, msg = lib.callback.await('ds_krimi:server:pflanzen', false, { x = c.x, y = c.y, z = z })
    Krimi.notify(msg or (ok2 and 'Eingepflanzt.' or 'Nicht möglich.'), ok2 and 'success' or 'error')
end)

-- Feinwaage: abpacken
exports('feinwaage', function()
    local opts = {}
    for _, r in ipairs(Config.Abpacken) do
        local teile = {}
        for item, n in pairs(r.zutaten) do
            local it = exports.ox_inventory:Items(item)
            teile[#teile + 1] = ('%dx %s'):format(n, it and it.label or item)
        end
        opts[#opts + 1] = { title = r.label, description = table.concat(teile, ', '), icon = 'scale-balanced', onSelect = function()
            local i = lib.inputDialog(r.label, { { type = 'slider', label = 'Wie oft?', min = 1, max = r.max, default = 1 } })
            if not i then return end
            local ok, dauer = lib.callback.await('ds_krimi:server:abpackenStart', false, r.key, i[1])
            if not ok then return Krimi.notify(dauer or 'Nicht möglich.', 'error') end
            if not lib.progressBar({ duration = dauer, label = 'Abwiegen und abpacken …', canCancel = true, disable = { move = true, car = true, combat = true },
                anim = { dict = 'anim@amb@business@weed@weed_sorting_seated@', clip = 'sorter_right_sort_v3_sorter02' } }) then
                lib.callback.await('ds_krimi:server:abpackenFertig', false) -- verfällt (Mindestzeit nicht erreicht)
                return Krimi.notify('Abgebrochen.', 'inform')
            end
            local ok2, msg = lib.callback.await('ds_krimi:server:abpackenFertig', false)
            Krimi.notify(msg or (ok2 and 'Fertig.' or 'Nicht möglich.'), ok2 and 'success' or 'error')
        end }
    end
    lib.registerContext({ id = 'ds_krimi_waage', title = 'Feinwaage', options = opts })
    lib.showContext('ds_krimi_waage')
end)

---------------------------------------------------------------------------
-- Straßenverkauf: Target-Auge an Passanten
---------------------------------------------------------------------------

local gefragt = {} -- [ped] = true (jede Person nur einmal)
local DROGEN = {}
for item in pairs(Config.Verkauf.preise) do DROGEN[#DROGEN + 1] = item end

local function hatDrogen()
    for _, item in ipairs(DROGEN) do if (exports.ox_inventory:Search('count', item) or 0) > 0 then return true end end
end

exports.ox_target:addGlobalPed({ {
    name = 'ds_krimi_verkauf', icon = 'fa-solid fa-cannabis', label = 'Etwas anbieten', distance = 2.0,
    canInteract = function(ped)
        return not IsPedAPlayer(ped) and not IsPedDeadOrDying(ped, true) and not IsPedInAnyVehicle(ped, false) and not gefragt[ped]
            and not cache.vehicle and not IsEntityAMissionEntity(ped) and GetPedType(ped) ~= 28 and hatDrogen()
    end,
    onSelect = function(d)
        local ped = d.entity
        gefragt[ped] = true
        ClearPedTasks(ped)
        TaskTurnPedToFaceEntity(ped, cache.ped, 1500)
        TaskTurnPedToFaceEntity(cache.ped, ped, 1500)
        Wait(1500)
        local net = NetworkGetEntityIsNetworked(ped) and NetworkGetNetworkIdFromEntity(ped) or 0
        local ok, ergebnis, info = lib.callback.await('ds_krimi:server:verkaufen', false, net)
        if not ok then
            gefragt[ped] = nil
            return Krimi.notify(ergebnis or 'Nicht möglich.', 'error')
        end
        if ergebnis == 'kauf' then
            Krimi.anim('mp_common', 'givetake1_a', 48)
            if pcall(lib.requestAnimDict, 'mp_common', 2000) then TaskPlayAnim(ped, 'mp_common', 'givetake1_b', 3.0, 3.0, 1500, 48, 0, false, false, false) end
            Krimi.notify(('Verkauft: %dx %s für $%d Schwarzgeld.'):format(info.menge, info.label, info.preis), 'success')
            Wait(1800)
            TaskWanderStandard(ped, 10.0, 10)
        elseif ergebnis == 'polizei' then
            Krimi.notify('„Spinnst du? Ich ruf die Polizei!“', 'error')
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
            SetTimeout(12000, function() if DoesEntityExist(ped) then ClearPedTasks(ped) TaskWanderStandard(ped, 10.0, 10) end end)
        else
            Krimi.notify('„Kein Interesse.“', 'inform')
            TaskWanderStandard(ped, 10.0, 10)
        end
    end,
} })

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(objekte) do objektWeg(id) end
    exports.ox_target:removeGlobalPed('ds_krimi_verkauf')
end)
