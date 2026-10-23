-- Bankraub (Client): Panel hacken, Tresortür öffnen/schließen (für alle), Schließfächer aufbohren

local B = Config.Bank
local zonen = {}
local tueren = {} -- [i] = { obj, heading } (Original-Ausrichtung)

local function hacken()
    if GetResourceState('mhacking') == 'started' then
        local p = promise.new()
        TriggerEvent('mhacking:show')
        TriggerEvent('mhacking:start', B.hack.bloecke, B.hack.sekunden, function(erfolg)
            TriggerEvent('mhacking:hide')
            p:resolve(erfolg == true)
        end)
        return Citizen.Await(p)
    end
    return lib.skillCheck({ 'medium', 'medium', 'hard', 'hard', 'hard' }, { '1', '2', '3', '4' })
end

local function bankHack(i)
    local ok, msg = lib.callback.await('ds_krimi:server:bankHackStart', false, i)
    if not ok then return Krimi.notify(msg or 'Nicht möglich.', 'error') end
    Krimi.anim('anim@heists@prison_heiststation@cop_reactions', 'cop_b_idle', 1)
    local erfolg = hacken()
    ClearPedTasks(cache.ped)
    local ok2, r = lib.callback.await('ds_krimi:server:bankHackEnde', false, i, erfolg)
    if not ok2 then return Krimi.notify(r or 'Fehlgeschlagen.', 'error') end
    Krimi.notify(('Zugriff erteilt. Das Zeitschloss gibt die Tresortür in %d Sekunden frei.'):format(r), 'success')
end

local function fachBohren(i, f)
    local ok, dauer = lib.callback.await('ds_krimi:server:bankFachStart', false, i, f)
    if not ok then return Krimi.notify(dauer or 'Nicht möglich.', 'error') end
    local fertig = lib.progressBar({ duration = dauer, label = 'Schließfach aufbohren …', canCancel = true, disable = { move = true, car = true, combat = true },
        anim = { dict = 'anim@heists@fleeca_bank@drilling', clip = 'drill_straight_idle' } })
    local ok2, r = lib.callback.await('ds_krimi:server:bankFachEnde', false, not fertig)
    Krimi.notify(ok2 and ('$%d Schwarzgeld aus dem Schließfach.'):format(r) or (r or 'Abgebrochen.'), ok2 and 'success' or 'error')
end

local function tuerSuchen(b)
    for _, m in ipairs(B.tuerModelle) do
        local obj = GetClosestObjectOfType(b.x, b.y, b.z, 8.0, joaat(m), false, false, false)
        if obj ~= 0 then return obj end
    end
end

---Tresortür passend zum Zustand drehen (offen = gedreht)
local function tuerSetzen(i, b, offen)
    local t = tueren[i]
    if not t or not DoesEntityExist(t.obj) then
        local obj = tuerSuchen(b)
        if not obj then return end
        t = { obj = obj, heading = GetEntityHeading(obj) }
        tueren[i] = t
    end
    local ziel = offen and (t.heading + B.tuerWinkel) or t.heading
    local jetzt = GetEntityHeading(t.obj)
    if math.abs(((ziel - jetzt + 540) % 360) - 180) < 1.0 then return end
    CreateThread(function()
        for s = 1, 60 do
            SetEntityHeading(t.obj, jetzt + (((ziel - jetzt + 540) % 360) - 180) * s / 60)
            Wait(33)
        end
    end)
end

local function bauen()
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    zonen = {}
    local orte = GlobalState.ds_krimi_orte or {}
    for i, b in ipairs(orte.banken or {}) do
        zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(b.x, b.y, b.z), radius = 0.8, options = { {
            name = 'ds_krimi_bank_' .. i, icon = 'fa-solid fa-laptop-code', label = 'Sicherheitssystem hacken', distance = 1.8,
            canInteract = function()
                local s = (GlobalState.ds_krimi_banken or {})[i]
                return (not s or s.status == 'zu') and (exports.ox_inventory:Search('count', 'hackgeraet') or 0) > 0
            end,
            onSelect = function() bankHack(i) end,
        } } })
        for f, fach in ipairs(b.beute or {}) do
            zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(fach.x, fach.y, fach.z), radius = 0.7, options = { {
                name = ('ds_krimi_fach_%d_%d'):format(i, f), icon = 'fa-solid fa-box', label = 'Schließfach aufbohren', distance = 1.8,
                canInteract = function()
                    local s = (GlobalState.ds_krimi_banken or {})[i]
                    return s and s.status == 'offen' and not (s.geleert or {})[f] and (exports.ox_inventory:Search('count', 'bohrer') or 0) > 0
                end,
                onSelect = function() fachBohren(i, f) end,
            } } })
        end
    end
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    bauen()
end)
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(300, bauen) end)

-- Tresortüren aller Banken in der Nähe dem Zustand anpassen
CreateThread(function()
    while true do
        local hier = GetEntityCoords(cache.ped)
        local banken = GlobalState.ds_krimi_banken or {}
        for i, b in ipairs((GlobalState.ds_krimi_orte or {}).banken or {}) do
            if #(hier - vec3(b.x, b.y, b.z)) < 80.0 then
                local s = banken[i]
                tuerSetzen(i, b, s and s.status == 'offen')
            else
                tueren[i] = nil
            end
        end
        Wait(1500)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    for _, t in pairs(tueren) do if DoesEntityExist(t.obj) then SetEntityHeading(t.obj, t.heading) end end
end)
