-- Phase 11: Stellenanzeigen, Bewerbungen und das öffentliche Firmenverzeichnis (Handy-App „Firmen“, Website-Views).
-- Verwalten mit dem Recht „personal.einstellen“. Eine Zusage stellt niemanden ein – das passiert wie bisher persönlich
-- im Büro (Personal → Einstellen); die Person bekommt nur Bescheid, dass sie vorbeikommen soll.
Stellen = { cache = nil, cacheZeit = 0 }
local F = Firmen
local API = F.API
local C = Config.Stellen

local OFFEN = { offen = true, gespraech = true }
local BETREFF = {
    gespraech = 'Einladung zum Gespräch',
    angenommen = 'Zusage',
    abgelehnt = 'Absage',
}

local function laenge(v, min, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('^%s+', ''):gsub('%s+$', '')
    if #v < min then return nil end
    return v:sub(1, max)
end

---Mitteilung aufs Handy (falls an und App installiert), sonst Hinweis am Bildschirm
function F.push(src, app, titel, text)
    local ok, zugestellt = false, false
    if FW.started('ds_handy') then ok, zugestellt = pcall(function() return exports.ds_handy:Mitteilung(src, app, titel, text) end) end
    if not (ok and zugestellt) then FW.notify(src, ('%s: %s'):format(titel, text), 'inform') end
end

---Alle online, die in der Firma das Recht haben
local function mitRecht(f, recht)
    local l = {}
    local cids = { f.inhaber }
    for cid in pairs(F.mitglieder[f.id] or {}) do cids[#cids + 1] = cid end
    for _, cid in ipairs(cids) do
        local src = FW.srcVonCid(cid)
        if src and F.darf(src, f, recht) then l[#l + 1] = src end
    end
    return l
end

local function rolleText(f, id)
    local r = id and F.rollen[f.id] and F.rollen[f.id][id]
    return r and { name = r.name, lohn = r.lohn } or nil
end

---------------------------------------------------------------------------
-- Öffentliches Verzeichnis (für alle – auch ohne Firma)
---------------------------------------------------------------------------

local function hauptOrt(f)
    local s = f.standort and F.standorte[f.standort]
    local p = s and (s.punkte.theke or s.punkte.buero)
    return p and { x = p.x, y = p.y } or nil, s and s.name or nil
end

---Alle aktiven Firmen mit Bewertung, Ruf, Profil, Ort und offenen Stellen (zwischengespeichert)
function Stellen.verzeichnis()
    local jetzt = os.time()
    if Stellen.cache and jetzt - Stellen.cacheZeit < C.verzeichnisSek then return Stellen.cache end
    -- je eine Abfrage für alle Firmen (kein N+1)
    local bew, stellen = {}, {}
    for _, r in ipairs(MySQL.query.await('SELECT firma, COUNT(*) AS n, AVG(sterne) AS schnitt FROM ds_firmen_bewertungen GROUP BY firma') or {}) do
        bew[r.firma] = { anzahl = tonumber(r.n) or 0, schnitt = math.floor((tonumber(r.schnitt) or 0) * 10 + 0.5) / 10 }
    end
    for _, r in ipairs(MySQL.query.await("SELECT firma, COUNT(*) AS n FROM ds_firmen_stellen WHERE status = 'offen' GROUP BY firma") or {}) do
        stellen[r.firma] = tonumber(r.n) or 0
    end
    local l = {}
    for _, f in pairs(F.liste) do
        if not f.aufloesend then
            local b = F.branche(f)
            local ort, flaeche = hauptOrt(f)
            local p = f.profil or {}
            l[#l + 1] = { id = f.id, name = f.name, branche = b.label, gruppe = b.gruppe, offen = f.offen == true, ruf = Ruf.wert(f), sterne = Ruf.sterne(f),
                bewertung = bew[f.id] or { anzahl = 0, schnitt = 0 }, stellen = stellen[f.id] or 0, ort = ort, flaeche = flaeche,
                beschreibung = p.beschreibung or '', zeiten = p.zeiten or '', farbe = p.farbe, icon = p.icon }
        end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    Stellen.cache, Stellen.cacheZeit = l, jetzt
    return l
end

---Eine Firma im Detail: Verzeichnis-Eintrag + neueste Bewertungen + offene Stellen
function Stellen.profil(id)
    id = tonumber(id) or 0
    local f = F.liste[id]
    if not f or f.aufloesend then return nil end
    local e
    for _, x in ipairs(Stellen.verzeichnis()) do if x.id == id then e = x end end
    if not e then return nil end
    local d = {}
    for k, v in pairs(e) do d[k] = v end
    d.bewertungen = MySQL.query.await('SELECT name, sterne, text, zeit FROM ds_firmen_bewertungen WHERE firma = ? ORDER BY id DESC LIMIT 8', { id }) or {}
    d.stellenListe = {}
    for _, s in ipairs(MySQL.query.await("SELECT id, titel, text, rolle, erstellt FROM ds_firmen_stellen WHERE firma = ? AND status = 'offen' ORDER BY id DESC", { id }) or {}) do
        d.stellenListe[#d.stellenListe + 1] = { id = s.id, titel = s.titel, text = s.text, erstellt = s.erstellt, rolle = rolleText(f, s.rolle) }
    end
    return d
end

---Alle offenen Stellen der Stadt (Jobbörse)
function Stellen.alleOffen()
    local l = {}
    for _, s in ipairs(MySQL.query.await("SELECT id, firma, titel, text, rolle, erstellt FROM ds_firmen_stellen WHERE status = 'offen' ORDER BY id DESC LIMIT 100") or {}) do
        local f = F.liste[s.firma]
        if f and not f.aufloesend then
            l[#l + 1] = { id = s.id, firma = f.id, firmaName = f.name, branche = F.branche(f).label, titel = s.titel, text = s.text, erstellt = s.erstellt, rolle = rolleText(f, s.rolle) }
        end
    end
    return l
end

---------------------------------------------------------------------------
-- Bewerben (Person)
---------------------------------------------------------------------------

local function bewerben(src, stelleId, text)
    local cid = FW.cid(src)
    if not cid then return false, 'Nicht möglich.' end
    local s = MySQL.single.await('SELECT id, firma, titel, status FROM ds_firmen_stellen WHERE id = ?', { tonumber(stelleId) or 0 })
    local f = s and F.liste[s.firma]
    if not s or s.status ~= 'offen' or not f or f.aufloesend then return false, 'Diese Stelle ist nicht mehr ausgeschrieben.' end
    if F.istMitglied(cid, f) then return false, ('Du arbeitest schon bei „%s“.'):format(f.name) end
    text = laenge(text, C.text[1], C.text[2])
    if not text then return false, ('Schreib mindestens %d Zeichen über dich.'):format(C.text[1]) end
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_bewerbungen WHERE stelle = ? AND citizenid = ? AND status IN ('offen', 'gespraech')", { s.id, cid })) or 0) > 0 then
        return false, 'Du hast dich auf diese Stelle schon beworben.'
    end
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_bewerbungen WHERE citizenid = ? AND status IN ('offen', 'gespraech')", { cid })) or 0) >= C.maxBewerbungen then
        return false, ('Du hast schon %d offene Bewerbungen – warte auf Antworten oder zieh eine zurück.'):format(C.maxBewerbungen)
    end
    local nummer
    if FW.started('ds_handy') then
        local ok, n = pcall(function() return exports.ds_handy:NummerVon(src) end)
        nummer = ok and type(n) == 'string' and n or nil
    end
    local name = FW.name(src)
    local id = MySQL.insert.await('INSERT INTO ds_firmen_bewerbungen (stelle, firma, citizenid, titel, name, nummer, text, status, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { s.id, f.id, cid, s.titel, name, nummer or '', text, 'offen', os.time() })
    if not id then return false, 'Die Bewerbung konnte nicht gespeichert werden.' end
    for _, p in ipairs(mitRecht(f, 'personal.einstellen')) do F.push(p, 'firmen', f.name, ('Neue Bewerbung: %s (%s)'):format(name, s.titel)) end
    FW.mail(f.inhaber, f.name, ('Bewerbung: %s'):format(s.titel), ('%s hat sich auf „%s“ beworben%s.\n\n%s\n\nAntworten: Firmen-App → Mein Betrieb → Bewerbungen oder Büro-PC → Personal.')
        :format(name, s.titel, nummer and nummer ~= '' and (' (Tel. ' .. nummer .. ')') or '', text))
    Audit.log(f.id, src, 'bewerbung.eingang', { id = id, name = name, stelle = s.titel })
    return true, ('Bewerbung an „%s“ gesendet. Die Antwort kommt per Mail.'):format(f.name)
end

---Je Person nur eine Bewerbung gleichzeitig in Arbeit (Zählprüfung und Speichern nicht getrennt)
function Stellen.bewerben(src, stelleId, text)
    return F.exklusiv('bewerbung:' .. tostring(FW.cid(src)), bewerben, src, stelleId, text)
end

function Stellen.meine(cid)
    local l = {}
    for _, b in ipairs(MySQL.query.await('SELECT id, firma, titel, status, antwort, zeit FROM ds_firmen_bewerbungen WHERE citizenid = ? ORDER BY id DESC LIMIT 20', { cid }) or {}) do
        local f = F.liste[b.firma]
        l[#l + 1] = { id = b.id, firma = b.firma, firmaName = f and f.name or 'aufgelöste Firma', titel = b.titel, status = b.status, antwort = b.antwort, zeit = b.zeit }
    end
    return l
end

function Stellen.zurueckziehen(src, id)
    local n = MySQL.update.await("UPDATE ds_firmen_bewerbungen SET status = 'zurueckgezogen', bearbeitet = ? WHERE id = ? AND citizenid = ? AND status IN ('offen', 'gespraech')",
        { os.time(), tonumber(id) or 0, FW.cid(src) })
    return n == 1, n == 1 and 'Bewerbung zurückgezogen.' or 'Diese Bewerbung läuft nicht mehr.'
end

---------------------------------------------------------------------------
-- Verwalten (Firma)
---------------------------------------------------------------------------

local function antwortMail(f, b, status, antwort)
    local texte = {
        gespraech = ('Danke für deine Bewerbung auf „%s“. Wir möchten dich kennenlernen – melde dich bei uns%s.'),
        angenommen = ('Gute Nachricht: Wir möchten dich für „%s“ einstellen. Komm in unser Büro, dort stellen wir dich ein%s.'),
        abgelehnt = ('Danke für dein Interesse an „%s“. Leider können wir dir diesmal keine Zusage geben%s.'),
    }
    local wo = ''
    local _, flaeche = hauptOrt(f)
    if status ~= 'abgelehnt' and flaeche then wo = (' (%s)'):format(flaeche) end
    local text = texte[status]:format(b.titel, wo)
    if antwort and antwort ~= '' then text = text .. '\n\n' .. antwort end
    FW.mail(b.citizenid, f.name, ('%s: %s'):format(BETREFF[status], b.titel), text)
end

---Entscheidung über eine Bewerbung (gespraech, angenommen, abgelehnt) – genau einmal je Übergang
function Stellen.entscheiden(src, f, id, status, antwort)
    if not BETREFF[status] then return false, 'UNGUELTIG' end
    local b = MySQL.single.await('SELECT id, firma, citizenid, titel, name, status FROM ds_firmen_bewerbungen WHERE id = ?', { tonumber(id) or 0 })
    if not b or b.firma ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not OFFEN[b.status] or (b.status == 'gespraech' and status == 'gespraech') then return false, 'Über diese Bewerbung ist schon entschieden.' end
    antwort = type(antwort) == 'string' and antwort:sub(1, C.antwort) or ''
    if MySQL.update.await('UPDATE ds_firmen_bewerbungen SET status = ?, antwort = ?, bearbeitet = ?, bearbeitet_von = ? WHERE id = ? AND status = ?',
        { status, antwort, os.time(), FW.name(src), b.id, b.status }) ~= 1 then return false, 'Die Bewerbung wurde inzwischen geändert.' end
    antwortMail(f, b, status, antwort)
    Audit.log(f.id, src, 'bewerbung.' .. status, { id = b.id, name = b.name, stelle = b.titel })
    return true, ('%s: %s an %s geschickt.'):format(b.name, BETREFF[status], b.name)
end

---Stelle schließen: offene Bewerbungen bekommen eine Absage
function Stellen.schliessen(src, f, id)
    if MySQL.update.await("UPDATE ds_firmen_stellen SET status = 'geschlossen' WHERE id = ? AND firma = ? AND status = 'offen'", { tonumber(id) or 0, f.id }) ~= 1 then
        return false, 'Die Stelle ist nicht mehr offen.'
    end
    local n = 0
    for _, b in ipairs(MySQL.query.await("SELECT id, firma, citizenid, titel, name, status FROM ds_firmen_bewerbungen WHERE stelle = ? AND status IN ('offen', 'gespraech')", { tonumber(id) }) or {}) do
        if MySQL.update.await("UPDATE ds_firmen_bewerbungen SET status = 'abgelehnt', antwort = ?, bearbeitet = ? WHERE id = ? AND status = ?",
            { 'Die Stelle ist nicht mehr ausgeschrieben.', os.time(), b.id, b.status }) == 1 then
            antwortMail(f, b, 'abgelehnt', 'Die Stelle ist nicht mehr ausgeschrieben.')
            n = n + 1
        end
    end
    Stellen.cache = nil
    Audit.log(f.id, src, 'stellen.schliessen', { id = tonumber(id), absagen = n })
    return true, n > 0 and ('Stelle geschlossen – %d Bewerbung(en) bekamen eine Absage.'):format(n) or 'Stelle geschlossen.'
end

function Stellen.speichern(src, f, d)
    local titel = laenge(d.titel, C.titel[1], C.titel[2])
    local text = laenge(d.text, C.beschreibung[1], C.beschreibung[2])
    if not titel or not text then return false, ('Titel %d–%d, Beschreibung %d–%d Zeichen.'):format(C.titel[1], C.titel[2], C.beschreibung[1], C.beschreibung[2]) end
    local rolle = tonumber(d.rolle)
    if rolle and not (F.rollen[f.id] and F.rollen[f.id][rolle]) then rolle = nil end
    local id = tonumber(d.id)
    if id then
        if MySQL.update.await("UPDATE ds_firmen_stellen SET titel = ?, text = ?, rolle = NULLIF(?, 0) WHERE id = ? AND firma = ? AND status = 'offen'", { titel, text, rolle or 0, id, f.id }) ~= 1 then
            return false, 'Die Stelle ist nicht mehr offen.'
        end
    else
        if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_stellen WHERE firma = ? AND status = 'offen'", { f.id })) or 0) >= C.maxOffen then
            return false, ('Höchstens %d offene Stellenanzeigen.'):format(C.maxOffen)
        end
        id = MySQL.insert.await("INSERT INTO ds_firmen_stellen (firma, titel, text, rolle, status, erstellt, erstellt_von) VALUES (?, ?, ?, NULLIF(?, 0), 'offen', ?, ?)",
            { f.id, titel, text, rolle or 0, os.time(), FW.name(src) })
        if not id then return false, 'Nicht gespeichert.' end
    end
    Stellen.cache = nil
    Audit.log(f.id, src, 'stellen.speichern', { id = id, titel = titel })
    return true, ('Stellenanzeige „%s“ ist online – im Handy (Firmen-App) und auf der Website.'):format(titel)
end

---Firma aufgelöst: Anzeigen schließen, offene Bewerbungen absagen → Anzahl
function Stellen.firmaAufgeloest(id)
    MySQL.update.await("UPDATE ds_firmen_stellen SET status = 'geschlossen' WHERE firma = ? AND status = 'offen'", { id })
    local n = 0
    for _, b in ipairs(MySQL.query.await("SELECT id, citizenid, titel, status FROM ds_firmen_bewerbungen WHERE firma = ? AND status IN ('offen', 'gespraech')", { id }) or {}) do
        if MySQL.update.await("UPDATE ds_firmen_bewerbungen SET status = 'abgelehnt', antwort = ?, bearbeitet = ? WHERE id = ? AND status = ?",
            { 'Die Firma wurde aufgelöst.', os.time(), b.id, b.status }) == 1 then
            FW.mail(b.citizenid, 'Gewerbeamt Los Santos', ('Absage: %s'):format(b.titel), ('Deine Bewerbung auf „%s“ ist erledigt – die Firma wurde aufgelöst.'):format(b.titel))
            n = n + 1
        end
    end
    Stellen.cache = nil
    return n
end

API['stellen.liste'] = { recht = 'personal.einstellen', fn = function(_, f)
    local stellen = MySQL.query.await('SELECT id, titel, text, rolle, status, erstellt, erstellt_von FROM ds_firmen_stellen WHERE firma = ? ORDER BY status = \'offen\' DESC, id DESC LIMIT 20', { f.id }) or {}
    local bewerbungen = MySQL.query.await([[SELECT id, stelle, titel, name, nummer, text, status, antwort, zeit, bearbeitet_von FROM ds_firmen_bewerbungen
        WHERE firma = ? ORDER BY status IN ('offen', 'gespraech') DESC, id DESC LIMIT 40]], { f.id }) or {}
    local rollen = {}
    for _, r in pairs(F.rollen[f.id] or {}) do rollen[#rollen + 1] = { id = r.id, name = r.name, lohn = r.lohn, rang = r.rang } end
    table.sort(rollen, function(a, b) return a.rang < b.rang end)
    for _, s in ipairs(stellen) do s.rolleText = rolleText(f, s.rolle) end
    return true, { stellen = stellen, bewerbungen = bewerbungen, rollen = rollen, maxOffen = C.maxOffen, grenzen = { titel = C.titel, text = C.beschreibung, antwort = C.antwort } }
end }
API['stellen.speichern'] = { recht = 'personal.einstellen', schwer = true, fn = function(src, f, d) return Stellen.speichern(src, f, d) end }
API['stellen.schliessen'] = { recht = 'personal.einstellen', fn = function(src, f, d) return Stellen.schliessen(src, f, d.id) end }
API['bewerbung.entscheiden'] = { recht = 'personal.einstellen', fn = function(src, f, d) return Stellen.entscheiden(src, f, d.id, d.status, d.antwort) end }

---Übersicht „Mein Betrieb“ fürs Handy (Rechte und Zähler – Details holt die App über die freigegebenen Aktionen)
API['handy.betrieb'] = { fn = function(src, f)
    local darf = function(r) return F.darf(src, f, r) end
    local d = { id = f.id, name = f.name, branche = F.branche(f).label, dienst = F.dienst[src] == f.id, offen = f.offen == true, ruf = Ruf.wert(f), sterne = Ruf.sterne(f),
        npc = #Npc.artenFuer(f) > 0, gastro = F.hatModul(f, 'gastro') and (darf('gastro.bedienen') or darf('gastro.kueche')), personal = darf('personal.einstellen') }
    if darf('finanzen.ansehen') then d.konto = Finanzen.kontostand(f) end
    if d.npc then d.angebote = tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_npc WHERE firma = ? AND status = 'angeboten' AND bis > ?", { f.id, os.time() })) or 0 end
    if d.personal then d.bewerbungen = tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_bewerbungen WHERE firma = ? AND status IN ('offen', 'gespraech')", { f.id })) or 0 end
    return true, d
end }

---------------------------------------------------------------------------
-- Für ds_handy (App „Firmen“)
---------------------------------------------------------------------------

-- Nur diese Aktionen darf das Handy auslösen – alles andere (Geld, Personal, Lager) bleibt am Büro-PC/Tablet.
-- Rechte, Mitgliedschaft und Ratenlimit prüft F.apiAufruf wie bei der Firmen-Oberfläche.
local HANDY = {
    ['handy.betrieb'] = true, ['npc.liste'] = true, ['npc.annehmen'] = true, ['gastro.daten'] = true, ['bewertungen.liste'] = true,
    ['stellen.liste'] = true, ['stellen.speichern'] = true, ['stellen.schliessen'] = true, ['bewerbung.entscheiden'] = true,
}

exports('HandyApi', function(src, aktion, firmaId, daten)
    if not HANDY[aktion] then return { ok = false, fehler = 'UNGUELTIG', meldung = 'Das geht nur am Büro-PC oder Tablet.' } end
    return F.apiAufruf(src, aktion, firmaId, daten)
end)
exports('Verzeichnis', function() return Stellen.verzeichnis() end)
exports('FirmaProfil', function(id) return Stellen.profil(id) end)
exports('OffeneStellen', function() return Stellen.alleOffen() end)
exports('Bewerben', function(src, stelleId, text)
    if not F.drossel(src, 'bewerben', 3000) then return false, 'Einen Moment …' end
    return Stellen.bewerben(src, stelleId, text)
end)
exports('MeineBewerbungen', function(src) return Stellen.meine(FW.cid(src)) end)
exports('BewerbungZurueckziehen', function(src, id) return Stellen.zurueckziehen(src, id) end)
