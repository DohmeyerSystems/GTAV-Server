-- Verletzungen je Körperzone (server-autoritativ). Zustand im Player-Statebag 'ds_koerper' (für Arzt-Ansicht)
-- und in den Charakter-Metadaten (bleibt über Relog erhalten).
-- Zustand: { z = { [zone] = { { a = art, s = stufe, b = blutet, v = versorgt, g = 'gips'|'schiene', t = zeit,
--   p = Projektil steckt (Schuss), r = geröntgt } } }, blut = 0–100, sm = Schmerzmittel bis }

local ZONEN, BEHANDLUNG = {}, {}
for _, z in ipairs(Config.Zonen) do ZONEN[z.key] = z end
for _, b in ipairs(Config.Behandlungen) do BEHANDLUNG[b.key] = b end

local zustand = {}       -- source -> Zustand
local lastHit = {}       -- source -> { zeit, anzahl } (Spam-Schutz)
local notaufnahme = {}   -- source -> { start, preis }

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end
local function now() return os.time() end

local function log(message, opts)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('medizin', message, opts) end
end

local function charName(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

local function leer() return { z = {}, blut = 100, sm = 0 } end

local function laden(src)
    if zustand[src] then return zustand[src] end
    local p = getPlayer(src)
    local z = p and p.PlayerData.metadata.ds_koerper
    zustand[src] = type(z) == 'table' and z or leer()
    zustand[src].z = zustand[src].z or {}
    zustand[src].blut = tonumber(zustand[src].blut) or 100
    return zustand[src]
end

local function sync(src, persist)
    local z = zustand[src]
    if not z then return end
    Player(src).state:set('ds_koerper', z, true)
    if persist and getPlayer(src) then exports.qbx_core:SetMetadata(src, 'ds_koerper', z) end
end

local function neueVerletzung(art, stufe)
    local a = Config.Arten[art]
    return { a = art, s = stufe, b = a.blutung, v = false, t = now(), p = a.steckschuss and math.random() < a.steckschuss or nil }
end

local function stufeFuer(schaden)
    local s = 1
    for i, grenze in ipairs(Config.Stufen) do
        if schaden >= grenze then s = i end
    end
    return s
end

---------------------------------------------------------------------------
-- Schaden (vom eigenen Client gemeldet: Zone über getroffenen Knochen, Art über die Waffe)
---------------------------------------------------------------------------

RegisterNetEvent('ds_koerper:server:schaden', function(zone, art, schaden)
    local src = source
    if not ZONEN[zone] or not Config.Arten[art] then return end
    schaden = tonumber(schaden) or 0
    if schaden < 3 then return end
    local hit = lastHit[src] or { zeit = 0, anzahl = 0 }
    if now() ~= hit.zeit then hit = { zeit = now(), anzahl = 0 } end
    hit.anzahl = hit.anzahl + 1
    lastHit[src] = hit
    if hit.anzahl > 8 then return end

    local z = laden(src)
    local liste = z.z[zone] or {}
    local stufe = stufeFuer(schaden)
    -- gleiche Art in der Zone verschlimmert sich, statt eine zweite Wunde anzulegen
    for _, v in ipairs(liste) do
        if v.a == art then
            if stufe >= v.s then v.s = math.min(3, v.s + 1) end -- erneuter Treffer verschlimmert
            v.b = Config.Arten[art].blutung or v.b
            v.v, v.g, v.t = false, nil, now()
            z.z[zone] = liste
            return sync(src, true)
        end
    end
    if #liste >= 4 then table.remove(liste, 1) end
    liste[#liste + 1] = neueVerletzung(art, stufe)
    z.z[zone] = liste
    sync(src, true)
end)

---------------------------------------------------------------------------
-- Verlauf je Minute: Blutverlust, Heilung
---------------------------------------------------------------------------

local function tick(src, z)
    local blutung, changed = 0, false
    for zone, liste in pairs(z.z) do
        for i = #liste, 1, -1 do
            local v = liste[i]
            local art = Config.Arten[v.a]
            if v.b and not v.v then blutung = blutung + (Config.Blut.verlust[v.a] or 0) * v.s end
            -- Heilung: versorgt (oder leichte Verletzungen von selbst)
            local minuten = (v.v or v.g == 'gips') and Config.HeiltVersorgt[v.a] or art.heilt
            if minuten and (not v.b or v.v) and now() - (v.t or now()) >= minuten * 60 then
                v.s = v.s - 1
                v.t = now()
                changed = true
                if v.s <= 0 then table.remove(liste, i) end
            end
        end
        if #liste == 0 then z.z[zone] = nil end
    end
    local vorher = z.blut
    if blutung > 0 then
        z.blut = math.max(0, z.blut - blutung)
    elseif z.blut < 100 then
        z.blut = math.min(100, z.blut + Config.Blut.regeneration)
    end
    if changed or z.blut ~= vorher then sync(src, changed or math.floor(vorher / 10) ~= math.floor(z.blut / 10)) end
end

CreateThread(function()
    while true do
        Wait(60000)
        for src, z in pairs(zustand) do
            if getPlayer(src) then tick(src, z) else zustand[src] = nil end
        end
    end
end)

AddEventHandler('QBCore:Server:OnPlayerLoaded', function()
    local src = source
    zustand[src] = nil
    laden(src)
    sync(src)
end)

RegisterNetEvent('ds_koerper:server:bereit', function()
    local src = source
    if not getPlayer(src) then return end
    laden(src)
    sync(src)
end)

AddEventHandler('playerDropped', function()
    local src = source
    if zustand[src] and getPlayer(src) then exports.qbx_core:SetMetadata(src, 'ds_koerper', zustand[src]) end
    zustand[src], lastHit[src], notaufnahme[src] = nil, nil, nil
end)

---------------------------------------------------------------------------
-- Rechte und Behandlung
---------------------------------------------------------------------------

local function imKrankenhaus(src)
    local c = GetEntityCoords(GetPlayerPed(src))
    for _, k in ipairs(Config.Krankenhaeuser) do
        if #(c - k.coords) <= k.radius then return k end
    end
end

local function darf(src, b, target)
    if b.wer == 'selbst' then return true end
    local p = getPlayer(src)
    local job = p and p.PlayerData.job
    if not job or not job.onduty then return false, 'Nur medizinisches Personal im Dienst.' end
    local min = b.wer[job.name]
    if not min or job.grade.level < min then return false, 'Dafür fehlt dir die Qualifikation.' end
    if b.ort == 'krankenhaus' and not imKrankenhaus(target) then return false, 'Das geht nur im Krankenhaus.' end
    return true
end

-- Material: eigenes Inventar, sonst ein abgestellter Notfallrucksack in der Nähe (ds_medical)
local function itemCount(src, item)
    local n = exports.ox_inventory:Search(src, 'count', item) or 0
    if n > 0 or GetResourceState('ds_medical') ~= 'started' then return n end
    local ok, r = pcall(function() return exports.ds_medical:RucksackMenge(src, item) end)
    return ok and tonumber(r) or 0
end

local function itemNehmen(src, item)
    if (exports.ox_inventory:Search(src, 'count', item) or 0) > 0 then return exports.ox_inventory:RemoveItem(src, item, 1) end
    if GetResourceState('ds_medical') ~= 'started' then return false end
    local ok, r = pcall(function() return exports.ds_medical:RucksackNehmen(src, item) end)
    return ok and r == true
end

---Testmodus (/medtest, Team): Fachbehandlungen auch an sich selbst, um allein testen zu können
local function testmodus(src) return Player(src).state.ds_medtest == true end

---Welche Behandlungen kann `src` am Patienten `target` durchführen? (für die Oberfläche)
local function behandlungenFuer(src, target)
    local list = {}
    -- Erste Hilfe (wer = 'selbst') darf jeder – an sich und an anderen; Fachbehandlungen nur Personal am Patienten
    for _, b in ipairs(Config.Behandlungen) do
        local erlaubt = b.wer == 'selbst' or ((src ~= target or testmodus(src)) and darf(src, b, target))
        if erlaubt then
            list[#list + 1] = { key = b.key, label = b.label, global = b.global == true, arten = b.arten, item = b.item,
                itemLabel = exports.ox_inventory:Items(b.item)?.label or b.item, vorhanden = itemCount(src, b.item),
                fach = b.wer ~= 'selbst' }
        end
    end
    return list
end

lib.callback.register('ds_koerper:server:ansicht', function(src, target)
    target = tonumber(target) or src
    if target ~= src then
        if not getPlayer(target) then return end
        if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > 4.0 then return end
    end
    local z = laden(target)
    return { zustand = z, behandlungen = behandlungenFuer(src, target), patient = target ~= src and charName(target) or nil,
        krankenhaus = imKrankenhaus(target) ~= nil }
end)

local function anwenden(target, b, zone, index)
    local z = laden(target)
    if b.global then
        if b.wirkung == 'schmerz' then
            z.sm = now() + (b.minuten or 10) * 60
        elseif b.wirkung == 'blut' then
            z.blut = math.min(100, z.blut + (b.menge or 30))
        end
        return true
    end
    local v = z.z[zone] and z.z[zone][index]
    if not v then return false, 'Diese Verletzung gibt es nicht mehr.' end
    local max = b.arten[v.a]
    if not max then return false, ('%s hilft nicht bei %s.'):format(b.label, Config.Arten[v.a].label) end
    if v.s > max then return false, 'Dafür ist die Verletzung zu schwer – ab ins Krankenhaus.' end
    if b.wirkung == 'versorgt' then
        v.v, v.b, v.t = true, false, now()
    elseif b.wirkung == 'blutstopp' then
        v.b = false
    elseif b.wirkung == 'heilen' then
        table.remove(z.z[zone], index)
    elseif b.wirkung == 'gips' then
        v.g, v.v, v.t = 'gips', true, now()
    elseif b.wirkung == 'schiene' then
        v.g = 'schiene'
    elseif b.wirkung == 'medikit' then
        v.s = v.s - 1
        if v.s <= 0 then table.remove(z.z[zone], index) else v.b = false end
        TriggerClientEvent('ds_koerper:client:gesundheit', target, b.heilt or 20)
    end
    if z.z[zone] and #z.z[zone] == 0 then z.z[zone] = nil end
    return true
end

local function behandeln(src, target, key, zone, index)
    target = tonumber(target) or src
    local b = BEHANDLUNG[key]
    if not b or not getPlayer(target) then return false end
    if target ~= src and #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > 4.0 then return false, 'Zu weit entfernt.' end
    local ok, grund = darf(src, b, target)
    if not ok then return false, grund end
    if itemCount(src, b.item) < 1 then return false, ('Dir fehlt: %s.'):format(exports.ox_inventory:Items(b.item)?.label or b.item) end
    local done, err = anwenden(target, b, zone, tonumber(index))
    if not done then return false, err end
    itemNehmen(src, b.item)
    sync(target, true)
    if target ~= src then
        lib.notify(target, { title = 'Behandlung', description = ('%s: %s.'):format(charName(src), b.label), type = 'inform' })
        if b.wer ~= 'selbst' and GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'behandlung') end
        log(('%s behandelt %s: %s (%s)'):format(charName(src), charName(target), b.label, zone or 'gesamt'), { source = src, target = target })
    end
    return true, ('%s erledigt.'):format(b.label)
end

lib.callback.register('ds_koerper:server:behandeln', behandeln)

---------------------------------------------------------------------------
-- Notaufnahme (NPC), wenn kein medizinisches Personal im Dienst ist
---------------------------------------------------------------------------

local function personalImDienst()
    for _, id in ipairs(GetPlayers()) do
        local p = getPlayer(tonumber(id))
        if p and p.PlayerData.job.type == 'ems' and p.PlayerData.job.onduty then return true end
    end
    return false
end

local function anzahlVerletzungen(z)
    local n = 0
    for _, liste in pairs(z.z) do n = n + #liste end
    return n
end

lib.callback.register('ds_koerper:server:notaufnahme', function(src)
    if not imKrankenhaus(src) then return false, 'Du bist nicht im Krankenhaus.' end
    if personalImDienst() then return false, 'Es ist Personal im Dienst – bitte am Empfang warten oder anrufen.' end
    local z = laden(src)
    local n = anzahlVerletzungen(z)
    if n == 0 and z.blut >= 95 then return false, 'Der Arzt findet nichts. Gute Besserung trotzdem!' end
    local preis = Config.Notaufnahme.grundpreis + n * Config.Notaufnahme.proVerletzung
    notaufnahme[src] = { start = now(), preis = preis }
    return true, { preis = preis, anzahl = n, dauer = Config.Notaufnahme.dauer }
end)

lib.callback.register('ds_koerper:server:notaufnahmeFertig', function(src)
    local n = notaufnahme[src]
    notaufnahme[src] = nil
    if not n or now() - n.start < Config.Notaufnahme.dauer / 1000 - 3 then return false, 'Behandlung abgebrochen.' end
    if not imKrankenhaus(src) then return false, 'Du hast das Krankenhaus verlassen.' end
    local p = getPlayer(src)
    local paid = p.Functions.GetMoney('bank') >= n.preis and p.Functions.RemoveMoney('bank', n.preis, 'Notaufnahme')
        or p.Functions.GetMoney('cash') >= n.preis and p.Functions.RemoveMoney('cash', n.preis, 'Notaufnahme')
    if not paid then return false, 'Du kannst die Behandlung nicht bezahlen.' end
    zustand[src] = leer()
    sync(src, true)
    TriggerClientEvent('ds_koerper:client:gesundheit', src, 'voll')
    log(('Notaufnahme (NPC) behandelt %s für $%d'):format(charName(src), n.preis), { source = src })
    return true, ('Du wurdest behandelt und entlassen. Rechnung: $%d.'):format(n.preis)
end)

---------------------------------------------------------------------------
-- Für andere Resources
---------------------------------------------------------------------------

---Komplett geheilt (z. B. nach Aufwachen im Krankenhaus)
exports('Heilen', function(src)
    zustand[src] = leer()
    sync(src, true)
end)

---Notfallversorgt (Wiederbelebung durch Rettungsdienst): Blutungen gestoppt, Kreislauf stabil
exports('Stabilisieren', function(src)
    local z = laden(src)
    for _, liste in pairs(z.z) do
        for _, v in ipairs(liste) do v.b = false end
    end
    z.blut = math.max(z.blut, 45)
    sync(src, true)
end)

exports('GetZustand', function(src) return laden(src) end)

-- Für die Notfallversorgung (ds_medical)
exports('Behandeln', behandeln)
exports('BehandlungenFuer', function(src, target)
    if target then return behandlungenFuer(src, target) end
    -- ohne Spieler (Übungspuppe): Ort = Helfer
    local list = {}
    for _, b in ipairs(Config.Behandlungen) do
        if b.wer == 'selbst' or darf(src, b, src) then
            list[#list + 1] = { key = b.key, label = b.label, global = b.global == true, arten = b.arten, item = b.item,
                itemLabel = exports.ox_inventory:Items(b.item)?.label or b.item, vorhanden = itemCount(src, b.item), fach = b.wer ~= 'selbst' }
        end
    end
    return list
end)
exports('ItemMenge', itemCount)
exports('ItemNehmen', itemNehmen)

---Blutung in einer Zone (oder überall, zone = nil) stoppen → Anzahl gestoppter Wunden
exports('BlutungStoppen', function(src, zone)
    local z = laden(src)
    local n = 0
    for k, liste in pairs(z.z) do
        if not zone or k == zone then
            for _, v in ipairs(liste) do if v.b then v.b = false n = n + 1 end end
        end
    end
    if n > 0 then sync(src, true) end
    return n
end)

---Blutvolumen erhöhen (Infusion/Transfusion)
exports('Blut', function(src, menge)
    local z = laden(src)
    z.blut = math.min(100, z.blut + (tonumber(menge) or 0))
    sync(src, true)
    return z.blut
end)

---Verletzung hinzufügen (Testhilfe /verletzen, andere Resources)
---@return boolean, string?
exports('Verletzen', function(src, zone, art, stufe)
    if not ZONEN[zone] then return false, 'Unbekannte Zone.' end
    if not Config.Arten[art] then return false, 'Unbekannte Art.' end
    stufe = math.max(1, math.min(3, math.floor(tonumber(stufe) or 1)))
    local z = laden(src)
    local liste = z.z[zone] or {}
    if #liste >= 4 then table.remove(liste, 1) end
    liste[#liste + 1] = neueVerletzung(art, stufe)
    z.z[zone] = liste
    sync(src, true)
    return true
end)

---Felder einer Verletzung ändern (Klinik: geröntgt, Projektil entfernt, operiert, Gips) → true | false, Grund
---werte: { v?, b?, g?, p?, r?, s? } – s <= 0 entfernt die Verletzung
exports('VerletzungSetzen', function(src, zone, index, werte)
    local z = laden(src)
    local v = z.z[zone] and z.z[zone][tonumber(index) or 0]
    if not v or type(werte) ~= 'table' then return false, 'Diese Verletzung gibt es nicht mehr.' end
    for _, k in ipairs({ 'v', 'b', 'g', 'p', 'r', 's' }) do
        if werte[k] ~= nil then v[k] = werte[k] end
    end
    if werte.v then v.t = now() end
    if v.s and v.s <= 0 then table.remove(z.z[zone], tonumber(index)) end
    if #z.z[zone] == 0 then z.z[zone] = nil end
    sync(src, true)
    return true
end)

---Blutvolumen senken (Blutverlust bei einer Operation)
exports('BlutVerlust', function(src, menge)
    local z = laden(src)
    z.blut = math.max(0, z.blut - (tonumber(menge) or 0))
    sync(src, true)
    return z.blut
end)

-- Admin: /heilen [id]
lib.addCommand('heilen', {
    help = 'Alle Verletzungen heilen (Team)',
    params = { { name = 'id', type = 'playerId', help = 'Spieler-ID (leer = du selbst)', optional = true } },
    restricted = 'group.mod',
}, function(src, args)
    local target = args.id or src
    if target == 0 or not getPlayer(target) then return end
    zustand[target] = leer()
    sync(target, true)
    log('/heilen benutzt', { source = src, target = target })
end)
