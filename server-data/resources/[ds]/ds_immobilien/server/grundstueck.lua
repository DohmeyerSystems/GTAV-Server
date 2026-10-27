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
-- Tore
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:torRegistrieren', function(src, id, d)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nur der Eigentümer (oder Makler) kann Tore einrichten.' end
    if not o.garten then return false, 'Diese Immobilie hat kein Grundstück.' end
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
    g.tore[#g.tore + 1] = t
    aendern(o)
    I.log(('%s richtet an Immobilie #%d ein Tor ein'):format(I.charName(src), o.id), { source = src })
    return true, 'Tor eingerichtet und abgeschlossen. Aufschließen können alle mit Schlüssel.'
end)

lib.callback.register('ds_immo:server:torEntfernen', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local g = gs(o)
    if not g.tore[tonumber(i) or 0] then return false, 'Tor nicht gefunden.' end
    table.remove(g.tore, tonumber(i))
    aendern(o)
    return true, 'Tor ist wieder ein normales Tor (immer offen).'
end)

-- Manche Spiel-Tore (z. B. Schiebetore an NPC-Häusern) reagieren spiegelverkehrt – je Tor umschaltbar
lib.callback.register('ds_immo:server:torUmkehren', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local t = gs(o).tore[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    t.umgekehrt = not t.umgekehrt or nil
    aendern(o)
    return true, t.umgekehrt and 'Richtung umgekehrt – prüfe jetzt: „abgeschlossen“ muss physisch zu sein.' or 'Richtung wieder normal.'
end)

lib.callback.register('ds_immo:server:torModus', function(src, id, i)
    local o = objekt(id)
    if not o or not darfGrundstueck(src, o) then return false, 'Nicht erlaubt.' end
    local t = gs(o).tore[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    t.automatik = not t.automatik or nil
    aendern(o)
    return true, t.automatik and 'Modus: Automatik – aufgeschlossen öffnet das Tor bei Annäherung.' or 'Modus: Offen halten – aufgeschlossen fährt das Tor ganz auf.'
end)

lib.callback.register('ds_immo:server:torSchalten', function(src, id, i)
    local o = objekt(id)
    if not o or not I.hatSchluessel(src, o) then return false, 'Du hast keinen Schlüssel.' end
    local t = gs(o).tore[tonumber(i) or 0]
    if not t then return false end
    if #(I.pedPos(src) - vec3(t.x, t.y, t.z)) > G.torReichweite then return false, 'Zu weit entfernt.' end
    t.zu = not t.zu
    aendern(o)
    return true, t.zu and 'Tor geschlossen und abgeschlossen.' or 'Tor aufgeschlossen – es öffnet sich.', t.zu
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
