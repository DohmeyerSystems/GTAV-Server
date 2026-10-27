-- Aufträge (Statusmaschine shared/status.lua, Verlauf) und Rechnungen über ds_billing (Ausgang, Eingang, Zahlungseingang).
Auftraege = {}
Rechnungen = {}
local F = Firmen
local API = F.API
local SA = Status.Auftrag

local function auftrag(f, id)
    id = tonumber(id)
    return id and MySQL.single.await('SELECT * FROM ds_firmen_auftraege WHERE id = ? AND firma = ?', { id, f.id }) or nil
end

local function verlauf(id, von, nach, wer, notiz)
    MySQL.insert.await('INSERT INTO ds_firmen_auftraege_verlauf (auftrag, von, nach, akteur_name, notiz) VALUES (?, ?, ?, ?, ?)',
        { id, von, nach, tostring(wer):sub(1, 100), notiz and tostring(notiz):sub(1, 300) or nil })
end

---Status atomar wechseln (nur wenn er noch „von“ ist)
local function wechseln(a, nach, wer, notiz)
    if MySQL.update.await('UPDATE ds_firmen_auftraege SET status = ? WHERE id = ? AND status = ?', { nach, a.id, a.status }) ~= 1 then return false end
    verlauf(a.id, a.status, nach, wer, notiz)
    return true
end

---Vom System ausgelöster Wechsel (Rechnung gestellt/storniert/bezahlt)
function Auftraege.system(firmaId, id, nach, notiz)
    local a = MySQL.single.await('SELECT * FROM ds_firmen_auftraege WHERE id = ? AND firma = ?', { tonumber(id), tonumber(firmaId) })
    if not a or not Status.pruefen(SA, a.status, nach, true) then return false end
    return wechseln(a, nach, 'System', notiz)
end

function Auftraege.anlegen(src, f, d)
    local titel = Validierung.text(d.titel, 3, 80)
    if not titel then return false, 'Titel (3–80 Zeichen) angeben.' end
    local k = d.kontakt and Kunden.kontakt(f, d.kontakt) or nil
    if d.kontakt and not k then return false, 'Kunde nicht gefunden.' end
    local pos, summe = nil, 0
    if type(d.positionen) == 'table' and #d.positionen > 0 then
        pos, summe = Status.positionen(d.positionen, Config.Angebote.maxPositionen)
        if not pos then return false, summe end
    end
    local offen = MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_auftraege WHERE firma = ? AND status NOT IN ('bezahlt', 'storniert')", { f.id }) or 0
    if offen >= Config.Auftraege.maxOffen then return false, ('Höchstens %d offene Aufträge.'):format(Config.Auftraege.maxOffen) end
    local tage = Validierung.zahl(d.faelligTage, 0, 60)
    local id = MySQL.insert.await([[INSERT INTO ds_firmen_auftraege (firma, kontakt, angebot, titel, beschreibung, positionen, summe, faellig, erstellt_von)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)]], { f.id, k and k.id, tonumber(d.angebot), titel, Validierung.text(d.beschreibung, 1, 500),
        pos and json.encode(pos) or nil, summe, tage and tage > 0 and (os.time() + tage * 86400) or nil, FW.name(src) })
    verlauf(id, nil, 'offen', FW.name(src), d.angebot and ('aus Angebot #%d'):format(d.angebot) or nil)
    Audit.log(f.id, src, 'auftraege.anlegen', { id = id, name = titel, betrag = summe })
    return true, ('Auftrag #%d angelegt.'):format(id), id
end

local function personen(f)
    local l = { { cid = f.inhaber, name = f.inhaberName } }
    for _, m in ipairs(Personal.liste(f)) do l[#l + 1] = { cid = m.cid, name = m.name } end
    return l
end

API['auftraege.liste'] = { fn = function(src, f, d)
    local cid = FW.cid(src)
    local alle = F.modus(src, f, false) == 'buero' and F.darf(src, f, 'auftraege.ansehen')
    local nurAktiv = d.alle ~= true
    local sql = [[SELECT a.id, a.kontakt, k.name AS kunde, k.telefon, a.angebot, a.titel, a.beschreibung, a.positionen, a.summe, a.status, a.zugewiesen, a.zugewiesen_name,
        a.faellig, a.rechnung, a.erstellt_von, UNIX_TIMESTAMP(a.erstellt) AS erstellt, UNIX_TIMESTAMP(a.geaendert) AS geaendert
        FROM ds_firmen_auftraege a LEFT JOIN ds_firmen_kontakte k ON k.id = a.kontakt WHERE a.firma = ?]]
    local p = { f.id }
    if not alle then sql = sql .. ' AND a.zugewiesen = ?' p[#p + 1] = cid end
    if nurAktiv then sql = sql .. " AND a.status NOT IN ('bezahlt', 'storniert')" end
    local l = MySQL.query.await(sql .. ' ORDER BY a.id DESC LIMIT 150', p) or {}
    for _, a in ipairs(l) do
        a.positionen = F.dec(a.positionen) or {}
        a.moeglich = Status.moeglich(SA, a.status)
        a.meiner = a.zugewiesen == cid
    end
    return true, { auftraege = l, alle = alle, labels = SA.labels, personen = alle and F.darf(src, f, 'auftraege.zuweisen') and personen(f) or nil }
end }

API['auftraege.verlauf'] = { fn = function(src, f, d)
    local a = auftrag(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if a.zugewiesen ~= FW.cid(src) and not F.darf(src, f, 'auftraege.ansehen') then return false, 'KEIN_RECHT' end
    return true, MySQL.query.await('SELECT von, nach, akteur_name, notiz, UNIX_TIMESTAMP(zeit) AS zeit FROM ds_firmen_auftraege_verlauf WHERE auftrag = ? ORDER BY id DESC LIMIT 50', { a.id }) or {}
end }

API['auftraege.speichern'] = { recht = 'auftraege.erstellen', modus = 'buero', fn = function(src, f, d)
    if not d.id then return Auftraege.anlegen(src, f, d) end
    local a = auftrag(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if not ({ offen = 1, in_arbeit = 1, wartet_material = 1, wartet_freigabe = 1 })[a.status] then return false, 'Abgenommene oder abgerechnete Aufträge lassen sich nicht mehr ändern.' end
    local titel = Validierung.text(d.titel, 3, 80)
    if not titel then return false, 'Titel (3–80 Zeichen) angeben.' end
    local k = d.kontakt and Kunden.kontakt(f, d.kontakt) or nil
    if d.kontakt and not k then return false, 'Kunde nicht gefunden.' end
    local pos, summe = nil, 0
    if type(d.positionen) == 'table' and #d.positionen > 0 then
        pos, summe = Status.positionen(d.positionen, Config.Angebote.maxPositionen)
        if not pos then return false, summe end
    end
    local tage = Validierung.zahl(d.faelligTage, 0, 60)
    MySQL.update.await('UPDATE ds_firmen_auftraege SET kontakt = ?, titel = ?, beschreibung = ?, positionen = ?, summe = ?, faellig = ? WHERE id = ? AND status = ?',
        { k and k.id, titel, Validierung.text(d.beschreibung, 1, 500), pos and json.encode(pos) or nil, summe,
          tage and tage > 0 and (os.time() + tage * 86400) or a.faellig, a.id, a.status })
    Audit.log(f.id, src, 'auftraege.bearbeiten', { id = a.id, name = titel })
    return true, 'Auftrag gespeichert.'
end }

API['auftraege.zuweisen'] = { recht = 'auftraege.zuweisen', fn = function(src, f, d)
    local a = auftrag(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if not SA.aktiv[a.status] then return false, 'Der Auftrag ist erledigt.' end
    local cid = d.cid and d.cid ~= '' and tostring(d.cid) or nil
    local name
    if cid then
        if not F.istMitglied(cid, f) then return false, 'Die Person gehört nicht zur Firma.' end
        name = cid == f.inhaber and f.inhaberName or F.mitglieder[f.id][cid].name
    end
    MySQL.update.await('UPDATE ds_firmen_auftraege SET zugewiesen = ?, zugewiesen_name = ? WHERE id = ?', { cid, name, a.id })
    verlauf(a.id, a.status, a.status, FW.name(src), name and ('zugewiesen an %s'):format(name) or 'Zuweisung entfernt')
    if cid and cid ~= FW.cid(src) then
        local p = FW.srcVonCid(cid)
        if p then FW.notify(p, ('„%s“: Auftrag #%d „%s“ wurde dir zugewiesen.'):format(f.name, a.id, a.titel), 'inform') end
    end
    Audit.log(f.id, src, 'auftraege.zuweisen', { id = a.id, name = name or '–' })
    return true, name and ('Auftrag an %s zugewiesen.'):format(name) or 'Zuweisung entfernt.'
end }

API['auftraege.status'] = { fn = function(src, f, d)
    local a = auftrag(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    local regel, err = Status.pruefen(SA, a.status, d.status)
    if not regel then return false, err end
    local meiner = a.zugewiesen == FW.cid(src)
    if regel.recht then
        if not F.darf(src, f, regel.recht) then return false, 'KEIN_RECHT' end
    elseif not ((meiner and F.darf(src, f, 'auftraege.bearbeiten')) or F.darf(src, f, 'auftraege.zuweisen')) then
        return false, meiner and 'KEIN_RECHT' or 'Nur eigene Aufträge (fremde mit dem Recht „zuweisen“).'
    end
    local notiz = Validierung.text(d.notiz, 1, 300)
    if not wechseln(a, d.status, FW.name(src), notiz) then return false, 'Der Auftrag wurde inzwischen geändert.' end
    Audit.log(f.id, src, 'auftraege.status', { id = a.id, name = a.titel, zu = SA.labels[d.status] })
    return true, ('Auftrag #%d: %s'):format(a.id, SA.labels[d.status])
end }

API['auftraege.notiz'] = { fn = function(src, f, d)
    local a = auftrag(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if not ((a.zugewiesen == FW.cid(src) and F.darf(src, f, 'auftraege.bearbeiten')) or F.darf(src, f, 'auftraege.zuweisen')) then return false, 'KEIN_RECHT' end
    local notiz = Validierung.text(d.notiz, 2, 300)
    if not notiz then return false, 'Notiz (2–300 Zeichen) angeben.' end
    verlauf(a.id, a.status, a.status, FW.name(src), notiz)
    return true, 'Notiz gespeichert.'
end }

---------------------------------------------------------------------------
-- Rechnungen (ds_billing): Ausgang an Personen/Firmen, Eingang von Firmen
---------------------------------------------------------------------------

local function billing() return FW.started('ds_billing') end

API['rechnungen.liste'] = { recht = 'rechnungen.ansehen', modus = 'buero', fn = function(_, f)
    if not billing() then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local r = exports.ds_billing:FirmaRechnungen(f.id, 100) or {}
    for _, b in ipairs(r.ausgang or {}) do b.positionen = F.dec(b.positionen) end
    for _, b in ipairs(r.eingang or {}) do b.positionen = F.dec(b.positionen) end
    return true, { ausgang = r.ausgang or {}, eingang = r.eingang or {}, steuer = Config.Umsatzsteuer }
end }

-- Rechnung stellen: frei (Positionen) oder zu einem abgeschlossenen Auftrag. Auch per Tablet (vor Ort beim Kunden).
API['rechnungen.erstellen'] = { recht = 'rechnungen.erstellen', schwer = true, fn = function(src, f, d)
    if not billing() then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local a
    if d.auftrag then
        a = auftrag(f, d.auftrag)
        if not a then return false, 'Auftrag nicht gefunden.' end
        if a.status ~= 'abgeschlossen' then return false, 'Rechnungen gibt es erst für abgeschlossene Aufträge.' end
    end
    local k = Kunden.kontakt(f, d.kontakt or (a and a.kontakt))
    if not k then return false, 'Kunden auswählen (aus der Kundenliste).' end
    local roh = type(d.positionen) == 'table' and #d.positionen > 0 and d.positionen or (a and F.dec(a.positionen)) or nil
    local pos, summe = Status.positionen(roh, Config.Angebote.maxPositionen)
    if not pos then return false, summe end
    local grund = Validierung.text(d.grund, 3, 200) or (a and a.titel) or nil
    if not grund then return false, 'Betreff (3–200 Zeichen) angeben.' end
    local empfaenger, empfName = k.ref, k.name
    if k.typ == 'firma' then
        local z = F.liste[tonumber(k.ref) or 0]
        if not z or z.id == f.id then return false, 'Die Firma gibt es nicht mehr.' end
        empfaenger, empfName = 'firma:' .. z.id, z.name
    end
    local offen = 0
    for _, b in ipairs((exports.ds_billing:FirmaRechnungen(f.id, 200) or {}).ausgang or {}) do
        if b.status == 'offen' and b.empfaenger == empfaenger then offen = offen + 1 end
    end
    if offen >= Config.Rechnungen.maxOffenProEmpfaenger then return false, 'Dieser Kunde hat schon zu viele offene Rechnungen von euch.' end
    if a and not wechseln(a, 'abgerechnet', FW.name(src), 'Rechnung wird gestellt') then return false, 'Der Auftrag wurde inzwischen geändert.' end
    local id = exports.ds_billing:CreateBill({ recipient = empfaenger, recipientName = empfName, issuer = FW.cid(src), issuerName = FW.name(src),
        job = F.konto(f), jobLabel = f.name, typ = 'rechnung', amount = summe, reason = grund, firma = f.id, auftrag = a and a.id, positionen = pos })
    if not id then
        if a then Auftraege.system(f.id, a.id, 'abgeschlossen', 'Rechnung fehlgeschlagen') end
        return false, 'Die Rechnung konnte nicht angelegt werden.'
    end
    if a then
        MySQL.update.await('UPDATE ds_firmen_auftraege SET rechnung = ? WHERE id = ?', { id, a.id })
        verlauf(a.id, 'abgerechnet', 'abgerechnet', FW.name(src), ('Rechnung #%d über %s'):format(id, F.money(summe)))
    end
    if k.typ == 'firma' then
        local z = F.liste[tonumber(k.ref)]
        FW.mail(z.inhaber, f.name, ('Rechnung #%d über %s'):format(id, F.money(summe)),
            ('„%s“ hat „%s“ eine Rechnung gestellt.\n\n%s\n\nGesamt: %s\nBetreff: %s\n\nBezahlen im Büro-PC unter Rechnungen → Eingang.'):format(
                f.name, z.name, Kunden.positionenText(pos), F.money(summe), grund))
    end
    Audit.log(f.id, src, 'rechnungen.erstellen', { id = id, kunde = empfName, betrag = summe })
    FW.log(('„%s“ stellt Rechnung #%d über %s an %s'):format(f.name, id, F.money(summe), empfName), { source = src })
    return true, ('Rechnung #%d über %s an %s gestellt.'):format(id, F.money(summe), empfName)
end }

API['rechnungen.stornieren'] = { recht = 'rechnungen.stornieren', modus = 'buero', fn = function(src, f, d)
    if not billing() then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local bill = exports.ds_billing:FirmaStornieren(d.id, f.id, FW.name(src))
    if not bill then return false, 'Rechnung nicht gefunden oder schon erledigt.' end
    if bill.auftrag then Auftraege.system(f.id, bill.auftrag, 'abgeschlossen', ('Rechnung #%d storniert'):format(bill.id)) end
    Audit.log(f.id, src, 'rechnungen.stornieren', { id = bill.id, kunde = bill.empfaenger_name, betrag = bill.betrag })
    return true, ('Rechnung #%d storniert.'):format(bill.id)
end }

-- Eingangsrechnung (von einer anderen Firma) vom Firmenkonto bezahlen
API['rechnungen.bezahlen'] = { recht = 'rechnungen.bezahlen', modus = 'buero', schwer = true, fn = function(src, f, d)
    if not billing() then return false, 'Das Rechnungssystem ist nicht gestartet.' end
    local vorab = exports.ds_billing:Rechnung(d.id)
    if not vorab or vorab.empfaenger ~= 'firma:' .. f.id or vorab.status ~= 'offen' then return false, 'Rechnung nicht gefunden oder schon erledigt.' end
    local ziel = F.liste[tonumber(vorab.firma) or 0]
    if not ziel then return false, 'Die ausstellende Firma gibt es nicht mehr.' end
    return Buchhaltung.zahlung(src, f, vorab.betrag, function()
        if Finanzen.kontostand(f) < vorab.betrag then return false, 'Das Firmenkonto reicht nicht.' end
        local bill = exports.ds_billing:FirmaErledigen(vorab.id, f.id, ('%s (%s)'):format(FW.name(src), f.name))
        if not bill then return false, 'Rechnung wurde inzwischen erledigt.' end
        local ok, err = Finanzen.umbuchen({ von = f, nach = ziel, betrag = bill.betrag, kategorie = 'eingangsrechnung', kategorieEin = 'rechnung',
            steuerEin = Finanzen.steuerVon(bill.betrag), zweck = ('Rechnung #%d: %s'):format(bill.id, bill.grund), schluessel = ('rechnung:%d'):format(bill.id), akteur = src })
        if not ok then
            exports.ds_billing:FirmaZuruecksetzen(bill.id)
            return false, err == 'DOPPELT' and 'Diese Rechnung wurde schon bezahlt.' or err
        end
        if bill.auftrag then Auftraege.system(ziel.id, bill.auftrag, 'bezahlt', ('Rechnung #%d bezahlt von %s'):format(bill.id, f.name)) end
        local p = FW.srcVonCid(bill.aussteller)
        if p then FW.notify(p, ('Rechnung #%d über %s wurde von „%s“ bezahlt.'):format(bill.id, F.money(bill.betrag), f.name), 'success') end
        Audit.log(f.id, src, 'rechnungen.bezahlen', { id = bill.id, kunde = ziel.name, betrag = bill.betrag })
        Audit.log(ziel.id, nil, 'rechnungen.eingang', { id = bill.id, kunde = f.name, betrag = bill.betrag })
        return true, ('Rechnung #%d an „%s“ bezahlt.'):format(bill.id, ziel.name)
    end)
end }

---Von ds_billing aufgerufen, wenn eine Person eine Firmenrechnung bezahlt hat (Geld ist beim Spieler schon abgezogen).
---true = verbucht (Journal, Umsatzsteuer, Auftrag „bezahlt“); false = ds_billing schreibt selbst aufs Konto gut.
function Rechnungen.bezahlt(bill, zahler)
    local f = type(bill) == 'table' and F.liste[tonumber(bill.firma) or 0]
    if not f then return false end
    local ok, err = Finanzen.buchen({ firma = f, richtung = 'ein', betrag = bill.betrag, steuer = Finanzen.steuerVon(bill.betrag), kategorie = 'rechnung',
        zweck = ('Rechnung #%d: %s'):format(bill.id, tostring(bill.grund)), bankTitel = ('Rechnung #%d'):format(bill.id),
        gegen = { typ = 'person', id = bill.empfaenger, name = zahler or bill.empfaenger_name }, schluessel = ('rechnung:%d'):format(bill.id), akteurName = 'Zahlungseingang' })
    if not ok and err ~= 'DOPPELT' then return false end
    if bill.auftrag then Auftraege.system(f.id, bill.auftrag, 'bezahlt', ('Rechnung #%d bezahlt'):format(bill.id)) end
    if type(bill.empfaenger) == 'string' and bill.empfaenger:sub(1, 6) ~= 'firma:' then Bewertungen.anlass(bill.empfaenger, f, 'Rechnung bezahlt') end
    Audit.log(f.id, nil, 'rechnungen.eingang', { id = bill.id, kunde = zahler or bill.empfaenger_name, betrag = bill.betrag })
    return true
end
