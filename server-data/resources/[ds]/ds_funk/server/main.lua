-- Funk (Server): Kanalwahl über pma-voice, Schutz der Behördenkanäle, Akku im Item, Status und Notruftaste.
-- Spieler-States: radioChannel (pma-voice), funkName (Anzeige beim Sprechen auf Behördenkanälen), funkAn

local pma = exports['pma-voice']
local KANAL = {}
for _, k in ipairs(Config.Kanaele) do KANAL[k.nr] = k end

local function log(msg, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', '[Funk] ' .. msg, opts) end
end

local function notify(src, msg, kind)
    lib.notify(src, { title = 'Funk', description = msg, type = kind or 'inform' })
end

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

---Darf der Spieler diesen Behördenkanal nutzen?
local function darf(src, k)
    local p = getPlayer(src)
    local job = p and p.PlayerData.job
    if not job then return false end
    local rang = job.grade and job.grade.level or 0
    local passt = (k.jobs and k.jobs[job.name] and rang >= k.jobs[job.name])
        or (k.typen and k.typen[job.type] and rang >= k.typen[job.type])
    if not passt then return false end
    if k.dienst and not job.onduty then return false end
    return true
end

---Kanalnummer prüfen und normalisieren (zwei Nachkommastellen)
local function kanalNr(v)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    v = math.floor(v * 100 + 0.5) / 100
    if v < 1 or v > Config.MaxKanal then return nil end
    if v <= Config.Geschuetzt and not KANAL[v] then return nil end -- im Behördenbereich nur die eingetragenen Kanäle
    return v
end

-- pma-voice lässt Behördenkanäle nur mit Berechtigung zu (auch wenn jemand das pma-Event direkt auslöst)
for _, k in ipairs(Config.Kanaele) do
    pma:addChannelCheck(k.nr, function(src) return darf(src, k) end)
end

---Funkgerät im Inventar: Slot mit dem höchsten Akkustand
local function geraet(src)
    local best
    for _, s in pairs(exports.ox_inventory:GetSlotsWithItem(src, Config.Item) or {}) do
        local akku = (s.metadata and s.metadata.akku) or 100
        if not best or akku > best.akku then best = { slot = s.slot, akku = akku, meta = s.metadata or {} } end
    end
    return best
end

local function anzeigeName(src)
    local pd = getPlayer(src).PlayerData
    local cs = pd.metadata.callsign
    local name = ('%s. %s'):format(pd.charinfo.firstname:sub(1, 1), pd.charinfo.lastname)
    return (cs and cs ~= 'NO CALLSIGN' and cs ~= '') and ('%s · %s'):format(cs, name) or name
end

local function ausschalten(src)
    if (Player(src).state.radioChannel or 0) ~= 0 then pma:setPlayerRadio(src, 0) end
    Player(src).state:set('funkAn', false, true)
end

lib.callback.register('ds_funk:server:daten', function(src)
    local p = getPlayer(src)
    if not p then return end
    local g = geraet(src)
    local liste = {}
    for _, k in ipairs(Config.Kanaele) do
        if darf(src, k) then liste[#liste + 1] = { nr = k.nr, name = k.name } end
    end
    local job = p.PlayerData.job
    return {
        hatGeraet = g ~= nil, akku = g and g.akku or 0, letzter = g and g.meta.kanal or nil,
        kanal = Player(src).state.radioChannel or 0, an = Player(src).state.funkAn == true,
        kanaele = liste, geschuetzt = Config.Geschuetzt, max = Config.MaxKanal,
        status = job.type == Config.StatusJobTyp and job.onduty and GetResourceState('ds_police') == 'started' and exports.ds_police:GetStatuses() or nil,
        notruf = job.onduty and (job.type == 'leo' or Config.NotrufJobs[job.name] == true) or false,
    }
end)

lib.callback.register('ds_funk:server:kanal', function(src, nr)
    local g = geraet(src)
    if not g then return false, 'Du hast kein Funkgerät.' end
    if g.akku <= 0 then return false, 'Akku leer – im Fahrzeug mit laufendem Motor laden.' end
    nr = kanalNr(nr)
    if not nr then return false, ('Kanal 1–%d (Behördenfunk) oder %d–%s (Jedermannfunk).'):format(Config.Geschuetzt, Config.Geschuetzt + 1, Config.MaxKanal) end
    local k = KANAL[nr]
    if k and not darf(src, k) then return false, 'Geschützter Kanal – keine Berechtigung.' end
    Player(src).state:set('funkName', anzeigeName(src), true)
    Player(src).state:set('funkAn', true, true)
    pma:setPlayerRadio(src, nr)
    if (Player(src).state.radioChannel or 0) ~= nr then return false, 'Kanal nicht verfügbar.' end
    local meta = g.meta
    meta.kanal, meta.akku = nr, g.akku
    exports.ox_inventory:SetMetadata(src, g.slot, meta)
    return true, { nr = nr, name = k and k.name or nil, digital = k ~= nil }
end)

lib.callback.register('ds_funk:server:aus', function(src)
    ausschalten(src)
    return true
end)

lib.callback.register('ds_funk:server:status', function(src, nr)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.type ~= Config.StatusJobTyp or GetResourceState('ds_police') ~= 'started' then return false end
    return exports.ds_police:SetStatus(src, tonumber(nr))
end)

RegisterNetEvent('ds_funk:server:notruf', function(strasse)
    local src = source
    local p = getPlayer(src)
    if not p or not geraet(src) or GetResourceState('ds_police') ~= 'started' then return end
    local job = p.PlayerData.job
    if not job.onduty then return end
    strasse = type(strasse) == 'string' and strasse:sub(1, 120) or ''
    -- Leitstelle der Polizei (wie die Notfalltaste F9), auch für den Rettungsdienst
    if job.type == 'leo' or Config.NotrufJobs[job.name] then
        exports.ds_police:AddDispatch({
            type = 'panik', title = '!!! NOTRUFTASTE FUNK !!!',
            text = ('%s (%s) braucht sofort Unterstützung!'):format(anzeigeName(src), job.label),
            caller = anzeigeName(src), street = strasse, coords = GetEntityCoords(GetPlayerPed(src)),
        })
        log(('Notruftaste: %s (%s)'):format(anzeigeName(src), job.label), { source = src })
    end
end)

lib.callback.register('ds_funk:server:teilnehmer', function(src)
    local nr = Player(src).state.radioChannel or 0
    if not KANAL[nr] then return {} end -- nur Behördenkanäle zeigen Teilnehmer (digitale Kennung)
    local l = {}
    for id in pairs(pma:getPlayersInRadioChannel(nr) or {}) do
        id = tonumber(id)
        if id and getPlayer(id) then l[#l + 1] = anzeigeName(id) end
    end
    table.sort(l)
    return l
end)

---------------------------------------------------------------------------
-- Akku, Berechtigung und Gerät laufend prüfen
---------------------------------------------------------------------------

CreateThread(function()
    local minute = 0
    while true do
        Wait(10000)
        minute = minute + 1
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id) --[[@as number]]
            local nr = Player(src).state.radioChannel or 0
            if nr > 0 then
                local g = getPlayer(src) and geraet(src)
                local k = KANAL[nr]
                if not g then
                    ausschalten(src)
                    notify(src, 'Funkgerät weg – Funk getrennt.', 'error')
                elseif k and not darf(src, k) then
                    pma:setPlayerRadio(src, 0)
                    notify(src, ('Kein Zugang mehr zu „%s“ (Dienst/Job) – Funk getrennt.'):format(k.name), 'error')
                elseif minute % 6 == 0 then -- jede Minute Akku
                    local ped = GetPlayerPed(src)
                    local veh = GetVehiclePedIsIn(ped, false)
                    local laden = veh ~= 0 and GetIsVehicleEngineRunning(veh)
                    local akku = math.max(0, math.min(100, g.akku + (laden and Config.Akku.ladenAuto or -Config.Akku.verbrauch)))
                    g.meta.akku = math.floor(akku * 100 + 0.5) / 100
                    exports.ox_inventory:SetMetadata(src, g.slot, g.meta)
                    TriggerClientEvent('ds_funk:client:akku', src, g.meta.akku, laden)
                    if akku <= 0 then
                        ausschalten(src)
                        notify(src, 'Akku leer – Funkgerät aus.', 'error')
                    elseif akku <= 10 and not laden and math.floor(akku) % 5 == 0 then
                        notify(src, ('Funkgerät: Akku %d %%'):format(math.floor(akku)), 'warning')
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    if (Player(src).state.radioChannel or 0) ~= 0 then pma:setPlayerRadio(src, 0) end
end)

exports('Kanaele', function() return Config.Kanaele end)
