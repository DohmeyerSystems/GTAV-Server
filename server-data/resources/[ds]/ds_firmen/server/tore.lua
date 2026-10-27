-- Tore an Gewerbeflächen: eintragen (Recht „standorte.verwalten“ der Besitzer-Firma oder Team), öffnen/schließen
-- (alle Mitglieder der Besitzer-Firma). Tür, Animation und [E]-Bedienung übernimmt ox_doorlock (Türnamen
-- „ds_firma:<standort>:<key>“, Berechtigung über unseren Hook). Gespeichert in ds_firmen_standorte.tore.
Tore = {}
local F = Firmen
local T = Config.Tore

local function zahl(v) v = tonumber(v) return v and v == v and v ~= math.huge and v ~= -math.huge and v or nil end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

local function doorlock() return GetResourceState('ox_doorlock') == 'started' and exports.ox_doorlock or nil end

---Tür in ox_doorlock anlegen, falls es sie (noch) nicht gibt
function Tore.tuer(s, t)
    local dl = doorlock()
    if not dl then return end
    if t.doorId and dl:getDoor(t.doorId) then return end
    t.key = t.key or ('%x%x'):format(os.time(), math.random(0, 0xffff))
    local ok, id = pcall(function()
        return dl:createDoor({ name = ('ds_firma:%d:%s'):format(s.id, t.key), model = t.model, coords = vec3(t.x, t.y, t.z), heading = t.h or 0.0,
            state = t.zu == false and 0 or 1, maxDistance = 5.0, auto = not t.halten or nil, holdOpen = t.halten or nil })
    end)
    if ok and id then t.doorId = id else print(('[ds_firmen] Tor %s konnte in ox_doorlock nicht angelegt werden: %s'):format(t.key, tostring(id))) end
end

function Tore.alleTueren()
    for _, s in pairs(F.standorte) do
        local neu = false
        for _, t in ipairs(s.tore or {}) do
            local vorher = t.doorId
            Tore.tuer(s, t)
            if t.doorId ~= vorher then neu = true end
        end
        if neu then Tore.speichern(s) end
    end
end

local hookId
local function hookSetzen()
    local dl = doorlock()
    if not dl then return end
    if hookId then pcall(function() dl:removeResourceHook(hookId) end) end
    hookId = dl:registerHook('doorAuthorization', function(payload)
        local sid = payload.door and payload.door.name and tonumber(payload.door.name:match('^ds_firma:(%d+):'))
        if not sid then return end
        return Tore.darfSchalten(payload.source, F.standorte[sid])
    end, { nameFilter = '^ds_firma:' })
end

local function bereit() hookSetzen() Tore.alleTueren() end
Tore.bereit = bereit
AddEventHandler('ox_doorlock:loaded', bereit)
AddEventHandler('onResourceStart', function(res) if res == 'ox_doorlock' then SetTimeout(3000, bereit) end end)
CreateThread(function()
    while not F.geladen or GetResourceState('ox_doorlock') ~= 'started' do Wait(1000) end
    Wait(3000)
    bereit()
end)

AddEventHandler('ox_doorlock:stateChanged', function(_, doorId, gesperrt)
    for _, s in pairs(F.standorte) do
        for _, t in ipairs(s.tore or {}) do
            if t.doorId == doorId then t.zu = gesperrt == true Tore.speichern(s) return end
        end
    end
end)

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
    if not doorlock() then return false, 'ox_doorlock läuft nicht.' end
    local t = { model = model, x = rund(x), y = rund(y), z = rund(z), h = zahl(d.h) or 0.0, zu = true }
    Tore.tuer(s, t)
    if not t.doorId then return false, 'Das Tor konnte nicht angelegt werden (ox_doorlock).' end
    s.tore[#s.tore + 1] = t
    Tore.speichern(s)
    Audit.log(s.besitzer, src, 'standort.tor', { name = s.name })
    return true, 'Tor eingetragen und abgeschlossen. Öffnen: [E] am Tor oder [Pos1] – alle Mitglieder der Firma.'
end

function Tore.aendern(src, s, i, aktion)
    if not Tore.darfEinrichten(src, s) then return false, 'Nicht erlaubt.' end
    local t = (s.tore or {})[tonumber(i) or 0]
    if not t then return false, 'Tor nicht gefunden.' end
    local dl = doorlock()
    if aktion == 'entfernen' then
        if dl and t.doorId and dl:getDoor(t.doorId) then pcall(function() dl:removeDoor(t.doorId) end) end
        table.remove(s.tore, tonumber(i))
        Tore.speichern(s)
        return true, 'Tor ausgetragen – es ist wieder ein normales Tor.'
    elseif aktion == 'modus' then
        t.halten = not t.halten or nil
        if dl and t.doorId then pcall(function() dl:editDoor(t.doorId, { auto = not t.halten or '', holdOpen = t.halten or '' }) end) end
        Tore.speichern(s)
        return true, t.halten and 'Modus: Offen halten – aufgeschlossen bleibt das Tor offen.' or 'Modus: Automatik – aufgeschlossen öffnet das Tor selbst (Rolltor).'
    end
    return false
end

function Tore.schalten(src, s, i)
    local t = s and (s.tore or {})[tonumber(i) or 0]
    if not t then return false end
    if not Tore.darfSchalten(src, s) then return false, 'Nur Mitglieder der Firma, der die Fläche gehört.' end
    if #(FW.pos(src) - vec3(t.x, t.y, t.z)) > T.reichweite then return false, 'Zu weit entfernt.' end
    local dl = doorlock()
    local tuer = dl and t.doorId and dl:getDoor(t.doorId)
    if not tuer then return false, 'Tor nicht verfügbar.' end
    local zu = tuer.state ~= 1
    dl:setDoorState(t.doorId, zu and 1 or 0)
    t.zu = zu
    Tore.speichern(s)
    return true, zu and 'Tor geschlossen und abgeschlossen.' or 'Tor geöffnet.'
end

local function standort(id) return F.standorte[tonumber(id) or 0] end
lib.callback.register('ds_firmen:server:toreDarf', function(src, id) return Tore.darfEinrichten(src, standort(id)) end)
lib.callback.register('ds_firmen:server:torEintragen', function(src, id, d) return Tore.eintragen(src, standort(id), d) end)
lib.callback.register('ds_firmen:server:torAendern', function(src, id, i, aktion) return Tore.aendern(src, standort(id), i, aktion) end)
lib.callback.register('ds_firmen:server:torSchalten', function(src, id, i) return Tore.schalten(src, standort(id), i) end)
