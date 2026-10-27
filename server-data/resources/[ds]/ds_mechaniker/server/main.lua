-- Mechaniker: Bauteil-Zustand (Statebag ds_teile, gespeichert je Spielerfahrzeug), Reparaturen durch
-- Mechaniker, Großhandel, Firmenfahrzeuge, Pannenhilfe-Aufträge, NPC-Notdienst und Notfall-Kit.

local WEAR = { 'oel', 'kuehlung', 'bremsen', 'reifen', 'getriebe' }
-- alle Zustandswerte im Statebag; die Batterie verwaltet nur der Server (Laden/Entladen), nicht der Fahrer-Verschleiß
local ZUSTAND = { 'oel', 'kuehlung', 'bremsen', 'reifen', 'getriebe', 'batterie' }
local TEILE = {}
for _, t in ipairs(Config.Teile) do TEILE[t.key] = t end

local cache = {}       -- vehicle_id -> { daten, dirty }
local arbeit = {}      -- source -> { { text, betrag } } erledigte Arbeiten für die Rechnung
local firmenwagen = {} -- source -> entity
local auftraege, auftragId = {}, 0
local letzterRuf = {}
local notdienst = {}   -- source -> { vehicle, start, preis, dauer, art }

local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function round1(v) return math.floor(v * 10 + 0.5) / 10 end

local function notify(src, msg, kind, title)
    lib.notify(src, { title = title or 'Werkstatt', description = msg, type = kind or 'inform', duration = 7000 })
end

local function log(message, opts)
    if started('ds_logs') then exports.ds_logs:Log('arbeit', message, opts) else print(('[werkstatt] %s'):format(message)) end
end

local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local function isMechanic(src)
    local p = getPlayer(src)
    return p and p.PlayerData.job.name == Config.Job and p.PlayerData.job.onduty, p
end

---------------------------------------------------------------------------
-- Betreiber (Firmen 2.0 Phase 6b): Eine Werkstatt kann einer Spielerfirma gehören (ds_firmen, config/betriebe.lua).
-- Ohne Betreiber ist sie Staatsbetrieb (Job-Konto Config.Job). Der Arbeitgeber eines Mechanikers im Dienst bestimmt
-- Konto, Lager, Bestellungen, Aufträge und Kollegen. Schlüssel dafür ist das Konto: 'mechanic' oder 'firma_<id>'
-- (Spalte `job` in ds_werkstatt_bestellungen/_auftraege).
---------------------------------------------------------------------------
local Betreiber = {}

---Arbeitgeber eines Mechanikers im Dienst: { firma, name, konto, kennung } oder nil (Stadt)
function Betreiber.dienst(src)
    if not started('ds_firmen') then return nil end
    local ok, d = pcall(function() return exports.ds_firmen:BetriebsDienst(src) end)
    return ok and d or nil
end

---Firma, die eine Werkstatt führt ({ id, name }) oder nil (Stadt)
function Betreiber.von(w)
    if not w or not started('ds_firmen') then return nil end
    local ok, b = pcall(function() return exports.ds_firmen:BetriebsBetreiber(Config.Job, w.id) end)
    return ok and b or nil
end

function Betreiber.konto(src)
    local d = Betreiber.dienst(src)
    return d and d.konto or Config.Job
end

function Betreiber.name(src)
    local d = Betreiber.dienst(src)
    return d and d.name or Config.Firma
end

---Gehört die Werkstatt dem Arbeitgeber des Mechanikers?
function Betreiber.darf(src, w)
    if not w then return false end
    local b, d = Betreiber.von(w), Betreiber.dienst(src)
    if b then return d ~= nil and d.firma == b.id end
    return d == nil
end

function Betreiber.werkstaetten(src)
    local l = {}
    for _, w in ipairs(Config.Aktive()) do if Betreiber.darf(src, w) then l[#l + 1] = w end end
    return l
end

function Betreiber.kontostand(src)
    if Betreiber.dienst(src) then return exports.ds_firmen:BetriebKontostand(src) or 0 end
    return started('Renewed-Banking') and exports['Renewed-Banking']:getAccountMoney(Config.Job) or 0
end

---Vom Konto des Arbeitgebers bezahlen (Firma: über ihr Journal)
function Betreiber.bezahlen(src, betrag, zweck, empfaenger)
    if Betreiber.dienst(src) then return exports.ds_firmen:BetriebBuchen(src, 'aus', betrag, 'einkauf', zweck, empfaenger) == true end
    local bank = exports['Renewed-Banking']
    if not bank:removeAccountMoney(Config.Job, betrag) then return false end
    bank:handleTransaction(Config.Job, empfaenger, betrag, zweck, charName(src), empfaenger, 'withdraw')
    return true
end

---Erlös auf das Konto des Arbeitgebers (z. B. Wrack-Prämie)
function Betreiber.gutschrift(src, betrag, zweck, von)
    if Betreiber.dienst(src) then return exports.ds_firmen:BetriebBuchen(src, 'ein', betrag, 'verkauf', zweck, von) == true end
    if not started('Renewed-Banking') then return false end
    exports['Renewed-Banking']:addAccountMoney(Config.Job, betrag)
    exports['Renewed-Banking']:handleTransaction(Config.Job, von, betrag, zweck, von, charName(src), 'deposit')
    return true
end

---Mechaniker im Dienst, optional nur eines Arbeitgebers (Konto)
local function mechanicsOnDuty(konto)
    local list = {}
    for _, src in ipairs(GetPlayers()) do
        src = tonumber(src)
        if isMechanic(src) and (not konto or Betreiber.konto(src) == konto) then list[#list + 1] = src end
    end
    return list
end

local function vehicleFromNet(netId)
    if type(netId) ~= 'number' then return end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if veh ~= 0 and DoesEntityExist(veh) and GetEntityType(veh) == 2 then return veh end
end

local function near(src, coords, dist)
    return #(GetEntityCoords(GetPlayerPed(src)) - coords) <= dist
end

local function pedCoords(src) return GetEntityCoords(GetPlayerPed(src)) end

---Werkstatt des eigenen Arbeitgebers, in deren Halle der Spieler steht (oder nil)
local function inWerkstatt(src)
    local w = Config.WerkstattIn(pedCoords(src))
    return w and Betreiber.darf(src, w) and w or nil
end

---------------------------------------------------------------------------
-- Datenbank
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_fahrzeugzustand` (
            `vehicle_id` int(11) NOT NULL,
            `daten` longtext NOT NULL,
            `aktualisiert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`vehicle_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function flush()
    local rows = {}
    for id, entry in pairs(cache) do
        if entry.dirty then
            entry.dirty = false
            local d = table.clone(entry.daten)
            d.verformung = entry.verformung -- Dellen getrennt halten (nicht im Statebag)
            local data = json.encode(d)
            rows[#rows + 1] = { id, data, data }
        end
    end
    if #rows > 0 then
        MySQL.prepare('INSERT INTO ds_fahrzeugzustand (vehicle_id, daten) VALUES (?, ?) ON DUPLICATE KEY UPDATE daten = ?', rows)
    end
end

CreateThread(function()
    while true do
        Wait(60000)
        flush()
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    flush()
    for _, veh in pairs(firmenwagen) do
        if DoesEntityExist(veh) then DeleteEntity(veh) end
    end
end)

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

---Spielerfahrzeug-ID (player_vehicles.id) oder false; wird pro Entity gemerkt
local function vehicleId(veh)
    local state = Entity(veh).state
    if state.ds_vid ~= nil then return state.ds_vid end
    local id = state.vehicleid
    if not id and started('qbx_vehicles') then
        id = exports.qbx_vehicles:GetVehicleIdByPlate(GetVehicleNumberPlateText(veh))
    end
    state:set('ds_vid', id or false, false)
    return id or false
end

local function randomRange(a, b) return a + math.random() * (b - a) end

local function neuerZustand(veh, owned)
    local d = { v = 1 }
    if owned then
        for _, k in ipairs(ZUSTAND) do d[k] = 100 end
        d.km = math.random(5, 40)
    elseif GetEntityPopulationType(veh) == 7 then
        -- von Scripts erzeugt (Firmen-, Miet-, Dienstwagen): gewartet
        for _, k in ipairs(ZUSTAND) do d[k] = math.floor(randomRange(80, 100)) end
        d.km = math.random(5000, 60000)
    else
        -- NPC-Verkehr: gebrauchte Autos in jedem Zustand
        for _, k in ipairs(ZUSTAND) do d[k] = math.floor(randomRange(math.random() < 0.3 and 10 or 35, 100)) end
        d.km = math.random(20000, 250000)
    end
    return d
end

local function setZustand(veh, daten)
    daten.verformung = nil
    Entity(veh).state:set('ds_teile', daten, true)
    local id = vehicleId(veh)
    if id then cache[id] = { daten = daten, verformung = cache[id] and cache[id].verformung, dirty = true } end
end

---Verformung (Dellen) eines Spielerfahrzeugs löschen, z. B. nach Karosseriereparatur
local function verformungLoeschen(veh)
    local id = vehicleId(veh)
    if id and cache[id] then
        cache[id].verformung = nil
        cache[id].dirty = true
    end
end

local function ensureZustand(veh)
    local state = Entity(veh).state.ds_teile
    if state then return state end
    local id = vehicleId(veh)
    local daten
    if id then
        if cache[id] then
            daten = cache[id].daten
        else
            local row = MySQL.single.await('SELECT daten FROM ds_fahrzeugzustand WHERE vehicle_id = ?', { id })
            daten = row and json.decode(row.daten) or nil
            if daten then
                local verformung = daten.verformung
                daten.verformung = nil
                cache[id] = { daten = daten, verformung = verformung, dirty = false }
            end
        end
    end
    if not daten then
        daten = neuerZustand(veh, id ~= false)
        if id then cache[id] = { daten = daten, dirty = true } end
    end
    -- fehlende Werte (ältere Einträge) ergänzen
    for _, k in ipairs(ZUSTAND) do daten[k] = tonumber(daten[k]) or 100 end
    daten.km = tonumber(daten.km) or 0
    daten.v = tonumber(daten.v) or 1
    Entity(veh).state:set('ds_teile', daten, true)
    return daten
end

lib.callback.register('ds_mechaniker:server:laden', function(src, netId)
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then return end
    return ensureZustand(veh)
end)

-- Verschleiß vom Fahrer: nur Abnahme (begrenzt), Kilometer nur Zunahme (begrenzt)
RegisterNetEvent('ds_mechaniker:server:verschleiss', function(netId, data)
    local src = source
    local veh = vehicleFromNet(netId)
    if not veh or type(data) ~= 'table' or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return end
    local state = Entity(veh).state.ds_teile
    if not state or data.v ~= state.v then return end -- veraltet (inzwischen repariert)
    local neu, changed = table.clone(state), false
    for _, k in ipairs(WEAR) do
        local val = tonumber(data[k])
        if val and val < state[k] and val >= state[k] - 30 then
            neu[k] = math.max(0, round1(val))
            changed = true
        end
    end
    local km = tonumber(data.km)
    if km and km > state.km and km - state.km <= 10 then
        neu.km = round1(km)
        changed = true
    end
    if changed then setZustand(veh, neu) end
end)

---------------------------------------------------------------------------
-- Verformung (Dellen) über Ein-/Ausparken erhalten – Qbox speichert nur Motor-/Karosseriewerte
---------------------------------------------------------------------------

RegisterNetEvent('ds_mechaniker:server:verformung', function(netId, punkte)
    local src = source
    local veh = vehicleFromNet(netId)
    if not veh or type(punkte) ~= 'table' or #punkte > 60 then return end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then return end
    local id = vehicleId(veh)
    if not id then return end
    local clean = {}
    for _, p in ipairs(punkte) do
        if type(p) == 'table' and tonumber(p[1]) and tonumber(p[2]) and tonumber(p[3]) and tonumber(p[4]) then
            clean[#clean + 1] = { tonumber(p[1]), tonumber(p[2]), tonumber(p[3]), math.min(1.5, tonumber(p[4])) }
        end
    end
    ensureZustand(veh)
    cache[id].verformung = #clean > 0 and clean or nil
    cache[id].dirty = true
end)

AddEventHandler('qbx_garages:server:vehicleSpawned', function(veh)
    if not veh or not DoesEntityExist(veh) then return end
    ensureZustand(veh)
    local id = vehicleId(veh)
    local verformung = id and cache[id] and cache[id].verformung
    if verformung then Entity(veh).state:set('ds_verformung', verformung, true) end
end)

RegisterNetEvent('ds_mechaniker:server:verformungAngewendet', function(netId)
    local veh = vehicleFromNet(netId)
    if veh then Entity(veh).state:set('ds_verformung', nil, true) end
end)

---Werte des Owner-Clients setzen lassen (Motor-/Karosseriezustand, Reifen)
local function applyOwner(veh, fallback, art, wert)
    local owner = NetworkGetEntityOwner(veh)
    if not owner or owner <= 0 then owner = fallback end
    TriggerClientEvent('ds_mechaniker:client:anwenden', owner, NetworkGetNetworkIdFromEntity(veh), art, wert)
end

local function healthPercent(veh)
    return clamp(math.floor(GetVehicleEngineHealth(veh) / 10 + 0.5), 0, 100), clamp(math.floor(GetVehicleBodyHealth(veh) / 10 + 0.5), 0, 100)
end

---Aktueller Wert eines Bauteils in %
local function wertVon(veh, state, key)
    local motor, karosserie = healthPercent(veh)
    if key == 'motor' then return motor end
    if key == 'karosserie' then return karosserie end
    if key == 'reifen' then
        for i = 0, 7 do
            if IsVehicleTyreBurst(veh, i, false) then return 0 end -- platter Reifen
        end
    end
    return state[key] or 100
end

---Alle Bauteile auf mindestens `ziele[key]` % bringen (Notdienst, Notreparatur)
local function mindestens(veh, src, ziele, reifenFlicken)
    local state = ensureZustand(veh)
    local neu = table.clone(state)
    for _, k in ipairs(ZUSTAND) do
        if ziele[k] and neu[k] < ziele[k] then neu[k] = ziele[k] end
    end
    neu.v = state.v + 1
    setZustand(veh, neu)
    local motor, karosserie = healthPercent(veh)
    if ziele.motor and motor < ziele.motor then applyOwner(veh, src, 'motor', ziele.motor * 10) end
    if ziele.karosserie and karosserie < ziele.karosserie then
        applyOwner(veh, src, 'karosserie', ziele.karosserie * 10)
        verformungLoeschen(veh)
    end
    applyOwner(veh, src, reifenFlicken and 'reifenFlicken' or 'fahrbereit')
end

---------------------------------------------------------------------------
-- Diagnose und Reparatur (Mechaniker)
---------------------------------------------------------------------------

local function menge(teil, fehlend, raeder)
    if teil.menge == 'prozent' then return math.max(1, math.ceil(fehlend / 25)) end
    if teil.menge == 'raeder' then return raeder end
    if teil.menge == 'achsen' then return raeder <= 2 and 1 or 2 end
    return teil.menge
end

---Ziel einer Reparatur: Werkstatt 100 %, unterwegs ggf. begrenzt
local function zielVon(teil, werkstatt)
    if werkstatt then return 100 end
    if teil.werkstatt then return nil end
    return teil.mobilMax or 100
end

local function itemCount(src, item)
    return exports.ox_inventory:Search(src, 'count', item) or 0
end

local function tuningText(gruppen)
    local t = {}
    for key, label in pairs(Config.TuningGruppen) do
        if gruppen[key] then t[#t + 1] = label end
    end
    table.sort(t)
    return table.concat(t, ', ')
end

local function diagnose(src, veh, raeder, scheiben)
    local state = ensureZustand(veh)
    local werkstatt = inWerkstatt(src) ~= nil
    local hasTools = itemCount(src, Config.Werkzeug) > 0
    local teile = {}
    if Entity(veh).state.ds_fehlbetankung then
        teile[1] = { key = 'tank', label = 'Kraftstoff', wert = 0, aktion = 'Falscher Kraftstoff im Tank – abpumpen', knopf = 'Abpumpen', zustand = 'Fehlbetankung',
            grund = not hasTools and 'Werkzeugkasten fehlt' or nil }
    end
    local tuning = Entity(veh).state.ds_tuning
    if tuning then
        teile[#teile + 1] = { key = 'tuning', label = 'Tuning-Einbau', wert = 0, aktion = ('Bestellte Teile: %s – Einbau ausstehend, Motor gesperrt'):format(tuningText(tuning)),
            knopf = 'Einbauen', zustand = 'Einbau ausstehend', grund = not hasTools and 'Werkzeugkasten fehlt' or nil }
    end
    scheiben = clamp(math.floor(tonumber(scheiben) or 0), 0, 6)
    if scheiben > 0 then
        local c = Config.Scheiben
        local entry = { key = c.key, label = c.label, wert = math.max(0, 100 - scheiben * 25), item = c.item, ziel = 100, menge = scheiben, zustand = ('%d zerbrochen'):format(scheiben),
            vorhanden = itemCount(src, c.item), itemLabel = exports.ox_inventory:Items(c.item)?.label or c.item }
        if not hasTools then entry.grund = 'Werkzeugkasten fehlt' elseif entry.vorhanden < entry.menge then entry.grund = 'Teile fehlen' end
        teile[#teile + 1] = entry
    end
    for _, teil in ipairs(Config.Teile) do
        local wert = wertVon(veh, state, teil.key)
        local ziel = zielVon(teil, werkstatt)
        local entry = { key = teil.key, label = teil.label, wert = wert, item = teil.item, werkstatt = teil.werkstatt }
        if not ziel then
            entry.grund = 'Nur in der Werkstatt'
        elseif wert >= ziel then
            entry.grund = wert >= 100 and 'In Ordnung' or ('Unterwegs max. %d %%'):format(ziel)
            entry.ok = wert >= 100
        else
            entry.ziel = ziel
            entry.menge = menge(teil, ziel - wert, raeder)
            entry.vorhanden = itemCount(src, teil.item)
            entry.itemLabel = exports.ox_inventory:Items(teil.item)?.label or teil.item
            if not hasTools then entry.grund = 'Werkzeugkasten fehlt'
            elseif entry.vorhanden < entry.menge then entry.grund = 'Teile fehlen' end
        end
        teile[#teile + 1] = entry
    end
    return { teile = teile, km = state.km, werkstatt = werkstatt, werkzeug = hasTools }
end

lib.callback.register('ds_mechaniker:server:diagnose', function(src, netId, raeder, scheiben)
    if not isMechanic(src) then return end
    if itemCount(src, Config.Diagnosegeraet) < 1 then return { fehler = 'Du hast kein Diagnosegerät dabei (Spind → Werkzeugausgabe).' } end
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 10.0 then return { fehler = 'Fahrzeug nicht mehr in der Nähe.' } end
    local d = diagnose(src, veh, clamp(math.floor(tonumber(raeder) or 4), 2, 6), scheiben)
    d.probefahrt = Entity(veh).state.ds_probefahrt
    local w = inWerkstatt(src)
    if w then
        for _, t in ipairs(d.teile) do
            if t.item then t.lager = exports.ox_inventory:Search(Config.LagerId(w), 'count', t.item) or 0 end
        end
    end
    return d
end)

local laufend = {} -- source -> { netId, key, start, raeder } laufende Arbeitsschritte

---Ersatzteile entnehmen: neue zuerst, dann Gebrauchtteile (Metadaten `zustand`) vom besten zum schlechtesten
---@return boolean ok, number? cap niedrigster Zustand der verbauten Gebrauchtteile
local function teileEntnehmen(src, item, anzahl)
    local slots = exports.ox_inventory:Search(src, 'slots', item) or {}
    table.sort(slots, function(a, b)
        return (a.metadata and a.metadata.zustand or 101) > (b.metadata and b.metadata.zustand or 101)
    end)
    local rest, cap = anzahl, nil
    for _, slot in ipairs(slots) do
        if rest <= 0 then break end
        local n = math.min(rest, slot.count)
        if exports.ox_inventory:RemoveItem(src, item, n, nil, slot.slot) then
            rest = rest - n
            local z = slot.metadata and slot.metadata.zustand
            if z then cap = math.min(cap or 100, z) end
        end
    end
    return rest <= 0, cap
end

local function minZeit(teil, raeder)
    return (teil.minZeit or 0) + (teil.proRad or 0) * raeder
end

---Prüft, ob eine Reparatur möglich ist
---@return table|false info, string? fehler
local SONDER = { tank = Config.TankAbpumpen, scheiben = Config.Scheiben, tuning = Config.TuningEinbau }

local function pruefen(src, netId, key, raeder, scheiben)
    if not isMechanic(src) then return false, 'Nur Mechaniker im Dienst.' end
    local teil = TEILE[key] or SONDER[key]
    local veh = vehicleFromNet(netId)
    if not teil or not veh then return false, 'Fahrzeug nicht gefunden.' end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then return false, 'Zu weit vom Fahrzeug entfernt.' end
    if itemCount(src, Config.Werkzeug) < 1 then return false, 'Du brauchst einen Werkzeugkasten.' end
    raeder = clamp(math.floor(tonumber(raeder) or 4), 2, 6)
    if key == 'tank' then
        if not Entity(veh).state.ds_fehlbetankung or not started('ds_tankstelle') then return false, 'Hier gibt es nichts abzupumpen.' end
        return { veh = veh, teil = teil, raeder = raeder }
    end
    if key == 'tuning' then
        local gruppen = Entity(veh).state.ds_tuning
        if not gruppen then return false, 'Hier ist kein Tuning-Einbau offen.' end
        return { veh = veh, teil = teil, raeder = raeder, gruppen = gruppen }
    end
    if key == 'scheiben' then
        local anzahl = clamp(math.floor(tonumber(scheiben) or 0), 0, 6)
        if anzahl == 0 then return false, 'Alle Scheiben sind heil.' end
        if itemCount(src, teil.item) < anzahl then
            return false, ('Dir fehlen Ersatzteile: %dx %s (Lager/Großhandel).'):format(anzahl, exports.ox_inventory:Items(teil.item)?.label or teil.item)
        end
        return { veh = veh, teil = teil, raeder = raeder, anzahl = anzahl, scheiben = anzahl }
    end
    local state = ensureZustand(veh)
    local ziel = zielVon(teil, inWerkstatt(src) ~= nil)
    if not ziel then return false, ('%s geht nur in der Werkstatt.'):format(teil.label) end
    local wert = wertVon(veh, state, key)
    if wert >= ziel then return false, 'Hier gibt es nichts zu reparieren.' end
    local anzahl = menge(teil, ziel - wert, raeder)
    if itemCount(src, teil.item) < anzahl then
        return false, ('Dir fehlen Ersatzteile: %dx %s (hol sie aus dem Lager).'):format(anzahl, exports.ox_inventory:Items(teil.item)?.label or teil.item)
    end
    return { veh = veh, teil = teil, raeder = raeder, state = state, ziel = ziel, wert = wert, anzahl = anzahl }
end

lib.callback.register('ds_mechaniker:server:arbeitStart', function(src, netId, key, raeder, scheiben)
    local info, err = pruefen(src, netId, key, raeder, scheiben)
    if not info then return { fehler = err } end
    laufend[src] = { netId = netId, key = key, start = os.time(), raeder = info.raeder, scheiben = info.scheiben }
    return { ok = true, anzahl = info.anzahl, ziel = info.ziel, werkstatt = inWerkstatt(src) ~= nil, raeder = info.raeder, gruppen = info.gruppen }
end)

lib.callback.register('ds_mechaniker:server:arbeitAbbruch', function(src)
    laufend[src] = nil
    return true
end)

lib.callback.register('ds_mechaniker:server:reparieren', function(src, netId, key, raeder, fehler)
    local job = laufend[src]
    laufend[src] = nil
    if not job or job.netId ~= netId or job.key ~= key then return false, 'Keine laufende Arbeit an diesem Fahrzeug.' end
    local info, err = pruefen(src, netId, key, job.raeder, job.scheiben)
    if not info then return false, err end
    local veh, teil = info.veh, info.teil
    if os.time() - job.start < minZeit(teil, info.raeder) then return false, 'So schnell geht das nicht – Arbeit nicht ordentlich erledigt.' end

    if key == 'tank' then
        exports.ds_tankstelle:TankAbpumpen(veh)
        arbeit[src] = arbeit[src] or {}
        table.insert(arbeit[src], { text = teil.label, betrag = teil.lohn })
        log(('%s pumpt den Tank ab (Fehlbetankung) – %s'):format(charName(src), GetVehicleNumberPlateText(veh)), { source = src })
        return true, 'Tank abgepumpt. Jetzt mit dem richtigen Kraftstoff tanken.'
    end

    if key == 'tuning' then
        Entity(veh).state:set('ds_tuning', nil, true)
        arbeit[src] = arbeit[src] or {}
        table.insert(arbeit[src], { text = ('Tuning-Einbau (%s)'):format(tuningText(info.gruppen)), betrag = teil.lohn })
        log(('%s baut Tuningteile ein (%s) – %s'):format(charName(src), tuningText(info.gruppen), GetVehicleNumberPlateText(veh)), { source = src })
        return true, 'Tuningteile eingebaut – der Motor lässt sich wieder starten.'
    end

    local anzahl = info.anzahl
    local entnommen, gebrauchtCap = teileEntnehmen(src, teil.item, anzahl)
    if not entnommen then return false, 'Teile konnten nicht entnommen werden.' end

    if key == 'scheiben' then
        -- Scheiben-Reparatur überträgt GTA nicht: bei allen Spielern lokal anwenden (sonst bleibt sie für andere zerbrochen)
        TriggerClientEvent('ds_mechaniker:client:anwenden', -1, NetworkGetNetworkIdFromEntity(veh), 'scheiben')
        arbeit[src] = arbeit[src] or {}
        table.insert(arbeit[src], { text = ('Scheiben (%dx %s)'):format(anzahl, exports.ox_inventory:Items(teil.item)?.label or teil.item),
            betrag = math.floor((Config.Grosshandel.preise[teil.item] or 0) * anzahl * Config.Aufschlag + teil.lohn) })
        log(('%s tauscht %d Scheibe(n) – %s'):format(charName(src), anzahl, GetVehicleNumberPlateText(veh)), { source = src })
        return true, ('%d Scheibe(n) erneuert.'):format(anzahl)
    end

    -- Sorgfalt: der erste Fehler ist frei, danach sinkt die Qualität
    fehler = clamp(math.floor(tonumber(fehler) or 0), 0, 50)
    local abzug = math.min(Config.Arbeit.maxAbzug, math.max(0, fehler - 1) * Config.Arbeit.fehlerAbzug)
    local ziel = math.max(info.wert + 1, info.ziel - abzug)
    -- Gebrauchtteile bringen das Bauteil höchstens auf ihren eigenen Zustand
    if gebrauchtCap then ziel = math.max(info.wert, math.min(ziel, gebrauchtCap)) end

    if key == 'motor' then
        applyOwner(veh, src, 'motor', ziel * 10)
    elseif key == 'karosserie' then
        applyOwner(veh, src, 'karosserie', ziel * 10)
        verformungLoeschen(veh)
    else
        local neu = table.clone(info.state)
        neu[key] = ziel
        neu.v = info.state.v + 1
        setZustand(veh, neu)
        if key == 'reifen' then applyOwner(veh, src, 'reifen') end
    end

    if started('ds_karriere') and not Betreiber.dienst(src) then exports.ds_karriere:Aufgabe(src, 'reparatur') end
    local preis = (Config.Grosshandel.preise[teil.item] or 0) * anzahl * Config.Aufschlag + teil.lohn
    arbeit[src] = arbeit[src] or {}
    table.insert(arbeit[src], { text = ('%s (%dx %s)'):format(teil.label, anzahl, exports.ox_inventory:Items(teil.item)?.label or teil.item), betrag = math.floor(preis) })
    log(('%s repariert: %s auf %d %% (%dx %s, %d Fehler) – %s'):format(charName(src), teil.label, ziel, anzahl, teil.item, fehler, GetVehicleNumberPlateText(veh)), { source = src })
    if gebrauchtCap then return true, ('%s mit Gebrauchtteil repariert (%d %%).'):format(teil.label, ziel) end
    if abzug > 0 then return true, ('%s repariert – nicht ganz sauber gearbeitet (%d %% statt %d %%).'):format(teil.label, ziel, info.ziel) end
    return true, ('%s repariert (%d %%).'):format(teil.label, ziel)
end)

---------------------------------------------------------------------------
-- Rechnung
---------------------------------------------------------------------------

---Kunden aus offenen Werkstatt-Aufträgen (auch wenn sie nicht vor Ort oder offline sind)
local function auftragsKunden(konto)
    return MySQL.query.await("SELECT id, kunde, citizenid FROM ds_werkstatt_auftraege WHERE job = ? AND status <> 'abgeschlossen' AND citizenid IS NOT NULL ORDER BY id DESC LIMIT 30", { konto }) or {}
end

local NAME_SQL = "CONCAT(JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')), ' ', JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname')))"

---Name eines Charakters aus der Datenbank (auch offline)
local function charNameByCid(cid)
    local online = exports.qbx_core:GetPlayerByCitizenId(cid)
    if online then return charName(online.PlayerData.source) end
    return MySQL.scalar.await(('SELECT %s FROM players WHERE citizenid = ?'):format(NAME_SQL), { cid })
end

-- Namenssuche über alle Charaktere (für Rechnungen an Kunden, die nicht vor Ort sind)
lib.callback.register('ds_mechaniker:server:spielerSuche', function(src, text)
    if not isMechanic(src) then return {} end
    text = type(text) == 'string' and text:gsub('[%%_]', ''):sub(1, 40) or ''
    if #text < 2 then return {} end
    local rows = MySQL.query.await(('SELECT citizenid, %s AS name FROM players WHERE %s LIKE ? ORDER BY name LIMIT 10'):format(NAME_SQL, NAME_SQL), { '%' .. text .. '%' }) or {}
    local list = {}
    for _, row in ipairs(rows) do
        list[#list + 1] = { cid = row.citizenid, name = row.name, online = exports.qbx_core:GetPlayerByCitizenId(row.citizenid) ~= nil }
    end
    return list
end)

lib.callback.register('ds_mechaniker:server:rechnungDaten', function(src)
    local ok, p = isMechanic(src)
    if not ok then return end
    local ped = GetPlayerPed(src)
    -- man selbst zuerst (eigenes Auto), dann Leute in der Nähe, dann Auftragskunden
    local leute, gesehen = { { id = src, cid = p.PlayerData.citizenid, name = ('%s (ich selbst)'):format(charName(src)) } }, { [p.PlayerData.citizenid] = true }
    for _, other in ipairs(GetPlayers()) do
        other = tonumber(other)
        local op = other ~= src and getPlayer(other)
        if op and #(GetEntityCoords(GetPlayerPed(other)) - GetEntityCoords(ped)) < 10.0 then
            leute[#leute + 1] = { id = other, cid = op.PlayerData.citizenid, name = ('%s (in der Nähe)'):format(charName(other)) }
            gesehen[op.PlayerData.citizenid] = true
        end
    end
    for _, a in ipairs(auftragsKunden(Betreiber.konto(src))) do
        if not gesehen[a.citizenid] then
            gesehen[a.citizenid] = true
            leute[#leute + 1] = { id = 'cid:' .. a.citizenid, cid = a.citizenid, name = ('%s (Auftrag #%d)'):format(a.kunde, a.id) }
        end
    end
    return { arbeiten = arbeit[src] or {}, leute = leute }
end)

lib.callback.register('ds_mechaniker:server:rechnung', function(src, target, amount, reason)
    local ok, player = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    if not started('ds_billing') then return false, 'Rechnungssystem nicht gestartet.' end
    amount = math.floor(tonumber(amount) or 0)
    if amount < 1 or amount > 50000 then return false, 'Betrag ungültig (1–50.000).' end
    local citizenid, name
    if type(target) == 'string' and target:sub(1, 4) == 'cid:' then
        -- Kunde aus einem Auftrag oder aus der Namenssuche (auch offline)
        local cid = target:sub(5, 60)
        name = charNameByCid(cid)
        if not name then return false, 'Diesen Charakter gibt es nicht.' end
        citizenid = cid
    else
        local id = tonumber(target)
        local recipient = id and getPlayer(id)
        if not recipient then return false, 'Empfänger nicht gefunden.' end
        if id ~= src and #(GetEntityCoords(GetPlayerPed(id)) - GetEntityCoords(GetPlayerPed(src))) > 10.0 then return false, 'Empfänger ist zu weit weg.' end
        citizenid, name = recipient.PlayerData.citizenid, charName(id)
    end
    reason = type(reason) == 'string' and reason:sub(1, 250) or ''
    if #reason < 3 then reason = 'Werkstattleistung' end
    -- Firmenwerkstatt: Rechnung auf das Firmenkonto (Journal und Umsatzsteuer über ds_firmen), sonst Job-Konto
    local d = Betreiber.dienst(src)
    local id = exports.ds_billing:CreateBill({
        recipient = citizenid, recipientName = name,
        issuer = player.PlayerData.citizenid, issuerName = charName(src),
        job = d and d.konto or Config.Job, jobLabel = d and d.name or player.PlayerData.job.label, typ = 'rechnung',
        amount = amount, reason = reason, firma = d and d.firma or nil,
    })
    if not id then return false, 'Rechnung konnte nicht erstellt werden.' end
    arbeit[src] = nil
    log(('%s stellt Rechnung #%d über %s an %s'):format(charName(src), id, money(amount), name), { source = src })
    return true, ('Rechnung #%d über %s an %s gestellt.'):format(id, money(amount), name)
end)

---------------------------------------------------------------------------
-- Werkstatt-Punkte ingame (/werkstattpunkt): gespeichert im KVP, für Clients über GlobalState
---------------------------------------------------------------------------

local punkte = {}
do
    local ok, t = pcall(json.decode, GetResourceKvpString('werkstatt_punkte') or '')
    if ok and type(t) == 'table' then punkte = t end
    Config.PunkteAnwenden(punkte)
    GlobalState.ds_werkstatt_punkte = punkte
end

local tuningZonenSenden -- (Leistungen, weiter unten)
local darfTore          -- (Tore, weiter unten): Werkstattleitung, Betreiber-Firma oder Team

local function punkteSpeichern()
    SetResourceKvp('werkstatt_punkte', json.encode(punkte))
    Config.PunkteAnwenden(punkte)
    GlobalState.ds_werkstatt_punkte = punkte
    tuningZonenSenden()
end

local function werkstattDef(id)
    for _, w in ipairs(Config.Werkstaetten) do if w.id == id then return w end end
end

lib.addCommand('werkstattpunkt', {
    help = 'Punkte einer Werkstatt setzen (Halle, Stempeluhr, Lager, Spind, Firmenfahrzeuge)',
    restricted = Config.PunktRecht,
}, function(src)
    if src == 0 then return end
    TriggerClientEvent('ds_mechaniker:client:punktMenue', src)
end)

local INHABER_MAX = 30.0 -- Inhaber: Punkt höchstens so weit verschieben (die Halle selbst und ihren Radius legt das Team fest)

lib.callback.register('ds_mechaniker:server:punktSetzen', function(src, id, key, wert)
    local w = werkstattDef(id)
    if not w then return false, 'Werkstatt nicht gefunden.' end
    local team = IsPlayerAceAllowed(src, 'command.werkstattpunkt')
    if not team then
        if not darfTore(src, w) then return false, 'Nicht erlaubt.' end
        if key == 'coords' or key == 'radius' then return false, 'Halle und Radius legt das Team fest.' end
        if not Config.Bereit(w) then return false, 'Die Werkstatt ist noch nicht eingerichtet.' end
        local ped = GetPlayerPed(src)
        local veh = GetVehiclePedIsIn(ped, false)
        local c = GetEntityCoords((key == 'spawn' or (key == 'tuning' and veh ~= 0)) and veh ~= 0 and veh or ped)
        local alt = key == 'fahrzeuge' and w.fahrzeuge.point or key == 'spawn' and w.fahrzeuge.spawn or w[key]
        if alt and #(vec3(alt.x, alt.y, alt.z) - c) > INHABER_MAX then return false, ('Höchstens %.0f m vom bisherigen Punkt.'):format(INHABER_MAX) end
        if #(c - w.coords) > w.radius + 15.0 then return false, 'Der Punkt muss in der Werkstatt liegen.' end
    end
    punkte[w.id] = punkte[w.id] or {}
    if key == 'radius' then
        local r = tonumber(wert)
        if not r or r < 5 or r > 60 then return false, 'Radius zwischen 5 und 60 m.' end
        punkte[w.id].radius = math.floor(r * 10 + 0.5) / 10
    else
        local gueltig = false
        for _, p in ipairs(Config.Punkte) do if p.key == key then gueltig = true end end
        if not gueltig then return false, 'Unbekannter Punkt.' end
        local ped = GetPlayerPed(src)
        local veh = GetVehiclePedIsIn(ped, false)
        if key == 'spawn' and veh == 0 then return false, 'Für den Ausparkplatz im Fahrzeug sitzen (Blickrichtung zählt).' end
        local ent = (key == 'spawn' or (key == 'tuning' and veh ~= 0)) and veh or ped
        local c = GetEntityCoords(ent)
        punkte[w.id][key] = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ent) }
    end
    punkteSpeichern()
    log(('%s setzt Werkstatt-Punkt „%s“ (%s)'):format(charName(src), key, w.label), { source = src })
    return true, Config.Bereit(w) and ('%s: gespeichert – Werkstatt in Betrieb.'):format(w.label) or ('%s: gespeichert.'):format(w.label)
end)

lib.callback.register('ds_mechaniker:server:punktZuruecksetzen', function(src, id, key)
    if not IsPlayerAceAllowed(src, 'command.werkstattpunkt') then return false, 'Nicht erlaubt.' end
    local w = werkstattDef(id)
    if not w or not punkte[w.id] then return false, 'Nichts gespeichert.' end
    if key == '*' then punkte[w.id] = nil else punkte[w.id][key] = nil end
    punkteSpeichern()
    log(('%s setzt Werkstatt-Punkt „%s“ (%s) zurück'):format(charName(src), key == '*' and 'alle' or key, w.label), { source = src })
    return true, ('%s: auf Standard zurückgesetzt.'):format(w.label)
end)

---------------------------------------------------------------------------
-- Werkstatt-Tore über ox_doorlock: wir merken uns je Werkstatt die Tür-IDs (KVP), ox_doorlock steuert Tür, Animation
-- und [E]-Bedienung. Wer öffnen darf, entscheidet unser Hook „doorAuthorization“ (Türnamen „ds_werkstatt:<id>:<key>“).
---------------------------------------------------------------------------

local tore = {}
do
    local ok, t = pcall(json.decode, GetResourceKvpString('werkstatt_tore') or '')
    if ok and type(t) == 'table' then tore = t end
end
local function toreSpeichern()
    SetResourceKvp('werkstatt_tore', json.encode(tore))
    GlobalState.ds_werkstatt_tore = tore
end
local function doorlock() return GetResourceState('ox_doorlock') == 'started' and exports.ox_doorlock or nil end

---Tore einrichten: Team, Werkstattleitung der Stadt (Staatswerkstatt) oder Betreiber-Firma mit „Betriebe übernehmen“
darfTore = function(src, w)
    if not w then return false end
    if IsPlayerAceAllowed(src, 'command.werkstattpunkt') then return true end
    if Betreiber.von(w) then
        local ok, darf = pcall(function() return exports.ds_firmen:BetriebVerwalten(src, Config.Job, w.id) end)
        return ok and darf == true
    end
    local p = getPlayer(src)
    return p ~= nil and p.PlayerData.job.name == Config.Job and p.PlayerData.job.isboss == true and Betreiber.dienst(src) == nil
end

---Öffnen/schließen: Personal genau dieser Werkstatt im Dienst (Firmenwerkstatt: nur deren Personal) – oder wer die Tore einrichtet
local function darfSchalten(src, w)
    return w ~= nil and ((isMechanic(src) and Betreiber.darf(src, w)) or darfTore(src, w))
end

---Tür in ox_doorlock anlegen, falls es sie (noch) nicht gibt; Automatik = Rolltor öffnet beim Aufschließen selbst
local function torTuer(wid, t)
    local dl = doorlock()
    if not dl then return end
    if t.doorId and dl:getDoor(t.doorId) then return end
    t.key = t.key or ('%x%x'):format(os.time(), math.random(0, 0xffff))
    local ok, id = pcall(function()
        return dl:createDoor({ name = ('ds_werkstatt:%s:%s'):format(wid, t.key), model = t.model, coords = vec3(t.x, t.y, t.z), heading = t.h or 0.0,
            state = t.zu == false and 0 or 1, maxDistance = 5.0, auto = not t.halten or nil, holdOpen = t.halten or nil })
    end)
    if ok and id then t.doorId = id else print(('[ds_mechaniker] Tor %s konnte in ox_doorlock nicht angelegt werden: %s'):format(t.key, tostring(id))) end
end

local function alleTueren()
    local neu = false
    for wid, l in pairs(tore) do
        for _, t in ipairs(l) do
            local vorher = t.doorId
            torTuer(wid, t)
            if t.doorId ~= vorher then neu = true end
        end
    end
    if neu then toreSpeichern() else GlobalState.ds_werkstatt_tore = tore end
end

local hookId
local function hookSetzen()
    local dl = doorlock()
    if not dl then return end
    if hookId then pcall(function() dl:removeResourceHook(hookId) end) end
    hookId = dl:registerHook('doorAuthorization', function(payload)
        local wid = payload.door and payload.door.name and payload.door.name:match('^ds_werkstatt:([^:]+):')
        if not wid then return end
        return darfSchalten(payload.source, werkstattDef(wid))
    end, { nameFilter = '^ds_werkstatt:' })
end

AddEventHandler('ox_doorlock:loaded', function() hookSetzen() alleTueren() end)
AddEventHandler('onResourceStart', function(res) if res == 'ox_doorlock' then SetTimeout(3000, function() hookSetzen() alleTueren() end) end end)
CreateThread(function()
    while GetResourceState('ox_doorlock') ~= 'started' do Wait(1000) end
    Wait(3000)
    hookSetzen()
    alleTueren()
end)

-- Zustand mitschreiben (Menü/Anzeige), wenn jemand über ox_doorlock auf- oder abschließt
AddEventHandler('ox_doorlock:stateChanged', function(_, doorId, gesperrt)
    for _, l in pairs(tore) do
        for _, t in ipairs(l) do
            if t.doorId == doorId then t.zu = gesperrt == true toreSpeichern() return end
        end
    end
end)

local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end

lib.callback.register('ds_mechaniker:server:toreDarf', function(src, id)
    return darfTore(src, werkstattDef(id))
end)

lib.callback.register('ds_mechaniker:server:torEintragen', function(src, id, d)
    local w = werkstattDef(id)
    if not darfTore(src, w) then return false, 'Tore richtet die Werkstattleitung bzw. der Betreiber ein.' end
    if not Config.Bereit(w) then return false, 'Die Werkstatt ist noch nicht eingerichtet (/werkstattpunkt).' end
    if not doorlock() then return false, 'ox_doorlock läuft nicht.' end
    if type(d) ~= 'table' then return false, 'Ungültige Auswahl.' end
    local model, x, y, z = math.floor(zahl(d.model) or 0), zahl(d.x), zahl(d.y), zahl(d.z)
    if model == 0 or not x or not y or not z then return false, 'Kein Tor erkannt.' end
    local pos = vec3(x, y, z)
    if #(pedCoords(src) - pos) > 20.0 then return false, 'Zu weit weg – geh näher an das Tor.' end
    if #(pos - w.coords) > w.radius + Config.Tore.umkreis then return false, 'Das Tor gehört nicht zu dieser Werkstatt.' end
    for wid, l in pairs(tore) do
        for _, t in ipairs(l) do
            if t.model == model and #(vec3(t.x, t.y, t.z) - pos) < 0.5 then
                return false, wid == w.id and 'Dieses Tor ist schon eingetragen.' or 'Dieses Tor gehört schon zu einer anderen Werkstatt.'
            end
        end
    end
    tore[w.id] = tore[w.id] or {}
    if #tore[w.id] >= Config.Tore.max then return false, ('Höchstens %d Tore je Werkstatt.'):format(Config.Tore.max) end
    local r = function(v) return math.floor(v * 100 + 0.5) / 100 end
    local t = { model = model, x = r(x), y = r(y), z = r(z), h = zahl(d.h) or 0.0, zu = true }
    torTuer(w.id, t)
    if not t.doorId then return false, 'Das Tor konnte nicht angelegt werden (ox_doorlock).' end
    tore[w.id][#tore[w.id] + 1] = t
    toreSpeichern()
    log(('%s trägt ein Tor bei %s ein (ox_doorlock #%d)'):format(charName(src), w.label, t.doorId), { source = src })
    return true, 'Tor eingetragen und abgeschlossen. Öffnen: [E] am Tor oder [Pos1] – Mechaniker dieser Werkstatt im Dienst.'
end)

lib.callback.register('ds_mechaniker:server:torAendern', function(src, id, i, aktion)
    local w = werkstattDef(id)
    if not darfTore(src, w) then return false, 'Nicht erlaubt.' end
    local l = tore[w.id] or {}
    local t = l[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    local dl = doorlock()
    if aktion == 'entfernen' then
        if dl and t.doorId and dl:getDoor(t.doorId) then pcall(function() dl:removeDoor(t.doorId) end) end
        table.remove(l, tonumber(i))
        if #l == 0 then tore[w.id] = nil end
        toreSpeichern()
        return true, 'Tor ausgetragen – es ist wieder ein normales Tor.'
    elseif aktion == 'modus' then
        t.halten = not t.halten or nil
        if dl and t.doorId then pcall(function() dl:editDoor(t.doorId, { auto = not t.halten or '', holdOpen = t.halten or '' }) end) end
        toreSpeichern()
        return true, t.halten and 'Modus: Offen halten – aufgeschlossen bleibt das Tor offen.' or 'Modus: Automatik – aufgeschlossen öffnet das Tor selbst (Rolltor).'
    end
    return false
end)

---Fernbedienung [Pos1] und Menü: auf-/abschließen über ox_doorlock
lib.callback.register('ds_mechaniker:server:torSchalten', function(src, id, i)
    local w = werkstattDef(id)
    if not w or not Config.Bereit(w) then return false end
    local t = (tore[w.id] or {})[tonumber(i) or 0]
    local dl = doorlock()
    if not t or not dl or not t.doorId then return false, 'Tor nicht verfügbar.' end
    if not darfSchalten(src, w) then return false, 'Nur das Personal dieser Werkstatt im Dienst.' end
    if #(pedCoords(src) - vec3(t.x, t.y, t.z)) > Config.Tore.reichweite then return false, 'Zu weit entfernt.' end
    local tuer = dl:getDoor(t.doorId)
    if not tuer then return false, 'Tor nicht verfügbar.' end
    local zu = tuer.state ~= 1
    dl:setDoorState(t.doorId, zu and 1 or 0)
    t.zu = zu
    toreSpeichern()
    return true, zu and 'Tor geschlossen und abgeschlossen.' or 'Tor geöffnet.'
end)

---------------------------------------------------------------------------
-- Leistungen je Werkstatt (Tuning, Abschleppen): Werkstattleitung bzw. Betreiber-Firma entscheidet, Standard = alles
---------------------------------------------------------------------------

local leistungen = {}
do
    local ok, t = pcall(json.decode, GetResourceKvpString('werkstatt_leistungen') or '')
    if ok and type(t) == 'table' then leistungen = t end
    GlobalState.ds_werkstatt_leistungen = leistungen
end

---Bietet die Werkstatt diese Leistung an? (art: 'tuning' | 'abschleppen')
local function bietetWerkstatt(wid, art)
    local l = leistungen[wid]
    return not l or l[art] ~= false
end

---Bietet der Arbeitgeber dieses Mechanikers die Leistung an? Firmenpersonal: seine Werkstatt; Stadt: alle Stadtwerkstätten wie bisher
local function bietet(src, art)
    local d = Betreiber.dienst(src)
    if d and d.kennung then return bietetWerkstatt(d.kennung, art) end
    return true
end

---Tuning-Plätze für qbx_customs (Override): nur Werkstätten in Betrieb, mit Tuning-Platz und Leistung „Tuning“
tuningZonenSenden = function()
    local l = {}
    for _, w in ipairs(Config.Werkstaetten) do
        if Config.Bereit(w) and w.tuning and bietetWerkstatt(w.id, 'tuning') then
            l[#l + 1] = { id = w.id, label = w.label, x = w.tuning.x, y = w.tuning.y, z = w.tuning.z }
        end
    end
    GlobalState.ds_tuningzonen = l
end
tuningZonenSenden()

lib.callback.register('ds_mechaniker:server:leistungSetzen', function(src, id, art, an)
    local w = werkstattDef(id)
    if not darfTore(src, w) then return false, 'Leistungen legt die Werkstattleitung bzw. der Betreiber fest.' end
    if art ~= 'tuning' and art ~= 'abschleppen' then return false end
    leistungen[w.id] = leistungen[w.id] or {}
    leistungen[w.id][art] = an == true
    SetResourceKvp('werkstatt_leistungen', json.encode(leistungen))
    GlobalState.ds_werkstatt_leistungen = leistungen
    tuningZonenSenden()
    log(('%s: %s bei %s %s'):format(charName(src), art == 'tuning' and 'Tuning' or 'Abschleppen', w.label, an and 'angeboten' or 'nicht mehr angeboten'), { source = src })
    return true, ('%s: %s %s.'):format(w.label, art == 'tuning' and 'Tuning' or 'Abschleppen', an and 'wird angeboten' or 'wird nicht angeboten')
end)

---Für ds_firmen (Büro-Modus): Büro-PC-Punkt der Werkstatt oder nil
exports('BueroPunkt', function(id)
    local w = werkstattDef(id)
    if not Config.Bereit(w) or not w.buero then return nil end
    return { x = w.buero.x, y = w.buero.y, z = w.buero.z }
end)

---Für ds_firmen: Werkstatt in Betrieb (alle Punkte gesetzt)? Mit Hallenmitte für die Karte.
exports('WerkstattBereit', function(id)
    local w = werkstattDef(id)
    if not Config.Bereit(w) then return false end
    return true, { x = w.coords.x, y = w.coords.y, z = w.coords.z }
end)

---------------------------------------------------------------------------
-- Stempeluhr, Lager, Firmenfahrzeuge
---------------------------------------------------------------------------

-- Lager nur für Mechaniker des Arbeitgebers, dem die Werkstatt gehört (Gruppe allein reicht nicht: Firmenpersonal hat auch den Job)
local LAGER_VON = {}
for _, w in ipairs(Config.Werkstaetten) do LAGER_VON[Config.LagerId(w)] = w end
local lagerHook

local function lagerHookSetzen()
    if lagerHook then pcall(function() exports.ox_inventory:removeHooks(lagerHook) end) end
    lagerHook = exports.ox_inventory:registerHook('openInventory', function(payload)
        local w = LAGER_VON[payload.inventoryId]
        if not w then return end
        if Betreiber.darf(payload.source, w) then return end
        notify(payload.source, 'Dieses Lager gehört einem anderen Betrieb.', 'error')
        return false
    end, { inventoryFilter = { '^ds_werkstatt_lager' } })
end

AddEventHandler('onResourceStart', function(res) if res == 'ox_inventory' then SetTimeout(3000, lagerHookSetzen) end end)

CreateThread(function()
    lagerHookSetzen()
    for _, w in ipairs(Config.Werkstaetten) do
        exports.ox_inventory:RegisterStash(Config.LagerId(w), ('Lager %s'):format(w.label), 120, 2000000, false, { [Config.Job] = 0 })
        -- owner = true: jeder Mitarbeiter hat seinen eigenen Spind
        exports.ox_inventory:RegisterStash(Config.SpindId(w), 'Spind', Config.Spind.slots, Config.Spind.gewicht, true, { [Config.Job] = 0 })
    end
end)

lib.callback.register('ds_mechaniker:server:ausruestung', function(src)
    if not isMechanic(src) then return false, 'Nur im Dienst.' end
    local ws = Config.WerkstattAm(pedCoords(src), 'spind', 5.0)
    if not ws then return false, 'Zu weit vom Spind entfernt.' end
    if not Betreiber.darf(src, ws) then return false, 'Werkzeug gibt es nur in der Werkstatt deines Arbeitgebers.' end
    local ausgegeben = {}
    for _, a in ipairs(Config.Ausruestung) do
        local fehlt = a.anzahl - itemCount(src, a.item)
        if fehlt > 0 and exports.ox_inventory:CanCarryItem(src, a.item, fehlt) then
            exports.ox_inventory:AddItem(src, a.item, fehlt)
            ausgegeben[#ausgegeben + 1] = ('%dx %s'):format(fehlt, exports.ox_inventory:Items(a.item)?.label or a.item)
        end
    end
    if #ausgegeben == 0 then return false, 'Du hast schon alles dabei (oder keinen Platz).' end
    log(('%s holt Ausrüstung: %s'):format(charName(src), table.concat(ausgegeben, ', ')), { source = src })
    return true, ('Ausgegeben: %s'):format(table.concat(ausgegeben, ', '))
end)

---Dienst über das Werkstatt-Tablet (überall)
lib.callback.register('ds_mechaniker:server:dienstTablet', function(src)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return false, 'Du arbeitest nicht in der Werkstatt.' end
    -- Firmenwerkstatt: Ausstempeln setzt auch den Job zurück (Einstempeln nur an der Stempeluhr)
    local d = Betreiber.dienst(src)
    if d then return exports.ds_firmen:BetriebDienst(src, Config.Job, d.kennung) end
    local onduty = not p.PlayerData.job.onduty
    exports.qbx_core:SetJobDuty(src, onduty)
    log(('%s %s (Tablet)'):format(charName(src), onduty and 'hat sich zum Dienst gemeldet' or 'hat den Dienst beendet'), { source = src })
    return true, onduty and 'Dienst begonnen. Gutes Schaffen!' or 'Dienst beendet.'
end)

lib.callback.register('ds_mechaniker:server:dienst', function(src)
    local p = getPlayer(src)
    if not p then return false end
    local w = Config.WerkstattAm(pedCoords(src), 'stempeluhr', 5.0)
    if not w then return false, 'Zu weit von der Stempeluhr entfernt.' end
    -- Firmenwerkstatt: Dienst über ds_firmen (Job auf Zeit); Staatswerkstatt: wie bisher über den Qbox-Job
    local b, d = Betreiber.von(w), Betreiber.dienst(src)
    if b then return exports.ds_firmen:BetriebDienst(src, Config.Job, w.id) end
    if d then return false, ('Du arbeitest gerade für „%s“ – erst dort ausstempeln.'):format(d.name) end
    if p.PlayerData.job.name ~= Config.Job then return false, 'Du arbeitest nicht in der Werkstatt.' end
    local onduty = not p.PlayerData.job.onduty
    exports.qbx_core:SetJobDuty(src, onduty)
    log(('%s %s'):format(charName(src), onduty and 'hat sich zum Dienst gemeldet' or 'hat den Dienst beendet'), { source = src })
    return true, onduty and 'Dienst begonnen. Gutes Schaffen!' or 'Dienst beendet.'
end)

local function deleteFirmenwagen(src)
    local veh = firmenwagen[src]
    firmenwagen[src] = nil
    if veh and DoesEntityExist(veh) then DeleteEntity(veh) end
end

local function spawnFrei(coords)
    for _, veh in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(veh) - coords.xyz) < 4.0 then return false end
    end
    return true
end

lib.callback.register('ds_mechaniker:server:fahrzeug', function(src, index)
    if not isMechanic(src) then return false, 'Nur im Dienst.' end
    local cfg = Config.Fahrzeuge[tonumber(index) or 0]
    if not cfg then return false end
    local w = Config.WerkstattAm(pedCoords(src), 'fahrzeuge', 8.0)
    if not w then return false, 'Zu weit entfernt.' end
    if not Betreiber.darf(src, w) then return false, 'Die Fahrzeuge gehören einem anderen Betrieb.' end
    if Config.Abschleppen.modelle[cfg.model] and not bietetWerkstatt(w.id, 'abschleppen') then return false, 'Diese Werkstatt bietet kein Abschleppen an.' end
    if firmenwagen[src] and DoesEntityExist(firmenwagen[src]) then return false, 'Du hast schon ein Firmenfahrzeug draußen.' end
    local spawn = w.fahrzeuge.spawn
    if not spawnFrei(spawn) then return false, 'Der Stellplatz ist belegt.' end
    local plate = ('WERK%04d'):format(math.random(0, 9999))
    local okSpawn, netId, veh = pcall(qbx.spawnVehicle, { model = cfg.model, spawnSource = spawn, props = { plate = plate, fuelLevel = 100.0 } })
    if not okSpawn or not netId then return false, 'Fahrzeug konnte nicht erzeugt werden.' end
    Entity(veh).state:set('ds_init', true, true)
    Entity(veh).state:set('fuel', 100.0, true)
    Entity(veh).state:set('ds_firmenfahrzeug', true, true)
    SetEntityOrphanMode(veh, 2)
    if started('ds_vehiclekeys') then
        exports.ds_vehiclekeys:GiveTempKey(src, plate)
        exports.ds_vehiclekeys:SetLockState(veh, 'unlock')
    end
    firmenwagen[src] = veh
    return true, ('%s steht bereit (%s).'):format(cfg.label, plate)
end)

lib.callback.register('ds_mechaniker:server:fahrzeugZurueck', function(src)
    local veh = firmenwagen[src]
    if not veh or not DoesEntityExist(veh) then firmenwagen[src] = nil return false, 'Du hast kein Firmenfahrzeug draußen.' end
    -- irgendwo an/in einer Werkstatt: Ausgabe, Ausparkplatz oder in der Halle (nicht nur 25 m um den Ausgabe-Punkt)
    local vc = GetEntityCoords(veh)
    local an = Config.WerkstattAm(vc, 'fahrzeuge', 25.0) or Config.WerkstattIn(vc)
    if not an then
        for _, w in ipairs(Config.Aktive()) do if #(vc - w.fahrzeuge.spawn.xyz) <= 25.0 then an = w end end
    end
    if not an then return false, 'Stell das Fahrzeug erst an einer Werkstatt ab (Halle, Ausgabe oder Ausparkplatz).' end
    deleteFirmenwagen(src)
    return true, 'Fahrzeug zurückgegeben.'
end)

---------------------------------------------------------------------------
-- Großhandel
---------------------------------------------------------------------------

lib.callback.register('ds_mechaniker:server:kaufen', function(src, item, anzahl)
    local ok, player = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    if player.PlayerData.job.grade.level < Config.Grosshandel.minRang then return false, 'Einkaufen dürfen erst Gesellen.' end
    if not near(src, Config.Grosshandel.npc.coords.xyz, 6.0) then return false, 'Zu weit entfernt.' end
    local preis = Config.Grosshandel.preise[item]
    anzahl = math.floor(tonumber(anzahl) or 0)
    if not preis or anzahl < 1 or anzahl > 50 then return false, 'Ungültige Menge.' end
    if not exports.ox_inventory:CanCarryItem(src, item, anzahl) then return false, 'Das kannst du nicht mehr tragen.' end
    local total = preis * anzahl
    local label = exports.ox_inventory:Items(item)?.label or item
    if not Betreiber.bezahlen(src, total, ('%dx %s'):format(anzahl, label), Config.Grosshandel.label) then return false, ('Das Firmenkonto reicht nicht (%s).'):format(money(total)) end
    exports.ox_inventory:AddItem(src, item, anzahl)
    log(('%s kauft %dx %s für %s (Firmenkonto)'):format(charName(src), anzahl, label, money(total)), { source = src })
    return true, ('%dx %s gekauft (%s vom Firmenkonto).'):format(anzahl, label, money(total))
end)

---------------------------------------------------------------------------
-- Teile-Bestellung (Werkstatt-Tablet): Lieferung ins Lager oder Abholung am Großhandel
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_werkstatt_bestellungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `job` varchar(50) NOT NULL,
            `citizenid` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `posten` longtext NOT NULL,
            `art` varchar(16) NOT NULL,
            `summe` int(11) NOT NULL DEFAULT 0,
            `gebuehr` int(11) NOT NULL DEFAULT 0,
            `status` varchar(20) NOT NULL,
            `faellig` int(11) NOT NULL DEFAULT 0,
            `ziel` varchar(20) DEFAULT NULL,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `job_status` (`job`, `status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    -- ältere Tabellen ohne Zielwerkstatt nachrüsten
    local hatZiel = MySQL.scalar.await("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'ds_werkstatt_bestellungen' AND COLUMN_NAME = 'ziel'")
    if hatZiel == 0 then MySQL.query.await('ALTER TABLE ds_werkstatt_bestellungen ADD COLUMN `ziel` varchar(20) DEFAULT NULL AFTER `faellig`') end
end)

local function zielWerkstatt(id)
    return Config.WerkstattById(id) or Config.Werkstaetten[1]
end

local STATUS = {
    unterwegs = 'Lieferung unterwegs',
    geliefert = 'Im Lager eingetroffen',
    kommissionierung = 'Wird zusammengestellt',
    abholbereit = 'Abholbereit am Großhandel',
    abgeholt = 'Abgeholt',
}

local function itemLabel(item) return exports.ox_inventory:Items(item)?.label or item end

local function postenText(posten)
    local parts = {}
    for _, p in ipairs(posten) do
        local offen = p.offen and p.offen < p.anzahl and p.offen > 0 and (' (noch %d offen)'):format(p.offen) or ''
        parts[#parts + 1] = ('%dx %s%s'):format(p.anzahl, itemLabel(p.item), offen)
    end
    return table.concat(parts, ', ')
end

local function mechanikerBenachrichtigen(msg, kind, konto)
    for _, m in ipairs(mechanicsOnDuty(konto)) do notify(m, msg, kind or 'inform', 'Teile-Bestellung') end
end

lib.callback.register('ds_mechaniker:server:katalog', function(src)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return end
    local artikel = {}
    for item, preis in pairs(Config.Grosshandel.preise) do
        local def = exports.ox_inventory:Items(item)
        artikel[#artikel + 1] = { item = item, label = def and def.label or item, preis = preis, gewicht = def and def.weight or 0, beschreibung = def and def.description or '' }
    end
    table.sort(artikel, function(a, b) return a.preis < b.preis end)
    local now = os.time()
    local konto = Betreiber.konto(src)
    local rows = MySQL.query.await('SELECT id, name, posten, art, summe, gebuehr, status, faellig, ziel, UNIX_TIMESTAMP(erstellt) AS erstellt FROM ds_werkstatt_bestellungen WHERE job = ? ORDER BY id DESC LIMIT 15', { konto }) or {}
    local bestellungen = {}
    for _, r in ipairs(rows) do
        local posten = json.decode(r.posten) or {}
        bestellungen[#bestellungen + 1] = {
            id = r.id, name = r.name, text = postenText(posten), art = r.art, summe = r.summe + r.gebuehr,
            ziel = r.art == 'lieferung' and zielWerkstatt(r.ziel).label or nil,
            status = r.status, statusText = STATUS[r.status] or r.status,
            restSek = (r.status == 'unterwegs' or r.status == 'kommissionierung') and math.max(0, r.faellig - now) or nil,
        }
    end
    return {
        artikel = artikel, bestellungen = bestellungen,
        gebuehr = Config.Bestellung.liefergebuehr, lieferMin = math.ceil(Config.Bestellung.lieferzeit / 60), abholMin = math.ceil(Config.Bestellung.abholzeit / 60),
        maxMenge = Config.Bestellung.maxMenge, maxPositionen = Config.Bestellung.maxPositionen,
        darf = p.PlayerData.job.grade.level >= Config.Bestellung.minRang and p.PlayerData.job.onduty,
        konto = Betreiber.kontostand(src),
        werkstaetten = (function()
            local list = {}
            for _, w in ipairs(Betreiber.werkstaetten(src)) do list[#list + 1] = { id = w.id, label = w.label } end
            return list
        end)(),
        hier = (inWerkstatt(src) or {}).id,
    }
end)

lib.callback.register('ds_mechaniker:server:bestellen', function(src, posten, art, zielId)
    local ok, player = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    if player.PlayerData.job.grade.level < Config.Bestellung.minRang then return false, 'Bestellen dürfen erst Gesellen.' end
    if art ~= 'lieferung' and art ~= 'abholung' then return false, 'Lieferart wählen.' end
    local ziel = art == 'lieferung' and Config.WerkstattById(zielId) or nil
    if art == 'lieferung' and not (ziel and Betreiber.darf(src, ziel)) then return false, 'Lieferadresse (eigene Werkstatt) wählen.' end
    if type(posten) ~= 'table' or #posten == 0 then return false, 'Der Warenkorb ist leer.' end
    if #posten > Config.Bestellung.maxPositionen then return false, ('Höchstens %d Positionen je Bestellung.'):format(Config.Bestellung.maxPositionen) end
    local clean, summe, seen = {}, 0, {}
    for _, p in ipairs(posten) do
        local item, anzahl = type(p) == 'table' and p.item, type(p) == 'table' and math.floor(tonumber(p.anzahl) or 0)
        local preis = item and Config.Grosshandel.preise[item]
        if not preis or seen[item] or anzahl < 1 or anzahl > Config.Bestellung.maxMenge then return false, 'Ungültige Position im Warenkorb.' end
        seen[item] = true
        summe = summe + preis * anzahl
        clean[#clean + 1] = { item = item, anzahl = anzahl, offen = anzahl }
    end
    local gebuehr = art == 'lieferung' and Config.Bestellung.liefergebuehr or 0
    local total = summe + gebuehr
    local text = postenText(clean)
    local zweck = ('Teilebestellung (%s): %s'):format(art == 'lieferung' and 'Lieferung' or 'Abholung', text):sub(1, 150)
    if not Betreiber.bezahlen(src, total, zweck, Config.Grosshandel.label) then return false, ('Das Firmenkonto reicht nicht (%s).'):format(money(total)) end
    local faellig = os.time() + (art == 'lieferung' and Config.Bestellung.lieferzeit or Config.Bestellung.abholzeit)
    local id = MySQL.insert.await('INSERT INTO ds_werkstatt_bestellungen (job, citizenid, name, posten, art, summe, gebuehr, status, faellig, ziel) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        Betreiber.konto(src), player.PlayerData.citizenid, charName(src), json.encode(clean), art, summe, gebuehr,
        art == 'lieferung' and 'unterwegs' or 'kommissionierung', faellig, ziel and ziel.id or nil,
    })
    log(('%s bestellt %s (%s) für %s'):format(charName(src), text, art, money(total)), { source = src })
    if art == 'lieferung' then
        return true, ('Bestellung #%d aufgegeben (%s inkl. Liefergebühr). Lieferung ins Lager %s in ca. %d Min.'):format(id, money(total), ziel.label, math.ceil(Config.Bestellung.lieferzeit / 60))
    end
    return true, ('Bestellung #%d aufgegeben (%s). Abholbereit am Großhandel in ca. %d Min.'):format(id, money(total), math.ceil(Config.Bestellung.abholzeit / 60))
end)

local lagerVoll = {} -- Bestell-ID -> true (nur einmal melden)

local function lieferungenPruefen()
    local rows = MySQL.query.await("SELECT id, job, posten, art, status, ziel FROM ds_werkstatt_bestellungen WHERE status IN ('unterwegs', 'kommissionierung') AND faellig <= ?", { os.time() }) or {}
    for _, r in ipairs(rows) do
        local posten = json.decode(r.posten) or {}
        if r.status == 'kommissionierung' then
            MySQL.update.await('UPDATE ds_werkstatt_bestellungen SET status = ? WHERE id = ?', { 'abholbereit', r.id })
            mechanikerBenachrichtigen(('Bestellung #%d liegt am %s zur Abholung bereit.'):format(r.id, Config.Grosshandel.label), 'success', r.job)
        else
            local w = zielWerkstatt(r.ziel)
            local lager = Config.LagerId(w)
            local passt = true
            for _, p in ipairs(posten) do
                if not exports.ox_inventory:CanCarryItem(lager, p.item, p.anzahl) then passt = false break end
            end
            if passt then
                for _, p in ipairs(posten) do exports.ox_inventory:AddItem(lager, p.item, p.anzahl) end
                MySQL.update.await('UPDATE ds_werkstatt_bestellungen SET status = ? WHERE id = ?', { 'geliefert', r.id })
                lagerVoll[r.id] = nil
                mechanikerBenachrichtigen(('Lieferung #%d ist eingetroffen und liegt im Lager %s: %s'):format(r.id, w.label, postenText(posten)), 'success', r.job)
                log(('Teilelieferung #%d ins Lager %s: %s'):format(r.id, w.label, postenText(posten)))
            elseif not lagerVoll[r.id] then
                lagerVoll[r.id] = true
                mechanikerBenachrichtigen(('Lieferung #%d wartet vor der Tür – im Lager %s ist kein Platz.'):format(r.id, w.label), 'error', r.job)
            end
        end
    end
end

CreateThread(function()
    Wait(15000)
    while true do
        lieferungenPruefen()
        Wait(20000)
    end
end)

lib.callback.register('ds_mechaniker:server:abholbereit', function(src)
    if not isMechanic(src) then return end
    local rows = MySQL.query.await("SELECT id, name, posten FROM ds_werkstatt_bestellungen WHERE job = ? AND status = 'abholbereit' ORDER BY id", { Betreiber.konto(src) }) or {}
    local list = {}
    for _, r in ipairs(rows) do list[#list + 1] = { id = r.id, name = r.name, text = postenText(json.decode(r.posten) or {}) } end
    return list
end)

lib.callback.register('ds_mechaniker:server:abholen', function(src, id)
    if not isMechanic(src) then return false, 'Nur Mechaniker im Dienst.' end
    if not near(src, Config.Grosshandel.npc.coords.xyz, 6.0) then return false, 'Zu weit entfernt.' end
    local row = MySQL.single.await("SELECT id, posten FROM ds_werkstatt_bestellungen WHERE id = ? AND job = ? AND status = 'abholbereit'", { tonumber(id) or 0, Betreiber.konto(src) })
    if not row then return false, 'Bestellung nicht gefunden oder schon abgeholt.' end
    local posten = json.decode(row.posten) or {}
    local erhalten, rest = {}, 0
    for _, p in ipairs(posten) do
        local offen = p.offen or p.anzahl
        local n = math.min(offen, exports.ox_inventory:CanCarryAmount(src, p.item) or 0)
        if n > 0 and exports.ox_inventory:AddItem(src, p.item, n) then
            offen = offen - n
            erhalten[#erhalten + 1] = ('%dx %s'):format(n, itemLabel(p.item))
        end
        p.offen = offen
        rest = rest + offen
    end
    if #erhalten == 0 then return false, 'Du kannst nichts mehr tragen. Inventar leeren oder mit Kollegen kommen.' end
    MySQL.update.await('UPDATE ds_werkstatt_bestellungen SET posten = ?, status = ? WHERE id = ?', { json.encode(posten), rest > 0 and 'abholbereit' or 'abgeholt', row.id })
    log(('%s holt Bestellung #%d ab: %s'):format(charName(src), row.id, table.concat(erhalten, ', ')), { source = src })
    if rest > 0 then return true, ('Erhalten: %s. Rest (%d Teile) bleibt zur Abholung liegen.'):format(table.concat(erhalten, ', '), rest) end
    return true, ('Bestellung #%d vollständig abgeholt: %s'):format(row.id, table.concat(erhalten, ', '))
end)

---------------------------------------------------------------------------
-- Werkstatt-Tablet: Übersicht und Lager
---------------------------------------------------------------------------

lib.callback.register('ds_mechaniker:server:tablet', function(src)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return end
    local job = p.PlayerData.job
    local konto = Betreiber.konto(src)
    local kollegen = {}
    for _, m in ipairs(mechanicsOnDuty(konto)) do kollegen[#kollegen + 1] = charName(m) end
    local offen, now = 0, os.time()
    for _, a in pairs(auftraege) do
        if now - a.zeit <= Config.Ruf.ablauf then offen = offen + 1 end
    end
    offen = offen + (MySQL.scalar.await("SELECT COUNT(*) FROM ds_werkstatt_auftraege WHERE job = ? AND status IN ('offen', 'arbeit')", { konto }) or 0)
    local unterwegs = MySQL.scalar.await("SELECT COUNT(*) FROM ds_werkstatt_bestellungen WHERE job = ? AND status IN ('unterwegs', 'kommissionierung', 'abholbereit')", { konto }) or 0
    return {
        name = charName(src), rang = job.grade.name, level = job.grade.level, dienst = job.onduty, chef = job.isboss,
        werkstatt = (inWerkstatt(src) or {}).label or Betreiber.name(src),
        konto = Betreiber.kontostand(src),
        kollegen = kollegen, auftraege = offen, bestellungen = unterwegs,
        darfBestellen = job.grade.level >= Config.Bestellung.minRang, darfHU = job.grade.level >= Config.HU.minRang,
    }
end)

lib.callback.register('ds_mechaniker:server:lager', function(src)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return end
    local hier = inWerkstatt(src)
    local result = {}
    for _, w in ipairs(Betreiber.werkstaetten(src)) do
        local summe = {}
        for _, item in pairs(exports.ox_inventory:GetInventoryItems(Config.LagerId(w)) or {}) do
            if item and item.name then summe[item.name] = (summe[item.name] or 0) + (item.count or 0) end
        end
        local list = {}
        for name, count in pairs(summe) do list[#list + 1] = { name = name, label = itemLabel(name), anzahl = count, teil = Config.Grosshandel.preise[name] ~= nil } end
        table.sort(list, function(x, y) return x.label < y.label end)
        result[#result + 1] = { id = w.id, label = w.label, hier = hier and hier.id == w.id or false, liste = list }
    end
    return result
end)

-- Startkapital der Werkstatt: zentral über ds_haushalt (aus der Staatskasse)

---------------------------------------------------------------------------
-- Abschleppen (Ladung am Plateauwagen merken)
---------------------------------------------------------------------------

RegisterNetEvent('ds_mechaniker:server:ladung', function(flatbedNet, carNet)
    local src = source
    if not isMechanic(src) then return end
    local flatbed = vehicleFromNet(flatbedNet)
    if not flatbed or #(GetEntityCoords(flatbed) - GetEntityCoords(GetPlayerPed(src))) > 20.0 then return end
    if carNet ~= nil and not vehicleFromNet(carNet) then return end
    Entity(flatbed).state:set('ds_ladung', carNet, true)
    if carNet then log(('%s lädt %s auf den Abschleppwagen'):format(charName(src), GetVehicleNumberPlateText(vehicleFromNet(carNet))), { source = src }) end
end)

---------------------------------------------------------------------------
-- Pannenhilfe-Aufträge
---------------------------------------------------------------------------

local function aufraeumen()
    local now = os.time()
    for id, a in pairs(auftraege) do
        if now - a.zeit > Config.Ruf.ablauf then auftraege[id] = nil end
    end
end

lib.callback.register('ds_mechaniker:server:ruf', function(src, art, text, street)
    local p = getPlayer(src)
    if not p then return end
    local now = os.time()
    if letzterRuf[src] and now - letzterRuf[src] < Config.Ruf.cooldown then return { fehler = 'Du hast gerade erst angerufen.' } end
    local mechaniker = {}
    for _, m in ipairs(mechanicsOnDuty()) do
        if art ~= 'abschleppen' or bietet(m, 'abschleppen') then mechaniker[#mechaniker + 1] = m end
    end
    if #mechaniker == 0 then return { keiner = true } end
    letzterRuf[src] = now
    aufraeumen()
    auftragId = auftragId + 1
    local a = {
        id = auftragId, src = src, name = charName(src), telefon = p.PlayerData.charinfo.phone,
        art = art == 'abschleppen' and 'abschleppen' or 'panne',
        text = type(text) == 'string' and text:sub(1, 200) or '',
        strasse = type(street) == 'string' and street:sub(1, 80) or '',
        coords = GetEntityCoords(GetPlayerPed(src)), zeit = now,
    }
    auftraege[a.id] = a
    for _, m in ipairs(mechaniker) do
        TriggerClientEvent('ds_mechaniker:client:neuerAuftrag', m, { id = a.id, art = a.art, strasse = a.strasse, name = a.name })
    end
    log(('Pannenhilfe-Ruf #%d von %s (%s)'):format(a.id, a.name, a.art), { source = src })
    return { ok = true, anzahl = #mechaniker }
end)

local function auftragsListe()
    aufraeumen()
    local list, now = {}, os.time()
    for _, a in pairs(auftraege) do
        list[#list + 1] = { id = a.id, art = a.art, name = a.name, telefon = a.telefon, text = a.text, strasse = a.strasse,
            minuten = math.floor((now - a.zeit) / 60), mechaniker = a.mechaniker and a.mechanikerName or nil }
    end
    table.sort(list, function(x, y) return x.id > y.id end)
    return list
end

lib.callback.register('ds_mechaniker:server:auftraege', function(src)
    if not isMechanic(src) then return end
    return auftragsListe()
end)

local function annehmen(src, id)
    local a = auftraege[tonumber(id) or 0]
    if not a then return false, 'Auftrag nicht mehr offen.' end
    if a.mechaniker and a.mechaniker ~= src then return false, ('Schon übernommen von %s.'):format(a.mechanikerName) end
    if a.art == 'abschleppen' and not bietet(src, 'abschleppen') then return false, 'Deine Werkstatt bietet kein Abschleppen an.' end
    a.mechaniker, a.mechanikerName = src, charName(src)
    if GetPlayerPed(a.src) ~= 0 then
        notify(a.src, ('%s von %s ist auf dem Weg zu dir.'):format(a.mechanikerName, Betreiber.name(src)), 'success', 'Pannenhilfe')
        a.coords = GetEntityCoords(GetPlayerPed(a.src))
    end
    return true, a.coords
end

lib.callback.register('ds_mechaniker:server:annehmen', function(src, id)
    if not isMechanic(src) then return end
    return annehmen(src, id)
end)

local function erledigt(src, id)
    id = tonumber(id) or 0
    if auftraege[id] then
        log(('Pannenhilfe-Auftrag #%d erledigt von %s'):format(id, charName(src)), { source = src })
        auftraege[id] = nil
    end
    return true
end

lib.callback.register('ds_mechaniker:server:erledigt', function(src, id)
    if not isMechanic(src) then return end
    return erledigt(src, id)
end)

-- Dienste-App im Handy (ds_handy)
exports('GetAuftraege', function() aufraeumen() return auftragsListe() end)
exports('Annehmen', function(src, id) if isMechanic(src) then return annehmen(src, id) end end)
exports('Erledigt', function(src, id) if isMechanic(src) then return erledigt(src, id) end end)

---------------------------------------------------------------------------
-- Werkstatt-Aufträge (vom Mechaniker angelegt: Kunde in der Halle, Anruf, Termin)
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_werkstatt_auftraege` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `job` varchar(50) NOT NULL,
            `werkstatt` varchar(20) NOT NULL,
            `kunde` varchar(100) NOT NULL,
            `citizenid` varchar(50) DEFAULT NULL,
            `telefon` varchar(30) DEFAULT NULL,
            `kennzeichen` varchar(12) DEFAULT NULL,
            `arbeiten` longtext NOT NULL,
            `notiz` varchar(500) DEFAULT NULL,
            `termin` varchar(60) DEFAULT NULL,
            `status` varchar(20) NOT NULL DEFAULT 'offen',
            `ersteller` varchar(100) NOT NULL,
            `mechaniker` varchar(100) DEFAULT NULL,
            `erstellt` timestamp NOT NULL DEFAULT current_timestamp(),
            `aktualisiert` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `job_status` (`job`, `status`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local AUFTRAG_STATUS = { offen = 'Offen', arbeit = 'In Arbeit', fertig = 'Fertig – abholbereit', abgeschlossen = 'Abgeschlossen' }
local function textFeld(v, max) return type(v) == 'string' and v:gsub('^%s+', ''):gsub('%s+$', ''):sub(1, max) or '' end

lib.callback.register('ds_mechaniker:server:auftragDaten', function(src, kennzeichen)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return end
    local ped = GetPlayerPed(src)
    -- Halter des Fahrzeugs nur vorschlagen, wenn er selbst in der Nähe steht (kein Zugriff aufs Zulassungsregister)
    local halter = type(kennzeichen) == 'string' and kennzeichen ~= '' and GetResourceState('ds_zulassung') == 'started'
        and exports.ds_zulassung:GetVehicleOwner(kennzeichen) or nil
    -- man selbst zuerst (eigenes Fahrzeug in die Werkstatt geben)
    local leute = { { id = src, name = charName(src), telefon = p.PlayerData.charinfo.phone, selbst = true } }
    for _, other in ipairs(GetPlayers()) do
        other = tonumber(other)
        local op = other ~= src and getPlayer(other)
        if op and #(GetEntityCoords(GetPlayerPed(other)) - GetEntityCoords(ped)) < 10.0 then
            leute[#leute + 1] = { id = other, name = charName(other), telefon = op.PlayerData.charinfo.phone,
                halter = halter and halter.citizenid == op.PlayerData.citizenid or nil }
        end
    end
    local werkstaetten, teile = {}, {}
    for _, w in ipairs(Betreiber.werkstaetten(src)) do werkstaetten[#werkstaetten + 1] = { id = w.id, label = w.label } end
    local da = {}
    for _, t in ipairs(Config.Teile) do teile[#teile + 1] = { key = t.key, label = t.label } da[t.key] = true end
    teile[#teile + 1] = { key = 'hu', label = 'Hauptuntersuchung' }
    if not da.tuning then teile[#teile + 1] = { key = 'tuning', label = 'Tuning' } end
    teile[#teile + 1] = { key = 'abschleppen', label = 'Abschleppen' }
    return { leute = leute, werkstaetten = werkstaetten, teile = teile, hier = (inWerkstatt(src) or {}).id }
end)

lib.callback.register('ds_mechaniker:server:auftragAnlegen', function(src, d)
    local ok, player = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    if type(d) ~= 'table' then return false, 'Ungültige Angaben.' end
    local w = Config.WerkstattById(d.werkstatt)
    if not w or not Betreiber.darf(src, w) then return false, 'Werkstatt wählen.' end
    local konto = Betreiber.konto(src)
    local kunde, citizenid, telefon = textFeld(d.kunde, 100), nil, textFeld(d.telefon, 30)
    local ziel = tonumber(d.spieler)
    if ziel then
        local kp = getPlayer(ziel)
        if not kp or #(GetEntityCoords(GetPlayerPed(ziel)) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then return false, 'Kunde nicht mehr in der Nähe.' end
        kunde, citizenid = charName(ziel), kp.PlayerData.citizenid
        if telefon == '' then telefon = kp.PlayerData.charinfo.phone or '' end
    end
    if #kunde < 2 then return false, 'Kundennamen eingeben oder Kunden in der Nähe wählen.' end
    local erlaubt = { hu = true, tuning = true, abschleppen = true }
    for _, t in ipairs(Config.Teile) do erlaubt[t.key] = true end
    local arbeiten = {}
    for _, k in ipairs(type(d.arbeiten) == 'table' and d.arbeiten or {}) do
        if erlaubt[k] and #arbeiten < 12 then arbeiten[#arbeiten + 1] = k end
    end
    local notiz = textFeld(d.notiz, 500)
    if #arbeiten == 0 and #notiz < 3 then return false, 'Arbeiten ankreuzen oder beschreiben.' end
    local kennzeichen = textFeld(d.kennzeichen, 12):upper()
    local id = MySQL.insert.await('INSERT INTO ds_werkstatt_auftraege (job, werkstatt, kunde, citizenid, telefon, kennzeichen, arbeiten, notiz, termin, ersteller) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        konto, w.id, kunde, citizenid, telefon ~= '' and telefon or nil, kennzeichen ~= '' and kennzeichen or nil,
        json.encode(arbeiten), notiz ~= '' and notiz or nil, textFeld(d.termin, 60) ~= '' and textFeld(d.termin, 60) or nil, charName(src),
    })
    if not id then return false, 'Auftrag konnte nicht gespeichert werden.' end
    for _, m in ipairs(mechanicsOnDuty(konto)) do
        if m ~= src then notify(m, ('Neuer Werkstatt-Auftrag #%d (%s): %s%s'):format(id, w.label, kunde, kennzeichen ~= '' and (' – ' .. kennzeichen) or ''), 'inform') end
    end
    if citizenid and ziel and ziel ~= src then notify(ziel, ('Dein Auftrag #%d bei %s ist angelegt. Wir melden uns, wenn das Fahrzeug fertig ist.'):format(id, w.label), 'success', w.label) end
    log(('%s legt Werkstatt-Auftrag #%d an: %s, %s'):format(charName(src), id, kunde, kennzeichen), { source = src })
    return true, ('Auftrag #%d angelegt.'):format(id)
end)

lib.callback.register('ds_mechaniker:server:werkstattAuftraege', function(src)
    local p = getPlayer(src)
    if not p or p.PlayerData.job.name ~= Config.Job then return end
    local rows = MySQL.query.await("SELECT id, werkstatt, kunde, citizenid, telefon, kennzeichen, arbeiten, notiz, termin, status, ersteller, mechaniker, UNIX_TIMESTAMP(erstellt) AS erstellt FROM ds_werkstatt_auftraege WHERE job = ? AND status <> 'abgeschlossen' ORDER BY FIELD(status, 'arbeit', 'offen', 'fertig'), id DESC LIMIT 40", { Betreiber.konto(src) }) or {}
    local labels = {}
    for _, t in ipairs(Config.Teile) do labels[t.key] = t.label end
    labels.hu, labels.tuning, labels.abschleppen = 'Hauptuntersuchung', 'Tuning', 'Abschleppen'
    local list = {}
    for _, r in ipairs(rows) do
        local arbeiten = {}
        for _, k in ipairs(json.decode(r.arbeiten) or {}) do arbeiten[#arbeiten + 1] = labels[k] or k end
        local w = Config.WerkstattById(r.werkstatt)
        list[#list + 1] = {
            id = r.id, werkstatt = w and w.label or r.werkstatt, kunde = r.kunde, cid = r.citizenid, telefon = r.telefon, kennzeichen = r.kennzeichen,
            arbeiten = arbeiten, notiz = r.notiz, termin = r.termin, status = r.status, statusText = AUFTRAG_STATUS[r.status] or r.status,
            ersteller = r.ersteller, mechaniker = r.mechaniker, tage = math.floor((os.time() - (r.erstellt or os.time())) / 86400),
        }
    end
    return list
end)

lib.callback.register('ds_mechaniker:server:auftragStatus', function(src, id, aktion)
    if not isMechanic(src) then return false, 'Nur Mechaniker im Dienst.' end
    local row = MySQL.single.await("SELECT id, werkstatt, kunde, citizenid, kennzeichen, status FROM ds_werkstatt_auftraege WHERE id = ? AND job = ? AND status <> 'abgeschlossen'", { tonumber(id) or 0, Betreiber.konto(src) })
    if not row then return false, 'Auftrag nicht gefunden.' end
    local name = charName(src)
    if aktion == 'uebernehmen' then
        MySQL.update.await("UPDATE ds_werkstatt_auftraege SET status = 'arbeit', mechaniker = ? WHERE id = ?", { name, row.id })
        return true, ('Auftrag #%d übernommen.'):format(row.id)
    elseif aktion == 'fertig' then
        MySQL.update.await("UPDATE ds_werkstatt_auftraege SET status = 'fertig', mechaniker = COALESCE(mechaniker, ?) WHERE id = ?", { name, row.id })
        local w = Config.WerkstattById(row.werkstatt)
        local kunde = row.citizenid and exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
        if kunde then
            notify(kunde.PlayerData.source, ('Dein Fahrzeug%s ist fertig und kann bei %s abgeholt werden (Auftrag #%d).'):format(
                row.kennzeichen and (' ' .. row.kennzeichen) or '', w and w.label or Betreiber.name(src), row.id), 'success', Betreiber.name(src))
        end
        return true, kunde and ('Auftrag #%d fertig – %s wurde benachrichtigt.'):format(row.id, row.kunde) or ('Auftrag #%d fertig. Kunde ist nicht in der Stadt – bitte anrufen.'):format(row.id)
    elseif aktion == 'abschliessen' then
        MySQL.update.await("UPDATE ds_werkstatt_auftraege SET status = 'abgeschlossen' WHERE id = ?", { row.id })
        log(('%s schließt Werkstatt-Auftrag #%d ab (%s)'):format(name, row.id, row.kunde), { source = src })
        return true, ('Auftrag #%d abgeschlossen.'):format(row.id)
    end
    return false, 'Unbekannte Aktion.'
end)

---------------------------------------------------------------------------
-- Ohne Mechaniker: Notdienst-Werkstatt, Pannendienst, Notfall-Kit
---------------------------------------------------------------------------

local function bezahlen(src, betrag, grund)
    local p = getPlayer(src)
    if not p then return false end
    if p.Functions.GetMoney('cash') >= betrag then return p.Functions.RemoveMoney('cash', betrag, grund) end
    if p.Functions.GetMoney('bank') >= betrag then return p.Functions.RemoveMoney('bank', betrag, grund) end
    return false
end

local function naechsterNotdienst(coords)
    for _, ort in ipairs(Config.Notdienst.orte) do
        if #(coords - ort.coords) <= Config.Notdienst.radius then return ort end
    end
end

lib.callback.register('ds_mechaniker:server:notdienstAngebot', function(src, netId)
    local veh = vehicleFromNet(netId)
    if not veh or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return end
    if not naechsterNotdienst(GetEntityCoords(veh)) then return end
    if #mechanicsOnDuty() > 0 then return { besetzt = true } end
    local state = ensureZustand(veh)
    local ziel, preis, posten = Config.Notdienst.ziel, Config.Notdienst.grundpreis, {}
    for _, teil in ipairs(Config.Teile) do
        local fehlend = ziel - wertVon(veh, state, teil.key)
        if fehlend > 0 then
            local kosten = math.floor(fehlend * (Config.Notdienst.proProzent[teil.key] or 5))
            preis = preis + kosten
            posten[#posten + 1] = ('%s: %d %% → %d %% (%s)'):format(teil.label, ziel - fehlend, ziel, money(kosten))
        end
    end
    if #posten == 0 then return { nichts = true } end
    notdienst[src] = { vehicle = veh, start = os.time(), preis = preis, dauer = Config.Notdienst.dauer, art = 'werkstatt' }
    return { preis = preis, posten = posten, dauer = Config.Notdienst.dauer }
end)

lib.callback.register('ds_mechaniker:server:pannendienst', function(src, netId)
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then return false, 'Kein Fahrzeug in der Nähe.' end
    if #mechanicsOnDuty() > 0 then return false, 'Es sind Mechaniker im Dienst – ruf sie mit /' .. Config.Ruf.befehl .. '.' end
    local p = getPlayer(src)
    if p.Functions.GetMoney('cash') + p.Functions.GetMoney('bank') < Config.Pannendienst.preis then return false, 'Du hast nicht genug Geld.' end
    local anfahrt = math.random(Config.Pannendienst.anfahrt[1], Config.Pannendienst.anfahrt[2])
    notdienst[src] = { vehicle = veh, start = os.time(), preis = Config.Pannendienst.preis, dauer = anfahrt + Config.Pannendienst.dauer, art = 'panne' }
    return true, anfahrt
end)

lib.callback.register('ds_mechaniker:server:notdienstFertig', function(src)
    local job = notdienst[src]
    notdienst[src] = nil
    if not job or not DoesEntityExist(job.vehicle) then return false, 'Auftrag abgebrochen.' end
    if os.time() - job.start < job.dauer / 1000 - 3 then return false, 'Zu schnell.' end
    if #(GetEntityCoords(job.vehicle) - GetEntityCoords(GetPlayerPed(src))) > 20.0 then return false, 'Du bist nicht beim Fahrzeug.' end
    if not bezahlen(src, job.preis, job.art == 'panne' and 'Pannendienst' or 'Notdienst-Werkstatt') then return false, 'Du hast nicht genug Geld.' end
    if Entity(job.vehicle).state.ds_fehlbetankung and GetResourceState('ds_tankstelle') == 'started' then
        exports.ds_tankstelle:TankAbpumpen(job.vehicle) -- Pannendienst/Notdienst pumpt falschen Kraftstoff ab
    end
    if job.art == 'panne' then
        mindestens(job.vehicle, src, Config.Notreparatur, true)
    else
        local z = Config.Notdienst.ziel
        mindestens(job.vehicle, src, { motor = z, karosserie = z, oel = z, kuehlung = z, bremsen = z, reifen = z, getriebe = z }, true)
    end
    log(('%s: %s für %s (%s)'):format(charName(src), job.art == 'panne' and 'Pannendienst' or 'Notdienst-Werkstatt', money(job.preis), GetVehicleNumberPlateText(job.vehicle)), { source = src })
    return true, ('Erledigt. %s bezahlt.'):format(money(job.preis))
end)

---------------------------------------------------------------------------
-- Hauptuntersuchung (HU)
---------------------------------------------------------------------------

local function huMaengel(veh)
    local state = ensureZustand(veh)
    local maengel = {}
    for _, teil in ipairs(Config.Teile) do
        local min = Config.HU.minimum[teil.key]
        local wert = wertVon(veh, state, teil.key)
        if min and wert < min then maengel[#maengel + 1] = ('%s %d %% (min. %d %%)'):format(teil.label, wert, min) end
    end
    return maengel
end

local function huDurchfuehren(veh)
    local id = vehicleId(veh)
    if not id then return false, 'Das Fahrzeug steht nicht im Fahrzeugregister (kein Spielerfahrzeug).' end
    if GetResourceState('ds_zulassung') ~= 'started' then return false, 'Zulassungsstelle nicht erreichbar.' end
    local maengel = huMaengel(veh)
    if #maengel > 0 then return false, ('HU nicht bestanden – erhebliche Mängel: %s'):format(table.concat(maengel, ', ')) end
    local bis = exports.ds_zulassung:SetHU(id)
    return true, ('HU bestanden – neue Plakette, gültig bis %s.'):format(bis)
end

lib.callback.register('ds_mechaniker:server:hu', function(src, netId)
    local ok, player = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    if player.PlayerData.job.grade.level < Config.HU.minRang then return false, 'Die HU dürfen erst Mechaniker ab Rang 2 abnehmen.' end
    if not inWerkstatt(src) then return false, 'Die HU geht nur in der Werkstatt.' end
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 8.0 then return false, 'Fahrzeug nicht gefunden.' end
    local passed, msg = huDurchfuehren(veh)
    if GetResourceState('ds_karriere') == 'started' and not Betreiber.dienst(src) then exports.ds_karriere:Aufgabe(src, 'hu') end
    arbeit[src] = arbeit[src] or {}
    table.insert(arbeit[src], { text = passed and 'Hauptuntersuchung' or 'Hauptuntersuchung (nicht bestanden)', betrag = Config.HU.gebuehr })
    log(('%s: HU %s – %s'):format(charName(src), passed and 'bestanden' or 'nicht bestanden', GetVehicleNumberPlateText(veh)), { source = src })
    return passed, msg
end)

lib.callback.register('ds_mechaniker:server:huNpc', function(src, netId)
    local veh = vehicleFromNet(netId)
    if not veh or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return false, 'Fahr mit dem Fahrzeug vor.' end
    if not naechsterNotdienst(GetEntityCoords(veh)) then return false, 'Hier ist keine Prüfstelle.' end
    if not vehicleId(veh) then return false, 'Das Fahrzeug steht nicht im Fahrzeugregister.' end
    if not bezahlen(src, Config.HU.npcPreis, 'Hauptuntersuchung (Prüfstelle)') then return false, 'Du hast nicht genug Geld.' end
    local passed, msg = huDurchfuehren(veh)
    log(('%s: HU an der Prüfstelle %s – %s'):format(charName(src), passed and 'bestanden' or 'nicht bestanden', GetVehicleNumberPlateText(veh)), { source = src })
    return passed, msg
end)

exports('notfallkit', function(event, _, inventory)
    if event ~= 'usingItem' then return end
    local src = inventory.id
    local netId = lib.callback.await('ds_mechaniker:client:notfallkit', src)
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 6.0 then return false end
    mindestens(veh, src, Config.Notreparatur, true)
    log(('%s nutzt ein Pannen-Notfallset (%s)'):format(charName(src), GetVehicleNumberPlateText(veh)), { source = src })
end)

-- Probefahrt-Protokoll: Messwerte vom Fahrer, Befunde aus dem tatsächlichen Zustand
lib.callback.register('ds_mechaniker:server:probefahrt', function(src, netId, m)
    if not isMechanic(src) then return false, 'Nur Mechaniker im Dienst.' end
    local veh = vehicleFromNet(netId)
    if not veh or type(m) ~= 'table' or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return false, 'Du musst am Steuer sitzen.' end
    local km, vmax, bremsweg = clamp(tonumber(m.km) or 0, 0, 50), clamp(tonumber(m.vmax) or 0, 0, 500), clamp(tonumber(m.bremsweg) or 0, 0, 200)
    local state = ensureZustand(veh)
    local motor, karosserie = healthPercent(veh)
    local w = function(k) return wertVon(veh, state, k) end
    local befunde = {}
    local function add(stufe, text) befunde[#befunde + 1] = { stufe = stufe, text = text } end
    local bw = ('%.1f m'):format(bremsweg):gsub('%.', ',')
    if bremsweg > 16 then add('schlecht', ('Bremsweg aus 50 km/h: %s – deutlich zu lang (Soll ≤ 13 m)'):format(bw))
    elseif bremsweg > 13.5 then add('warnung', ('Bremsweg aus 50 km/h: %s – etwas lang'):format(bw))
    else add('gut', ('Bremsweg aus 50 km/h: %s – in Ordnung'):format(bw)) end
    if w('reifen') <= 0 then add('schlecht', 'Reifen platt – Fahrzeug zieht stark zur Seite')
    elseif w('reifen') < 25 then add('schlecht', 'Lautes Abrollgeräusch, schwimmt in Kurven – Profil am Ende')
    elseif w('reifen') < 50 then add('warnung', 'Reifen leicht laut – Profil bald erneuern') end
    if motor < 40 then add('schlecht', 'Motor läuft unrund, deutlicher Leistungsverlust')
    elseif motor < 70 then add('warnung', 'Motor ruckelt beim Beschleunigen') end
    if w('oel') < 20 then add('schlecht', 'Öldruck-Warnleuchte flackert')
    elseif w('oel') < 40 then add('warnung', 'Ölstand niedrig – Ölwechsel bald fällig') end
    if w('kuehlung') < 30 then add('schlecht', 'Motortemperatur steigt stark an')
    elseif w('kuehlung') < 50 then add('warnung', 'Temperatur etwas erhöht') end
    if w('getriebe') < 30 then add('schlecht', 'Kupplung rutscht, Gänge springen heraus')
    elseif w('getriebe') < 55 then add('warnung', 'Schaltung hakt leicht') end
    if karosserie < 60 then add('warnung', 'Klappergeräusche von der Karosserie') end
    local probleme = 0
    for _, b in ipairs(befunde) do if b.stufe ~= 'gut' then probleme = probleme + 1 end end
    if probleme == 0 then add('gut', 'Keine Auffälligkeiten – Fahrzeug fährt einwandfrei') end
    Entity(veh).state:set('ds_probefahrt', {
        zeit = os.date('%d.%m. %H:%M'), mechaniker = charName(src),
        km = math.floor(km * 10 + 0.5) / 10, vmax = math.floor(vmax), bremsweg = math.floor(bremsweg * 10 + 0.5) / 10, befunde = befunde,
    }, true)
    arbeit[src] = arbeit[src] or {}
    table.insert(arbeit[src], { text = 'Probefahrt mit Protokoll', betrag = 60 })
    return true, probleme == 0 and 'Probefahrt beendet – keine Auffälligkeiten.' or ('Probefahrt beendet – %d Befund(e), siehe Diagnose.'):format(probleme)
end)

lib.callback.register('ds_mechaniker:server:waschStart', function(src, netId)
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 8.0 then return false, 'Fahrzeug nicht gefunden.' end
    if itemCount(src, Config.Waschen.item) < 1 then return false, 'Du brauchst Autoshampoo.' end
    laufend[src] = { netId = netId, key = 'waschen', start = os.time() }
    return true
end)

lib.callback.register('ds_mechaniker:server:waschen', function(src, netId)
    local job = laufend[src]
    laufend[src] = nil
    local veh = vehicleFromNet(netId)
    if not job or job.key ~= 'waschen' or job.netId ~= netId or not veh then return false, 'Nicht möglich.' end
    if os.time() - job.start < Config.Waschen.minZeit then return false, 'So schnell wird kein Auto sauber.' end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 8.0 then return false, 'Zu weit vom Fahrzeug entfernt.' end
    if not exports.ox_inventory:RemoveItem(src, Config.Waschen.item, 1) then return false, 'Kein Autoshampoo mehr.' end
    applyOwner(veh, src, 'waschen')
    return true, 'Fahrzeug glänzt wieder.'
end)

-- qbx_customs (Override) meldet gekaufte Tuningteile: Einbau steht aus, bis dahin springt der Motor nicht an
local TUNING_MOD = { [11] = 'motor', [18] = 'motor', [12] = 'bremsen', [13] = 'getriebe', [15] = 'fahrwerk', colors = 'lack', cosmetic = 'anbau' }
RegisterNetEvent('ds_mechaniker:server:tuningOffen', function(netId, mod)
    local src = source
    if not isMechanic(src) then return end
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 10.0 then return end
    local gruppe = TUNING_MOD[mod] or (type(mod) == 'number' and 'anbau') or nil
    if not gruppe then return end
    local offen = Entity(veh).state.ds_tuning or {}
    offen[gruppe] = true
    Entity(veh).state:set('ds_tuning', offen, true)
end)

---------------------------------------------------------------------------
-- Schrottplatz: Gebrauchtteile ausbauen, Fahrzeuge verschrotten
---------------------------------------------------------------------------

local function aufSchrottplatz(coords) return #(coords - Config.Schrottplatz.coords) <= Config.Schrottplatz.radius end

---Halter eines Spielerfahrzeugs (citizenid, Modell) oder nil
local function halter(veh)
    local id = vehicleId(veh)
    if not id then return end
    local row = MySQL.single.await('SELECT citizenid, vehicle FROM player_vehicles WHERE id = ?', { id })
    return row and row.citizenid, row and row.vehicle, id
end

local AUSBAU_MENGE = { reifen = 4 }

---Herrenlose Fahrzeuge nimmt der Platz nur als Wrack (Motor oder Karosserie unter 50 %)
local function istWrack(veh)
    local motor, karosserie = healthPercent(veh)
    return math.min(motor, karosserie) < 50
end

lib.callback.register('ds_mechaniker:server:ausbauInfo', function(src, netId)
    local ok, p = isMechanic(src)
    if not ok then return { fehler = 'Nur Mechaniker im Dienst.' } end
    local veh = vehicleFromNet(netId)
    if not veh or not aufSchrottplatz(GetEntityCoords(veh)) then return { fehler = 'Das Fahrzeug muss auf dem Schrottplatz stehen.' } end
    local cid = halter(veh)
    if cid and cid ~= p.PlayerData.citizenid then return { fehler = 'Fremdes zugelassenes Fahrzeug – nur der Halter kann es verwerten lassen.' } end
    if not cid and not istWrack(veh) then return { fehler = 'Kein Wrack – intakte Fahrzeuge werden nicht ausgeschlachtet.' } end
    local state = ensureZustand(veh)
    local ausgebaut = Entity(veh).state.ds_ausgebaut or {}
    local list = {}
    for _, key in ipairs(Config.Schrottplatz.teile) do
        local teil = TEILE[key]
        list[#list + 1] = { key = key, label = teil.label, zustand = wertVon(veh, state, key), ausgebaut = ausgebaut[key] == true,
            itemLabel = exports.ox_inventory:Items(teil.item)?.label or teil.item, menge = AUSBAU_MENGE[key] or 1 }
    end
    return { teile = list, mindest = Config.Schrottplatz.mindestZustand }
end)

lib.callback.register('ds_mechaniker:server:ausbauStart', function(src, netId, key)
    local ok, p = isMechanic(src)
    if not ok then return false, 'Nur Mechaniker im Dienst.' end
    local veh = vehicleFromNet(netId)
    if not veh or not TEILE[key] or not aufSchrottplatz(GetEntityCoords(veh)) then return false, 'Nicht möglich.' end
    if itemCount(src, Config.Werkzeug) < 1 then return false, 'Du brauchst einen Werkzeugkasten.' end
    local cid = halter(veh)
    if cid and cid ~= p.PlayerData.citizenid then return false, 'Fremdes zugelassenes Fahrzeug.' end
    if not cid and not istWrack(veh) then return false, 'Kein Wrack.' end
    if (Entity(veh).state.ds_ausgebaut or {})[key] then return false, 'Schon ausgebaut.' end
    laufend[src] = { netId = netId, key = 'ausbau:' .. key, start = os.time() }
    return true
end)

lib.callback.register('ds_mechaniker:server:ausbau', function(src, netId, key)
    local job = laufend[src]
    laufend[src] = nil
    local veh = vehicleFromNet(netId)
    local teil = TEILE[key]
    if not job or job.key ~= 'ausbau:' .. tostring(key) or job.netId ~= netId or not veh or not teil then return false, 'Keine laufende Arbeit.' end
    if os.time() - job.start < Config.Schrottplatz.ausbauMinZeit then return false, 'So schnell baut niemand ein Teil aus.' end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 10.0 then return false, 'Zu weit vom Fahrzeug entfernt.' end
    local ausgebaut = Entity(veh).state.ds_ausgebaut or {}
    if ausgebaut[key] then return false, 'Schon ausgebaut.' end
    local zustand = math.floor(wertVon(veh, ensureZustand(veh), key))
    ausgebaut[key] = true
    Entity(veh).state:set('ds_ausgebaut', ausgebaut, true)
    if zustand < Config.Schrottplatz.mindestZustand then
        return true, ('%s ausgebaut – nur noch Schrott (%d %%), nicht verwendbar.'):format(teil.label, zustand)
    end
    local menge = AUSBAU_MENGE[key] or 1
    local meta = { zustand = zustand, gebraucht = true, description = ('Gebrauchtteil · Zustand %d %% (repariert höchstens bis %d %%)'):format(zustand, zustand) }
    if not exports.ox_inventory:CanCarryItem(src, teil.item, menge, meta) then
        ausgebaut[key] = nil
        Entity(veh).state:set('ds_ausgebaut', ausgebaut, true)
        return false, 'Du kannst das nicht mehr tragen.'
    end
    exports.ox_inventory:AddItem(src, teil.item, menge, meta)
    log(('%s baut auf dem Schrottplatz %dx %s aus (%d %%) – %s'):format(charName(src), menge, teil.item, zustand, GetVehicleNumberPlateText(veh)), { source = src })
    return true, ('%dx %s ausgebaut (Gebrauchtteil, %d %%).'):format(menge, exports.ox_inventory:Items(teil.item)?.label or teil.item, zustand)
end)

local function schrottPreis(modell)
    local preis = started('ds_vehicleshop') and exports.ds_vehicleshop:GetPrice(modell) or 0
    local cfg = Config.Schrottplatz
    return math.floor(clamp((preis or 0) * cfg.praemieProzent, cfg.praemieMin, cfg.praemieMax))
end

lib.callback.register('ds_mechaniker:server:verschrottenInfo', function(src, netId)
    local p = getPlayer(src)
    local veh = vehicleFromNet(netId)
    if not p or not veh or not aufSchrottplatz(GetEntityCoords(veh)) then return { fehler = 'Stell das Fahrzeug auf dem Schrottplatz ab.' } end
    if GetPedInVehicleSeat(veh, -1) ~= 0 then return { fehler = 'Im Fahrzeug darf niemand sitzen.' } end
    local cid, modell = halter(veh)
    if cid then
        if cid ~= p.PlayerData.citizenid then return { fehler = 'Verschrotten kann nur der Halter (Fahrzeugbrief).' } end
        return { eigen = true, kennzeichen = GetVehicleNumberPlateText(veh), praemie = schrottPreis(modell) }
    end
    if not isMechanic(src) then return { fehler = 'Ohne Fahrzeugbrief nehmen wir nichts an. Wracks bringt der Abschleppdienst (Mechaniker).' } end
    if not istWrack(veh) then return { fehler = 'Das ist kein Wrack – ohne Fahrzeugbrief nehmen wir intakte Fahrzeuge nicht an.' } end
    return { wrack = true, kennzeichen = GetVehicleNumberPlateText(veh), praemie = Config.Schrottplatz.wrackPraemie }
end)

lib.callback.register('ds_mechaniker:server:verschrotten', function(src, netId)
    local p = getPlayer(src)
    local veh = vehicleFromNet(netId)
    if not p or not veh or not aufSchrottplatz(GetEntityCoords(veh)) or GetPedInVehicleSeat(veh, -1) ~= 0 then return false, 'Nicht möglich.' end
    if not near(src, Config.Schrottplatz.npc.coords.xyz, 8.0) then return false, 'Geh zum Platzwart.' end
    local plate = GetVehicleNumberPlateText(veh)
    local cid, modell, id = halter(veh)
    if cid then
        if cid ~= p.PlayerData.citizenid then return false, 'Verschrotten kann nur der Halter.' end
        local praemie = schrottPreis(modell)
        DeleteEntity(veh)
        exports.qbx_vehicles:DeletePlayerVehicles('vehicleId', id)
        MySQL.query('DELETE FROM ds_fahrzeugzustand WHERE vehicle_id = ?', { id })
        if started('ds_zulassung') then MySQL.query('DELETE FROM ds_fahrzeugpapiere WHERE vehicle_id = ?', { id }) end
        cache[id] = nil
        p.Functions.AddMoney('bank', praemie, 'Schrottprämie')
        log(('%s verschrottet sein Fahrzeug %s (%s) – Prämie %s'):format(charName(src), plate, tostring(modell), money(praemie)), { source = src })
        return true, ('Fahrzeug %s verschrottet und abgemeldet. Schrottprämie %s aufs Konto.'):format(plate, money(praemie))
    end
    if not isMechanic(src) or not istWrack(veh) then return false, 'Ohne Fahrzeugbrief nehmen wir nur Wracks vom Abschleppdienst an.' end
    DeleteEntity(veh)
    local praemie = Config.Schrottplatz.wrackPraemie
    Betreiber.gutschrift(src, praemie, ('Wrack verwertet (%s)'):format(plate), Config.Schrottplatz.label)
    log(('%s gibt ein Wrack zur Verwertung ab (%s) – %s an die Werkstatt'):format(charName(src), plate, money(praemie)), { source = src })
    return true, ('Wrack %s verwertet – %s gehen aufs Werkstattkonto.'):format(plate, money(praemie))
end)

---------------------------------------------------------------------------
-- Motor im Stand und Batterie: Leerlauf kostet Sprit, Licht bei Motor aus leert die Batterie
---------------------------------------------------------------------------

local function batterieSetzen(veh, wert)
    local state = Entity(veh).state.ds_teile
    if not state then return end
    local neu = table.clone(state)
    neu.batterie = math.floor(clamp(wert, 0, 100) * 10 + 0.5) / 10
    -- ohne v-Erhöhung: die Batterie meldet kein Fahrer-Client, Verschleiß-Meldungen bleiben gültig
    Entity(veh).state:set('ds_teile', neu, true)
    local id = vehicleId(veh)
    if id then cache[id] = { daten = neu, verformung = cache[id] and cache[id].verformung, dirty = true } end
end

CreateThread(function()
    local B = Config.Batterie
    while true do
        Wait(B.intervall * 1000)
        local minuten = B.intervall / 60
        for _, veh in ipairs(GetAllVehicles()) do
            local es = Entity(veh).state
            local teile = es.ds_teile
            if teile and DoesEntityExist(veh) then
                local laeuft = GetIsVehicleEngineRunning(veh)
                local batterie = tonumber(teile.batterie) or 100
                local neu = batterie
                if laeuft then
                    neu = batterie + B.laden * minuten
                    -- Leerlauf ohne Fahrer: Sprit (ox_fuel-Statebag); leer → Motor geht aus
                    if GetPedInVehicleSeat(veh, -1) == 0 and es.fuel then
                        local fuel = math.max(0, es.fuel - B.leerlauf * minuten)
                        es:set('fuel', fuel, true)
                        if fuel <= 0 then
                            local owner = NetworkGetEntityOwner(veh)
                            if owner and owner > 0 then TriggerClientEvent('ds_mechaniker:client:anwenden', owner, NetworkGetNetworkIdFromEntity(veh), 'motorAus') end
                        end
                    end
                else
                    local licht = tonumber(es.ds_licht) or 0
                    if licht > 0 then neu = neu - (licht == 2 and B.fernlicht or B.abblendlicht) * minuten end
                    if es.ds_innenlicht then neu = neu - B.innenlicht * minuten end
                end
                neu = clamp(neu, 0, 100)
                if math.abs(neu - batterie) >= 0.1 then batterieSetzen(veh, neu) end
                if neu <= 0 and not laeuft then
                    if (tonumber(es.ds_licht) or 0) > 0 then es:set('ds_licht', 0, true) end
                    if es.ds_innenlicht then es:set('ds_innenlicht', false, true) end
                end
            end
        end
    end
end)

-- Anlassen kostet etwas Batterie
RegisterNetEvent('ds_mechaniker:server:anlassen', function(netId)
    local src = source
    local veh = vehicleFromNet(netId)
    if not veh or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return end
    local teile = ensureZustand(veh)
    batterieSetzen(veh, (tonumber(teile.batterie) or 100) - Config.Batterie.anlassen)
end)

-- Starthilfe: Kabel + laufendes Spenderfahrzeug in der Nähe
lib.callback.register('ds_mechaniker:server:starthilfe', function(src, netId, spenderNetId)
    local veh, spender = vehicleFromNet(netId), vehicleFromNet(spenderNetId)
    if not veh or not spender or veh == spender then return false, 'Kein Spenderfahrzeug.' end
    local ped = GetEntityCoords(GetPlayerPed(src))
    if #(GetEntityCoords(veh) - ped) > 6.0 or #(GetEntityCoords(spender) - GetEntityCoords(veh)) > 9.0 then return false, 'Die Fahrzeuge stehen zu weit auseinander.' end
    if not GetIsVehicleEngineRunning(spender) then return false, 'Beim Spenderfahrzeug muss der Motor laufen.' end
    if itemCount(src, 'starthilfekabel') < 1 then return false, 'Du brauchst ein Starthilfekabel.' end
    local teile = ensureZustand(veh)
    local wert = tonumber(teile.batterie) or 100
    if wert >= Config.Batterie.starthilfe then return false, 'Die Batterie hat noch genug Ladung.' end
    batterieSetzen(veh, Config.Batterie.starthilfe)
    log(('%s gibt Starthilfe (%s)'):format(charName(src), GetVehicleNumberPlateText(veh)), { source = src })
    return true, 'Starthilfe gegeben – Motor jetzt starten und eine Weile laufen lassen, damit die Batterie lädt.'
end)

exports('reparaturkit', function(event, _, inventory)
    if event ~= 'usingItem' then return end
    local src = inventory.id
    local netId = lib.callback.await('ds_mechaniker:client:reparaturkit', src)
    local veh = vehicleFromNet(netId)
    if not veh or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 6.0 then return false end
    local state = ensureZustand(veh)
    local neu = table.clone(state)
    for _, k in ipairs(ZUSTAND) do neu[k] = 100 end
    neu.v = state.v + 1
    setZustand(veh, neu)
    applyOwner(veh, src, 'motor', 1000)
    applyOwner(veh, src, 'karosserie', 1000)
    applyOwner(veh, src, 'reifen')
    verformungLoeschen(veh)
    if Entity(veh).state.ds_fehlbetankung and started('ds_tankstelle') then exports.ds_tankstelle:TankAbpumpen(veh) end
    notify(src, 'Fahrzeug komplett repariert.', 'success')
    log(('%s nutzt ein Reparaturkit (%s)'):format(charName(src), GetVehicleNumberPlateText(veh)), { source = src })
end)

---------------------------------------------------------------------------
-- Für andere Resources (z. B. Admin-Reparatur)
---------------------------------------------------------------------------

exports('ResetTeile', function(veh)
    if not veh or not DoesEntityExist(veh) then return end
    local state = ensureZustand(veh)
    local neu = table.clone(state)
    for _, k in ipairs(ZUSTAND) do neu[k] = 100 end
    neu.v = state.v + 1
    setZustand(veh, neu)
end)

---qbx_customs: Tuningteile vom Konto des Arbeitgebers (Stadt oder Firma)
exports('TeileBezahlen', function(src, betrag, zweck)
    if not isMechanic(src) then return false end
    return Betreiber.bezahlen(src, math.floor(tonumber(betrag) or 0), tostring(zweck or 'Tuningteile'), 'Teilelieferant')
end)

---qbx_customs: in einer Werkstatt eines anderen Arbeitgebers nicht arbeiten (außerhalb konfigurierter Werkstätten: ja)
exports('DarfHierArbeiten', function(src)
    local w = Config.WerkstattIn(pedCoords(src))
    if w then return Betreiber.darf(src, w) and bietetWerkstatt(w.id, 'tuning') end
    return bietet(src, 'tuning') -- außerhalb der Hallen: nur wenn der eigene Arbeitgeber Tuning anbietet
end)

exports('GetZustand', function(veh)
    if veh and DoesEntityExist(veh) then return ensureZustand(veh) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    deleteFirmenwagen(src)
    arbeit[src], letzterRuf[src], notdienst[src], laufend[src] = nil, nil, nil, nil
    for id, a in pairs(auftraege) do
        if a.src == src then auftraege[id] = nil elseif a.mechaniker == src then a.mechaniker, a.mechanikerName = nil, nil end
    end
end)
