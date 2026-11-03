-- Ladenraub (Kasse mit Waffe, Tresor mit Bohrmaschine) und Fahrzeug-Hehler (Client)

local L = Config.Laden

local function raub(art, entity)
    local c = GetEntityCoords(entity)
    local ok, dauer = lib.callback.await('ds_krimi:server:raubStart', false, art, { x = c.x, y = c.y, z = c.z })
    if not ok then return Krimi.notify(dauer or 'Nicht möglich.', 'error') end
    TaskTurnPedToFaceEntity(cache.ped, entity, 800)
    Wait(800)
    local geschafft = true
    if art == 'tresor' then
        -- Bohrer ansetzen: nicht überhitzen lassen
        Krimi.anim('anim@heists@fleeca_bank@drilling', 'drill_straight_idle', 1)
        geschafft = lib.skillCheck({ 'easy', 'medium', 'medium', 'hard' }, { 'e' })
    end
    local fertig = geschafft and lib.progressBar({ duration = dauer, label = art == 'kasse' and 'Kasse leeren …' or 'Tresor aufbohren …', canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = art == 'kasse' and { dict = 'oddjobs@shop_robbery@rob_till', clip = 'loop' } or { dict = 'anim@heists@fleeca_bank@drilling', clip = 'drill_straight_idle' } })
    ClearPedTasks(cache.ped)
    local ok2, beute = lib.callback.await('ds_krimi:server:raubEnde', false, not fertig)
    if not geschafft then return Krimi.notify('Der Bohrer ist heißgelaufen – der Tresor bleibt zu.', 'error') end
    Krimi.notify(ok2 and ('$%d Schwarzgeld erbeutet. Weg hier!'):format(beute) or (beute or 'Abgebrochen.'), ok2 and 'success' or 'error')
end

exports.ox_target:addModel(L.kassen, { {
    name = 'ds_krimi_kasse', icon = 'fa-solid fa-cash-register', label = 'Kasse ausrauben', distance = 1.6,
    canInteract = function() return not cache.vehicle and IsPedArmed(cache.ped, 4) end,
    onSelect = function(d) raub('kasse', d.entity) end,
} })

exports.ox_target:addModel(L.tresore, { {
    name = 'ds_krimi_tresor', icon = 'fa-solid fa-vault', label = 'Tresor aufbohren', distance = 1.6,
    canInteract = function() return not cache.vehicle and (exports.ox_inventory:Search('count', 'bohrer') or 0) > 0 end,
    onSelect = function(d) raub('tresor', d.entity) end,
} })

---------------------------------------------------------------------------
-- Hehler
---------------------------------------------------------------------------

local hehlerPeds, auftrag = {}, nil

local function auftragZeigen(a)
    auftrag = a
    SetNewWaypoint(a.x + 0.0, a.y + 0.0)
    lib.alertDialog({ header = '„Ich brauch einen …“', centered = true, content = ('**%s**\n\nBring ihn hierher (Wegpunkt gesetzt). Du hast %d Minuten. Für einen sauberen Wagen gibt es bis zu **$%d** Schwarzgeld – je kaputter, desto weniger.\n\nNur Wagen von der Straße – nichts mit Halter.'):format(
        a.label, a.rest or Config.Hehler.minuten, a.wert) })
end

local function hehlerReden(index)
    local meiner = lib.callback.await('ds_krimi:server:hehlerMeiner', false)
    if meiner then
        auftrag = meiner
        return Krimi.notify(('„Wo bleibt mein %s?“'):format(meiner.label), 'inform')
    end
    local ok, a = lib.callback.await('ds_krimi:server:hehlerAuftrag', false, index)
    if not ok then return Krimi.notify(a or 'Nicht möglich.', 'error') end
    auftragZeigen(a)
end

local function hehlerBauen()
    for _, p in ipairs(hehlerPeds) do if DoesEntityExist(p) then exports.ox_target:removeLocalEntity(p) DeleteEntity(p) end end
    hehlerPeds = {}
    local orte = (GlobalState.ds_krimi_orte or {}).hehler or {}
    if #orte == 0 then return end
    local model = joaat(Config.Hehler.ped)
    if not pcall(lib.requestModel, model, 5000) then return end
    for i, o in ipairs(orte) do
        local ped = CreatePed(4, model, o.x, o.y, o.z - 1.0, o.w or 0.0, false, true)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
        exports.ox_target:addLocalEntity(ped, {
            { name = 'ds_krimi_hehler', icon = 'fa-solid fa-car-side', label = 'Mit dem Hehler sprechen', distance = 2.5, onSelect = function() hehlerReden(i) end },
            { name = 'ds_krimi_hehler_schmuck', icon = 'fa-solid fa-gem', label = 'Schmuck und Diebesgut anbieten', distance = 2.5,
                canInteract = function() return SchmuckDabei and SchmuckDabei() end, onSelect = function() SchmuckVerkaufen() end },
        })
        hehlerPeds[#hehlerPeds + 1] = ped
    end
    SetModelAsNoLongerNeeded(model)
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    hehlerBauen()
    auftrag = lib.callback.await('ds_krimi:server:hehlerMeiner', false)
end)
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(300, hehlerBauen) end)

-- Abliefern: im gesuchten Fahrzeug an der Abgabe [E]
CreateThread(function()
    local gezeigt = false
    while true do
        local warten = 1000
        local zeigen = false
        if auftrag and cache.vehicle then
            local o = ((GlobalState.ds_krimi_orte or {}).hehler or {})[auftrag.abgabe]
            if o and #(GetEntityCoords(cache.ped) - vec3(o.x, o.y, o.z)) < 15.0 then
                warten, zeigen = 0, true
                if IsControlJustPressed(0, 38) then
                    local ok, geld, zustand = lib.callback.await('ds_krimi:server:hehlerAbliefern', false, auftrag.abgabe)
                    if ok then
                        auftrag = nil
                        Krimi.notify(('„Sauber.“ $%d Schwarzgeld (Zustand %d %%).'):format(geld, zustand), 'success')
                    else
                        Krimi.notify(geld or 'Nicht möglich.', 'error')
                    end
                end
            end
        end
        if zeigen ~= gezeigt then
            if zeigen then lib.showTextUI(('[E] %s abliefern'):format(auftrag.label), { icon = 'car-side' }) else lib.hideTextUI() end
            gezeigt = zeigen
        end
        Wait(warten)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, p in ipairs(hehlerPeds) do if DoesEntityExist(p) then DeleteEntity(p) end end
    exports.ox_target:removeModel(L.kassen, 'ds_krimi_kasse')
    exports.ox_target:removeModel(L.tresore, 'ds_krimi_tresor')
end)
