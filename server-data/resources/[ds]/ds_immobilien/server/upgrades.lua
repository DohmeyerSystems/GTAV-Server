-- Ausbauten: Kameras, Bewegungsmelder, Wandtresor mit Code, Codeschlösser (PIN) für Lager-Möbel, mehr Stellfläche, Klingelton;
-- Betten zum Erholen. Gespeichert in ds_immobilien.upgrades (JSON), bleiben beim Objekt.

local I = ImmoIntern
local U = Config.Upgrades
local money = I.money

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function up(o) o.upgrades = o.upgrades or {} return o.upgrades end

---Für alle Clients (ohne Codes)
function UpgradesOeffentlich(o)
    local u = o.upgrades
    if not u or not next(u) then return nil end
    return { kamera = u.kamera or nil, bewegungsmelder = u.bewegungsmelder or nil, lagerpin = u.lagerpin or nil, stauraum = u.stauraum,
        wandtresor = u.wandtresor and { x = u.wandtresor.x, y = u.wandtresor.y, z = u.wandtresor.z, w = u.wandtresor.w, code = u.wandtresor.code ~= nil } or nil }
end

function UpgradeMoebelBonus(o, bereich)
    local stufe = o.upgrades and tonumber(o.upgrades.stauraum) or 0
    local s = stufe > 0 and U.stauraum.stufen[stufe]
    return s and (s[bereich] or 0) or 0
end

---------------------------------------------------------------------------
-- PIN (Codeschlösser, Wandtresor)
---------------------------------------------------------------------------

local fehler = {} -- [schluessel] = { n, bis }

local function pinHash(salz, pin) return tostring(GetHashKey(('ds_immo:%s:%s'):format(salz, pin))) end

local function pinGueltig(pin)
    pin = tostring(pin or '')
    return pin:match('^%d+$') and #pin >= Config.Pin.laenge[1] and #pin <= Config.Pin.laenge[2] and pin or nil
end

---Prüft eine PIN mit Fehlversuch-Sperre → ok, meldung ('pin' = Eingabe nötig)
local function pinPruefen(src, schluessel, salz, hash, pin)
    local k = ('%d:%s'):format(src, schluessel)
    local f = fehler[k]
    if f and f.bis and f.bis > os.time() then return false, ('Gesperrt – noch %d Sekunden.'):format(f.bis - os.time()) end
    if not pin then return false, 'pin' end
    if pinHash(salz, pin) == hash then fehler[k] = nil return true end
    f = f or { n = 0 }
    f.n = f.n + 1
    if f.n >= Config.Pin.fehlversuche then f.bis, f.n = os.time() + Config.Pin.sperreSek, 0 end
    fehler[k] = f
    return false, f.bis and f.bis > os.time() and ('Falsche PIN – %d Sekunden gesperrt.'):format(Config.Pin.sperreSek) or 'Falsche PIN.'
end

function UpgradeLagerSperre(src, o, m, pin)
    if not (o.upgrades and o.upgrades.lagerpin and m.daten and m.daten.pin) then return true end
    return pinPruefen(src, 'm' .. m.id, ('m%d'):format(m.id), m.daten.pin, pin)
end

lib.callback.register('ds_immo:server:lagerPin', function(src, id, mid, pin)
    local o = ob(id)
    local m = o and I.moebel[o.id] and I.moebel[o.id][tonumber(mid) or 0]
    if not m or not (I.KATALOG[m.key] or {}).lager then return false, 'Nicht möglich.' end
    if not (o.upgrades and o.upgrades.lagerpin) then return false, 'Dafür braucht das Objekt den Ausbau „Codeschlösser“.' end
    local cid = I.cidOf(src)
    if not (I.istBewohner(src, o) or m.von == cid) then return false, 'Die PIN stellt der Bewohner ein.' end
    if pin ~= '' and not pinGueltig(pin) then return false, ('PIN: %d–%d Ziffern.'):format(Config.Pin.laenge[1], Config.Pin.laenge[2]) end
    m.daten = m.daten or {}
    m.daten.pin = pin ~= '' and pinHash(('m%d'):format(m.id), pin) or nil
    if not next(m.daten) then m.daten = nil end
    MySQL.update.await('UPDATE ds_immo_moebel SET daten = ? WHERE id = ?', { m.daten and json.encode(m.daten) or nil, m.id })
    return true, pin ~= '' and 'PIN gesetzt.' or 'PIN entfernt.'
end)

---------------------------------------------------------------------------
-- Kaufen
---------------------------------------------------------------------------

local function kaufen(src, o, preis, text)
    if preis > 0 then
        if not I.bankAbbuchen(src, preis, text) then return false, ('Dein Konto reicht nicht (%s).'):format(money(preis)) end
        I.firmenkontoBuchen(preis, text, I.charName(src))
    end
    return true
end

lib.callback.register('ds_immo:server:upgradeInfo', function(src, id)
    local o = ob(id)
    if not o or not (I.istBesitzer(src, o) or I.istBewohner(src, o)) then return end
    local u = up(o)
    return { besitzer = I.istBesitzer(src, o), u = UpgradesOeffentlich(o) or {}, stauraum = tonumber(u.stauraum) or 0, klingelton = u.klingelton, klingel = u.klingel,
        drin = I.drinnen[src] == o.id, innen = o.vorlage ~= nil }
end)

lib.callback.register('ds_immo:server:upgradeKaufen', function(src, id, art, wert)
    local o = ob(id)
    if not o or not o.besitzer then return false, 'Nicht möglich.' end
    local u = up(o)
    local ist = I.istBesitzer(src, o)
    -- Klingelton: auch der Mieter
    if art == 'klingelton' then
        if not (ist or I.istBewohner(src, o)) then return false, 'Nicht dein Objekt.' end
        local gibt = false
        for _, t in ipairs(Config.Klingeltoene) do if t.key == wert then gibt = true end end
        if not gibt then return false end
        if not u.klingel then
            local ok, msg = kaufen(src, o, U.klingel.preis, ('Klingel %s'):format(o.name))
            if not ok then return false, msg end
            u.klingel = true
        end
        u.klingelton = wert
        I.speichern(o)
        return true, 'Klingelton eingestellt.'
    end
    if not ist or o.art ~= 'kauf' then return false, 'Ausbauten bestellt der Eigentümer.' end
    local cfg = U[art]
    if not cfg or art == 'klingel' then return false end
    local preis, text
    if art == 'stauraum' then
        local stufe = (tonumber(u.stauraum) or 0) + 1
        local s = cfg.stufen[stufe]
        if not s then return false, 'Schon auf der höchsten Stufe.' end
        preis, text = s.preis, ('Ausbau Stellfläche Stufe %d %s'):format(stufe, o.name)
        local ok, msg = kaufen(src, o, preis, text)
        if not ok then return false, msg end
        u.stauraum = stufe
    elseif art == 'wandtresor' then
        if not o.vorlage or I.drinnen[src] ~= o.id then return false, 'Stell dich drinnen an die Stelle, an die der Tresor soll.' end
        local c = I.pedPos(src)
        local pos = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(GetPlayerPed(src)) }
        if not u.wandtresor then
            local ok, msg = kaufen(src, o, cfg.preis, ('Einbau Wandtresor %s'):format(o.name))
            if not ok then return false, msg end
            u.wandtresor = pos
        else
            pos.code = u.wandtresor.code
            u.wandtresor = pos -- versetzen kostenlos
        end
    else
        if u[art] then return false, 'Schon eingebaut.' end
        local ok, msg = kaufen(src, o, cfg.preis, ('Einbau %s %s'):format(cfg.label, o.name))
        if not ok then return false, msg end
        u[art] = true
    end
    I.speichern(o)
    I.senden(o)
    I.log(('%s: Ausbau %s für %s (#%d)'):format(I.charName(src), art, o.name, o.id), { source = src })
    return true, ('%s eingebaut.'):format(cfg.label)
end)

---------------------------------------------------------------------------
-- Wandtresor
---------------------------------------------------------------------------

local function tresorId(o) return ('immo_t%d'):format(o.id) end

lib.callback.register('ds_immo:server:tresor', function(src, aktion, pin)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local t = o and o.upgrades and o.upgrades.wandtresor
    if not t then return false end
    if #(I.pedPos(src) - vec3(t.x, t.y, t.z)) > 3.0 then return false, 'Zu weit entfernt.' end
    if aktion == 'code' then
        if not I.istBewohner(src, o) and not I.istBesitzer(src, o) then return false, 'Den Code stellt der Bewohner ein.' end
        if t.code and not pinPruefen(src, 't' .. o.id, ('t%d'):format(o.id), t.code, pin and pin.alt) then return false, 'Alter Code falsch.' end
        local neu = pinGueltig(pin and pin.neu)
        if not neu then return false, ('Code: %d–%d Ziffern.'):format(Config.Pin.laenge[1], Config.Pin.laenge[2]) end
        t.code = pinHash(('t%d'):format(o.id), neu)
        I.speichern(o)
        I.senden(o)
        return true, 'Code gespeichert.'
    end
    if not t.code then return false, 'Erst einen Code einstellen.' end
    local ok, msg = pinPruefen(src, 't' .. o.id, ('t%d'):format(o.id), t.code, pin)
    if not ok then return false, msg end
    local cfg = U.wandtresor
    exports.ox_inventory:RegisterStash(tresorId(o), ('Wandtresor – %s'):format(o.name), cfg.slots, cfg.gewicht, false, { ['__ds_immo'] = 99 })
    exports.ox_inventory:forceOpenInventory(src, 'stash', tresorId(o))
    return true
end)

---------------------------------------------------------------------------
-- Kameras
---------------------------------------------------------------------------

local function istKamera(m)
    local k = I.KATALOG[m.key]
    return k and k.kat == 'sicherheit' and m.bereich == 'garten' and (k.model or ''):lower():find('cam') ~= nil
end

lib.callback.register('ds_immo:server:kameras', function(src, id)
    local o = ob(id)
    if not o or not (o.upgrades and o.upgrades.kamera) then return false, 'Keine Kameras eingebaut (Ausbau „Überwachungskameras“).' end
    if not I.hatSchluessel(src, o) then return false, 'Kein Zugriff.' end
    local vorOrt = I.drinnen[src] == o.id or #(I.pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) < 60.0
    if not vorOrt and not (o.versorgung and o.versorgung.internetAb) then return false, 'Von unterwegs nur mit Internetanschluss.' end
    if VersorgungGesperrt and VersorgungGesperrt(o) then return false, 'Die Kameras haben keinen Strom.' end
    local list = { { label = 'Haustür', pos = o.tuer, tuer = true } }
    for _, m in pairs(I.moebel[o.id] or {}) do
        if istKamera(m) then list[#list + 1] = { label = ('Kamera %d'):format(#list), pos = m.pos, rot = m.rot } end
    end
    I.log(('%s schaut die Kameras von %s (#%d)'):format(I.charName(src), o.name, o.id), { source = src })
    return true, list
end)

---------------------------------------------------------------------------
-- Bewegungsmelder: Person ohne Schlüssel an der Haustür → Mitteilung an Bewohner und Schlüsselinhaber
---------------------------------------------------------------------------

local zuletzt = {}
CreateThread(function()
    while true do
        Wait(3000)
        local jetzt = os.time()
        for id, o in pairs(I.objekte) do
            if o.besitzer and o.upgrades and o.upgrades.bewegungsmelder and (zuletzt[id] or 0) + U.bewegungsmelder.pauseSek < jetzt
                and not (VersorgungGesperrt and VersorgungGesperrt(o)) then
                local tuer = vec3(o.tuer.x, o.tuer.y, o.tuer.z)
                for _, s in ipairs(GetPlayers()) do
                    s = tonumber(s)
                    if GetPlayerRoutingBucket(s) == 0 and #(GetEntityCoords(GetPlayerPed(s)) - tuer) < U.bewegungsmelder.radius and not I.hatSchluessel(s, o) then
                        zuletzt[id] = jetzt
                        local an = {}
                        local b = I.bewohnerCid(o)
                        if b then an[b] = true end
                        for cid in pairs(I.schluessel[o.id] or {}) do an[cid] = true end
                        for cid in pairs(an) do
                            local p = exports.qbx_core:GetPlayerByCitizenId(cid)
                            if p then
                                I.notify(p.PlayerData.source, ('Bewegung an der Haustür: %s.%s'):format(o.name, o.upgrades.kamera and ' Kameras: /zuhause' or ''), 'warning', 'Bewegungsmelder')
                                TriggerClientEvent('ds_immo:client:bewegung', p.PlayerData.source, o.id)
                            end
                        end
                        break
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Betten: Erholen (Stress serverseitig, Gesundheit macht der Client)
---------------------------------------------------------------------------

local erholt = {}
lib.callback.register('ds_immo:server:erholen', function(src, mid)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local m = o and I.moebel[o.id] and I.moebel[o.id][tonumber(mid) or 0]
    if not m or not (I.KATALOG[m.key] or {}).liegen then return false end
    if #(I.pedPos(src) - vec3(m.pos.x, m.pos.y, m.pos.z)) > 3.0 then return false end
    local jetzt = GetGameTimer()
    if erholt[src] and jetzt - erholt[src] < (Config.Erholung.intervall - 1) * 1000 then return false end
    erholt[src] = jetzt
    local p = I.getPlayer(src)
    if p then p.Functions.SetMetaData('stress', math.max(0, (p.PlayerData.metadata.stress or 0) - Config.Erholung.stress)) end
    return true
end)

AddEventHandler('playerDropped', function() erholt[source] = nil end)
