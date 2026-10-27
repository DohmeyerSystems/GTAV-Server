-- Grundstück: Grenze prüfen (Makler/Admin), Tore registrieren und auf-/abschließen, Welt-Objekte ausblenden

local I = ImmoIntern
local G = Config.Grundstueck

local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

---Grenze aus den Ecken des Maklers prüfen; gibt das fertige Grundstück oder nil, Fehlertext
function GrenzePruefen(o, punkte)
    if type(punkte) ~= 'table' then return nil, 'Ungültige Grenze.' end
    if #punkte < G.minPunkte then return nil, ('Mindestens %d Ecken.'):format(G.minPunkte) end
    if #punkte > G.maxPunkte then return nil, ('Höchstens %d Ecken.'):format(G.maxPunkte) end
    local liste, zSumme = {}, 0
    for _, p in ipairs(punkte) do
        local x, y, z = zahl(type(p) == 'table' and p.x), zahl(type(p) == 'table' and p.y), zahl(type(p) == 'table' and p.z)
        if not x or not y or not z then return nil, 'Ungültige Ecke.' end
        if o.tuer and o.typ ~= 'garage' and #(vec2(x, y) - vec2(o.tuer.x, o.tuer.y)) > G.maxAbstandTuer then
            return nil, ('Eine Ecke ist mehr als %d m von der Haustür entfernt.'):format(math.floor(G.maxAbstandTuer))
        end
        liste[#liste + 1] = { x = rund(x), y = rund(y) }
        zSumme = zSumme + z
    end
    if Grenze.selbstSchnitt(liste) then return nil, 'Die Grenzlinie kreuzt sich selbst – Ecken der Reihe nach ablaufen.' end
    local flaeche = Grenze.flaeche(liste)
    if flaeche < 10 then return nil, 'Das Grundstück ist zu klein.' end
    if flaeche > G.maxFlaeche then return nil, ('Zu groß: %d m² (max. %d m²).'):format(math.floor(flaeche), G.maxFlaeche) end
    for _, a in pairs(I.objekte) do
        local ag = a.id ~= o.id and Grenze.normalisieren(a.garten)
        if ag and ag.punkte and Grenze.ueberlappt(liste, ag.punkte) then
            return nil, ('Überschneidet sich mit dem Grundstück „%s“ (#%d).'):format(a.name, a.id)
        end
    end
    local g = Grenze.bauen(liste, rund(zSumme / #liste))
    g.flaeche = math.floor(flaeche)
    return g
end

local function objekt(id) return I.objekte[tonumber(id) or 0] end
local function darfGrundstueck(src, o) return I.istBesitzer(src, o) or I.darfVerwalten(src) end
local function gs(o)
    o.grundstueck = o.grundstueck or {}
    o.grundstueck.tore = o.grundstueck.tore or {}
    o.grundstueck.entfernt = o.grundstueck.entfernt or {}
    return o.grundstueck
end

---Welt-Objekt aus dem Client (Modell + Position) prüfen
local function weltObjekt(src, d, maxAbstand)
    if type(d) ~= 'table' then return nil, nil, 'Ungültige Auswahl.' end
    local model, x, y, z = math.floor(zahl(d.model) or 0), zahl(d.x), zahl(d.y), zahl(d.z)
    if model == 0 or not x or not y or not z then return nil, nil, 'Ungültige Auswahl (kein Modell/keine Position).' end
    local pos = vec3(x, y, z)
    -- Bezugspunkt großer Tore liegt oft an einem Ende, daher großzügig
    local abstand = #(I.pedPos(src) - pos)
    if abstand > maxAbstand then return nil, nil, ('Zu weit weg (%.0f m) – geh näher an das Objekt.'):format(abstand) end
    return { model = model, x = rund(x), y = rund(y), z = rund(z), label = type(d.label) == 'string' and d.label:sub(1, 40) or nil }, pos
end

local function aendern(o)
    I.speichern(o)
    I.senden(o)
end

---------------------------------------------------------------------------
-- Tore über ox_doorlock: Tür, Animation und [E]-Bedienung macht ox_doorlock (Türnamen „ds_immo:<id>:<key>“),
-- wer öffnen darf, entscheidet unser Hook (Schlüssel der Immobilie bzw. Eigentümer/Makler)
---------------------------------------------------------------------------

local function doorlock() return GetResourceState('ox_doorlock') == 'started' and exports.ox_doorlock or nil end

---Tür in ox_doorlock anlegen, falls es sie (noch) nicht gibt. Standard „Offen halten“ (Einfahrtstore), Automatik für Rolltore
local function tuer(o, t)
    local dl = doorlock()
    if not dl then return end
    if t.doorId and dl:getDoor(t.doorId) then return end
    t.key = t.key or ('%x%x'):format(os.time(), math.random(0, 0xffff))
    local ok, id = pcall(function()
        return dl:createDoor({ name = ('ds_immo:%d:%s'):format(o.id, t.key), model = t.model, coords = vec3(t.x, t.y, t.z), heading = t.h or 0.0,
            state = t.zu == false and 0 or 1, maxDistance = 5.0, auto = t.automatik or nil, holdOpen = not t.automatik or nil })
    end)
    if ok and id then t.doorId = id else print(('[ds_immobilien] Tor %s konnte in ox_doorlock nicht angelegt werden: %s'):format(t.key, tostring(id))) end
end

---Alle Tore einer Immobilie aus ox_doorlock entfernen (Löschen der Immobilie oder der Grundstücksgrenze)
function ImmoToreEntfernen(o)
    local dl = doorlock()
    for _, t in ipairs(o.grundstueck and o.grundstueck.tore or {}) do
        if dl and t.doorId and dl:getDoor(t.doorId) then pcall(function() dl:removeDoor(t.doorId) end) end
    end
    if o.grundstueck then o.grundstueck.tore = {} end
end

local function alleTueren()
    for _, o in pairs(I.objekte) do
        local neu = false
        for _, t in ipairs(o.grundstueck and o.grundstueck.tore or {}) do
            local vorher = t.doorId
            tuer(o, t)
            if t.doorId ~= vorher then neu = true end
        end
        if neu then I.speichern(o) I.senden(o) end
    end
end

local hookId
local function hookSetzen()
    local dl = doorlock()
    if not dl then return end
    if hookId then pcall(function() dl:removeResourceHook(hookId) end) end
    hookId = dl:registerHook('doorAuthorization', function(payload)
        local id = payload.door and payload.door.name and tonumber(payload.door.name:match('^ds_immo:(%d+):'))
        if not id then return end
        local o = objekt(id)
        return o ~= nil and (I.hatSchluessel(payload.source, o) or darfGrundstueck(payload.source, o))
    end, { nameFilter = '^ds_immo:' })
end

local function bereit() hookSetzen() alleTueren() end
AddEventHandler('ox_doorlock:loaded', bereit)
AddEventHandler('onResourceStart', function(res) if res == 'ox_doorlock' then SetTimeout(3000, bereit) end end)
CreateThread(function()
    while GetResourceState('ox_doorlock') ~= 'started' do Wait(1000) end
    Wait(5000) -- Immobilien laden zuerst
    bereit()
end)

AddEventHandler('ox_doorlock:stateChanged', function(_, doorId, gesperrt)
    for _, o in pairs(I.objekte) do
        for _, t in ipairs(o.grundstueck and o.grundstueck.tore or {}) do
            if t.doorId == doorId then t.zu = gesperrt == true aendern(o) return end
        end
    end
end)

lib.callback.register('ds_immo:server:torRegistrieren', function(src, id, d)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nur der Eigentümer (oder Makler) kann Tore einrichten.' end
    if not o.garten then return false, 'Diese Immobilie hat kein Grundstück.' end
    if not doorlock() then return false, 'ox_doorlock läuft nicht.' end
    local t, pos, grund = weltObjekt(src, d, 20.0)
    if not t then return false, grund or 'Kein Tor erkannt.' end
    if not Grenze.enthaelt(o.garten, pos, G.torToleranz) then return false, 'Das Tor gehört nicht zu diesem Grundstück.' end
    for _, a in pairs(I.objekte) do
        for _, v in ipairs(a.grundstueck and a.grundstueck.tore or {}) do
            if v.model == t.model and #(vec3(v.x, v.y, v.z) - pos) < 0.5 then
                return false, a.id == o.id and 'Dieses Tor ist schon eingerichtet.' or 'Dieses Tor gehört schon zu einem anderen Grundstück.'
            end
        end
    end
    local g = gs(o)
    if #g.tore >= G.maxTore then return false, ('Höchstens %d Tore je Grundstück.'):format(G.maxTore) end
    t.zu = true
    t.h = type(d) == 'table' and zahl(d.h) or 0.0
    tuer(o, t)
    if not t.doorId then return false, 'Das Tor konnte nicht angelegt werden (ox_doorlock).' end
    g.tore[#g.tore + 1] = t
    aendern(o)
    I.log(('%s richtet an Immobilie #%d ein Tor ein (ox_doorlock #%d)'):format(I.charName(src), o.id, t.doorId), { source = src })
    return true, 'Tor eingerichtet und abgeschlossen. Öffnen: [E] am Tor oder [Pos1] – alle mit Schlüssel.'
end)

lib.callback.register('ds_immo:server:torEntfernen', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local g = gs(o)
    local t = g.tore[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    local dl = doorlock()
    if dl and t.doorId and dl:getDoor(t.doorId) then pcall(function() dl:removeDoor(t.doorId) end) end
    table.remove(g.tore, tonumber(i))
    aendern(o)
    return true, 'Tor ist wieder ein normales Tor (immer offen).'
end)

-- Automatik (Rolltore öffnen beim Aufschließen selbst) oder „Offen halten“ (Einfahrts-/Schiebetore)
lib.callback.register('ds_immo:server:torModus', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local t = gs(o).tore[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    t.automatik = not t.automatik or nil
    local dl = doorlock()
    if dl and t.doorId then pcall(function() dl:editDoor(t.doorId, { auto = t.automatik or '', holdOpen = not t.automatik or '' }) end) end
    aendern(o)
    return true, t.automatik and 'Modus: Automatik – aufgeschlossen öffnet das Tor selbst (Rolltor).' or 'Modus: Offen halten – aufgeschlossen bleibt das Tor offen.'
end)

---Fernbedienung [Pos1] und Menü
lib.callback.register('ds_immo:server:torSchalten', function(src, id, i)
    local o = objekt(id)
    if not o or not I.hatSchluessel(src, o) then return false, 'Du hast keinen Schlüssel.' end
    local t = gs(o).tore[tonumber(i) or 0]
    if not t then return false end
    if #(I.pedPos(src) - vec3(t.x, t.y, t.z)) > G.torReichweite then return false, 'Zu weit entfernt.' end
    local dl = doorlock()
    local tr = dl and t.doorId and dl:getDoor(t.doorId)
    if not tr then return false, 'Tor nicht verfügbar.' end
    local zu = tr.state ~= 1
    dl:setDoorState(t.doorId, zu and 1 or 0)
    t.zu = zu
    aendern(o)
    return true, zu and 'Tor geschlossen und abgeschlossen.' or 'Tor aufgeschlossen.', zu
end)

---------------------------------------------------------------------------
-- Welt-Objekte ausblenden (Büsche, Mülltonnen, Zaunteile …)
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:objektAusblenden', function(src, id, d)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nur der Eigentümer kann hier etwas entfernen.' end
    if not o.garten then return false, 'Diese Immobilie hat kein Grundstück.' end
    local e, pos, grund = weltObjekt(src, d, 25.0)
    if not e then return false, grund or 'Kein Objekt erkannt.' end
    if not Grenze.enthaelt(o.garten, pos, 0.5) then return false, 'Das steht nicht auf deinem Grundstück.' end
    local g = gs(o)
    for _, t in ipairs(g.tore) do
        if t.model == e.model and #(vec3(t.x, t.y, t.z) - pos) < 0.5 then return false, 'Erst das Tor austragen.' end
    end
    for _, v in ipairs(g.entfernt) do
        if v.model == e.model and #(vec3(v.x, v.y, v.z) - pos) < 0.3 then return false, 'Ist schon entfernt.' end
    end
    if #g.entfernt >= G.maxEntfernt then return false, ('Höchstens %d entfernte Objekte je Grundstück.'):format(G.maxEntfernt) end
    g.entfernt[#g.entfernt + 1] = e
    aendern(o)
    I.log(('%s entfernt auf Grundstück #%d ein Welt-Objekt (%s)'):format(I.charName(src), o.id, e.label or e.model), { source = src })
    return true, 'Entfernt.'
end)

lib.callback.register('ds_immo:server:objektZurueck', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local g = gs(o)
    if not g.entfernt[tonumber(i) or 0] then return false, 'Nicht gefunden.' end
    table.remove(g.entfernt, tonumber(i))
    aendern(o)
    return true, 'Wiederhergestellt.'
end)
