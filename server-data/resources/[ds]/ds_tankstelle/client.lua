-- Zapfsäule: wird von ox_fuel aufgerufen ([E] an der Säule mit Fahrzeug daneben).
-- Sorte wählen → Bezahlart → zapfen mit Live-Anzeige → [E] beenden → Bezahlung.

local fueling = false
local DIESEL = {}
for _, m in ipairs(Config.DieselModelle) do DIESEL[joaat(m)] = true end

local function notify(msg, kind)
    lib.notify({ title = 'Tankstelle', description = msg, type = kind or 'inform', duration = 6000 })
end

local function fuelArt(veh)
    local model = GetEntityModel(veh)
    if GetIsVehicleElectric(model) then return 'strom' end
    if Config.DieselKlassen[GetVehicleClass(veh)] or DIESEL[model] then return 'diesel' end
    return 'benzin'
end

local function preisText(sorte)
    return ('%s $/%s'):format(('%.2f'):format(sorte.preis):gsub('%.', ','), sorte.einheit)
end

local function zapfen(veh, sortKey, zahlung)
    local art = fuelArt(veh)
    local ok, data = lib.callback.await('ds_tankstelle:server:start', false, VehToNet(veh), sortKey, GetVehicleClass(veh), zahlung, art)
    if not ok then return notify(data or 'Gerade nicht möglich.', 'error') end

    fueling = true
    SendNUIMessage({ action = 'open', label = data.label, preis = data.preis, einheit = data.einheit, zahlung = zahlung })
    TaskTurnPedToFaceEntity(cache.ped, veh, 1000)
    Wait(1000)

    lib.requestAnimDict('timetable@gardener@filling_can')
    TaskPlayAnim(cache.ped, 'timetable@gardener@filling_can', 'gar_ig_5_filling_can', 2.0, 8.0, -1, 50, 0, false, false, false)
    local hash = lib.requestModel('prop_cs_fuel_nozle')
    local c = GetEntityCoords(cache.ped)
    local nozzle = CreateObject(hash, c.x, c.y, c.z, true, true, false)
    AttachEntityToEntity(nozzle, cache.ped, GetPedBoneIndex(cache.ped, 18905), 0.1, 0.02, 0.02, 90.0, 40.0, 170.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)

    lib.showTextUI('[E] Zapfen beenden', { icon = data.einheit == 'kWh' and 'charging-station' or 'gas-pump' })
    local rate = Config.Rate[data.einheit] or 0.6
    local menge, last = 0.0, GetGameTimer()
    Wait(300)
    while true do
        Wait(0)
        local now = GetGameTimer()
        menge = math.min(data.max, menge + rate * (now - last) / 1000)
        last = now
        SendNUIMessage({ action = 'update', menge = menge })
        if menge >= data.max - 0.001 then break end
        if IsControlJustReleased(0, 38) or IsControlJustReleased(0, 73) then break end
        if #(GetEntityCoords(cache.ped) - GetEntityCoords(veh)) > 5.0 or IsPedRagdoll(cache.ped) or cache.vehicle then break end
    end

    lib.hideTextUI()
    ClearPedTasks(cache.ped)
    if DoesEntityExist(nozzle) then DeleteEntity(nozzle) end

    local done, preis, gezapft = lib.callback.await('ds_tankstelle:server:ende', false, menge)
    if done and preis > 0 then
        SendNUIMessage({ action = 'paid', menge = gezapft, preis = preis })
        notify(('%s %s %s getankt – $%d %s bezahlt.'):format(('%.2f'):format(gezapft):gsub('%.', ','), data.einheit, data.label, preis,
            zahlung == 'bar' and 'bar' or 'mit Karte'), 'success')
        PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    else
        SendNUIMessage({ action = 'close' })
        if not done then notify(preis or 'Bezahlung fehlgeschlagen.', 'error') end
    end
    fueling = false
end

local function waehleZahlung(veh, sortKey)
    local sorte = Config.Sorten[sortKey]
    lib.registerContext({
        id = 'ds_tankstelle_zahlung', title = ('%s · %s'):format(sorte.label, preisText(sorte)), menu = 'ds_tankstelle',
        options = {
            { title = 'Karte an der Säule', description = 'Wird vom Bankkonto abgebucht', icon = 'credit-card', onSelect = function() zapfen(veh, sortKey, 'karte') end },
            { title = 'Bar bezahlen', description = 'Bargeld am Bezahlautomaten', icon = 'money-bill', onSelect = function() zapfen(veh, sortKey, 'bar') end },
        },
    })
    lib.showContext('ds_tankstelle_zahlung')
end

AddEventHandler('ds_tankstelle:client:zapfen', function(veh)
    if fueling or not veh or veh == 0 or not DoesEntityExist(veh) then return end
    if not NetworkGetEntityIsNetworked(veh) then return end
    local art = fuelArt(veh)
    local keys = art == 'strom' and { 'strom' } or { 'e10', 'superplus', 'diesel' }
    local options = {}
    for _, key in ipairs(keys) do
        local sorte = Config.Sorten[key]
        options[#options + 1] = {
            title = sorte.label, description = preisText(sorte),
            icon = key == 'strom' and 'charging-station' or 'gas-pump', arrow = true,
            onSelect = function() waehleZahlung(veh, key) end,
        }
    end
    options[#options + 1] = {
        title = 'Hinweis', icon = 'circle-info', readOnly = true,
        description = art == 'strom' and 'Elektroauto: nur Schnellladen.' or 'Achte auf den richtigen Kraftstoff (steht am Tankdeckel). Falsch getankt = Motorschaden.',
    }
    lib.registerContext({ id = 'ds_tankstelle', title = 'Zapfsäule', options = options })
    lib.showContext('ds_tankstelle')
end)

-- Fehlbetankung: Motor stottert und nimmt Schaden, bis ein Mechaniker den Tank abpumpt
CreateThread(function()
    local warned = {}
    while true do
        local veh = cache.vehicle
        if veh and cache.seat == -1 and Entity(veh).state.ds_fehlbetankung and GetIsVehicleEngineRunning(veh) then
            local engine = GetVehicleEngineHealth(veh)
            if engine > 0 then SetVehicleEngineHealth(veh, math.max(0.0, engine - Config.Fehlbetankung.schaden)) end
            if not warned[veh] then
                warned[veh] = true
                notify('Der Motor stottert – falscher Kraftstoff! Motor aus und Pannenhilfe rufen (/pannenhilfe).', 'error')
            end
            Wait(1000)
        else
            Wait(2000)
        end
    end
end)

---------------------------------------------------------------------------
-- Kraftstoffsorte erkennen: Aufkleber in der Tankklappe (alle) und Diagnose (Mechaniker)
---------------------------------------------------------------------------

local ART_TEXT = {
    benzin = { sorte = 'Benzin – Super E10 oder Super Plus', warnung = 'Kein Diesel tanken!', icon = 'gas-pump' },
    diesel = { sorte = 'Diesel', warnung = 'Kein Benzin tanken!', icon = 'gas-pump' },
    strom = { sorte = 'Elektro – Ladeanschluss (Schnellladen)', warnung = 'Nur an der Ladesäule laden.', icon = 'charging-station' },
}

---Kraftstoffart, Tankgröße und Füllstand eines Fahrzeugs
---@return { art: string, sorte: string, warnung: string, tank: number, einheit: string, stand: number }?
local function kraftstoffInfo(veh)
    if not veh or not DoesEntityExist(veh) then return end
    local art = fuelArt(veh)
    local tank = art == 'strom' and Config.Akku or (Config.Tank[GetVehicleClass(veh)] or 60)
    if tank <= 0 then return end
    local stand = Entity(veh).state.fuel or GetVehicleFuelLevel(veh)
    return { art = art, sorte = ART_TEXT[art].sorte, warnung = ART_TEXT[art].warnung, tank = tank, einheit = art == 'strom' and 'kWh' or 'L',
        stand = math.floor(math.max(0, math.min(100, stand or 0)) + 0.5) }
end
exports('KraftstoffInfo', kraftstoffInfo)

local function tankklappe(veh)
    local info = kraftstoffInfo(veh)
    if not info then return notify('Dieses Fahrzeug hat keinen Tank.', 'inform') end
    local bone = GetEntityBoneIndexByName(veh, 'petrolcap')
    local p = bone ~= -1 and GetWorldPositionOfEntityBone(veh, bone) or GetEntityCoords(veh)
    TaskTurnPedToFaceCoord(cache.ped, p.x, p.y, p.z, 600)
    Wait(600)
    if not lib.progressBar({ duration = 1200, label = info.art == 'strom' and 'Ladeklappe öffnen …' or 'Tankklappe öffnen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 49 } }) then return end
    lib.alertDialog({
        header = info.art == 'strom' and 'Ladeklappe' or 'Aufkleber in der Tankklappe', centered = true,
        content = ('**%s**\n\n%s: %d %s\n\n⚠ %s'):format(info.sorte, info.art == 'strom' and 'Akku' or 'Tankinhalt', info.tank, info.einheit, info.warnung),
        labels = { confirm = 'Klappe schließen' },
    })
end

exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_tankklappe', icon = 'fa-solid fa-gas-pump', label = 'Tankklappe ansehen (Kraftstoffsorte)', distance = 2.5,
        canInteract = function(entity) return not cache.vehicle and not fueling and kraftstoffInfo(entity) ~= nil end,
        onSelect = function(data) CreateThread(function() tankklappe(data.entity) end) end,
    },
})

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then exports.ox_target:removeGlobalVehicle({ 'ds_tankklappe' }) end
end)
