-- Phase 12: Testvorbereitung. /firmentest (Szenarien, nur im Testmodus) und /testprotokoll (Ergebnisse der Checkliste O–W, Bericht).
--
-- Testmodus nur auf einem Testserver einschalten: `setr ds_firmen_testmodus 1` (server.cfg). Er erzeugt Testgeld und Waren
-- aus dem Nichts – auf dem Live-Server bleibt er aus (Standard). Das Protokoll funktioniert immer (verändert keine Wirtschaft).
Testmodus = {}
local F = Firmen
local ox = exports.ox_inventory

function Testmodus.an() return GetConvar('ds_firmen_testmodus', '0') == '1' end

local function hinweis(src, text, art)
    if src == 0 then print('[ds_firmen] ' .. text) else FW.notify(src, text, art or 'inform') end
end

---Firma des Testers: im Dienst, sonst die erste
local function meineFirma(src) return F.hauptfirma(src) end

---------------------------------------------------------------------------
-- Szenarien
---------------------------------------------------------------------------

local S = {}

---Testfirma: Branche, Fläche an der eigenen Position (falls die Branche eine braucht), 50.000 $ Testgeld, ein Gebinde je Großhandelsware
S.firma = function(src, branche)
    local b = Config.Branchen[branche or '']
    if not b then
        local l = {}
        for k in pairs(Config.Branchen) do l[#l + 1] = k end
        table.sort(l)
        return false, ('Branche angeben: %s'):format(table.concat(l, ', '))
    end
    local sitz, standort = 'keiner', nil
    local brauchtFlaeche = true
    for _, x in ipairs(b.sitz) do if x == 'keiner' then brauchtFlaeche = false end end
    if brauchtFlaeche then
        local t = Config.Typen[b.standortTyp]
        local c = FW.pos(src)
        local p = { x = c.x, y = c.y, z = c.z }
        local punkte = { theke = p, lager = p, buero = p }
        if t.station then punkte.station = p end
        if t.garage then punkte.garage, punkte.garageSpawn = p, p end
        local name = ('Testfläche %s'):format(t.label)
        local id = MySQL.insert.await("INSERT INTO ds_firmen_standorte (name, typ, preis, pacht, punkte, status, notiz) VALUES (?, ?, 0, ?, ?, 'bereit', '[TEST]')",
            { name, b.standortTyp, t.pacht, F.enc(punkte) })
        if not id then return false, 'Testfläche konnte nicht angelegt werden.' end
        F.standorte[id] = { id = id, name = name, typ = b.standortTyp, preis = 0, pacht = t.pacht, punkte = punkte, status = 'bereit', notiz = '[TEST]' }
        sitz, standort = 'standort', id
    end
    local n = 1
    for _, f in pairs(F.liste) do if f.daten and f.daten.test then n = n + 1 end end
    local ok, r = Gruendung.gruenden(src, { branche = b.key, name = ('Testfirma %s %d'):format(b.label:gsub('[^%w%säöüÄÖÜß]', ''), n), sitz = sitz, standort = standort,
        startkapital = 50000 }, { test = true })
    if not ok then
        if standort then MySQL.query.await('DELETE FROM ds_firmen_standorte WHERE id = ?', { standort }) F.standorte[standort] = nil end
        return false, r
    end
    local f = F.liste[r.id]
    local s = standort and F.standorte[standort]
    local typ = s and Config.Typen[s.typ]
    local waren = 0
    if s and typ and typ.katalog then
        for _, k in ipairs(Config.Grosshandel[typ.katalog] or {}) do
            if ox:AddItem(F.lagerId(f, s), k.item, k.menge) then waren = waren + 1 end
            -- Verkaufspreis (doppelter Einkauf), damit Regal, Kasse und Warenlieferungen sofort gehen
            Lager.artikelSpeichern(f, k.item, { vk = math.max(1, math.ceil(k.preis / k.menge * 2)) })
        end
    end
    -- Gastro: alles, was die Küche herstellt, auf die Speisekarte (Catering-Aufträge, Bons)
    if typ and typ.rezepte and F.hatModul(f, 'gastro') then
        for _, r in ipairs(Config.Rezepte[typ.rezepte] or {}) do Lager.artikelSpeichern(f, r.item, { vk = 6, karte = true }) end
    end
    if s then F.senden(s) end
    return true, ('„%s“ angelegt (50.000 $ Testgeld%s). Büro-PC: F6 oder Tresen/Büro-Punkt hier.'):format(f.name, waren > 0 and (', %d Waren im Lager'):format(waren) or '')
end

---Kundenanfrage sofort (statt alle 12 Minuten)
S.npc = function(src)
    local f = meineFirma(src)
    if not f then return false, 'Du gehörst zu keiner Firma.' end
    if #Npc.artenFuer(f) == 0 then return false, 'Diese Branche bekommt keine Kundenaufträge.' end
    local id = Npc.erzeugen(f)
    return id ~= nil, id and ('Kundenanfrage #%d für „%s“ – Firmen-Tablet → Kundenaufträge.'):format(id, f.name)
        or 'Keine Anfrage: Wochentopf leer, oder es fehlen Verkaufspreise (Lager → Artikel) bzw. die Speisekarte (Gastro).'
end

---Stelle + Bewerbung einer Testperson
S.bewerbung = function(src)
    local f = meineFirma(src)
    if not f then return false, 'Du gehörst zu keiner Firma.' end
    local stelle = MySQL.scalar.await("SELECT id FROM ds_firmen_stellen WHERE firma = ? AND status = 'offen' ORDER BY id DESC LIMIT 1", { f.id })
    if not stelle then
        local ok, msg = Stellen.speichern(src, f, { titel = 'Teststelle', text = 'Automatisch angelegt für den Test der Bewerbungen.' })
        if not ok then return false, msg end
        stelle = MySQL.scalar.await("SELECT id FROM ds_firmen_stellen WHERE firma = ? AND status = 'offen' ORDER BY id DESC LIMIT 1", { f.id })
    end
    local id = MySQL.insert.await('INSERT INTO ds_firmen_bewerbungen (stelle, firma, citizenid, titel, name, nummer, text, status, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { stelle, f.id, ('TEST-%d'):format(os.time()), 'Teststelle', 'Testbewerber/in', '', 'Das ist eine Testbewerbung (/firmentest). Bitte einladen, zusagen oder absagen.', 'offen', os.time() })
    return id ~= nil, ('Testbewerbung #%d bei „%s“ – Reiter „Stellen“ oder Handy → Firmen → Mein Betrieb.'):format(id or 0, f.name)
end

---Bewertungsanlass für eine Firma (zum Testen von /bewerten)
S.anlass = function(src, firmaId)
    local f = F.liste[tonumber(firmaId) or 0]
    if not f then return false, 'Firmen-ID angeben (steht in /firmenadmin bzw. im Büro-PC).' end
    if F.istMitglied(FW.cid(src), f) then return false, 'Die eigene Firma kannst du nicht bewerten – nimm eine fremde.' end
    Bewertungen.anlass(FW.cid(src), f, 'Test')
    return true, ('Du darfst „%s“ jetzt bewerten: /bewerten'):format(f.name)
end

---Termine der eigenen Firma auf jetzt (danach /firmentakt …)
S.faellig = function(src, was)
    local f = meineFirma(src)
    if not f then return false, 'Du gehörst zu keiner Firma.' end
    local jetzt = os.time() - 1
    if was == 'pacht' then
        f.faellig = jetzt
        F.speichern(f)
        return true, 'Pacht fällig – jetzt /firmentakt pacht.'
    elseif was == 'kredit' then
        local n = MySQL.update.await("UPDATE ds_kredite SET faellig = ? WHERE schuldner_typ = 'firma' AND schuldner = ? AND status IN ('aktiv', 'inkasso')", { jetzt, tostring(f.id) }) or 0
        return n > 0, n > 0 and 'Kreditrate fällig – jetzt /firmentakt kredit.' or 'Kein laufender Kredit.'
    elseif was == 'vertrag' then
        local n = MySQL.update.await("UPDATE ds_firmen_vertraege SET naechste = ? WHERE (kaeufer = ? OR lieferant = ?) AND status = 'aktiv'", { jetzt, f.id, f.id }) or 0
        return n > 0, n > 0 and 'Nächste Vertragslieferung fällig – jetzt /firmentakt lieferv.' or 'Kein aktiver Liefervertrag.'
    elseif was == 'frist' then
        local n = MySQL.update.await("UPDATE ds_firmen_vertraege SET frist = ? WHERE (kaeufer = ? OR lieferant = ?) AND frist > 0", { jetzt, f.id, f.id }) or 0
        return n > 0, n > 0 and 'Lieferfrist abgelaufen – jetzt /firmentakt lieferv (Ausfall + Vertragsstrafe).' or 'Keine laufende Vertragslieferung.'
    elseif was == 'auftrag' then
        local n = MySQL.update.await("UPDATE ds_firmen_npc SET bis = ? WHERE firma = ? AND status IN ('angeboten', 'angenommen')", { jetzt - 3600 * 3, f.id }) or 0
        return n > 0, n > 0 and 'Kundenaufträge abgelaufen – jetzt /firmentakt kundenaufträge: abl.' or 'Keine offenen Kundenaufträge.'
    end
    return false, 'Was? pacht, kredit, vertrag, frist oder auftrag'
end

---Ruf der eigenen Firma setzen (Preise der Kundenaufträge, Sterne)
S.ruf = function(src, wert)
    local f = meineFirma(src)
    wert = tonumber(wert)
    if not f or not wert then return false, 'Ruf 0–100 angeben.' end
    Ruf.aendern(f, F.clamp(math.floor(wert), 0, 100) - Ruf.wert(f), 'Testmodus')
    return true, ('Ruf von „%s“: %d'):format(f.name, Ruf.wert(f))
end

---Alle Testfirmen auflösen (Testgeld verschwindet), Testflächen löschen, Ausfallvermerke aus Tests entfernen
S.aufraeumen = function(src)
    local ids, n = {}, 0
    for _, f in pairs(F.liste) do if f.daten and f.daten.test then ids[#ids + 1] = f end end
    for _, f in ipairs(ids) do
        if F.aufloesen(f, 'Test beendet', false, src, { verwerfen = true }) then n = n + 1 end
        -- ein nicht gedeckter Testkredit soll niemandem einen Ausfallvermerk hinterlassen
        MySQL.update.await("UPDATE ds_kredite SET status = 'storniert' WHERE schuldner_typ = 'firma' AND schuldner = ? AND status = 'abgeschrieben'", { tostring(f.id) })
    end
    local flaechen = 0
    for id, s in pairs(F.standorte) do
        if s.notiz == '[TEST]' and Standorte.frei(s) then
            MySQL.query.await('DELETE FROM ds_firmen_standorte WHERE id = ?', { id })
            F.standorte[id] = nil
            TriggerClientEvent('ds_firmen:client:standortWeg', -1, id)
            flaechen = flaechen + 1
        end
    end
    MySQL.query.await("DELETE FROM ds_firmen_bewerbungen WHERE citizenid LIKE 'TEST-%'")
    return true, ('%d Testfirmen aufgelöst, %d Testflächen gelöscht.'):format(n, flaechen)
end

Testmodus.szenarien = S

local HILFE = 'firma <branche> · npc · bewerbung · anlass <firmaId> · faellig <pacht|kredit|vertrag|frist|auftrag> · ruf <0-100> · aufraeumen'

lib.addCommand('firmentest', { help = 'Testszenarien für Firmen (Team, nur im Testmodus): ' .. HILFE,
    params = { { name = 'szenario', type = 'string', optional = true }, { name = 'wert', type = 'string', optional = true } } },
    function(src, args)
        if src == 0 or not FW.istAdmin(src) then return hinweis(src, 'Nur für das Team im Spiel.', 'error') end
        if not Testmodus.an() then return hinweis(src, 'Testmodus ist aus. Nur auf einem Testserver: setr ds_firmen_testmodus 1 (server.cfg) und Neustart.', 'error') end
        local fn = S[args.szenario or '']
        if not fn then return hinweis(src, 'Szenarien: ' .. HILFE, 'inform') end
        local ok, err, msg = pcall(fn, src, args.wert)
        if not ok then return hinweis(src, 'Fehler: ' .. tostring(err), 'error') end
        hinweis(src, msg or '', err and 'success' or 'error')
        FW.log(('%s: /firmentest %s %s → %s'):format(FW.name(src), args.szenario, args.wert or '', tostring(msg)), { source = src })
    end)

---------------------------------------------------------------------------
-- Testprotokoll (Checkliste O–W): Ergebnisse je Punkt, gemeinsam für das ganze Team
---------------------------------------------------------------------------

local STATUS = { ok = 'bestanden', fehler = 'Fehler', offen = 'offen', uebersprungen = 'übersprungen' }

function Testmodus.protokoll()
    local erg = {}
    for _, r in ipairs(MySQL.query.await('SELECT punkt, status, notiz, tester, zeit FROM ds_firmen_testprotokoll') or {}) do erg[r.punkt] = r end
    local l = {}
    for _, p in ipairs(Config.Testpunkte or {}) do
        local e = erg[p.id] or {}
        l[#l + 1] = { id = p.id, abschnitt = p.abschnitt, text = p.text, status = e.status or 'offen', notiz = e.notiz, tester = e.tester, zeit = e.zeit }
    end
    return { abschnitte = Config.TestAbschnitte or {}, punkte = l }
end

function Testmodus.setzen(src, punkt, status, notiz)
    local gibt = false
    for _, p in ipairs(Config.Testpunkte or {}) do if p.id == punkt then gibt = true end end
    if not gibt or not STATUS[status] then return false, 'Unbekannter Punkt oder Status.' end
    if status == 'offen' then
        MySQL.query.await('DELETE FROM ds_firmen_testprotokoll WHERE punkt = ?', { punkt })
    else
        MySQL.update.await('INSERT INTO ds_firmen_testprotokoll (punkt, status, notiz, tester, zeit) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE status = VALUES(status), notiz = VALUES(notiz), tester = VALUES(tester), zeit = VALUES(zeit)',
            { punkt, status, type(notiz) == 'string' and notiz:sub(1, 300) or '', FW.name(src), os.time() })
    end
    return true, ('%s: %s'):format(punkt, STATUS[status])
end

---Bericht als Markdown (Fehler zuerst) → Text, Zähler
function Testmodus.bericht()
    local d = Testmodus.protokoll()
    local z = { ok = 0, fehler = 0, offen = 0, uebersprungen = 0 }
    for _, p in ipairs(d.punkte) do z[p.status] = (z[p.status] or 0) + 1 end
    local t = { ('# Testbericht Firmen 2.0 (%s)'):format(os.date('%d.%m.%Y %H:%M')), '',
        ('%d Punkte: **%d bestanden**, **%d Fehler**, %d übersprungen, %d offen.'):format(#d.punkte, z.ok, z.fehler, z.uebersprungen, z.offen), '' }
    local function zeile(p)
        local wann = p.zeit and os.date('%d.%m. %H:%M', p.zeit) or ''
        return ('| %s | %s | %s | %s | %s |'):format(p.id, STATUS[p.status] or p.status, (p.notiz or ''):gsub('|', '/'):gsub('\n', ' '), p.tester or '', wann)
    end
    if z.fehler > 0 then
        t[#t + 1] = '## Fehler'
        t[#t + 1] = ''
        for _, p in ipairs(d.punkte) do
            if p.status == 'fehler' then t[#t + 1] = ('- **%s** %s\n  - Beobachtung: %s (%s)'):format(p.id, p.text, p.notiz ~= '' and p.notiz or '–', p.tester or '?') end
        end
        t[#t + 1] = ''
    end
    for _, a in ipairs(d.abschnitte) do
        t[#t + 1] = ('## %s %s'):format(a.id, a.titel)
        t[#t + 1] = ''
        t[#t + 1] = '| Punkt | Ergebnis | Notiz | Tester | Zeit |'
        t[#t + 1] = '|---|---|---|---|---|'
        for _, p in ipairs(d.punkte) do if p.abschnitt == a.id then t[#t + 1] = zeile(p) end end
        t[#t + 1] = ''
    end
    return table.concat(t, '\n'), z
end

lib.callback.register('ds_firmen:server:testprotokoll', function(src)
    if not FW.istAdmin(src) then return nil end
    return Testmodus.protokoll()
end)
lib.callback.register('ds_firmen:server:testErgebnis', function(src, punkt, status, notiz)
    if not FW.istAdmin(src) then return false, 'Nicht erlaubt.' end
    if not F.drossel(src, 'testErgebnis', 300) then return false, 'Einen Moment …' end
    return Testmodus.setzen(src, punkt, status, notiz)
end)

lib.addCommand('testbericht', { help = 'Testbericht der Firmen-Checkliste als Datei speichern (Team): ds_firmen/testbericht.md' }, function(src)
    if src ~= 0 and not FW.istAdmin(src) then return hinweis(src, 'Nicht erlaubt.', 'error') end
    local text, z = Testmodus.bericht()
    local ok = SaveResourceFile(GetCurrentResourceName(), 'testbericht.md', text, -1)
    hinweis(src, ok and ('Testbericht gespeichert: resources/[ds]/ds_firmen/testbericht.md (%d bestanden, %d Fehler, %d offen).'):format(z.ok, z.fehler, z.offen)
        or 'Testbericht konnte nicht gespeichert werden.', ok and 'success' or 'error')
end)
