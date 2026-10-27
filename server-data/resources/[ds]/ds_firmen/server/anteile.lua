-- Anteile (Phase 7): Umwandlung in eine Anteilsgesellschaft (100 Anteile), Handel zwischen Personen (Zustimmung,
-- Zahlung und Umschreibung in einem Schritt), Ausschüttung, Kontrolle: Wer mehr als die Hälfte hält, ist Inhaber.
Anteile = { cache = {} } -- cache[firmaId][citizenid] = { name, anteile }
local F = Firmen
local A = Config.Anteile
local API = F.API

function Anteile.laden()
    Anteile.cache = {}
    for _, r in ipairs(MySQL.query.await('SELECT firma, citizenid, name, anteile FROM ds_firmen_anteile') or {}) do
        if F.liste[r.firma] then
            Anteile.cache[r.firma] = Anteile.cache[r.firma] or {}
            Anteile.cache[r.firma][r.citizenid] = { name = r.name, anteile = r.anteile }
        end
    end
end

function Anteile.istAG(f) return f ~= nil and f.rechtsform == 'ag' end
function Anteile.von(f, cid) local c = Anteile.cache[f.id] return c and c[cid] and c[cid].anteile or 0 end

function Anteile.liste(f)
    local l = {}
    for cid, h in pairs(Anteile.cache[f.id] or {}) do l[#l + 1] = { cid = cid, name = h.name, anteile = h.anteile, prozent = h.anteile * 100 / A.anzahl } end
    table.sort(l, function(a, b) return a.anteile == b.anteile and a.name < b.name or a.anteile > b.anteile end)
    return l
end

-- Cache zuerst (synchron), dann die Datenbank: Prüfungen gleichzeitiger Aufrufe sehen sofort den neuen Stand
local function setzen(f, cid, name, anzahl)
    Anteile.cache[f.id] = Anteile.cache[f.id] or {}
    if anzahl <= 0 then
        Anteile.cache[f.id][cid] = nil
        MySQL.query.await('DELETE FROM ds_firmen_anteile WHERE firma = ? AND citizenid = ?', { f.id, cid })
    else
        Anteile.cache[f.id][cid] = { name = name, anteile = anzahl }
        MySQL.insert.await('INSERT INTO ds_firmen_anteile (firma, citizenid, name, anteile) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), anteile = VALUES(anteile)',
            { f.id, cid, name, anzahl })
    end
end

local function anzahlHalter(f) local n = 0 for _ in pairs(Anteile.cache[f.id] or {}) do n = n + 1 end return n end

---------------------------------------------------------------------------
-- Umwandlung, Eigentümerwechsel
---------------------------------------------------------------------------

function Anteile.umwandeln(src, f)
    if f.inhaber ~= FW.cid(src) then return false, 'Nur der Inhaber.' end
    if Anteile.istAG(f) then return false, 'Die Firma ist schon eine Anteilsgesellschaft.' end
    local ok, err = Finanzen.abbuchen(f, A.umwandlung, 'Handelsregister', 'Umwandlung in eine Anteilsgesellschaft', 'Handelsregister', 'gebuehr', { akteur = src })
    if not ok then return false, err end
    Finanzen.anStaat(A.umwandlung, 'Handelsregister', ('Umwandlung %s'):format(f.name), f.name)
    f.rechtsform = 'ag'
    MySQL.update.await("UPDATE ds_firmen SET rechtsform = 'ag' WHERE id = ?", { f.id })
    setzen(f, f.inhaber, f.inhaberName, A.anzahl)
    Audit.log(f.id, src, 'anteile.umwandeln', { gebuehr = A.umwandlung })
    FW.log(('„%s“ wird Anteilsgesellschaft (%s)'):format(f.name, FW.name(src)), { source = src })
    return true, ('„%s“ ist jetzt eine Anteilsgesellschaft – alle %d Anteile liegen bei dir.'):format(f.name, A.anzahl)
end

---Mehrheit wechselt: neuer Inhaber; der bisherige bleibt mit der höchsten Rolle in der Firma
function Anteile.inhaberWechsel(f, neu, neuName)
    local alt, altName = f.inhaber, f.inhaberName
    if F.mitglieder[f.id] and F.mitglieder[f.id][neu] then
        MySQL.update.await("UPDATE ds_firmen_mitglieder SET status = 'ehemalig' WHERE firma = ? AND citizenid = ?", { f.id, neu })
        F.mitglieder[f.id][neu] = nil
    end
    Fuhrpark.inhaberWechsel(f, neu)
    f.inhaber, f.inhaberName = neu, neuName
    F.indexSetzen(neu, f.id, true)
    local hoechste
    for _, r in pairs(F.rollen[f.id] or {}) do if not hoechste or r.rang > hoechste.rang then hoechste = r end end
    if hoechste then
        MySQL.insert.await([[INSERT INTO ds_firmen_mitglieder (firma, citizenid, name, rang, rolle_id, status, seit) VALUES (?, ?, ?, ?, ?, 'aktiv', NOW())
            ON DUPLICATE KEY UPDATE name = VALUES(name), rang = VALUES(rang), rolle_id = VALUES(rolle_id), status = 'aktiv', seit = NOW()]], { f.id, alt, altName, hoechste.rang, hoechste.id })
        F.mitglieder[f.id] = F.mitglieder[f.id] or {}
        F.mitglieder[f.id][alt] = { name = altName, rolle = hoechste.id, seit = os.time() }
    else
        F.indexSetzen(alt, f.id, false)
    end
    F.speichern(f)
    Finanzen.kontoZugriff(f)
    for _, cid in ipairs({ alt, neu }) do
        local s = FW.srcVonCid(cid)
        if s then F.meineSenden(s) end
        FW.mail(cid, f.name, 'Neuer Inhaber', ('%s hält jetzt die Mehrheit der Anteile und ist Inhaber/in von „%s“.'):format(neuName, f.name))
    end
    Audit.log(f.id, nil, 'firma.eigentuemerwechsel', { von = altName, an = neuName })
    FW.log(('„%s“: Eigentümerwechsel über Anteile – %s → %s'):format(f.name, altName, neuName))
end

local function kontrolle(f)
    for cid, h in pairs(Anteile.cache[f.id] or {}) do
        if h.anteile * 2 > A.anzahl and cid ~= f.inhaber then Anteile.inhaberWechsel(f, cid, h.name) return end
    end
end

---------------------------------------------------------------------------
-- Handel und Ausschüttung
---------------------------------------------------------------------------

local function verkaufen(src, f, ziel, anzahl, preis)
    if not Anteile.istAG(f) then return false, 'Die Firma hat keine Anteile.' end
    ziel, anzahl, preis = tonumber(ziel), Validierung.zahl(anzahl, 1, A.anzahl), Validierung.zahl(preis, 0, A.maxPreis)
    if not ziel or ziel == src or not FW.spieler(ziel) or not anzahl or not preis then return false, 'Käufer, Anzahl und Preis angeben.' end
    if #(FW.pos(src) - FW.pos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    local von, an = FW.cid(src), FW.cid(ziel)
    if Anteile.von(f, von) < anzahl then return false, ('Du hältst nur %d Anteile.'):format(Anteile.von(f, von)) end
    if Anteile.von(f, an) == 0 and anzahlHalter(f) >= A.maxHalter then return false, ('Höchstens %d Anteilseigner.'):format(A.maxHalter) end
    if (Anteile.von(f, an) + anzahl) * 2 > A.anzahl and an ~= f.inhaber and F.eigeneFirmen(an) >= Config.MaxFirmenProInhaber then
        return false, 'Mit diesem Kauf hätte die Person die Mehrheit – sie besitzt aber schon zu viele Firmen.'
    end
    if not F.zustimmung(ziel, ('%s verkauft dir %d Anteile (%d %%) an „%s“ für %s. Kaufen?'):format(FW.name(src), anzahl, math.floor(anzahl * 100 / A.anzahl), f.name, F.money(preis))) then
        return false, 'Abgelehnt.'
    end
    if Anteile.von(f, von) < anzahl then return false, 'Die Anteile sind nicht mehr verfügbar.' end
    if preis > 0 then
        if FW.geld(ziel, 'bank') < preis or not FW.abziehen(ziel, 'bank', preis, ('Anteile %s'):format(f.name)) then return false, 'Der Käufer kann nicht bezahlen.' end
        FW.gutschreiben(src, 'bank', preis, ('Verkauf Anteile %s'):format(f.name))
    end
    local vonNeu, anNeu = Anteile.von(f, von) - anzahl, Anteile.von(f, an) + anzahl
    setzen(f, von, FW.name(src), vonNeu)
    setzen(f, an, FW.name(ziel), anNeu)
    MySQL.insert.await('INSERT INTO ds_firmen_anteil_handel (firma, von, an, anteile, preis) VALUES (?, ?, ?, ?, ?)', { f.id, von, an, anzahl, preis })
    Audit.log(f.id, src, 'anteile.verkauf', { an = FW.name(ziel), anteile = anzahl, preis = preis })
    FW.log(('%s verkauft %d Anteile an „%s“ an %s für %s'):format(FW.name(src), anzahl, f.name, FW.name(ziel), F.money(preis)), { source = src, target = ziel })
    kontrolle(f)
    return true, ('%d Anteile an %s verkauft (%s).'):format(anzahl, FW.name(ziel), F.money(preis))
end

---Ein Handel je Firma gleichzeitig (Zustimmung und Umschreibung warten auf den Client bzw. die Datenbank)
function Anteile.verkaufen(src, f, ziel, anzahl, preis) return F.exklusiv('anteile:' .. f.id, verkaufen, src, f, ziel, anzahl, preis) end

---Betrag anteilig an alle Anteilseigner (Bank, auch offline) → ausgezahlte Summe
function Anteile.verteilen(f, betrag, zweck)
    local summe, gehalten = 0, 0
    for _, h in ipairs(Anteile.liste(f)) do gehalten = gehalten + h.anteile end
    -- nie mehr als den Betrag verteilen, selbst wenn die Anteile (Datenfehler) mehr als A.anzahl ergeben
    local teiler = math.max(A.anzahl, gehalten)
    for _, h in ipairs(Anteile.liste(f)) do
        local teil = math.floor(betrag * h.anteile / teiler)
        if teil > 0 and FW.gutschreiben(h.cid, 'bank', teil, zweck) then
            summe = summe + teil
            FW.mail(h.cid, f.name, zweck, ('Für deine %d Anteile an „%s“ wurden %s überwiesen.'):format(h.anteile, f.name, F.money(teil)))
        end
    end
    return summe
end

function Anteile.ausschuetten(src, f, betrag)
    if f.inhaber ~= FW.cid(src) then return false, 'Ausschüttungen beschließt der Inhaber (Mehrheit der Anteile).' end
    if not Anteile.istAG(f) then return false, 'Die Firma hat keine Anteile.' end
    if Kredite.gruendungOffen(f) then return false, 'Solange der Gründungskredit läuft, gibt es keine Ausschüttung.' end
    betrag = Validierung.zahl(betrag, A.anzahl, Config.Finanzen.maxBetrag)
    if not betrag then return false, ('Mindestens %s.'):format(F.money(A.anzahl)) end
    -- auf ganze Dollar je Anteil abrunden, damit Journal und Auszahlungen übereinstimmen
    betrag = math.floor(betrag / A.anzahl) * A.anzahl
    local ok, err, buchung = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = betrag, kategorie = 'ausschuettung', zweck = 'Ausschüttung an die Anteilseigner',
        bankTitel = 'Ausschüttung', gegen = { typ = 'extern', name = 'Anteilseigner' }, akteur = src })
    if not ok then return false, err end
    local gezahlt = Anteile.verteilen(f, betrag, 'Ausschüttung')
    if gezahlt < betrag and buchung then Finanzen.gutschreiben(f, betrag - gezahlt, 'Ausschüttung', 'Rest der Ausschüttung (nicht zustellbar)', 'Anteilseigner', 'ausschuettung') end
    Audit.log(f.id, src, 'anteile.ausschuettung', { betrag = gezahlt })
    FW.log(('„%s“ schüttet %s an die Anteilseigner aus (%s)'):format(f.name, F.money(gezahlt), FW.name(src)), { source = src })
    return true, ('%s an %d Anteilseigner ausgeschüttet.'):format(F.money(gezahlt), #Anteile.liste(f))
end

---Firma aufgelöst: Register löschen
function Anteile.aufgeloest(f)
    MySQL.query.await('DELETE FROM ds_firmen_anteile WHERE firma = ?', { f.id })
    Anteile.cache[f.id] = nil
end

---Depot einer Person (alle Firmen, an denen sie Anteile hält – auch ohne Mitgliedschaft)
function Anteile.depot(cid)
    local l = {}
    for id, c in pairs(Anteile.cache) do
        local f = F.liste[id]
        if f and c[cid] then l[#l + 1] = { firma = f.id, name = f.name, anteile = c[cid].anteile, inhaber = f.inhaber == cid, halter = anzahlHalter(f) } end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end

lib.callback.register('ds_firmen:server:depot', function(src)
    if not F.drossel(src, 'depot', 1000) then return {} end
    return Anteile.depot(FW.cid(src))
end)
lib.callback.register('ds_firmen:server:anteilVerkaufen', function(src, firmaId, ziel, anzahl, preis)
    if not F.drossel(src, 'anteilVerkaufen', 3000) then return false, 'Einen Moment …' end
    local f = F.liste[tonumber(firmaId) or 0]
    if not f then return false, 'Firma nicht gefunden.' end
    return Anteile.verkaufen(src, f, ziel, anzahl, preis)
end)

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

API['anteile.liste'] = { fn = function(src, f)
    local cid = FW.cid(src)
    local handel = MySQL.query.await('SELECT von, an, anteile, preis, UNIX_TIMESTAMP(zeit) AS zeit FROM ds_firmen_anteil_handel WHERE firma = ? ORDER BY id DESC LIMIT 10', { f.id }) or {}
    local namen = {}
    for _, h in ipairs(Anteile.liste(f)) do namen[h.cid] = h.name end
    for _, h in ipairs(handel) do h.vonName, h.anName = namen[h.von] or 'ehemalig', namen[h.an] or 'ehemalig' h.von, h.an = nil, nil end
    return true, { ag = Anteile.istAG(f), anzahl = A.anzahl, halter = Anteile.liste(f), meine = Anteile.von(f, cid), inhaber = f.inhaber == cid,
        umwandlung = A.umwandlung, konto = Finanzen.kontostand(f), handel = handel, maxHalter = A.maxHalter }
end }
API['anteile.umwandeln'] = { modus = 'buero', schwer = true, fn = function(src, f) return Anteile.umwandeln(src, f) end }
API['anteile.verkaufen'] = { schwer = true, fn = function(src, f, d) return Anteile.verkaufen(src, f, d.ziel, d.anzahl, d.preis) end }
API['anteile.ausschuetten'] = { modus = 'buero', schwer = true, fn = function(src, f, d) return Anteile.ausschuetten(src, f, d.betrag) end }
