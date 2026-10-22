-- Für alle Spieler: Reifen prüfen (Profil, Luftdruck), Ölstand/Kühlmittel und Batterie bei offener Haube prüfen,
-- Starthilfe geben, Fahrzeug waschen

local WHEELS = { wheel_lf = 'vorne links', wheel_rf = 'vorne rechts', wheel_lr = 'hinten links', wheel_rr = 'hinten rechts' }
local WHEEL_INDEX = { wheel_lf = 0, wheel_rf = 1, wheel_lr = 4, wheel_rr = 5 }

local function notify(msg, kind) Notify(msg, kind, 'Fahrzeug') end

local function komma(v, n) return (('%.' .. (n or 1) .. 'f'):format(v):gsub('%.', ',')) end

---Bauteil-Zustand laden (Statebag ds_teile, sonst beim Server anlegen lassen)
local function teile(veh)
    local t = Entity(veh).state.ds_teile
    if t then return t end
    if not NetworkGetEntityIsNetworked(veh) then return end
    return lib.callback.await('ds_mechaniker:server:laden', false, VehToNet(veh))
end

local function naechstesRad(veh)
    local pos, best, bestDist = GetEntityCoords(cache.ped), nil, 99.0
    for bone in pairs(WHEELS) do
        local idx = GetEntityBoneIndexByName(veh, bone)
        if idx ~= -1 then
            local d = #(pos - GetWorldPositionOfEntityBone(veh, idx))
            if d < bestDist then best, bestDist = bone, d end
        end
    end
    return best
end

local function reifenPruefen(veh)
    local t = teile(veh)
    if not t then return notify('Gerade nicht möglich.', 'error') end
    local bone = naechstesRad(veh)
    if not bone then return end
    local rp = GetWorldPositionOfEntityBone(veh, GetEntityBoneIndexByName(veh, bone))
    TaskTurnPedToFaceCoord(cache.ped, rp.x, rp.y, rp.z, 600)
    Wait(600)
    if not lib.progressBar({ duration = 3000, label = 'Profiltiefe und Luftdruck messen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 1 } }) then return end
    local wert = tonumber(t.reifen) or 100
    local platt = IsVehicleTyreBurst(veh, WHEEL_INDEX[bone] or 0, false)
    -- Neureifen 8 mm; gesetzliches Minimum 1,6 mm (empfohlen 3 mm)
    local profil = 1.0 + 7.0 * wert / 100
    local druck = platt and 0.0 or (wert < 25 and 1.7 or wert < 50 and 2.0 or 2.3) + math.random() * 0.15
    local urteil
    if platt then urteil = '❌ **Reifen platt** – Pannenhilfe/Reifenwechsel nötig.'
    elseif profil < 1.6 then urteil = '❌ **Unter dem gesetzlichen Minimum (1,6 mm)** – sofort tauschen, sonst Bußgeld und keine HU.'
    elseif profil < 3.0 then urteil = '⚠ Profil wird knapp – bald neue Reifen (Werkstatt).'
    else urteil = '✓ Reifen in Ordnung.' end
    if not platt and druck < 2.1 then urteil = urteil .. '\n\n⚠ Luftdruck zu niedrig (Soll 2,3–2,5 bar) – an der Tankstelle/Werkstatt auffüllen.' end
    lib.alertDialog({
        header = ('Reifen %s'):format(WHEELS[bone]), centered = true,
        content = ('Profiltiefe: **%s mm**\n\nLuftdruck: **%s bar**\n\n%s'):format(komma(platt and 0 or profil), komma(druck), urteil),
        labels = { confirm = 'OK' },
    })
end

local function haubeOffen(veh) return GetVehicleDoorAngleRatio(veh, 4) > 0.1 end

local function oelPruefen(veh)
    local t = teile(veh)
    if not t then return notify('Gerade nicht möglich.', 'error') end
    if not lib.progressBar({ duration = 4000, label = 'Messstab ziehen, abwischen, nochmal eintauchen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 } }) then return end
    local oel, kuehl = tonumber(t.oel) or 100, tonumber(t.kuehlung) or 100
    local stand, farbe
    if oel >= 70 then stand, farbe = '✓ zwischen MIN und MAX', 'goldgelb, klar'
    elseif oel >= 40 then stand, farbe = 'knapp über MIN', 'dunkelbraun'
    elseif oel >= 15 then stand, farbe = '⚠ an der MIN-Markierung', 'schwarz – Ölwechsel fällig'
    else stand, farbe = '❌ unter MIN – nicht weiterfahren!', 'schwarz und dünn' end
    local kStand = kuehl >= 60 and '✓ zwischen MIN und MAX' or kuehl >= 30 and '⚠ knapp – nachfüllen' or '❌ fast leer – Überhitzungsgefahr'
    lib.alertDialog({
        header = 'Motorraum', centered = true,
        content = ('**Motoröl (Messstab)**\nStand: %s\nFarbe: %s\n\n**Kühlmittel (Ausgleichsbehälter)**\nStand: %s\n\nÖlwechsel und Kühlsystem macht die Werkstatt.'):format(stand, farbe, kStand),
        labels = { confirm = 'Messstab zurück' },
    })
end

---------------------------------------------------------------------------
-- Waschen (Item Autoshampoo, Arbeitsschritte rund ums Fahrzeug)
---------------------------------------------------------------------------

local function waschen(veh)
    if exports.ox_inventory:Search('count', 'autoshampoo') < 1 then return notify('Du brauchst Autoshampoo (24/7).', 'error') end
    if GetVehicleDirtLevel(veh) < 0.5 then return notify('Das Fahrzeug ist schon sauber.', 'inform') end
    local netId = VehToNet(veh)
    local ok, err = lib.callback.await('ds_mechaniker:server:waschStart', false, netId)
    if not ok then return notify(err or 'Nicht möglich.', 'error') end
    local fertig = StarteArbeit(veh, 'waschen', { werkstatt = false })
    if not fertig then
        lib.callback.await('ds_mechaniker:server:arbeitAbbruch', false)
        return notify('Waschen abgebrochen.', 'inform')
    end
    local done, msg = lib.callback.await('ds_mechaniker:server:waschen', false, netId)
    notify(msg, done and 'success' or 'error')
end

---------------------------------------------------------------------------
-- Starthilfe (Item Starthilfekabel, zweites Fahrzeug mit laufendem Motor)
---------------------------------------------------------------------------

local function spenderFahrzeug(veh)
    local pos = GetEntityCoords(veh)
    for _, other in ipairs(GetGamePool('CVehicle')) do
        if other ~= veh and GetIsVehicleEngineRunning(other) and #(GetEntityCoords(other) - pos) < 9.0 and NetworkGetEntityIsNetworked(other) then return other end
    end
end

local function batterieWert(veh)
    local t = Entity(veh).state.ds_teile
    return t and tonumber(t.batterie) or 100
end

local function starthilfe(veh)
    local spender = spenderFahrzeug(veh)
    if not spender then return notify('Stell ein zweites Fahrzeug mit laufendem Motor daneben (max. 9 m).', 'error') end
    if not lib.progressBar({ duration = 12000, label = 'Starthilfekabel anklemmen: Rot an Plus, Schwarz an Masse – kurz laden …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 } }) then return end
    local ok, msg = lib.callback.await('ds_mechaniker:server:starthilfe', false, VehToNet(veh), VehToNet(spender))
    notify(msg, ok and 'success' or 'error')
end

local function batterieAnzeigen(veh)
    local b = batterieWert(veh)
    local text = b < Config.Batterie.startMin and '❌ leer – Starthilfe oder neue Batterie' or b < Config.Batterie.startSchwach and '⚠ schwach – Motor startet schlecht'
        or b < 50 and 'halb voll' or '✓ gut geladen'
    lib.alertDialog({ header = 'Batterie', centered = true, content = ('Ladung: **%d %%**\n\n%s'):format(math.floor(b), text), labels = { confirm = 'OK' } })
end

local optionen = {
    {
        name = 'ds_reifen_pruefen', icon = 'fa-solid fa-circle-dot', label = 'Reifen prüfen (Profil & Luftdruck)', distance = 1.8,
        bones = { 'wheel_lf', 'wheel_rf', 'wheel_lr', 'wheel_rr' },
        canInteract = function() return not cache.vehicle and not ArbeitAktiv() end,
        onSelect = function(data) CreateThread(function() reifenPruefen(data.entity) end) end,
    },
    {
        name = 'ds_oel_pruefen', icon = 'fa-solid fa-oil-can', label = 'Ölstand & Kühlmittel prüfen', distance = 2.0,
        offset = vec3(0.5, 1.0, 0.5),
        canInteract = function(entity)
            return not cache.vehicle and not ArbeitAktiv() and haubeOffen(entity) and not GetIsVehicleElectric(GetEntityModel(entity))
        end,
        onSelect = function(data) CreateThread(function() oelPruefen(data.entity) end) end,
    },
    {
        name = 'ds_starthilfe', icon = 'fa-solid fa-car-battery', label = 'Starthilfe geben', distance = 2.0,
        offset = vec3(0.5, 1.0, 0.5),
        canInteract = function(entity)
            return not cache.vehicle and not ArbeitAktiv() and haubeOffen(entity) and not GetIsVehicleEngineRunning(entity)
                and batterieWert(entity) < Config.Batterie.starthilfe and exports.ox_inventory:Search('count', 'starthilfekabel') > 0
        end,
        onSelect = function(data) CreateThread(function() starthilfe(data.entity) end) end,
    },
    {
        name = 'ds_batterie_pruefen', icon = 'fa-solid fa-car-battery', label = 'Batterie prüfen', distance = 2.0,
        offset = vec3(0.5, 1.0, 0.5),
        canInteract = function(entity) return not cache.vehicle and not ArbeitAktiv() and haubeOffen(entity) end,
        onSelect = function(data) batterieAnzeigen(data.entity) end,
    },
    {
        name = 'ds_waschen', icon = 'fa-solid fa-soap', label = 'Fahrzeug waschen', distance = 2.5,
        canInteract = function(entity)
            return not cache.vehicle and not ArbeitAktiv() and GetVehicleDirtLevel(entity) >= 0.5 and exports.ox_inventory:Search('count', 'autoshampoo') > 0
        end,
        onSelect = function(data) CreateThread(function() waschen(data.entity) end) end,
    },
}
exports.ox_target:addGlobalVehicle(optionen)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    exports.ox_target:removeGlobalVehicle({ 'ds_reifen_pruefen', 'ds_oel_pruefen', 'ds_waschen', 'ds_starthilfe', 'ds_batterie_pruefen' })
end)
