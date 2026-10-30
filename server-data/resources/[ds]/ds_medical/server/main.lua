-- Logs: Konsole + Discord über ds_logs (falls gestartet)
local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

-- Zustand wird im Charakter gespeichert (überlebt Relog -> kein "Combat Logging"):
--   metadata.isdead       = true/false   (Standardfeld von qbx_core)
--   metadata.ds_downedAt  = os.time() beim Bewusstlos-Werden
-- Zusätzlich State Bags für andere Resources:
--   isDead (qbx_core: kein Hunger-Schaden), dead (ox_inventory: Inventar gesperrt)

local illegalItems = {}
for _, name in ipairs(ServerConfig.IllegalItems) do illegalItems[name] = true end

local lastDispatch = {} -- source -> os.time()

---@param src number
local function getPlayer(src)
    return exports.qbx_core:GetPlayer(src)
end

---@param src number
---@return boolean
local function isDowned(src)
    local player = getPlayer(src)
    return player ~= nil and player.PlayerData.metadata.isdead == true
end

---@param src number
---@param value boolean
local function setDeadState(src, value)
    local state = Player(src).state
    state:set('isDead', value, true)
    state:set('dead', value, true)
end

---@param src number
---@return boolean
local function isEmsOnDuty(src)
    local player = getPlayer(src)
    local job = player and player.PlayerData.job
    return job ~= nil and job.type == Config.EmsJobType and job.onduty == true
end

---@return number[]
local function getEmsOnDuty()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        if isEmsOnDuty(src) then list[#list + 1] = src end
    end
    return list
end

---@param src number
---@return integer remaining Sekunden bis zum möglichen Respawn
local function remainingTime(src)
    local downedAt = getPlayer(src).PlayerData.metadata.ds_downedAt or 0
    return math.max(0, Config.RespawnTime - (os.time() - downedAt))
end

---@param coords vector3
local function nearestHospital(coords)
    local best, bestDist
    for _, h in ipairs(Config.Hospitals) do
        local dist = #(coords - h.respawn.xyz)
        if not bestDist or dist < bestDist then best, bestDist = h, dist end
    end
    return best
end

---@param src number
---@return integer removed Anzahl entfernter Stapel
local function removeIllegalItems(src)
    local player = getPlayer(src)
    local weaponsIllegal = ServerConfig.WeaponsAreIllegal and not ServerConfig.WeaponExemptJobs[player.PlayerData.job.name]
    -- Mit Waffenschein sind registrierte Waffen (legal gekauft, metadata.registered) und Munition erlaubt
    local hasWeaponLicence = (player.PlayerData.metadata.licences or {}).weapon == true
    local items = exports.ox_inventory:GetInventoryItems(src) or {}
    local removed = 0

    for slot, item in pairs(items) do
        local name = item.name
        local isWeapon, isAmmo = name:sub(1, 7) == 'WEAPON_', name:sub(1, 5) == 'ammo-'
        local legalWithLicence = hasWeaponLicence and (isAmmo or (isWeapon and item.metadata and item.metadata.registered))
        local illegal = illegalItems[name] or (weaponsIllegal and (isWeapon or isAmmo) and not legalWithLicence)
        if illegal and exports.ox_inventory:RemoveItem(src, name, item.count, nil, slot) then
            removed = removed + 1
        end
    end
    return removed
end

---@param src number
---@param coords? vector4 Teleport-Ziel (nil = an Ort und Stelle)
local function revive(src, coords)
    -- [ds_koerper] Krankenhaus = komplett behandelt; Wiederbelebung vor Ort = nur stabilisiert
    if GetResourceState('ds_koerper') == 'started' then
        if coords then exports.ds_koerper:Heilen(src) else exports.ds_koerper:Stabilisieren(src) end
    end
    exports.qbx_core:SetMetadata(src, 'isdead', false)
    exports.qbx_core:SetMetadata(src, 'ds_downedAt', nil)
    setDeadState(src, false)
    if Kreislauf then Kreislauf.entfernen('p:' .. src) end
    TriggerClientEvent('ds_medical:client:revive', src, coords)
end

---Ins nächste Krankenhaus (Zeit abgelaufen oder Tod festgestellt): illegale Items weg, komplett behandelt
local function respawnKrankenhaus(src, grund)
    local hospital = nearestHospital(GetEntityCoords(GetPlayerPed(src)))
    local removed = removeIllegalItems(src)
    revive(src, hospital.respawn)
    lib.notify(src, { title = 'Krankenhaus', description = Config.Text.respawned:format(hospital.label), type = 'inform', duration = 15000 })
    log('medizin', ('Respawn im %s (%s), %d illegale Stapel entfernt'):format(hospital.label, grund or 'Zeit abgelaufen', removed), { target = src })
end

-- Für die Notfallversorgung (server/kreislauf.lua)
Medical = { revive = revive, isDowned = isDowned, isEmsOnDuty = isEmsOnDuty, getPlayer = getPlayer, log = log, respawnKrankenhaus = respawnKrankenhaus }

exports('IsDowned', isDowned)
exports('Revive', function(src) if isDowned(src) then revive(src) end end)

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------

RegisterNetEvent('ds_medical:server:downed', function(info)
    local src = source
    local player = getPlayer(src)
    if not player or isDowned(src) then return end

    exports.qbx_core:SetMetadata(src, 'isdead', true)
    exports.qbx_core:SetMetadata(src, 'ds_downedAt', os.time())
    setDeadState(src, true)

    local killer = type(info) == 'table' and tonumber(info.killer)
    log('medizin', 'Spieler ist bewusstlos', {
        target = src,
        source = killer and killer > 0 and killer ~= src and killer or nil,
        fields = { { name = 'Ursache (Waffen-Hash)', value = type(info) == 'table' and tostring(info.cause) or '?' } },
    })
    -- für andere Resources (z. B. ds_gangs: gegnerisches Mitglied ausgeschaltet)
    TriggerEvent('ds_medical:server:bewusstlos', src, killer and killer > 0 and killer ~= src and killer or nil)
    Kreislauf.neu(src, type(info) == 'table' and info or {})
end)

-- Beim Charakter-Login: war der Charakter bewusstlos? Dann Restzeit zurückgeben.
lib.callback.register('ds_medical:server:getState', function(src)
    if not isDowned(src) then
        setDeadState(src, false)
        return nil
    end
    setDeadState(src, true)
    if not Kreislauf.hat('p:' .. src) then Kreislauf.neu(src, {}) end -- nach Serverneustart/Relog
    return remainingTime(src)
end)

RegisterNetEvent('ds_medical:server:respawn', function()
    local src = source
    if not isDowned(src) then return end
    if remainingTime(src) > 0 then return end -- Client darf die Zeit nicht abkürzen
    if Kreislauf.inBehandlung(src) then return end -- wird gerade versorgt: warten (Client fragt erneut)
    respawnKrankenhaus(src)
end)

-- Einsätze für die Dienste-App im Handy (ds_handy): letzte Alarmierungen, übernehmen, erledigt
local einsaetze, einsatzId = {}, 0
local function einsatzMerken(titel, text, location, coords)
    einsatzId = einsatzId + 1
    table.insert(einsaetze, 1, { id = einsatzId, titel = titel, text = text, strasse = location, x = coords.x, y = coords.y, z = coords.z, zeit = os.time() })
    if #einsaetze > 20 then table.remove(einsaetze) end
end

exports('GetEinsaetze', function()
    local jetzt, liste = os.time(), {}
    for _, e in ipairs(einsaetze) do
        if jetzt - e.zeit < 3600 and not e.erledigt then liste[#liste + 1] = e end
    end
    return liste
end)

exports('Uebernehmen', function(src, id)
    for _, e in ipairs(einsaetze) do
        if e.id == tonumber(id) and not e.erledigt then
            local p = getPlayer(src)
            e.uebernommen = p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or 'Rettungsdienst'
            return vec3(e.x, e.y, e.z)
        end
    end
end)

exports('Erledigt', function(_, id)
    for _, e in ipairs(einsaetze) do
        if e.id == tonumber(id) then e.erledigt = true return true end
    end
    return false
end)

lib.callback.register('ds_medical:server:dispatch', function(src, street)
    if not isDowned(src) then return false end

    local now = os.time()
    if lastDispatch[src] and now - lastDispatch[src] < Config.Dispatch.cooldown then
        return false, Config.Dispatch.cooldown - (now - lastDispatch[src])
    end
    lastDispatch[src] = now

    local coords = GetEntityCoords(GetPlayerPed(src))
    local location = type(street) == 'string' and street:sub(1, 120) or 'Unbekannter Ort'
    local ems = getEmsOnDuty()
    for _, medic in ipairs(ems) do
        TriggerClientEvent('ds_medical:client:dispatch', medic, coords, location)
    end
    einsatzMerken('Bewusstlose Person', 'Notruf über das Handy einer bewusstlosen Person', location, coords)
    return true, #ems
end)

---Notruf 112 vom Handy (ds_handy): alarmiert alle Rettungskräfte im Dienst
---@return number Anzahl alarmierter Rettungskräfte
exports('Notruf', function(src, text, strasse, nummer)
    local coords = GetEntityCoords(GetPlayerPed(src))
    local location = type(strasse) == 'string' and strasse ~= '' and strasse:sub(1, 120) or 'Unbekannter Ort'
    local info = { titel = ('Notruf 112 – %s'):format(nummer or 'ohne SIM'), text = tostring(text or ''):sub(1, 300) }
    local ems = getEmsOnDuty()
    for _, medic in ipairs(ems) do
        TriggerClientEvent('ds_medical:client:dispatch', medic, coords, location, info)
    end
    einsatzMerken(info.titel, info.text, location, coords)
    log('medizin', ('Notruf 112 (%s): %s'):format(location, info.text), { source = src })
    return #ems
end)

---Übungseinsatz (ds_uebung): alarmiert wie ein Notruf 112, ohne anrufenden Spieler
---@return number Anzahl alarmierter Rettungskräfte
exports('UebungsNotruf', function(coords, location, titel, text)
    local info = { titel = tostring(titel or 'Notruf 112'):sub(1, 80), text = tostring(text or ''):sub(1, 300) }
    location = type(location) == 'string' and location ~= '' and location:sub(1, 120) or 'Unbekannter Ort'
    local ems = getEmsOnDuty()
    for _, medic in ipairs(ems) do
        TriggerClientEvent('ds_medical:client:dispatch', medic, coords, location, info)
    end
    einsatzMerken(info.titel, info.text, location, coords)
    return #ems
end)

---------------------------------------------------------------------------
-- Rettungsdienst
---------------------------------------------------------------------------

-- Wiederbeleben läuft über die Notfallversorgung (server/kreislauf.lua): Puls, Atmung, Blutung, Herzdruckmassage, Defibrillator

RegisterNetEvent('ds_medical:server:toggleDuty', function(hospitalIndex)
    local src = source
    local hospital = Config.Hospitals[tonumber(hospitalIndex) or 0]
    local player = getPlayer(src)
    if not hospital or not player or player.PlayerData.job.type ~= Config.EmsJobType then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - hospital.duty) > 5.0 then return end

    local onDuty = not player.PlayerData.job.onduty
    exports.qbx_core:SetJobDuty(src, onDuty)
    lib.notify(src, { title = 'Rettungsdienst', description = onDuty and 'Dienst begonnen' or 'Dienst beendet', type = 'inform' })
end)

---Dienst über das Dienst-Tablet (überall); nil = umschalten
exports('SetDienst', function(src, onDuty)
    local player = getPlayer(src)
    if not player or player.PlayerData.job.type ~= Config.EmsJobType then return false end
    if onDuty == nil then onDuty = not player.PlayerData.job.onduty end
    exports.qbx_core:SetJobDuty(src, onDuty)
    lib.notify(src, { title = 'Rettungsdienst', description = onDuty and 'Dienst begonnen' or 'Dienst beendet', type = 'inform' })
    log('medizin', onDuty and 'Dienstbeginn (Tablet)' or 'Dienstende (Tablet)', { source = src })
    return true, onDuty
end)

---------------------------------------------------------------------------
-- Team
---------------------------------------------------------------------------

lib.addCommand('revive', {
    help = 'Spieler wiederbeleben (Team)',
    params = { { name = 'id', type = 'playerId', help = 'Spieler-ID (leer = du selbst)', optional = true } },
    restricted = 'group.mod',
}, function(src, args)
    local target = args.id or src
    if target == 0 then return print('Spieler-ID angeben') end
    if not getPlayer(target) then return end
    revive(target)
    log('team', '/revive benutzt', { source = src, target = target })
end)

AddEventHandler('playerDropped', function()
    lastDispatch[source] = nil
end)
