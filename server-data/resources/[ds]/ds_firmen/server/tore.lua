-- Tore an Gewerbeflächen: eintragen (Recht „standorte.verwalten“ der Besitzer-Firma oder Team), öffnen/schließen
-- (alle Mitglieder der Besitzer-Firma). Gespeichert in ds_firmen_standorte.tore, an die Clients mit F.senden.
Tore = {}
local F = Firmen
local T = Config.Tore

local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

function Tore.speichern(s)
    MySQL.update.await('UPDATE ds_firmen_standorte SET tore = ? WHERE id = ?', { #(s.tore or {}) > 0 and F.enc(s.tore) or nil, s.id })
    F.senden(s)
end

---Tore einrichten: Team oder Besitzer-Firma mit „Filialen kaufen und zurückgeben“
function Tore.darfEinrichten(src, s)
    if not s then return false end
    if FW.istAdmin(src) then return true end
    local f = F.firmaVonStandort(s)
    return f ~= nil and F.darf(src, f, 'standorte.verwalten') == true
end

---Öffnen/schließen: Mitglieder der Besitzer-Firma (und Team)
function Tore.darfSchalten(src, s)
    if FW.istAdmin(src) then return true end
    local f = F.firmaVonStandort(s)
    return f ~= nil and F.rolle(src, f) ~= nil
end

---Abstand eines Punkts zur Fläche (nächster gesetzter Punkt)
local function abstandZurFlaeche(s, pos)
    local best
    for _, p in pairs(s.punkte or {}) do
        if type(p) == 'table' and tonumber(p.x) then
            local d = #(F.v3(p) - pos)
            if not best or d < best then best = d end
        end
    end
    return best
end

function Tore.eintragen(src, s, d)
    if not Tore.darfEinrichten(src, s) then return false, 'Tore richtet ein, wer Filialen verwalten darf.' end
    if type(d) ~= 'table' then return false, 'Ungültige Auswahl.' end
    local model, x, y, z = math.floor(zahl(d.model) or 0), zahl(d.x), zahl(d.y), zahl(d.z)
    if model == 0 or not x or not y or not z then return false, 'Kein Tor erkannt.' end
    local pos = vec3(x, y, z)
    if #(FW.pos(src) - pos) > 20.0 then return false, 'Zu weit weg – geh näher an das Tor.' end
    local ab = abstandZurFlaeche(s, pos)
    if not ab then return false, 'Die Fläche hat noch keine Punkte.' end
    if ab > T.abstand then return false, ('Das Tor ist %.0f m von der Fläche entfernt (höchstens %.0f m).'):format(ab, T.abstand) end
    for _, a in pairs(F.standorte) do
        for _, t in ipairs(a.tore or {}) do
            if t.model == model and #(vec3(t.x, t.y, t.z) - pos) < 0.5 then
                return false, a.id == s.id and 'Dieses Tor ist schon eingetragen.' or 'Dieses Tor gehört schon zu einer anderen Fläche.'
            end
        end
    end
    s.tore = s.tore or {}
    if #s.tore >= T.max then return false, ('Höchstens %d Tore je Fläche.'):format(T.max) end
    s.tore[#s.tore + 1] = { model = model, x = rund(x), y = rund(y), z = rund(z), zu = true }
    Tore.speichern(s)
    Audit.log(s.besitzer, src, 'standort.tor', { name = s.name })
    return true, 'Tor eingetragen und abgeschlossen. Öffnen können alle Mitglieder der Firma.'
end

function Tore.aendern(src, s, i, aktion)
    if not Tore.darfEinrichten(src, s) then return false, 'Nicht erlaubt.' end
    local t = (s.tore or {})[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    if aktion == 'entfernen' then
        table.remove(s.tore, tonumber(i))
        Tore.speichern(s)
        return true, 'Tor ausgetragen – es ist wieder ein normales Tor.'
    elseif aktion == 'modus' then
        t.halten = not t.halten or nil
        Tore.speichern(s)
        return true, t.halten and 'Modus: Offen halten – aufgeschlossen fährt das Tor ganz auf.' or 'Modus: Automatik – aufgeschlossen öffnet das Tor bei Annäherung.'
    elseif aktion == 'umkehren' then
        t.umgekehrt = not t.umgekehrt or nil
        Tore.speichern(s)
        return true, t.umgekehrt and 'Richtung umgekehrt – prüfe: „abgeschlossen“ muss physisch zu sein.' or 'Richtung wieder normal.'
    end
    return false
end

function Tore.schalten(src, s, i)
    local t = s and (s.tore or {})[tonumber(i) or 0]
    if not t then return false end
    if not Tore.darfSchalten(src, s) then return false, 'Nur Mitglieder der Firma, der die Fläche gehört.' end
    if #(FW.pos(src) - vec3(t.x, t.y, t.z)) > T.reichweite then return false, 'Zu weit entfernt.' end
    t.zu = not t.zu
    Tore.speichern(s)
    return true, t.zu and 'Tor geschlossen und abgeschlossen.' or (t.halten and 'Tor geöffnet.' or 'Tor aufgeschlossen – öffnet bei Annäherung.')
end

local function standort(id) return F.standorte[tonumber(id) or 0] end
lib.callback.register('ds_firmen:server:toreDarf', function(src, id) return Tore.darfEinrichten(src, standort(id)) end)
lib.callback.register('ds_firmen:server:torEintragen', function(src, id, d) return Tore.eintragen(src, standort(id), d) end)
lib.callback.register('ds_firmen:server:torAendern', function(src, id, i, aktion) return Tore.aendern(src, standort(id), i, aktion) end)
lib.callback.register('ds_firmen:server:torSchalten', function(src, id, i) return Tore.schalten(src, standort(id), i) end)
