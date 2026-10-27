-- Einkauf: Großhandel (NPC, Lieferung ins Lager einer Fläche, Firmenkonto) und Bestellungen bei anderen Firmen
-- (Lieferant gibt frei → Ware wechselt ins Käuferlager, Rechnung über ds_billing; bezahlt wird im Büro-PC unter Rechnungen → Eingang).
Einkauf = {}
local F = Firmen
local ox = exports.ox_inventory

local function label(item) return ox:Items(item)?.label or item end

---Fläche mit Lager für Lieferungen (gewünschte oder erste)
function Einkauf.lieferflaeche(f, standortId)
    if standortId then return F.standortDerFirma(f, standortId) end
    return F.standorteVon(f)[1]
end

---------------------------------------------------------------------------
-- Großhandel
---------------------------------------------------------------------------

function Einkauf.katalog(f)
    local list = {}
    for i, k in ipairs(Config.Grosshandel[F.typOf(f).katalog or ''] or {}) do
        list[#list + 1] = { index = i, item = k.item, label = label(k.item), menge = k.menge, preis = k.preis }
    end
    return list
end

lib.callback.register('ds_firmen:server:katalog', function(src, firmaId)
    if not F.drossel(src, 'katalog', 1000) then return end
    local f = F.firmaFuer(src, firmaId)
    if not f then return end
    return { katalog = Einkauf.katalog(f), konto = Finanzen.kontostand(f), aufschlag = Config.LieferungAufschlag, min = Config.LieferungMin }
end)

function Einkauf.grosshandel(src, f, index, gebinde, standortId, key)
    if not F.darf(src, f, 'einkauf.bestellen') then return false, 'Dafür fehlt dir das Recht.' end
    local s = Einkauf.lieferflaeche(f, standortId)
    if not s then return false, 'Ohne Gewerbefläche gibt es kein Lager.' end
    local k = (Config.Grosshandel[F.typOf(f).katalog or ''] or {})[tonumber(index) or 0]
    gebinde = F.clamp(math.floor(tonumber(gebinde) or 1), 1, 50)
    if not k or not ox:Items(k.item) then return false end
    local anzahl = k.menge * gebinde
    local lagerId = F.lagerId(f, s)
    if not ox:CanCarryItem(lagerId, k.item, anzahl) then return false, 'Dafür ist im Lager kein Platz.' end
    local ware = k.preis * gebinde
    local lieferung = math.max(Config.LieferungMin, math.floor(ware * Config.LieferungAufschlag))
    local ok, err, buchung = Finanzen.abbuchen(f, ware + lieferung, 'Großhandel', ('%dx %s + Lieferung (%s)'):format(anzahl, label(k.item), s.name),
        'Großhandel Los Santos', 'einkauf', { akteur = src, schluessel = key })
    if not ok then
        if err == 'DOPPELT' then return false, 'Diese Bestellung wurde schon ausgeführt.' end
        return false, ('Das Firmenkonto reicht nicht (%s).'):format(F.money(ware + lieferung))
    end
    if not ox:AddItem(lagerId, k.item, anzahl) then
        if buchung then Finanzen.zurueck(f, buchung, ware + lieferung) end
        return false, 'Lieferung fehlgeschlagen – der Betrag wurde zurückgebucht.'
    end
    Lager.journal(f, s, k.item, anzahl, 'einkauf', 'Großhandel', src)
    Lager.artikelSpeichern(f, k.item, { ek = math.max(1, math.floor(k.preis / k.menge + 0.5)) })
    Audit.log(f.id, src, 'einkauf.bestellen', { item = k.item, anzahl = anzahl, betrag = ware + lieferung, name = s.name })
    FW.log(('„%s“ bestellt %dx %s für %s (%s)'):format(f.name, anzahl, label(k.item), F.money(ware + lieferung), FW.name(src)), { source = src })
    return true, ('%dx %s ins Lager %s geliefert (%s inkl. Lieferung).'):format(anzahl, label(k.item), s.name, F.money(ware + lieferung))
end

-- Kontextmenü (alter Weg): Lieferung an die erste Fläche
lib.callback.register('ds_firmen:server:bestellen', function(src, firmaId, index, gebinde)
    if not F.drossel(src, 'bestellen', 1500) then return false, 'Einen Moment …' end
    local f = F.firmaFuer(src, firmaId)
    if not f then return false end
    return Einkauf.grosshandel(src, f, index, gebinde)
end)

---------------------------------------------------------------------------
-- Bestellungen bei anderen Firmen
---------------------------------------------------------------------------

---Verfügbarer Bestand im Lager (nicht Regal) aller Flächen
local function lagerbestand(f, item)
    local n = 0
    for _, s in ipairs(F.standorteVon(f)) do n = n + (ox:Search(F.lagerId(f, s), 'count', item) or 0) end
    return n
end

---Angebote anderer Firmen (Artikel mit Firmenpreis), optional gefiltert
function Einkauf.lieferanten(f, q)
    q = Validierung.normName(q or '')
    local l = {}
    for _, x in pairs(F.liste) do
        if x.id ~= f.id then
            for item, a in pairs(x.artikel or {}) do
                if (tonumber(a.b2b) or 0) > 0 then
                    local lab = label(item)
                    if q == '' or Validierung.normName(lab):find(q, 1, true) or Validierung.normName(x.name):find(q, 1, true) then
                        l[#l + 1] = { firma = x.id, firmaName = x.name, branche = F.branche(x).label, item = item, label = lab, preis = a.b2b, lager = lagerbestand(x, item) }
                    end
                end
            end
        end
    end
    table.sort(l, function(a, b) return a.label == b.label and a.preis < b.preis or a.label < b.label end)
    while #l > 60 do l[#l] = nil end
    return l
end

local function bestellung(id)
    local b = MySQL.single.await('SELECT * FROM ds_firmen_bestellungen WHERE id = ?', { tonumber(id) or 0 })
    if b then b.positionen = F.dec(b.positionen) or {} end
    return b
end

local function benachrichtigen(f, recht, text)
    for cid in pairs(F.mitglieder[f.id] or {}) do
        local p = FW.srcVonCid(cid)
        if p and F.darf(p, f, recht) then FW.notify(p, text, 'inform') end
    end
    local p = FW.srcVonCid(f.inhaber)
    if p then FW.notify(p, text, 'inform') end
end

function Einkauf.bestellen(src, f, d)
    local l = F.liste[tonumber(d.lieferant) or 0]
    if not l or l.id == f.id then return false, 'Lieferant nicht gefunden.' end
    local s = Einkauf.lieferflaeche(f, d.standort)
    if not s then return false, 'Wähle die Fläche, an die geliefert wird (ohne Gewerbefläche kein Lager).' end
    if type(d.positionen) ~= 'table' or #d.positionen == 0 then return false, 'Mindestens einen Artikel bestellen.' end
    if #d.positionen > Config.Bestellungen.maxPositionen then return false, ('Höchstens %d Artikel je Bestellung.'):format(Config.Bestellungen.maxPositionen) end
    local pos, summe, doppelt = {}, 0, {}
    for _, p in ipairs(d.positionen) do
        local item = type(p) == 'table' and type(p.item) == 'string' and p.item or nil
        local menge = Validierung.zahl(type(p) == 'table' and p.menge, 1, Config.Bestellungen.maxMenge)
        local a = item and Lager.artikel(l, item)
        if not item or not menge or not a or (tonumber(a.b2b) or 0) <= 0 then return false, ('„%s“ bietet %s nicht an.'):format(l.name, item and label(item) or 'diesen Artikel') end
        if doppelt[item] then return false, 'Jeden Artikel nur einmal aufführen.' end
        doppelt[item] = true
        pos[#pos + 1] = { item = item, label = label(item), menge = menge, preis = a.b2b }
        summe = summe + menge * a.b2b
    end
    local offen = MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_bestellungen WHERE kaeufer = ? AND status IN ('offen', 'angenommen')", { f.id }) or 0
    if offen >= Config.Bestellungen.maxOffen then return false, ('Höchstens %d offene Bestellungen.'):format(Config.Bestellungen.maxOffen) end
    local id = MySQL.insert.await('INSERT INTO ds_firmen_bestellungen (kaeufer, kaeufer_standort, lieferant, positionen, summe, notiz, erstellt_von) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { f.id, s.id, l.id, json.encode(pos), summe, Validierung.text(d.notiz, 1, 200), FW.name(src) })
    local liste = {}
    for _, p in ipairs(pos) do liste[#liste + 1] = ('%dx %s à %s'):format(p.menge, p.label, F.money(p.preis)) end
    FW.mail(l.inhaber, f.name, ('Bestellung #%d über %s'):format(id, F.money(summe)),
        ('„%s“ bestellt bei „%s“:\n\n%s\n\nGesamt: %s\nLieferung an: %s\n\nAnnehmen und liefern im Büro-PC unter Einkauf → Eingehende Bestellungen.'):format(
            f.name, l.name, table.concat(liste, '\n'), F.money(summe), s.name))
    benachrichtigen(l, 'bestellungen.bearbeiten', ('Neue Bestellung #%d von „%s“ (%s).'):format(id, f.name, F.money(summe)))
    Audit.log(f.id, src, 'einkauf.firma', { id = id, kunde = l.name, betrag = summe })
    return true, ('Bestellung #%d an „%s“ gesendet (%s). Bezahlt wird per Rechnung nach der Lieferung.'):format(id, l.name, F.money(summe))
end

function Einkauf.bestellungen(f)
    local function namen(l)
        for _, b in ipairs(l) do
            b.positionen = F.dec(b.positionen) or {}
            local k, li = F.liste[b.kaeufer], F.liste[b.lieferant]
            b.kaeuferName, b.lieferantName = k and k.name or ('Firma #%d'):format(b.kaeufer), li and li.name or ('Firma #%d'):format(b.lieferant)
            local s = F.standorte[b.kaeufer_standort]
            b.ziel = s and s.name or '–'
            if b.status == 'versand' or b.status == 'verloren' then
                local fr = MySQL.single.await('SELECT id, status, spedition, preis FROM ds_firmen_fracht WHERE bestellung = ? ORDER BY id DESC LIMIT 1', { b.id })
                if fr then
                    local sp = F.liste[fr.spedition]
                    b.fracht = { id = fr.id, status = fr.status, preis = fr.preis, spedition = sp and sp.name or ('Firma #%d'):format(fr.spedition) }
                end
            end
        end
        return l
    end
    local felder = 'id, kaeufer, kaeufer_standort, lieferant, positionen, summe, status, rechnung, notiz, erstellt_von, UNIX_TIMESTAMP(erstellt) AS erstellt'
    return {
        ausgehend = namen(MySQL.query.await(('SELECT %s FROM ds_firmen_bestellungen WHERE kaeufer = ? ORDER BY id DESC LIMIT 50'):format(felder), { f.id }) or {}),
        eingehend = namen(MySQL.query.await(('SELECT %s FROM ds_firmen_bestellungen WHERE lieferant = ? ORDER BY id DESC LIMIT 50'):format(felder), { f.id }) or {}),
    }
end

local function statusWechsel(b, von, nach)
    return MySQL.update.await('UPDATE ds_firmen_bestellungen SET status = ? WHERE id = ? AND status = ?', { nach, b.id, von }) == 1
end

function Einkauf.annehmen(src, f, id)
    local b = bestellung(id)
    if not b or b.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not statusWechsel(b, 'offen', 'angenommen') then return false, 'Die Bestellung ist nicht mehr offen.' end
    local k = F.liste[b.kaeufer]
    if k then benachrichtigen(k, 'einkauf.bestellen', ('„%s“ hat Bestellung #%d angenommen.'):format(f.name, b.id)) end
    Audit.log(f.id, src, 'bestellungen.annehmen', { id = b.id, kunde = k and k.name })
    return true, ('Bestellung #%d angenommen.'):format(b.id)
end

function Einkauf.ablehnen(src, f, id)
    local b = bestellung(id)
    if not b or b.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not (statusWechsel(b, 'offen', 'abgelehnt') or statusWechsel(b, 'angenommen', 'abgelehnt')) then return false, 'Die Bestellung ist schon erledigt.' end
    local k = F.liste[b.kaeufer]
    if k then
        benachrichtigen(k, 'einkauf.bestellen', ('„%s“ hat Bestellung #%d abgelehnt.'):format(f.name, b.id))
        FW.mail(k.inhaber, f.name, ('Bestellung #%d abgelehnt'):format(b.id), ('„%s“ kann Bestellung #%d nicht liefern.'):format(f.name, b.id))
    end
    Audit.log(f.id, src, 'bestellungen.ablehnen', { id = b.id, kunde = k and k.name })
    return true, ('Bestellung #%d abgelehnt.'):format(b.id)
end

function Einkauf.stornieren(src, f, id)
    local b = bestellung(id)
    if not b or b.kaeufer ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if not statusWechsel(b, 'offen', 'storniert') then return false, 'Nur offene (noch nicht angenommene) Bestellungen lassen sich stornieren.' end
    local l = F.liste[b.lieferant]
    if l then benachrichtigen(l, 'bestellungen.bearbeiten', ('„%s“ hat Bestellung #%d storniert.'):format(f.name, b.id)) end
    Audit.log(f.id, src, 'einkauf.stornieren', { id = b.id })
    return true, ('Bestellung #%d storniert.'):format(b.id)
end

---Rechnung des Lieferanten an den Käufer (ds_billing), an der Bestellung vermerkt. → Rechnungs-ID oder nil
function Einkauf.rechnungStellen(f, k, b, ausstellerCid, ausstellerName)
    local pos = {}
    for _, p in ipairs(b.positionen) do pos[#pos + 1] = { text = p.label, menge = p.menge, preis = p.preis } end
    local rechnung = exports.ds_billing:CreateBill({ recipient = 'firma:' .. k.id, recipientName = k.name, issuer = ausstellerCid, issuerName = ausstellerName,
        job = F.konto(f), jobLabel = f.name, typ = 'rechnung', amount = b.summe, reason = ('Lieferung zu Bestellung #%d'):format(b.id), firma = f.id, positionen = pos })
    if rechnung then MySQL.update.await('UPDATE ds_firmen_bestellungen SET rechnung = ? WHERE id = ?', { rechnung, b.id }) end
    return rechnung
end

---Firma aufgelöst: offene und angenommene Bestellungen (noch nicht unterwegs) stornieren → Anzahl.
---Bezahlt wird erst bei Lieferung (Rechnung), daher fließt hier kein Geld zurück; Ware „versand“ regelt die Spedition.
function Einkauf.firmaAufgeloest(id)
    local n = 0
    Takt.jeweils('Wartung', MySQL.query.await("SELECT id, kaeufer, lieferant, status FROM ds_firmen_bestellungen WHERE status IN ('offen', 'angenommen') AND (kaeufer = ? OR lieferant = ?)", { id, id }), function(b)
        if not statusWechsel(b, b.status, 'storniert') then return end
        n = n + 1
        local partner = F.liste[b.kaeufer == id and b.lieferant or b.kaeufer]
        if partner then
            benachrichtigen(partner, b.kaeufer == id and 'bestellungen.bearbeiten' or 'einkauf.bestellen', ('Bestellung #%d entfällt – die andere Firma wurde aufgelöst.'):format(b.id))
        end
    end)
    return n
end

Einkauf.bestellung = bestellung
Einkauf.benachrichtigen = benachrichtigen
Einkauf.statusWechsel = statusWechsel

---Ware aus dem eigenen Lager ins Käuferlager, Rechnung an den Käufer. Alles oder nichts.
function Einkauf.liefern(src, f, id, standortId)
    if not FW.started('ds_billing') then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local b = bestellung(id)
    if not b or b.lieferant ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if b.status ~= 'offen' and b.status ~= 'angenommen' then return false, 'Die Bestellung ist schon erledigt.' end
    local k = F.liste[b.kaeufer]
    local ks = k and F.standortDerFirma(k, b.kaeufer_standort)
    if not ks then return false, 'Der Käufer hat diese Fläche nicht mehr – Bestellung ablehnen.' end
    local qs = Einkauf.lieferflaeche(f, standortId)
    if not qs then return false, 'Wähle das Lager, aus dem geliefert wird.' end
    local von, nach = F.lagerId(f, qs), F.lagerId(k, ks)
    for _, p in ipairs(b.positionen) do
        if (ox:Search(von, 'count', p.item) or 0) < p.menge then return false, ('Im Lager %s fehlt: %dx %s.'):format(qs.name, p.menge, p.label) end
        if not ox:CanCarryItem(nach, p.item, p.menge) then return false, ('Im Lager des Käufers ist kein Platz für %s.'):format(p.label) end
    end
    if not statusWechsel(b, b.status, 'geliefert') then return false, 'Die Bestellung wurde inzwischen geändert.' end
    local function zurueck(grund)
        MySQL.update.await('UPDATE ds_firmen_bestellungen SET status = ? WHERE id = ? AND status = ?', { b.status, b.id, 'geliefert' })
        return false, grund
    end
    -- Rechnung zuerst: scheitert die Ware, wird sie storniert
    local rechnung = Einkauf.rechnungStellen(f, k, b, FW.cid(src), FW.name(src))
    if not rechnung then return zurueck('Die Rechnung konnte nicht angelegt werden.') end
    -- Ware bewegen (alles oder nichts)
    local raus, rein = {}, {}
    local fehler
    for _, p in ipairs(b.positionen) do
        if not ox:RemoveItem(von, p.item, p.menge) then fehler = p break end
        raus[#raus + 1] = p
        if not ox:AddItem(nach, p.item, p.menge) then fehler = p break end
        rein[#rein + 1] = p
    end
    if fehler then
        for _, p in ipairs(rein) do ox:RemoveItem(nach, p.item, p.menge) end
        for _, p in ipairs(raus) do ox:AddItem(von, p.item, p.menge) end
        exports.ds_billing:FirmaStornieren(rechnung, f.id, 'System (Lieferung fehlgeschlagen)')
        return zurueck(('Lieferung von %s fehlgeschlagen – nichts wurde bewegt.'):format(fehler.label))
    end
    local ref = ('Bestellung #%d'):format(b.id)
    for _, p in ipairs(b.positionen) do
        Lager.journal(f, qs, p.item, -p.menge, 'lieferung', ref, src)
        Lager.journal(k, ks, p.item, p.menge, 'wareneingang', ref, ('%s (%s)'):format(FW.name(src), f.name))
        Lager.artikelSpeichern(k, p.item, { ek = p.preis })
    end
    benachrichtigen(k, 'einkauf.bestellen', ('„%s“ hat Bestellung #%d geliefert (Lager %s). Rechnung #%d über %s.'):format(f.name, b.id, ks.name, rechnung, F.money(b.summe)))
    FW.mail(k.inhaber, f.name, ('Lieferung zu Bestellung #%d'):format(b.id), ('„%s“ hat Bestellung #%d ins Lager %s geliefert.\n\nRechnung #%d über %s – bezahlen im Büro-PC unter Rechnungen → Eingang.'):format(
        f.name, b.id, ks.name, rechnung, F.money(b.summe)))
    Audit.log(f.id, src, 'bestellungen.liefern', { id = b.id, kunde = k.name, betrag = b.summe })
    Audit.log(k.id, nil, 'einkauf.wareneingang', { id = b.id, kunde = f.name, betrag = b.summe })
    FW.log(('„%s“ liefert Bestellung #%d an „%s“ (%s)'):format(f.name, b.id, k.name, F.money(b.summe)), { source = src })
    return true, ('Bestellung #%d geliefert, Rechnung #%d an „%s“ gestellt.'):format(b.id, rechnung, k.name)
end
