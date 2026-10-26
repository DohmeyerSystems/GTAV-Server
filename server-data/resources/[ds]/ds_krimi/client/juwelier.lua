-- Juwelierraub (Client): Vitrinen einschlagen, Glassplitter, Alarmsirene, Schmuck beim Hehler verkaufen

local J = Config.Juwelier
local zonen = {}
local swaps = {} -- getauschte Vitrinen-Modelle (Original-Vangelico): [schluessel] = { x, y, z, von, nach }

-- Original-Vitrinen von GTA (heile → zerbrochen). Bei Juwelier-Maps mit eigenen Modellen passiert hier einfach nichts.
local VITRINEN = {
    { `des_jewel_cab_start`, `des_jewel_cab_end` },
    { `des_jewel_cab2_start`, `des_jewel_cab2_end` },
    { `des_jewel_cab3_start`, `des_jewel_cab3_end` },
    { `des_jewel_cab4_start`, `des_jewel_cab4_end` },
}

local function zustand(i) return ((GlobalState.ds_krimi_juweliere or {})[i]) or { geleert = {} } end

local function bewaffnet() return GetSelectedPedWeapon(cache.ped) ~= `WEAPON_UNARMED` end

local function zerbrechen(v, an)
    local k = ('%.1f:%.1f'):format(v.x, v.y)
    if an and not swaps[k] then
        swaps[k] = true
        for _, m in ipairs(VITRINEN) do CreateModelSwap(v.x, v.y, v.z, 1.2, m[1], m[2], false) end
    elseif not an and swaps[k] then
        swaps[k] = nil
        for _, m in ipairs(VITRINEN) do RemoveModelSwap(v.x, v.y, v.z, 1.2, m[1], m[2], false) end
    end
end

local function splitter(v)
    if not pcall(lib.requestNamedPtfxAsset, 'scr_jewelheist', 2000) then return end
    UseParticleFxAsset('scr_jewelheist')
    StartParticleFxNonLoopedAtCoord('scr_jewel_cab_smash', v.x, v.y, v.z, 0.0, 0.0, 0.0, 1.0, false, false, false)
end

local function einschlagen(i, vi, v)
    if not bewaffnet() then return Krimi.notify('Mit bloßen Händen bekommst du das Panzerglas nicht kaputt.', 'error') end
    local ok, dauer = lib.callback.await('ds_krimi:server:vitrineStart', false, i, vi)
    if not ok then return Krimi.notify(dauer or 'Nicht möglich.', 'error') end
    SetEntityHeading(cache.ped, v.w or GetEntityHeading(cache.ped))
    SetTimeout(900, function() splitter(v) end)
    local fertig = lib.progressBar({ duration = dauer, label = 'Vitrine ausräumen …', canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = { dict = 'missheist_jewel', clip = 'smash_case', flag = 1 } })
    ClearPedTasks(cache.ped)
    local ok2, beute = lib.callback.await('ds_krimi:server:vitrineEnde', false, not fertig)
    if not ok2 then return Krimi.notify(beute or 'Abgebrochen.', 'error') end
    Krimi.notify(#beute > 0 and ('Eingesteckt: %s'):format(table.concat(beute, ', ')) or 'Die Vitrine war fast leer.', #beute > 0 and 'success' or 'inform')
end

local function bauen()
    for _, id in ipairs(zonen) do exports.ox_target:removeZone(id) end
    zonen = {}
    for i, l in ipairs((GlobalState.ds_krimi_orte or {}).juweliere or {}) do
        for vi, v in ipairs(l.beute or {}) do
            zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(v.x, v.y, v.z), radius = 0.9, options = { {
                name = 'ds_krimi_vitrine', icon = 'fa-solid fa-gem', label = 'Vitrine einschlagen', distance = 1.8,
                canInteract = function() return not cache.vehicle and bewaffnet() and not zustand(i).geleert[vi] and not zustand(i).geleert[tostring(vi)] end,
                onSelect = function() einschlagen(i, vi, v) end,
            } } })
        end
    end
end

-- Zustand: zerbrochene Vitrinen anzeigen, Alarmsirene in der Nähe
local alarmAn = false
local function aktualisieren()
    local hier = GetEntityCoords(cache.ped)
    local jetzt = GetCloudTimeAsInt()
    local sirene = false
    for i, l in ipairs((GlobalState.ds_krimi_orte or {}).juweliere or {}) do
        local s = zustand(i)
        for vi, v in ipairs(l.beute or {}) do zerbrechen(v, s.geleert[vi] or s.geleert[tostring(vi)]) end
        if (s.alarmBis or 0) > jetzt and #(hier - vec3(l.x, l.y, l.z)) < 120.0 then sirene = true end
    end
    if sirene and not alarmAn then
        CreateThread(function()
            local t = GetGameTimer()
            while not PrepareAlarm('JEWEL_STORE_HEIST_ALARMS') and GetGameTimer() - t < 3000 do Wait(100) end
            StartAlarm('JEWEL_STORE_HEIST_ALARMS', false)
        end)
        alarmAn = true
    elseif not sirene and alarmAn then
        StopAlarm('JEWEL_STORE_HEIST_ALARMS', true)
        alarmAn = false
    end
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    bauen()
    while true do
        aktualisieren()
        Wait(2000)
    end
end)
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(300, bauen) end)
AddStateBagChangeHandler('ds_krimi_juweliere', 'global', function() SetTimeout(100, aktualisieren) end)

---------------------------------------------------------------------------
-- Schmuck beim Hehler verkaufen (Option am Hehler, siehe client/raub.lua)
---------------------------------------------------------------------------

function SchmuckDabei()
    for item in pairs(J.ankauf) do
        if (exports.ox_inventory:Search('count', item) or 0) > 0 then return true end
    end
    return false
end

function SchmuckVerkaufen()
    local l = lib.callback.await('ds_krimi:server:schmuckAngebot', false)
    if not l or #l == 0 then return Krimi.notify('„Zeig mir erst mal was.“', 'inform') end
    local zeilen = {}
    for _, e in ipairs(l) do zeilen[#zeilen + 1] = ('%dx %s ($%d–%d je Stück)'):format(e.n, e.label, e.von, e.bis) end
    if lib.alertDialog({ header = '„Lass mal sehen …“', centered = true, cancel = true,
        content = table.concat(zeilen, '  \n') .. '\n\nEr zahlt in Schwarzgeld, je nach Zustand.' }) ~= 'confirm' then return end
    local ok, summe, stueck = lib.callback.await('ds_krimi:server:schmuckVerkaufen', false)
    if not ok then return Krimi.notify(summe or 'Nicht möglich.', 'error') end
    Krimi.notify(('„Abgemacht.“ %d Stück für $%d Schwarzgeld.'):format(stueck, summe), 'success')
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, id in ipairs(zonen) do exports.ox_target:removeZone(id) end
    for i, l in ipairs((GlobalState.ds_krimi_orte or {}).juweliere or {}) do
        for _, v in ipairs(l.beute or {}) do zerbrechen(v, false) end
    end
    if alarmAn then StopAlarm('JEWEL_STORE_HEIST_ALARMS', true) end
end)
