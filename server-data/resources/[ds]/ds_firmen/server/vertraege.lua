-- Lieferverträge (Phase 8): Käufer bietet an (Ware, Menge, Preis, Rhythmus, Laufzeit, Vertragsstrafe), Lieferant nimmt an.
-- Zu jedem Termin entsteht eine normale, schon angenommene Bestellung (direkt liefern oder per Spedition). Ist sie bis zur
-- Frist nicht unterwegs oder geliefert, fällt sie aus: Vertragsstrafe vom Lieferanten an den Käufer, Ruf des Lieferanten sinkt.
Vertraege = {}
local F = Firmen
local V = Config.Vertraege
local ox = exports.ox_inventory
local API = F.API
local TAG = 86400

local function label(item) return (ox:Items(item) or {}).label or item end
local function zeile(id) return MySQL.single.await('SELECT * FROM ds_firmen_vertraege WHERE id = ?', { tonumber(id) or 0 }) end

local function setzen(id, von, felder)
    local sets, p = {}, {}
    for _, kv in ipairs(felder) do sets[#sets + 1] = kv[1] .. ' = ?' p[#p + 1] = kv[2] end
    p[#p + 1] = id
    p[#p + 1] = von
    return MySQL.update.await(('UPDATE ds_firmen_vertraege SET %s WHERE id = ? AND status = ?'):format(table.concat(sets, ', ')), p) == 1
end

local function laufende(f)
    return tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_vertraege WHERE (kaeufer = ? OR lieferant = ?) AND status IN ('angeboten', 'aktiv')", { f.id, f.id })) or 0
end

local function text(v) return ('%dx %s alle %d Tag(e) zu je %s'):format(v.menge, label(v.item), v.rhythmus, F.money(v.preis)) end

---------------------------------------------------------------------------
-- Anbieten, annehmen, ablehnen, kündigen
---------------------------------------------------------------------------

function Vertraege.anbieten(src, f, d)
    local l = F.liste[tonumber(d.lieferant) or 0]
    if not l or l.id == f.id then return false, 'Lieferant nicht gefunden.' end
    local s = Einkauf.lieferflaeche(f, d.standort)
    if not s then return false, 'Wähle die Fläche, an die geliefert wird.' end
    local item = type(d.item) == 'string' and d.item or ''
    if not ox:Items(item) then return false, 'Unbekannte Ware.' end
    local menge = Validierung.zahl(d.menge, 1, V.maxMenge)
    local preis = Validierung.zahl(d.preis, 1, 100000)
    local rhythmus = Validierung.zahl(d.rhythmus, V.rhythmus[1], V.rhythmus[2])
    local wochen = Validierung.zahl(d.wochen, V.wochen[1], V.wochen[2])
    local strafe = Validierung.zahl(d.strafe or 0, 0, V.strafeMax)
    if not menge or not preis or not rhythmus or not wochen or not strafe then
        return false, ('Menge 1–%d, Preis je Stück, Rhythmus %d–%d Tage, Laufzeit %d–%d Wochen, Strafe 0–%d %%.'):format(V.maxMenge, V.rhythmus[1], V.rhythmus[2], V.wochen[1], V.wochen[2], V.strafeMax)
    end
    if laufende(f) >= V.maxProFirma or laufende(l) >= V.maxProFirma then return false, ('Höchstens %d Verträge je Firma.'):format(V.maxProFirma) end
    local id = MySQL.insert.await([[INSERT INTO ds_firmen_vertraege (kaeufer, kaeufer_standort, lieferant, item, menge, preis, rhythmus, wochen, strafe, status, erstellt_von)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'angeboten', ?)]], { f.id, s.id, l.id, item, menge, preis, rhythmus, wochen, strafe, FW.name(src) })
    local v = { menge = menge, item = item, rhythmus = rhythmus, preis = preis }
    Einkauf.benachrichtigen(l, 'vertraege.verwalten', ('„%s“ bietet einen Liefervertrag an: %s.'):format(f.name, text(v)))
    FW.mail(l.inhaber, f.name, ('Liefervertrag #%d angeboten'):format(id), ('„%s“ möchte einen Liefervertrag:\n\n%s\nLaufzeit %d Wochen, Lieferung an %s, Vertragsstrafe bei Ausfall %d %%.\n\nAnnehmen oder ablehnen im Büro-PC unter Einkauf → Verträge.')
        :format(f.name, text(v), wochen, s.name, strafe))
    Audit.log(f.id, src, 'vertrag.anbieten', { id = id, lieferant = l.name, ware = label(item), menge = menge, preis = preis })
    return true, ('Vertrag #%d an „%s“ gesendet.'):format(id, l.name)
end

function Vertraege.annehmen(src, f, id)
    local v = zeile(id)
    if not v or v.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    local jetzt = os.time()
    if not setzen(v.id, 'angeboten', { { 'status', 'aktiv' }, { 'naechste', jetzt }, { 'bis', jetzt + v.wochen * 7 * TAG } }) then return false, 'Der Vertrag ist nicht mehr offen.' end
    local k = F.liste[v.kaeufer]
    if k then
        Einkauf.benachrichtigen(k, 'vertraege.verwalten', ('„%s“ hat Liefervertrag #%d angenommen.'):format(f.name, v.id))
        FW.mail(k.inhaber, f.name, ('Liefervertrag #%d angenommen'):format(v.id), ('„%s“ liefert ab sofort %s, %d Wochen lang.'):format(f.name, text(v), v.wochen))
    end
    Audit.log(f.id, src, 'vertrag.annehmen', { id = v.id, kunde = k and k.name })
    Vertraege.takt()
    return true, ('Vertrag #%d angenommen – die erste Lieferung steht unter Einkauf → Eingehende Bestellungen.'):format(v.id)
end

function Vertraege.beenden(src, f, id, art)
    local v = zeile(id)
    if not v or (v.kaeufer ~= f.id and v.lieferant ~= f.id) then return false, 'NICHT_GEFUNDEN' end
    local nach
    if v.status == 'angeboten' then nach = v.lieferant == f.id and 'abgelehnt' or 'zurueckgezogen'
    elseif v.status == 'aktiv' then nach = 'gekuendigt'
    else return false, 'Der Vertrag läuft nicht.' end
    if not setzen(v.id, v.status, { { 'status', nach } }) then return false, 'Der Vertrag wurde inzwischen geändert.' end
    local andere = F.liste[v.kaeufer == f.id and v.lieferant or v.kaeufer]
    local wort = ({ abgelehnt = 'abgelehnt', zurueckgezogen = 'zurückgezogen', gekuendigt = 'gekündigt' })[nach]
    if andere then
        Einkauf.benachrichtigen(andere, 'vertraege.verwalten', ('„%s“ hat Liefervertrag #%d %s.'):format(f.name, v.id, wort))
        FW.mail(andere.inhaber, f.name, ('Liefervertrag #%d %s'):format(v.id, wort), ('„%s“ hat den Liefervertrag (%s) %s.%s'):format(f.name, text(v), wort,
            nach == 'gekuendigt' and ' Eine schon erzeugte Bestellung bleibt bestehen; es entstehen keine neuen.' or ''))
    end
    Audit.log(f.id, src, 'vertrag.' .. nach, { id = v.id, art = art })
    return true, ('Vertrag #%d %s.'):format(v.id, wort)
end

---------------------------------------------------------------------------
-- Takt: Ausfälle prüfen, neue Lieferungen anlegen, Laufzeit beenden
---------------------------------------------------------------------------

local function ausfall(v)
    local b = v.bestellung and Einkauf.bestellung(v.bestellung)
    if not b or (b.status ~= 'offen' and b.status ~= 'angenommen') then return false end
    if not Einkauf.statusWechsel(b, b.status, 'ausgefallen') then return false end
    local l, k = F.liste[v.lieferant], F.liste[v.kaeufer]
    local strafe = math.floor(b.summe * v.strafe / 100)
    local bezahlt = false
    if strafe > 0 and l and k then
        bezahlt = Finanzen.umbuchen({ von = l, nach = k, betrag = strafe, kategorie = 'vertragsstrafe', zweck = ('Vertragsstrafe Liefervertrag #%d (Bestellung #%d)'):format(v.id, b.id),
            schluessel = ('vstrafe:%d'):format(b.id) }) == true
    end
    if l then Ruf.aendern(l, V.rufAusfall, ('Lieferung aus Vertrag #%d ausgefallen'):format(v.id)) end
    MySQL.update.await('UPDATE ds_firmen_vertraege SET ausfaelle = ausfaelle + 1 WHERE id = ?', { v.id })
    local msg = ('Lieferung #%d aus Vertrag #%d ist ausgefallen.%s'):format(b.id, v.id,
        strafe > 0 and (bezahlt and (' Vertragsstrafe %s an „%s“.'):format(F.money(strafe), k and k.name or '?') or ' Die Vertragsstrafe konnte nicht eingezogen werden (Konto leer).') or '')
    for _, x in ipairs({ l, k }) do
        if x then
            Einkauf.benachrichtigen(x, 'vertraege.verwalten', msg)
            FW.mail(x.inhaber, 'Liefervertrag', ('Lieferung #%d ausgefallen'):format(b.id), msg)
            Audit.log(x.id, nil, 'vertrag.ausfall', { id = v.id, bestellung = b.id, strafe = strafe })
        end
    end
    return true
end

---Neue Bestellung zum Vertrag (schon angenommen) → id
local function lieferungAnlegen(v)
    local k, l = F.liste[v.kaeufer], F.liste[v.lieferant]
    if not k or not l or not F.standortDerFirma(k, v.kaeufer_standort) then return nil end
    local pos = { { item = v.item, label = label(v.item), menge = v.menge, preis = v.preis } }
    local id = MySQL.insert.await([[INSERT INTO ds_firmen_bestellungen (kaeufer, kaeufer_standort, lieferant, positionen, summe, notiz, erstellt_von, vertrag, status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'angenommen')]], { k.id, v.kaeufer_standort, l.id, json.encode(pos), v.menge * v.preis, ('Liefervertrag #%d'):format(v.id), 'Liefervertrag', v.id })
    if id then
        Einkauf.benachrichtigen(l, 'bestellungen.bearbeiten', ('Liefervertrag #%d: Bestellung #%d für „%s“ – %dx %s bis in %d Std. liefern.'):format(v.id, id, k.name, v.menge, label(v.item),
            math.min(V.lieferfristStunden, v.rhythmus * 24)))
    end
    return id
end

function Vertraege.takt()
    local jetzt = os.time()
    -- Ausfälle: Frist der laufenden Lieferung vorbei
    Takt.jeweils('Lieferverträge', MySQL.query.await("SELECT * FROM ds_firmen_vertraege WHERE bestellung IS NOT NULL AND frist > 0 AND frist <= ? AND status IN ('aktiv', 'gekuendigt', 'beendet')", { jetzt }), function(v)
        -- Frist zuerst zurücksetzen: Ein Fehler in ausfall() darf die Strafe nicht alle 5 Minuten erneut auslösen
        if MySQL.update.await('UPDATE ds_firmen_vertraege SET frist = 0 WHERE id = ? AND frist > 0', { v.id }) == 1 then ausfall(v) end
    end)
    -- Neue Lieferungen
    Takt.jeweils('Lieferverträge', MySQL.query.await("SELECT * FROM ds_firmen_vertraege WHERE status = 'aktiv' AND naechste <= ?", { jetzt }), function(v)
        if jetzt >= v.bis then
            setzen(v.id, 'aktiv', { { 'status', 'beendet' } })
            local k, l = F.liste[v.kaeufer], F.liste[v.lieferant]
            for _, x in ipairs({ k, l }) do if x then FW.mail(x.inhaber, 'Liefervertrag', ('Liefervertrag #%d beendet'):format(v.id), ('Der Liefervertrag (%s) ist ausgelaufen.'):format(text(v))) end end
        else
            local naechste = v.naechste
            while naechste <= jetzt do naechste = naechste + v.rhythmus * TAG end
            local id = lieferungAnlegen(v)
            if id then
                local frist = jetzt + math.min(V.lieferfristStunden * 3600, v.rhythmus * TAG)
                MySQL.update.await("UPDATE ds_firmen_vertraege SET naechste = ?, bestellung = ?, frist = ?, lieferungen = lieferungen + 1 WHERE id = ? AND status = 'aktiv'",
                    { naechste, id, frist, v.id })
            else
                setzen(v.id, 'aktiv', { { 'status', 'gekuendigt' } })
                local k = F.liste[v.kaeufer]
                if k then FW.mail(k.inhaber, 'Liefervertrag', ('Liefervertrag #%d beendet'):format(v.id), 'Die Lieferfläche oder eine der Firmen gibt es nicht mehr.') end
            end
        end
    end)
end

---Firma aufgelöst: alle offenen Verträge enden ohne Vertragsstrafe (laufende Lieferung storniert Einkauf.firmaAufgeloest) → Anzahl
function Vertraege.firmaAufgeloest(id)
    local n = 0
    Takt.jeweils('Wartung', MySQL.query.await("SELECT * FROM ds_firmen_vertraege WHERE status IN ('angeboten', 'aktiv', 'gekuendigt') AND (kaeufer = ? OR lieferant = ?)", { id, id }), function(v)
        if not setzen(v.id, v.status, { { 'status', 'beendet' }, { 'frist', 0 } }) then return end
        n = n + 1
        local partner = F.liste[v.kaeufer == id and v.lieferant or v.kaeufer]
        if partner then
            FW.mail(partner.inhaber, 'Liefervertrag', ('Liefervertrag #%d beendet'):format(v.id), ('Die Partnerfirma wurde aufgelöst. Der Vertrag (%s) endet ohne Vertragsstrafe.'):format(text(v)))
        end
    end)
    return n
end

Takt.neu('Lieferverträge', 5 * 60000, Vertraege.takt)

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

API['vertraege.liste'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'vertraege.verwalten') or F.darf(src, f, 'einkauf.bestellen') or F.darf(src, f, 'bestellungen.bearbeiten')) then return false, 'KEIN_RECHT' end
    local rows = MySQL.query.await([[SELECT * FROM ds_firmen_vertraege WHERE (kaeufer = ? OR lieferant = ?) ORDER BY FIELD(status, 'angeboten', 'aktiv') DESC, id DESC LIMIT 40]], { f.id, f.id }) or {}
    local l = {}
    for _, v in ipairs(rows) do
        local k, li = F.liste[v.kaeufer], F.liste[v.lieferant]
        local s = F.standorte[v.kaeufer_standort]
        l[#l + 1] = { id = v.id, rolle = v.kaeufer == f.id and 'kaeufer' or 'lieferant', partner = (v.kaeufer == f.id and li or k) and (v.kaeufer == f.id and li or k).name or '?',
            item = v.item, label = label(v.item), menge = v.menge, preis = v.preis, rhythmus = v.rhythmus, wochen = v.wochen, strafe = v.strafe, status = v.status,
            naechste = v.naechste, bis = v.bis, lieferungen = v.lieferungen, ausfaelle = v.ausfaelle, ziel = s and s.name or '?' }
    end
    return true, { vertraege = l, darf = F.darf(src, f, 'vertraege.verwalten'), flaechen = (function()
        local fl = {}
        for _, s in ipairs(F.standorteVon(f)) do fl[#fl + 1] = { id = s.id, name = s.name, hauptsitz = F.istHauptsitz(f, s) } end
        return fl
    end)(), firmen = (function()
        local fi = {}
        for _, x in pairs(F.liste) do if x.id ~= f.id then fi[#fi + 1] = { id = x.id, name = x.name, branche = F.branche(x).label } end end
        table.sort(fi, function(a, b) return a.name < b.name end)
        return fi
    end)(), grenzen = V }
end }
API['vertraege.anbieten'] = { recht = 'vertraege.verwalten', modus = 'buero', schwer = true, fn = function(src, f, d) return Vertraege.anbieten(src, f, d) end }
API['vertraege.annehmen'] = { recht = 'vertraege.verwalten', modus = 'buero', fn = function(src, f, d) return Vertraege.annehmen(src, f, d.id) end }
API['vertraege.beenden'] = { recht = 'vertraege.verwalten', modus = 'buero', fn = function(src, f, d) return Vertraege.beenden(src, f, d.id) end }
