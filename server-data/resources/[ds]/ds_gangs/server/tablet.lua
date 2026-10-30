-- Crew-App (Server): alle Aktionen nur als Mitglied einer Gang aus ds_gangs (mit Config.Tablet.itemNoetig zusätzlich nur mit Crew-Tablet im Inventar).
-- Die eigentliche Logik (Ränge, Einladen, Rauswerfen …) liegt in server/main.lua (Gangs.*).

local inv = exports.ox_inventory
local T = Config.Tablet

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_gang_ansagen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `gang` varchar(50) NOT NULL,
            `name` varchar(100) NOT NULL,
            `text` varchar(500) NOT NULL,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`),
            KEY `gang` (`gang`, `zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

AddEventHandler('ds_gangs:server:aufgeloest', function(name) MySQL.update('DELETE FROM ds_gang_ansagen WHERE gang = ?', { name }) end)

local function hatTablet(src) return not T.itemNoetig or (inv:Search(src, 'count', T.item) or 0) > 0 end

---Prüft Tablet + Mitgliedschaft; gibt gang, rang zurück
local function zugang(src)
    if not hatTablet(src) then return nil, 'Kein Tablet dabei.' end
    local s = Player(src).state
    if s.dead or s.ds_cuffed then return nil, 'Gerade nicht möglich.' end
    local g, rang = Gangs.von(src)
    if not g then return nil, 'Auf diesem Tablet ist keine Crew eingerichtet.' end
    return g, rang
end

local function mitZugang(fn)
    return function(src, ...)
        local g, rang = zugang(src)
        if not g then return false, rang end
        return fn(src, g, rang, ...)
    end
end

lib.callback.register('ds_gangs:server:tablet', mitZugang(function(src, g)
    local d = Gangs.daten(src)
    d.online = #Gangs.online(g.name)
    d.maxMitglieder = Config.MaxMitglieder
    d.besitzAb = Config.Einfluss.besitzAb
    d.einladenAbstand = T.einladenAbstand
    d.auszahlenAb = (Config.Raenge[Config.Versteck.kasseAuszahlen] or {}).name
    d.kasse.buchungen = MySQL.query.await('SELECT name, art, waehrung, betrag, zeit FROM ds_gang_kasse WHERE gang = ? ORDER BY id DESC LIMIT ?', { g.name, T.buchungenAnzeigen }) or {}
    d.ansagen = MySQL.query.await('SELECT id, name, text, zeit FROM ds_gang_ansagen WHERE gang = ? ORDER BY id DESC LIMIT ?', { g.name, T.ansagenAnzeigen }) or {}
    d.einladungenOffen = MySQL.query.await('SELECT e.citizenid, e.von, e.zeit, p.charinfo FROM ds_gang_einladungen e LEFT JOIN players p ON p.citizenid = e.citizenid WHERE e.gang = ? AND e.zeit >= ?',
        { g.name, os.time() - Config.EinladungStunden * 3600 }) or {}
    for _, e in ipairs(d.einladungenOffen) do
        local ok, c = pcall(json.decode, e.charinfo or '')
        e.name = ok and type(c) == 'table' and ('%s %s'):format(c.firstname or '?', c.lastname or '?') or 'Unbekannt'
        e.charinfo = nil
    end
    d.verwaltenAb = 'Rechte Hand'
    for lvl, r in pairs(Config.Raenge) do if r.verwalten and lvl < Config.BossRang then d.verwaltenAb = r.name end end
    return true, d
end))

-- Einladen: Person direkt neben mir (Server-ID vom Client, Abstand wird hier geprüft) oder per Handynummer
lib.callback.register('ds_gangs:server:tabletEinladen', mitZugang(function(src, _, _, art, wert)
    local ziel
    if art == 'nah' then
        ziel = tonumber(wert)
        if not ziel or not GetPlayerName(ziel) or #(Gangs.pos(src) - Gangs.pos(ziel)) > T.einladenAbstand + 1.0 then return false, 'Niemand direkt neben dir.' end
    elseif art == 'nummer' then
        if GetResourceState('ds_handy') ~= 'started' then return false, 'Handynetz nicht erreichbar.' end
        local nr = tostring(wert or ''):gsub('%D', '')
        if #nr < 3 then return false, 'Nummer eingeben.' end
        for _, id in ipairs(GetPlayers()) do
            local n = exports.ds_handy:NummerVon(tonumber(id))
            if n and tostring(n):gsub('%D', '') == nr then ziel = tonumber(id) break end
        end
        if not ziel then return false, 'Unter dieser Nummer ist gerade niemand erreichbar.' end
    else
        return false
    end
    return Gangs.einladen(src, ziel)
end))

lib.callback.register('ds_gangs:server:tabletEinladungZurueck', mitZugang(function(src, g, rang, cid)
    if not (Config.Raenge[rang] or {}).verwalten then return false, 'Nicht erlaubt.' end
    MySQL.update.await('DELETE FROM ds_gang_einladungen WHERE gang = ? AND citizenid = ?', { g.name, tostring(cid) })
    return true
end))

lib.callback.register('ds_gangs:server:tabletRang', mitZugang(function(src, _, _, cid, rang) return Gangs.rangSetzen(src, tostring(cid), rang) end))
lib.callback.register('ds_gangs:server:tabletRauswerfen', mitZugang(function(src, _, _, cid) return Gangs.rauswerfen(src, tostring(cid)) end))
lib.callback.register('ds_gangs:server:tabletAustreten', mitZugang(function(src) return Gangs.austreten(src) end))

-- Ansagen (schwarzes Brett der Crew): Boss und Rechte Hand schreiben, alle lesen; Online-Mitglieder bekommen eine Mitteilung
lib.callback.register('ds_gangs:server:tabletAnsage', mitZugang(function(src, g, rang, text)
    if not (Config.Raenge[rang] or {}).verwalten then return false, 'Nur Boss und Rechte Hand.' end
    text = tostring(text or ''):gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, T.ansageMax)
    if #text < 3 then return false, 'Text fehlt.' end
    MySQL.insert.await('INSERT INTO ds_gang_ansagen (gang, name, text, zeit) VALUES (?, ?, ?, ?)', { g.name, Gangs.name(src), text, os.time() })
    Gangs.melden(g.name, g.label, text)
    Gangs.log(('%s schreibt eine Ansage für „%s“: %s'):format(Gangs.name(src), g.label, text), { source = src })
    return true
end))

lib.callback.register('ds_gangs:server:tabletAnsageLoeschen', mitZugang(function(src, g, rang, id)
    if not (Config.Raenge[rang] or {}).verwalten then return false, 'Nicht erlaubt.' end
    MySQL.update.await('DELETE FROM ds_gang_ansagen WHERE id = ? AND gang = ?', { tonumber(id) or 0, g.name })
    return true
end))
