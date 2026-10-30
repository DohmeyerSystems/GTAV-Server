-- Übungen (Server): Testpersonen mit fiktiven Personalien, Durchsuchung, Fahndung; Testnotrufe mit Einsatzort.
-- Die Szene entsteht erst, wenn jemand in die Nähe kommt (der nächste Client erzeugt die Peds und Fahrzeuge).

local PERS = {}     -- [cid] = { cid, vorlage, charinfo, licences, job, promille, fahrzeuge, net, szene, cuffed }
local KZ = {}       -- [plate] = { plate, vehicle, name, citizenid }
local SZENEN = {}   -- [id] = { id, typ, coords, heading, strasse, ersteller, erstellt, gespawnt, teile, ents }
local szeneId = 0

local function log(message, src)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('team', message, { source = src })
    else print(('[ds_uebung] %s'):format(message)) end
end

local function notify(src, text, typ)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Übung', description = text, type = typ or 'inform', duration = 8000 })
end

local function job(src)
    local p = exports.qbx_core:GetPlayer(src)
    return p and p.PlayerData.job
end

local function imDienst(src, typ)
    local j = job(src)
    return j ~= nil and j.type == typ and j.onduty == true
end

local function darf(src) return src == 0 or IsPlayerAceAllowed(src, Config.Recht) end

local function zufall(l) return l[math.random(#l)] end

local function neueCid()
    local cid
    repeat cid = ('UEB%05d'):format(math.random(0, 99999)) until not PERS[cid]
    return cid
end

local function neuesKz()
    local zeichen, kz = 'ABCDEFGHJKLMNPRSTUVWXYZ0123456789', nil
    repeat
        kz = 'UEB'
        for _ = 1, 5 do local i = math.random(#zeichen) kz = kz .. zeichen:sub(i, i) end
    until not KZ[kz]
    return kz
end

local function mdt() return GetResourceState('ds_mdt') == 'started' end

local function fahndungAnlegen(typ, ziel, label, grund)
    if not mdt() then return end
    MySQL.insert('INSERT INTO ds_mdt_fahndungen (typ, ziel, ziel_label, grund, autor) VALUES (?, ?, ?, ?, ?)', { typ, ziel, label, grund, 'Übung' })
end

---Fiktive Person nach Vorlage (ohne Ped)
local function personAnlegen(vorlageKey, szene)
    local v = Config.Personen[vorlageKey]
    local g = math.random() < 0.65 and 'm' or 'w'
    local cid = neueCid()
    local jahr = 1960 + math.random(0, 45)
    local p = {
        cid = cid, vorlage = vorlageKey, szene = szene, geschlecht = g,
        charinfo = {
            firstname = zufall(Config.Vornamen[g]), lastname = zufall(Config.Nachnamen),
            birthdate = ('%04d-%02d-%02d'):format(jahr, math.random(1, 12), math.random(1, 28)),
            gender = g == 'w' and 1 or 0, nationality = zufall(Config.Nationalitaeten),
            phone = ('0176%07d'):format(math.random(0, 9999999)),
        },
        licences = { driver = v.fs == true, weapon = v.ws == true },
        job = zufall(Config.Jobs),
        promille = v.promille or (math.random() < 0.15 and 0.2 or 0.0),
        fahrzeuge = {},
        verhalten = v.verhalten,
        model = zufall(Config.Modelle[g]),
    }
    p.name = ('%s %s'):format(p.charinfo.firstname, p.charinfo.lastname)
    PERS[cid] = p

    local stash = 'uebung_' .. cid
    exports.ox_inventory:RegisterStash(stash, ('Durchsuchung: %s'):format(p.name), 12, 30000, false, { ['__ds_uebung'] = 99 })
    for _, it in ipairs(v.items or {}) do exports.ox_inventory:AddItem(stash, it[1], it[2]) end

    if v.fahndung then fahndungAnlegen('person', cid, p.name, v.fahndung) end
    return p
end

---Fahrzeug mit Kennzeichen; halter = Person oder neue fiktive Halterperson (nicht vor Ort)
local function kennzeichenAnlegen(halter, fahndung)
    local f = zufall(Config.Fahrzeuge)
    local plate = neuesKz()
    if not halter then halter = personAnlegen('unauffaellig') end
    KZ[plate] = { plate = plate, vehicle = f[2], name = halter.name, citizenid = halter.cid, model = f[1] }
    halter.fahrzeuge[#halter.fahrzeuge + 1] = { plate = plate, label = f[2], impounded = false }
    if fahndung then fahndungAnlegen('fahrzeug', plate, ('%s (%s)'):format(plate, f[2]), fahndung) end
    return KZ[plate]
end

---Szene aufbauen: Teile in Personen/Fahrzeuge/Patient übersetzen (Daten), Peds entstehen später beim Client
local function szeneAnlegen(typ, coords, heading, strasse, teile, ersteller)
    szeneId = szeneId + 1
    local s = { id = szeneId, typ = typ, coords = coords, heading = heading or 0.0, strasse = strasse, ersteller = ersteller, erstellt = os.time(), teile = {}, ents = {} }
    for _, t in ipairs(teile) do
        if t.person then
            local p = personAnlegen(t.person, s.id)
            local v = Config.Personen[t.person]
            local teil = { t = 'person', cid = p.cid, model = p.model, verhalten = p.verhalten, szenario = v.szenario, betrunken = v.betrunken or (p.promille >= 1.0), abstand = t.abstand }
            if v.fahrzeug and not t.zuFuss then
                local kz = kennzeichenAnlegen(v.fahrzeugFahndung and nil or p, v.fahrzeugFahndung)
                teil.fahrzeug = { model = kz.model, plate = kz.plate, faehrt = v.fahrzeug == 'faehrt' }
            end
            s.teile[#s.teile + 1] = teil
        elseif t.fahrzeug then
            local kz = kennzeichenAnlegen(nil, t.fahrzeug == 'gestohlen' and 'Fahrzeug als gestohlen gemeldet (Übung)' or nil)
            s.teile[#s.teile + 1] = { t = 'fahrzeug', model = kz.model, plate = kz.plate, art = t.fahrzeug, abstand = t.abstand }
        elseif t.patient then
            s.teile[#s.teile + 1] = { t = 'patient', szenario = t.patient, abstand = t.abstand }
        end
    end
    SZENEN[s.id] = s
    return s
end

local function szeneStarten(s, src)
    if s.gespawnt then return end
    s.gespawnt = src
    TriggerClientEvent('ds_uebung:client:szene', src, { id = s.id, coords = s.coords, heading = s.heading, teile = s.teile })
end

local function entfernen(s)
    for _, net in ipairs(s.ents) do
        local e = NetworkGetEntityFromNetworkId(net)
        if e ~= 0 and DoesEntityExist(e) then DeleteEntity(e) end
    end
    for _, t in ipairs(s.teile) do
        if t.cid and PERS[t.cid] then PERS[t.cid].net = nil PERS[t.cid].weg = true end
    end
    SZENEN[s.id] = nil
end

---------------------------------------------------------------------------
-- Szene entstehen lassen, Flucht auslösen, Aufräumen
---------------------------------------------------------------------------

CreateThread(function()
    while true do
        Wait(2000)
        local jetzt = os.time()
        local spieler = {}
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id) --[[@as number]]
            spieler[#spieler + 1] = { src = src, pos = GetEntityCoords(GetPlayerPed(src)), cop = imDienst(src, Config.JobPolizei), ems = imDienst(src, Config.JobRettung) }
        end
        for _, s in pairs(SZENEN) do
            if jetzt - s.erstellt > Config.Lebensdauer then
                entfernen(s)
            elseif not s.gespawnt then
                for _, p in ipairs(spieler) do
                    if (p.cop or p.ems or p.src == s.ersteller) and #(p.pos - s.coords) <= Config.Notruf.spawnRadius then szeneStarten(s, p.src) break end
                end
            end
        end
        -- „flucht“: läuft/fährt los, sobald Polizei im Dienst nah ist (einmal)
        for _, p in pairs(PERS) do
            if p.net and p.verhalten == 'flucht' and not p.geflohen and not p.cuffed then
                local e = NetworkGetEntityFromNetworkId(p.net)
                if e ~= 0 and DoesEntityExist(e) then
                    local c = GetEntityCoords(e)
                    for _, sp in ipairs(spieler) do
                        if sp.cop and #(sp.pos - c) <= Config.FluchtRadius then
                            p.geflohen = true
                            Entity(e).state:set('ds_uebung_flucht', sp.src, true)
                            break
                        end
                    end
                end
            end
        end
    end
end)

-- Client meldet erzeugte Entities (Peds bekommen ihren State)
lib.callback.register('ds_uebung:server:angemeldet', function(src, szene, liste)
    local s = SZENEN[tonumber(szene) or 0]
    if not s or s.gespawnt ~= src or type(liste) ~= 'table' then return false end
    for _, x in ipairs(liste) do
        local e = NetworkGetEntityFromNetworkId(tonumber(x.net) or 0)
        if e ~= 0 and DoesEntityExist(e) then
            s.ents[#s.ents + 1] = x.net
            if x.cid and PERS[x.cid] then
                local p = PERS[x.cid]
                p.net = x.net
                Entity(e).state:set('ds_uebung', { cid = p.cid, betrunken = x.betrunken == true }, true)
            end
        end
    end
    return true
end)

-- Patient (ds_medical) am Einsatzort: der Client, der die Szene erzeugt, bekommt die Übungspuppe dazu
lib.callback.register('ds_uebung:server:patient', function(src, szene, szenario, ziel)
    local s = SZENEN[tonumber(szene) or 0]
    if not s or s.gespawnt ~= src or GetResourceState('ds_medical') ~= 'started' then return false end
    return exports.ds_medical:PuppeAnfordern(src, szenario, vector3(ziel.x, ziel.y, ziel.z))
end)

---------------------------------------------------------------------------
-- Polizei an der Testperson
---------------------------------------------------------------------------

local function personVon(src, net, maxAbstand)
    if not imDienst(src, Config.JobPolizei) then return nil end
    local e = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if e == 0 or not DoesEntityExist(e) then return nil end
    local st = Entity(e).state.ds_uebung
    local p = st and PERS[st.cid]
    if not p or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(e)) > (maxAbstand or 4.0) then return nil end
    return p, e
end

lib.callback.register('ds_uebung:server:ausweis', function(src, net)
    local p, e = personVon(src, net)
    if not p then return nil end
    -- nervös: bei der Kontrolle 40 % Fluchtversuch
    if p.verhalten == 'nervoes' and not p.geflohen and not p.cuffed and math.random() < 0.4 then
        p.geflohen = true
        Entity(e).state:set('ds_uebung_flucht', src, true)
        return { flucht = true }
    end
    local c = p.charinfo
    return {
        name = p.name, birthdate = c.birthdate, nationality = c.nationality, citizenid = p.cid,
        licences = p.licences, warrant = mdt() and exports.ds_mdt:GetActiveWarrant('person', p.cid) or nil,
    }
end)

lib.callback.register('ds_uebung:server:alkohol', function(src, net)
    local p = personVon(src, net)
    if not p then return nil end
    return math.max(0, p.promille + (math.random() - 0.5) * 0.08)
end)

lib.callback.register('ds_uebung:server:fesseln', function(src, net, an)
    local p, e = personVon(src, net, 2.5)
    if not p then return false end
    if an and p.verhalten == 'widerstand' and not p.gewehrt then
        p.gewehrt = true
        return false, 'Die Person reißt sich los und wehrt sich. Noch einmal versuchen.'
    end
    p.cuffed = an == true
    if an then Entity(e).state:set('ds_uebung_flucht', false, true) end
    Entity(e).state:set('ds_uebung_cuffed', an == true, true)
    if not an then Entity(e).state:set('ds_uebung_escort', false, true) end
    return true
end)

lib.callback.register('ds_uebung:server:festhalten', function(src, net)
    local p, e = personVon(src, net, 3.0)
    if not p then return false end
    Entity(e).state:set('ds_uebung_flucht', false, true)
    Entity(e).state:set('ds_uebung_boden', os.time(), true)
    return true
end)

lib.callback.register('ds_uebung:server:eskorte', function(src, net)
    local p, e = personVon(src, net, 3.0)
    if not p or not p.cuffed then return false end
    local jetzt = Entity(e).state.ds_uebung_escort
    Entity(e).state:set('ds_uebung_escort', jetzt == src and false or src, true)
    return true
end)

lib.callback.register('ds_uebung:server:sitz', function(src, net, vehNet, sitz)
    local p, e = personVon(src, net, 8.0)
    if not p then return false end
    if vehNet and not p.cuffed then return false end
    Entity(e).state:set('ds_uebung_escort', false, true)
    Entity(e).state:set('ds_uebung_sitz', vehNet and { veh = vehNet, sitz = tonumber(sitz) or 1 } or false, true)
    return true
end)

lib.callback.register('ds_uebung:server:durchsuchen', function(src, net)
    local p, e = personVon(src, net, 3.0)
    if not p then return false end
    if not p.cuffed and p.verhalten ~= 'kooperativ' then return false, 'Die Person lässt sich nicht durchsuchen. Erst fesseln.' end
    exports.ox_inventory:forceOpenInventory(src, 'stash', 'uebung_' .. p.cid)
    return true
end)

lib.callback.register('ds_uebung:server:abfuehren', function(src, net)
    local p, e = personVon(src, net, 8.0)
    if not p then return false end
    DeleteEntity(e)
    p.net, p.weg = nil, true
    log(('Übung: %s (%s) abgeführt von %d'):format(p.name, p.cid, src), src)
    return true
end)

---------------------------------------------------------------------------
-- Admin: Testperson, Testnotruf, Übersicht, Aufräumen
---------------------------------------------------------------------------

local function vorlagenListe(tab)
    local l = {}
    for k, v in pairs(tab) do l[#l + 1] = { key = k, label = v.label, polizei = v.polizei, rettung = v.rettung } end
    table.sort(l, function(a, b) return a.label < b.label end)
    return l
end

lib.addCommand('uebung', { help = 'Übungen für Polizei und Rettungsdienst (Menü)', restricted = Config.Recht }, function(src)
    local aktiv = {}
    for _, s in pairs(SZENEN) do
        aktiv[#aktiv + 1] = { id = s.id, typ = s.typ, strasse = s.strasse, coords = s.coords, gespawnt = s.gespawnt ~= nil, alter = math.floor((os.time() - s.erstellt) / 60) }
    end
    table.sort(aktiv, function(a, b) return a.id > b.id end)
    TriggerClientEvent('ds_uebung:client:menue', src, { personen = vorlagenListe(Config.Personen), notrufe = vorlagenListe(Config.Notrufe), aktiv = aktiv })
end)

lib.addCommand('testperson', {
    help = 'NPC-Testperson vor dir (Polizei): Vorlage z. B. drogen, fahndung, betrunken, fahrer',
    params = { { name = 'vorlage', type = 'string', optional = true, help = 'unauffaellig | drogen | fahndung | bewaffnet | betrunken | ladendieb | fahrer | fahrer_ohne | raser' } },
    restricted = Config.Recht,
}, function(src, args)
    local key = args.vorlage or 'unauffaellig'
    if not Config.Personen[key] then return notify(src, 'Unbekannte Vorlage.', 'error') end
    TriggerClientEvent('ds_uebung:client:hierPerson', src, key)
end)

lib.addCommand('testnotruf', {
    help = 'Testnotruf mit Einsatzort in der Nähe (Polizei/Rettung)',
    params = { { name = 'art', type = 'string', optional = true, help = 'ladendiebstahl | streit | verdaechtig | drogen | fahrzeug | raser | unfall | schuss | sturz | herz' } },
    restricted = Config.Recht,
}, function(src, args)
    local key = args.art or 'unfall'
    if not Config.Notrufe[key] then return notify(src, 'Unbekannte Art.', 'error') end
    TriggerClientEvent('ds_uebung:client:notrufOrt', src, key)
end)

-- Testperson direkt vor dem Admin
RegisterNetEvent('ds_uebung:server:hierPerson', function(key, ort)
    local src = source
    if not darf(src) or not Config.Personen[key] or type(ort) ~= 'table' then return end
    local coords = vector3(tonumber(ort.x) or 0.0, tonumber(ort.y) or 0.0, tonumber(ort.z) or 0.0)
    if #(GetEntityCoords(GetPlayerPed(src)) - coords) > 30.0 then return end
    local s = szeneAnlegen('Testperson: ' .. Config.Personen[key].label, coords, tonumber(ort.h) or 0.0, 'hier', { { person = key } }, src)
    szeneStarten(s, src)
    log(('Übung: Testperson „%s“ angelegt'):format(Config.Personen[key].label), src)
end)

-- Testnotruf: Ort wählt der Client des Admins (Straße in der Nähe), Alarm geht an Polizei/Rettung
RegisterNetEvent('ds_uebung:server:notruf', function(key, ort)
    local src = source
    local n = Config.Notrufe[key]
    if not darf(src) or not n or type(ort) ~= 'table' then return end
    local coords = vector3(tonumber(ort.x) or 0.0, tonumber(ort.y) or 0.0, tonumber(ort.z) or 0.0)
    if #(GetEntityCoords(GetPlayerPed(src)) - coords) > Config.Notruf.abstand[2] + 200.0 then return end
    local strasse = type(ort.strasse) == 'string' and ort.strasse:sub(1, 120) or 'Unbekannter Ort'
    local s = szeneAnlegen(n.label, coords, tonumber(ort.h) or 0.0, strasse, n.teile, src)
    local cops, ems = 0, 0
    if n.polizei and GetResourceState('ds_police') == 'started' then
        exports.ds_police:AddDispatch({ type = 'notruf', title = ('Notruf 110: %s (Übung)'):format(n.label), text = n.text, caller = 'Übung', phone = '—', street = strasse, coords = coords })
        cops = exports.ds_police:CopsOnDuty()
    end
    if n.rettung and GetResourceState('ds_medical') == 'started' then
        ems = exports.ds_medical:UebungsNotruf(coords, strasse, ('Notruf 112: %s (Übung)'):format(n.label), n.text)
    end
    notify(src, ('Testnotruf #%d „%s“ – %s. Alarmiert: %d Polizei, %d Rettung. Die Szene entsteht, sobald jemand näher als %d m ist.')
        :format(s.id, n.label, strasse, cops, ems, math.floor(Config.Notruf.spawnRadius)), 'success')
    log(('Übung: Testnotruf #%d „%s“ (%s)'):format(s.id, n.label, strasse), src)
end)

RegisterNetEvent('ds_uebung:server:entfernen', function(id)
    local src = source
    if not darf(src) then return end
    if id == 'alle' then
        for _, s in pairs(SZENEN) do entfernen(s) end
        notify(src, 'Alle Übungen entfernt.', 'success')
    elseif SZENEN[tonumber(id) or 0] then
        entfernen(SZENEN[tonumber(id)])
        notify(src, 'Übung entfernt.', 'success')
    end
end)

-- Übungsdaten im MDT löschen (Strafregister, Notizen, Fahndungen, Kontrollen mit „UEB“)
RegisterNetEvent('ds_uebung:server:mdtLoeschen', function()
    local src = source
    if not darf(src) or not mdt() then return end
    local n = 0
    n = n + MySQL.update.await("DELETE FROM ds_mdt_strafregister WHERE citizenid LIKE 'UEB%'")
    n = n + MySQL.update.await("DELETE FROM ds_mdt_notizen WHERE citizenid LIKE 'UEB%'")
    n = n + MySQL.update.await("DELETE FROM ds_mdt_fahndungen WHERE ziel LIKE 'UEB%' OR autor = 'Übung'")
    n = n + MySQL.update.await("DELETE FROM ds_mdt_kontrollen WHERE plate LIKE 'UEB%'")
    notify(src, ('%d Übungseinträge im MDT gelöscht.'):format(n), 'success')
    log(('Übung: %d MDT-Einträge mit UEB gelöscht'):format(n), src)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, s in pairs(SZENEN) do entfernen(s) end
end)

---------------------------------------------------------------------------
-- Für das MDT (ds_mdt): Personen und Kennzeichen der Übung
---------------------------------------------------------------------------

exports('Person', function(cid)
    local p = PERS[cid]
    if not p then return nil end
    return { charinfo = p.charinfo, licences = p.licences, job = p.job, fahrzeuge = p.fahrzeuge }
end)

exports('Suche', function(q)
    q = tostring(q or ''):lower()
    local l = {}
    for cid, p in pairs(PERS) do
        if cid:lower() == q or p.name:lower():find(q, 1, true) or p.charinfo.phone == q then
            l[#l + 1] = { citizenid = cid, name = p.name, birthdate = p.charinfo.birthdate }
            if #l >= 10 then break end
        end
    end
    return l
end)

exports('Fahrzeug', function(plate)
    local k = KZ[tostring(plate or ''):upper()]
    return k and { plate = k.plate, vehicle = k.vehicle, name = k.name, citizenid = k.citizenid } or nil
end)
