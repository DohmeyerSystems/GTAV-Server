-- Klinik (Server): Behandlungsplätze, Patient lagern, Blutgruppe (Bedside-Test), Transfusion, Ultraschall (eFAST)
-- mit Behandlungsplan, Röntgen, Operation (Projektil) und Gips. Patienten kommen aus dem Kreislauf (server/kreislauf.lua):
-- Bewusstlose sind dort ohnehin geführt, wache Spieler auf einem Platz werden mit Kreislauf.wach angelegt.
local KL = Config.Klinik
local I = KL.items
local K = Kreislauf._
local ox = exports.ox_inventory

local function notify(src, msg, art) lib.notify(src, { title = 'Klinik', description = msg, type = art or 'inform', duration = 7000 }) end
local function jetzt() return os.time() end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end

---------------------------------------------------------------------------
-- Rechte (Job → Mindestrang); /medtest hebt die Prüfung auf
---------------------------------------------------------------------------

local function darf(src, aktion)
    if Player(src).state.ds_medtest then return true end
    local p = Medical.getPlayer(src)
    local job = p and p.PlayerData.job
    if not job or not job.onduty then return false end
    local min = (KL.rechte[aktion] or {})[job.name]
    return min ~= nil and (job.grade.level or 0) >= min
end

local function rechte(src)
    local r = {}
    for a in pairs(KL.rechte) do r[a] = darf(src, a) end
    return r
end

---------------------------------------------------------------------------
-- Behandlungsplätze (KVP, für Clients im GlobalState)
---------------------------------------------------------------------------

local plaetze = {}   -- [id] = { id, typ, label, x, y, z, w }
local belegt = {}    -- [id] = key ('p:<src>' | 'n:<net>')

local function veroeffentlichen()
    local l = {}
    for _, p in pairs(plaetze) do l[#l + 1] = p end
    table.sort(l, function(a, b) return a.id < b.id end)
    GlobalState.ds_klinikplaetze = l
    SetResourceKvp('klinikplaetze', json.encode(plaetze))
end

local function belegtSync()
    local b = {}
    for id, key in pairs(belegt) do b[tostring(id)] = key end
    GlobalState.ds_klinikbelegt = b
end

CreateThread(function()
    local ok, d = pcall(json.decode, GetResourceKvpString('klinikplaetze') or '')
    if ok and type(d) == 'table' then
        for _, p in pairs(d) do if p.id and KL.typen[p.typ] then plaetze[p.id] = p end end
    end
    veroeffentlichen()
    belegtSync()
end)

local function platzVon(id) return plaetze[tonumber(id) or 0] end
local function platzPos(pl) return vec3(pl.x, pl.y, pl.z) end

local function naechsteId()
    local n = 0
    for id in pairs(plaetze) do n = math.max(n, id) end
    return n + 1
end

lib.addCommand('klinikpunkt', {
    help = 'Behandlungsplatz setzen: op, schockraum, roentgen, bett',
    params = {
        { name = 'typ', type = 'string', help = 'op | schockraum | roentgen | bett' },
        { name = 'name', type = 'longString', help = 'Bezeichnung (optional)', optional = true },
    },
    restricted = KL.recht,
}, function(src, args)
    if not KL.typen[args.typ] then return notify(src, 'Typ unbekannt: op, schockraum, roentgen, bett.', 'error') end
    TriggerClientEvent('ds_medical:client:platzSetzen', src, args.typ, args.name)
end)

lib.addCommand('klinikpunkte', { help = 'Behandlungsplätze anzeigen, hinlaufen, löschen', restricted = KL.recht }, function(src)
    TriggerClientEvent('ds_medical:client:platzListe', src, GlobalState.ds_klinikplaetze or {})
end)

lib.callback.register('ds_medical:server:platzSpeichern', function(src, typ, label, p)
    if not IsPlayerAceAllowed(src, KL.recht) then return false end
    if not KL.typen[typ] or type(p) ~= 'table' then return false end
    local x, y, z, w = tonumber(p.x), tonumber(p.y), tonumber(p.z), tonumber(p.w) or 0.0
    if not x or not y or not z or #(pos(src) - vec3(x, y, z)) > 15.0 then return false end
    local id = naechsteId()
    local r = function(v) return math.floor(v * 1000 + 0.5) / 1000 end
    plaetze[id] = { id = id, typ = typ, label = (label and label ~= '' and label:sub(1, 40)) or KL.typen[typ].label, x = r(x), y = r(y), z = r(z), w = r(w) }
    veroeffentlichen()
    K.log(('Behandlungsplatz #%d gesetzt (%s)'):format(id, typ), { source = src })
    return true, id
end)

lib.callback.register('ds_medical:server:platzLoeschen', function(src, id)
    if not IsPlayerAceAllowed(src, KL.recht) then return false end
    id = tonumber(id)
    if not plaetze[id] then return false end
    if belegt[id] then return false, 'Der Platz ist belegt.' end
    plaetze[id] = nil
    veroeffentlichen()
    K.log(('Behandlungsplatz #%d gelöscht'):format(id), { source = src })
    return true
end)

---------------------------------------------------------------------------
-- Patient auf einen Platz legen / herunternehmen
---------------------------------------------------------------------------

local function keyPos(key)
    local typ, id = tostring(key):match('^(%a):(%d+)$')
    id = tonumber(id)
    if typ == 'p' and id and Medical.getPlayer(id) then return pos(id), id end
    if typ == 'n' and id then
        local e = NetworkGetEntityFromNetworkId(id)
        if e ~= 0 and DoesEntityExist(e) and Entity(e).state.ds_puppe then return GetEntityCoords(e), nil, id end
    end
end

local function platzVonKey(key)
    for id, k in pairs(belegt) do if k == key then return id end end
end

local function freigeben(id)
    local key = belegt[id]
    if not key then return end
    belegt[id] = nil
    belegtSync()
    local _, src, net = keyPos(key)
    if src then
        Player(src).state:set('ds_aufPlatz', false, true)
        Kreislauf.wachEnde(src)
    elseif net then
        TriggerClientEvent('ds_medical:client:puppePlatz', -1, net, nil)
    end
end

lib.callback.register('ds_medical:server:lagern', function(src, platzId, key)
    local pl = platzVon(platzId)
    if not pl then return false end
    if not darf(src, 'lagern') then return false, 'Nur Rettungsdienst/Krankenhaus im Dienst.' end
    if belegt[pl.id] then return false, 'Auf dem Platz liegt schon jemand.' end
    if #(pos(src) - platzPos(pl)) > KL.reichweite + 2.0 then return false, 'Zu weit vom Platz entfernt.' end
    local c, ziel, net = keyPos(key)
    if not c then return false, 'Kein Patient.' end
    if #(c - platzPos(pl)) > KL.reichweite + 2.5 then return false, 'Der Patient ist zu weit vom Platz entfernt.' end
    if platzVonKey(key) then return false, 'Der Patient liegt schon auf einem Platz.' end
    if ziel then
        if ziel == src and not Player(src).state.ds_medtest then return false, 'Nicht an dir selbst.' end
        if GetVehiclePedIsIn(GetPlayerPed(ziel), false) ~= 0 then return false, 'Erst aus dem Fahrzeug holen.' end
        if not Medical.isDowned(ziel) and ziel ~= src then
            local ok = lib.callback.await('ds_medical:client:zustimmung', ziel, ('Möchtest du dich auf den %s legen?'):format(pl.label), 15)
            if not ok then return false, 'Der Patient möchte nicht.' end
        end
        -- von Trage oder Tragen übernehmen
        if Rettung then Rettung.freimachen(ziel) end
        if not Medical.isDowned(ziel) then Kreislauf.wach(ziel) end
        belegt[pl.id] = 'p:' .. ziel
        Player(ziel).state:set('ds_aufPlatz', { id = pl.id, x = pl.x, y = pl.y, z = pl.z, w = pl.w }, true)
    else
        belegt[pl.id] = 'n:' .. net
        TriggerClientEvent('ds_medical:client:puppePlatz', -1, net, { x = pl.x, y = pl.y, z = pl.z, w = pl.w })
    end
    belegtSync()
    K.log(('%s lagert %s auf %s'):format(K.name(src), ziel and K.name(ziel) or 'Übungspuppe', pl.label), { source = src, target = ziel })
    return true
end)

lib.callback.register('ds_medical:server:platzRunter', function(src, platzId)
    local pl = platzVon(platzId)
    if not pl or not belegt[pl.id] then return false end
    if not darf(src, 'lagern') then return false, 'Nur Rettungsdienst/Krankenhaus im Dienst.' end
    if #(pos(src) - platzPos(pl)) > KL.reichweite + 2.0 then return false, 'Zu weit entfernt.' end
    freigeben(pl.id)
    return true
end)

-- Wacher Patient steht selbst auf (nicht während Narkose)
RegisterNetEvent('ds_medical:server:platzAufstehen', function()
    local src = source
    local id = platzVonKey('p:' .. src)
    if not id or Medical.isDowned(src) or Player(src).state.ds_narkose then return end
    freigeben(id)
end)

---Für die Trage: liegt der Spieler auf einem Platz? → herunter (z. B. zum Umlagern)
function KlinikFreimachen(src)
    local id = platzVonKey('p:' .. src)
    if id then freigeben(id) end
end

---------------------------------------------------------------------------
-- Material
---------------------------------------------------------------------------

local function konserven(src)
    local l = {}
    for _, s in pairs(ox:Search(src, 'slots', I.konserve) or {}) do
        local g = s.metadata and s.metadata.gruppe
        if g then l[#l + 1] = { slot = s.slot, gruppe = g, anzahl = s.count } end
    end
    table.sort(l, function(a, b) return a.gruppe < b.gruppe end)
    return l
end

local function material(src)
    return { test = K.menge(src, I.test), narkose = K.menge(src, I.narkose), ultraschall = K.menge(src, I.ultraschall),
        nahtset = K.menge(src, I.nahtset), verband = K.menge(src, I.verband), gips = K.menge(src, I.gips), konserven = konserven(src) }
end

---------------------------------------------------------------------------
-- Ergänzung der Patienteninfo (Menü/Ansicht in client/notfall.lua)
---------------------------------------------------------------------------

local transfusion = {} -- [key] = { gruppe, ende, rest, je, von }

function Kreislauf.infoErweitern(src, p, info)
    local id = platzVonKey(p.key)
    local pl = id and plaetze[id]
    info.platz = pl and { id = pl.id, typ = pl.typ, label = pl.label, kann = KL.typen[pl.typ] } or nil
    info.klinik = { rechte = rechte(src), material = material(src) }
    local t = transfusion[p.key]
    info.transfusion = t and { gruppe = t.gruppe, rest = math.max(0, t.ende - jetzt()) } or nil
    info.vital = Kreislauf.vital(p)
end

lib.callback.register('ds_medical:server:platzInfo', function(src, platzId)
    local pl = platzVon(platzId)
    if not pl then return nil end
    local key = belegt[pl.id]
    return { id = pl.id, typ = pl.typ, label = pl.label, kann = KL.typen[pl.typ], key = key, rechte = rechte(src) }
end)

---------------------------------------------------------------------------
-- Blutgruppe: Bedside-Test (AB0 + Rhesus) und Verträglichkeit
---------------------------------------------------------------------------

local function blutgruppeVon(p)
    if p.blutgruppe then return p.blutgruppe end
    local pl = p.src and Medical.getPlayer(p.src)
    return pl and pl.PlayerData.metadata.bloodtype or 'O+'
end

-- Empfänger darf Spender bekommen? (AB0: Spender-Antigene müssen beim Empfänger vorhanden sein; Rh- nur Rh-)
local function vertraeglich(spender, empfaenger)
    local function ab0(g) return g:gsub('[%+%-]', '') end
    local s, e = ab0(spender), ab0(empfaenger)
    local ok = s == 'O' or s == e or e == 'AB'
    if spender:sub(-1) == '+' and empfaenger:sub(-1) == '-' then ok = false end
    return ok
end

lib.callback.register('ds_medical:server:blutgruppeTest', function(src, key)
    local p, grund = K.patient(src, key)
    if not p then return false, grund end
    if not darf(src, 'blutgruppe') then return false, 'Dafür fehlt dir die Qualifikation.' end
    if not K.nehmen(src, I.test) then return false, 'Kein Bedside-Test dabei.' end
    p.behandelt = jetzt()
    local g = blutgruppeVon(p)
    p.befunde.blutgruppe = { wert = g, zeit = jetzt(), von = K.name(src) }
    return true, g
end)

---------------------------------------------------------------------------
-- Transfusion (läuft über die Zeit; falsche Gruppe → Transfusionsreaktion)
---------------------------------------------------------------------------

lib.callback.register('ds_medical:server:transfusion', function(src, key, slot)
    local p, grund = K.patient(src, key)
    if not p then return false, grund end
    if not darf(src, 'transfusion') then return false, 'Dafür fehlt dir die Qualifikation.' end
    if transfusion[p.key] then return false, 'Es läuft schon eine Konserve.' end
    local item = ox:GetSlot(src, tonumber(slot) or 0)
    local spender = item and item.name == I.konserve and item.metadata and item.metadata.gruppe
    if not spender then return false, 'Keine Blutkonserve in diesem Fach.' end
    if not ox:RemoveItem(src, I.konserve, 1, nil, item.slot) then return false end
    p.behandelt = jetzt()
    local empf = blutgruppeVon(p)
    K.log(('%s hängt %s eine Konserve %s an (Patient %s)'):format(K.name(src), p.name or 'Puppe', spender, empf), { source = src, target = p.src })
    if not vertraeglich(spender, empf) then
        -- akute hämolytische Transfusionsreaktion: Konserve wirkt nicht, Kreislauf bricht ein
        p.befunde.reaktion = { spender = spender, zeit = jetzt() }
        if p.src then TriggerClientEvent('ds_medical:client:transfusionsreaktion', p.src, KL.reaktion.schaden) end
        if not K.stillstand[p.rhythmus] and not p.wach and math.random() < KL.reaktion.kammerflimmern then
            p.rhythmus, p.stillstandSeit, p.roscSeit, p.stabilSeit, p.ohneHdm = 'vf', jetzt(), nil, nil, 0
            if p.ansprechbar then p.ansprechbar = false end
        end
        return true, ('Transfusion läuft (%s) – der Patient zittert, Fieber, Blutdruck fällt!'):format(spender), true
    end
    local je = KL.konserve.prozent / (KL.konserve.sekunden / 5)
    transfusion[p.key] = { gruppe = spender, ende = jetzt() + KL.konserve.sekunden, rest = KL.konserve.prozent, je = je, src = p.src, puppe = not p.src and p or nil }
    return true, ('Konserve %s läuft (ca. %d s).'):format(spender, KL.konserve.sekunden)
end)

CreateThread(function()
    while true do
        Wait(5000)
        for key, t in pairs(transfusion) do
            local p = K.P[key]
            local menge = math.min(t.rest, t.je)
            if p and menge > 0 then
                if p.src then exports.ds_koerper:Blut(p.src, menge) else p.koerper.blut = math.min(100, p.koerper.blut + menge) end
                t.rest = t.rest - menge
            end
            if not p or t.rest <= 0 then transfusion[key] = nil end
        end
    end
end)

---------------------------------------------------------------------------
-- Ultraschall eFAST + Behandlungsplan
---------------------------------------------------------------------------

local ARTEN = { prellung = 'Prellung', schnitt = 'Schnittwunde', schuss = 'Schusswunde', bruch = 'Knochenbruch', verbrennung = 'Verbrennung' }
local ZONEN = { kopf = 'Kopf', brust = 'Brust', bauch = 'Bauch', arm_l = 'Linker Arm', arm_r = 'Rechter Arm', bein_l = 'Linkes Bein', bein_r = 'Rechtes Bein' }

local function verletzungen(z)
    local l = {}
    for zone, liste in pairs(z.z or {}) do for i, v in ipairs(liste) do l[#l + 1] = { zone = zone, i = i, v = v } end end
    return l
end

local function befundEfast(p)
    local z = K.koerper(p)
    local r = { ruq = { frei = false }, luq = { frei = false }, becken = { frei = false }, herz = {}, lunge_r = { gleiten = true }, lunge_l = { gleiten = true } }
    for _, x in ipairs(verletzungen(z)) do
        local v = x.v
        local offen = not v.v
        if x.zone == 'bauch' and (v.a == 'schuss' or v.a == 'schnitt') and v.s >= 2 and offen then
            local seite = x.i % 2 == 1 and 'ruq' or 'luq'
            r[seite] = { frei = true, menge = v.s }
            if v.s >= 3 then r.becken = { frei = true, menge = 2 } end
        end
        if (x.zone == 'bein_l' or x.zone == 'bein_r' or x.zone == 'bauch') and v.a == 'bruch' and v.s >= 3 then r.becken = { frei = true, menge = 1 } end
        if x.zone == 'brust' and (v.a == 'schuss' or v.a == 'schnitt') and v.s >= 2 and offen then
            r[x.i % 2 == 1 and 'lunge_r' or 'lunge_l'] = { gleiten = false }
            if v.a == 'schuss' and v.s >= 3 then r.herz.erguss = true end
        end
    end
    local rh = p.rhythmus
    r.herz.aktion = (rh == 'sinus' and 'normal') or (rh == 'tachy' and 'schnell') or (rh == 'vf' and 'flimmern')
        or (rh == 'pea' and (z.blut >= 20 and 'schwach' or 'keine')) or 'keine'
    r.vci = z.blut < 55 and 'kollabiert' or 'normal'
    return r, z
end

local function plan(p, efast, z)
    local l = {}
    local function neu(prio, titel, text, material) l[#l + 1] = { prio = prio, titel = titel, text = text, material = material } end
    if K.stillstand[p.rhythmus] then
        neu('rot', 'Herz-Kreislauf-Stillstand', p.rhythmus == 'vf' and 'Herzdruckmassage, sofort defibrillieren, Adrenalin nach dem 3. Schock.'
            or 'Herzdruckmassage und Adrenalin – kein Schock. Ursache beheben (Blutung, Volumen, Tamponade).')
    end
    if efast.herz.erguss then neu('rot', 'Perikarderguss (Tamponade)', 'Notfall-OP an der Brust: Projektil entfernen, Blutung versorgen.') end
    for _, x in ipairs(verletzungen(z)) do
        local v = x.v
        if v.b then neu('rot', ('%s · %s – blutet'):format(ARTEN[v.a] or v.a, ZONEN[x.zone]), 'Blutung stillen (Druckverband).', { 'Verband' }) end
    end
    for _, x in ipairs(verletzungen(z)) do
        local v = x.v
        if v.a == 'schuss' and not v.v then
            neu(v.s >= 3 and 'rot' or 'gelb', ('Schusswunde · %s'):format(ZONEN[x.zone]),
                (v.p == false and 'Durchschuss: Wunde im OP versorgen.') or (v.r and 'Projektil im Röntgen sichtbar: OP-Tisch, Projektil entfernen.')
                or 'Röntgen (Projektil?), dann OP-Tisch: Wunde versorgen.', { 'Nahtset', 'Verband' })
        elseif v.a == 'bruch' and v.g ~= 'gips' and v.s >= 2 then
            neu('gelb', ('Knochenbruch · %s'):format(ZONEN[x.zone]), v.r and 'Reponieren und eingipsen.' or 'Röntgen, dann reponieren und eingipsen.', { 'Gips' })
        end
    end
    for _, k in ipairs({ 'ruq', 'luq', 'becken' }) do
        if efast[k].frei then neu('rot', 'Freie Flüssigkeit im Bauchraum', 'Innere Blutung: OP am Bauch, Konserven bereithalten.') break end
    end
    for _, k in ipairs({ 'lunge_r', 'lunge_l' }) do
        if not efast[k].gleiten then neu('gelb', ('Kein Lungengleiten %s (Pneumothorax)'):format(k == 'lunge_r' and 'rechts' or 'links'), 'Verletzung an der Brust im OP versorgen.') end
    end
    local verlust = math.floor((100 - z.blut) / 100 * KL.volumenMl / 100 + 0.5) * 100
    if z.blut < 70 then
        local g = p.befunde.blutgruppe and p.befunde.blutgruppe.wert
        neu(z.blut < 45 and 'rot' or 'gelb', ('Blut geben · etwa %d ml verloren'):format(verlust),
            g and ('Blutgruppe %s: passende Konserve anhängen und Transfusion starten.'):format(g)
            or 'Blutgruppe unbekannt: Bedside-Test, im Notfall 0 negativ geben.')
    end
    neu('ok', 'Nach der Versorgung erneut schallen', 'Behandelte Befunde verschwinden aus dem Bild.')
    local rang = { rot = 1, gelb = 2, ok = 3 }
    table.sort(l, function(a, b) return rang[a.prio] < rang[b.prio] end)
    return l
end

local function amPlatzMit(p, faehigkeit)
    local id = platzVonKey(p.key)
    local pl = id and plaetze[id]
    return pl and KL.typen[pl.typ][faehigkeit] and pl or nil
end

lib.callback.register('ds_medical:server:ultraschall', function(src, key)
    local p, grund = K.patient(src, key)
    if not p then return nil, grund end
    if not darf(src, 'ultraschall') then return nil, 'Dafür fehlt dir die Qualifikation.' end
    if not amPlatzMit(p, 'ultraschall') and K.menge(src, I.ultraschall) < 1 then return nil, 'Kein Ultraschallgerät (Schockraum/OP oder tragbares Gerät).' end
    p.behandelt = jetzt()
    local efast, z = befundEfast(p)
    p.befunde.efast = { zeit = jetzt(), von = K.name(src) }
    return { befund = efast, plan = plan(p, efast, z), vital = Kreislauf.vital(p), name = p.name or 'Übungspuppe',
        verlustMl = math.floor((100 - z.blut) / 100 * KL.volumenMl) }
end)

---------------------------------------------------------------------------
-- Röntgen (je Zone; markiert die Verletzungen als geröntgt)
---------------------------------------------------------------------------

local function verletzungAendern(p, zone, index, werte)
    if p.src then return exports.ds_koerper:VerletzungSetzen(p.src, zone, index, werte) end
    local v = p.koerper.z[zone] and p.koerper.z[zone][index]
    if not v then return false end
    for k, w in pairs(werte) do v[k] = w end
    if v.s and v.s <= 0 then table.remove(p.koerper.z[zone], index) end
    return true
end

-- feste Lage im Bild je Verletzung (gleiches Bild bei erneutem Röntgen)
local function lage(v, zone, i)
    local h = ((v.t or 0) + i * 7919 + #zone * 104729) % 1000
    return { x = 0.3 + (h % 37) / 37 * 0.4, y = 0.25 + (h % 53) / 53 * 0.5, w = (h % 60) - 30 }
end

lib.callback.register('ds_medical:server:roentgen', function(src, key, zone)
    local p, grund = K.patient(src, key)
    if not p then return nil, grund end
    if not ZONEN[zone] then return nil end
    if not darf(src, 'roentgen') then return nil, 'Dafür fehlt dir die Qualifikation.' end
    if not amPlatzMit(p, 'roentgen') then return nil, 'Der Patient muss auf dem Röntgentisch liegen.' end
    p.behandelt = jetzt()
    local z = K.koerper(p)
    local funde = {}
    for i, v in ipairs((z.z or {})[zone] or {}) do
        if v.a == 'bruch' or (v.a == 'schuss' and v.p) then
            funde[#funde + 1] = { art = v.a == 'bruch' and 'bruch' or 'projektil', stufe = v.s, gips = v.g == 'gips', lage = lage(v, zone, i) }
        end
        if not v.r then verletzungAendern(p, zone, i, { r = true }) end
    end
    K.log(('%s röntgt %s (%s)'):format(K.name(src), p.name or 'Puppe', zone), { source = src, target = p.src })
    return { zone = zone, funde = funde, name = p.name or 'Übungspuppe', zeit = os.date('%d.%m.%Y %H:%M') }
end)

---------------------------------------------------------------------------
-- Operation (Projektil/Wundversorgung) und Gips (Reposition) – Ablauf als Minispiel im Client
---------------------------------------------------------------------------

local laeuft = {} -- [src] = { key, zone, index, art, start, narkose }

local function narkoseEnde(p)
    if p.src and Player(p.src).state.ds_narkose then
        Player(p.src).state:set('ds_narkose', false, true)
    end
end

lib.callback.register('ds_medical:server:opStart', function(src, key, zone, index, art)
    local p, grund = K.patient(src, key)
    if not p then return nil, grund end
    index = tonumber(index)
    local recht = art == 'gips' and 'gips' or 'op'
    if not darf(src, recht) then return nil, 'Dafür fehlt dir die Qualifikation.' end
    if not amPlatzMit(p, recht) then return nil, art == 'gips' and 'Gipsen nur im Schockraum oder OP.' or 'Operieren nur auf dem OP-Tisch.' end
    local z = K.koerper(p)
    local v = z.z[zone] and z.z[zone][index]
    if not v then return nil, 'Diese Verletzung gibt es nicht mehr.' end
    if art == 'gips' then
        if v.a ~= 'bruch' then return nil end
        if not v.r then return nil, 'Erst röntgen.' end
        if K.menge(src, I.gips) < 1 then return nil, 'Kein Gips dabei.' end
    else
        if v.a ~= 'schuss' and not (v.a == 'schnitt' and v.s >= 2) then return nil, 'Hier ist keine OP nötig.' end
        if v.v then return nil, 'Bereits versorgt.' end
        if K.menge(src, I.nahtset) < 1 or K.menge(src, I.verband) < 1 then return nil, 'Du brauchst Nahtset und Verband.' end
    end
    -- wache Patienten bekommen eine Narkose (OP) bzw. lokale Betäubung (Gips: keine Narkose nötig)
    local narkose = false
    if art ~= 'gips' and p.src and p.wach then
        if not K.nehmen(src, I.narkose) then return nil, 'Der Patient ist wach – du brauchst ein Narkosemittel.' end
        Player(p.src).state:set('ds_narkose', true, true)
        narkose = true
        SetTimeout(KL.op.narkoseMaxSek * 1000, function() narkoseEnde(p) end)
    end
    p.behandelt = jetzt()
    laeuft[src] = { key = p.key, zone = zone, index = index, art = art == 'gips' and 'gips' or 'op', start = jetzt(), narkose = narkose, t = v.t }
    return {
        art = art == 'gips' and 'gips' or (v.a == 'schuss' and (v.p and 'projektil' or 'durchschuss') or 'wunde'),
        zone = zone, stufe = v.s, geroentgt = v.r == true, lage = lage(v, zone, index), blutet = v.b == true,
        vital = Kreislauf.vital(p), name = p.name or 'Übungspuppe', narkose = narkose,
    }
end)

lib.callback.register('ds_medical:server:opFertig', function(src, ergebnis)
    local op = laeuft[src]
    laeuft[src] = nil
    if not op or type(ergebnis) ~= 'table' then return false end
    local p = K.P[op.key]
    if not p then return false, 'Der Patient ist nicht mehr da.' end
    if op.narkose then narkoseEnde(p) end
    if ergebnis.abbruch then return true, 'Abgebrochen.' end
    local min = op.art == 'gips' and KL.gips.minSek or KL.op.minSek
    if jetzt() - op.start < min then return false, 'Zu schnell – das glaubt dir niemand.' end
    local z = K.koerper(p)
    local v = z.z[op.zone] and z.z[op.zone][op.index]
    if not v or v.t ~= op.t then return false, 'Die Verletzung hat sich verändert – neu ansehen.' end
    local verlust = math.max(0, math.min(2500, tonumber(ergebnis.blutverlust) or 0))
    local prozent = verlust / KL.volumenMl * 100
    if prozent > 0 then
        if p.src then exports.ds_koerper:BlutVerlust(p.src, prozent) else z.blut = math.max(0, z.blut - prozent) end
    end
    if op.art == 'gips' then
        if not K.nehmen(src, I.gips) then return false, 'Kein Gips mehr.' end
        if ergebnis.erfolg then
            verletzungAendern(p, op.zone, op.index, { g = 'gips', v = true })
            K.log(('%s gipst %s (%s)'):format(K.name(src), p.name or 'Puppe', op.zone), { source = src, target = p.src })
            return true, 'Bruch reponiert und eingegipst.'
        end
        return true, 'Reposition misslungen – der Gips sitzt nicht. Neu versuchen.'
    end
    K.nehmen(src, I.nahtset)
    K.nehmen(src, I.verband)
    if ergebnis.erfolg then
        verletzungAendern(p, op.zone, op.index, { v = true, b = false, p = false })
        K.log(('%s operiert %s (%s, %d ml Blutverlust)'):format(K.name(src), p.name or 'Puppe', op.zone, verlust), { source = src, target = p.src })
        if p.src and GetResourceState('ds_karriere') == 'started' then exports.ds_karriere:Aufgabe(src, 'behandlung') end
        return true, ('OP erfolgreich. Blutverlust %d ml.'):format(verlust)
    end
    verletzungAendern(p, op.zone, op.index, { b = true })
    return true, ('OP abgebrochen – die Wunde blutet. Blutverlust %d ml.'):format(verlust)
end)

---------------------------------------------------------------------------
-- Aufräumen
---------------------------------------------------------------------------

AddEventHandler('playerDropped', function()
    local src = source
    laeuft[src] = nil
    local id = platzVonKey('p:' .. src)
    if id then belegt[id] = nil belegtSync() end
    transfusion['p:' .. src] = nil
end)

-- Platz wird frei, wenn der Patient wegkommt (Respawn, Puppe gelöscht)
CreateThread(function()
    while true do
        Wait(5000)
        for id, key in pairs(belegt) do
            local c, src = keyPos(key)
            local pl = plaetze[id]
            if not c or not pl or #(c - platzPos(pl)) > 4.0 then
                belegt[id] = nil
                belegtSync()
                if src then Player(src).state:set('ds_aufPlatz', false, true) Kreislauf.wachEnde(src) end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(belegt) do freigeben(id) end
end)
