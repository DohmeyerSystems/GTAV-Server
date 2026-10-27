-- Kunden/Lieferanten (ds_firmen_kontakte) und Angebote (ds_firmen_angebote).
Kunden = {}
local F = Firmen
local API = F.API

local function bool(v) return v == true or v == 1 end

---Aktiver Kontakt dieser Firma
function Kunden.kontakt(f, id)
    id = tonumber(id)
    if not id then return nil end
    return MySQL.single.await("SELECT * FROM ds_firmen_kontakte WHERE id = ? AND firma = ? AND status = 'aktiv'", { id, f.id })
end

---citizenid, an die Mails für diesen Kontakt gehen (Person selbst bzw. Inhaber der Firma)
function Kunden.mailAn(k)
    if k.typ == 'person' then return k.ref end
    local z = F.liste[tonumber(k.ref) or 0]
    return z and z.inhaber or nil
end

local function anlegen(src, f, typ, ref, name, telefon, d)
    local vorhanden = MySQL.single.await('SELECT id, status FROM ds_firmen_kontakte WHERE firma = ? AND typ = ? AND ref = ?', { f.id, typ, ref })
    local kunde, lieferant = d.lieferant == true and d.kunde ~= true and 0 or 1, d.lieferant == true and 1 or 0
    local notiz = Validierung.text(d.notiz, 1, 300)
    if vorhanden then
        if vorhanden.status == 'aktiv' then return false, 'Diesen Kontakt gibt es schon.' end
        MySQL.update.await("UPDATE ds_firmen_kontakte SET status = 'aktiv', name = ?, telefon = COALESCE(?, telefon), kunde = ?, lieferant = ? WHERE id = ?",
            { name, telefon, kunde, lieferant, vorhanden.id })
    else
        MySQL.insert.await('INSERT INTO ds_firmen_kontakte (firma, typ, ref, name, telefon, notiz, kunde, lieferant) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { f.id, typ, ref, name, telefon, notiz, kunde, lieferant })
    end
    Audit.log(f.id, src, 'kunden.anlegen', { name = name, typ = typ })
    return true, ('%s gespeichert.'):format(name)
end

API['kontakte.liste'] = { recht = 'kunden.ansehen', fn = function(_, f)
    local l = MySQL.query.await([[SELECT id, typ, ref, name, telefon, notiz, kunde, lieferant, UNIX_TIMESTAMP(erstellt) AS erstellt
        FROM ds_firmen_kontakte WHERE firma = ? AND status = 'aktiv' ORDER BY name]], { f.id }) or {}
    for _, k in ipairs(l) do
        k.kunde, k.lieferant = bool(k.kunde), bool(k.lieferant)
        if k.typ == 'firma' then k.aktiv = F.liste[tonumber(k.ref) or 0] ~= nil end
    end
    return true, l
end }

-- Person, die neben einem steht (stimmt der Speicherung von Name und Nummer zu)
API['kontakte.person'] = { recht = 'kunden.verwalten', schwer = true, fn = function(src, f, d)
    local ziel = tonumber(d.ziel)
    if not ziel or ziel == src or not FW.spieler(ziel) then return false, 'Person nicht gefunden.' end
    if #(FW.pos(src) - FW.pos(ziel)) > 5.0 then return false, 'Die Person muss neben dir stehen.' end
    if not F.zustimmung(ziel, ('„%s“ möchte dich als Kontakt speichern (Name und Handynummer). Einverstanden?'):format(f.name)) then return false, 'Abgelehnt.' end
    return anlegen(src, f, 'person', FW.cid(ziel), FW.name(ziel), FW.telefon(ziel), d)
end }

-- Andere Firma (Suche nach Name)
API['kontakte.firmensuche'] = { recht = 'kunden.verwalten', fn = function(_, f, d)
    local q = Validierung.normName(tostring(d.q or ''))
    local l = {}
    if #q < 2 then return true, l end
    for _, x in pairs(F.liste) do
        if x.id ~= f.id and Validierung.normName(x.name):find(q, 1, true) then
            l[#l + 1] = { id = x.id, name = x.name, branche = F.branche(x).label }
            if #l >= 10 then break end
        end
    end
    table.sort(l, function(a, b) return a.name < b.name end)
    return true, l
end }

API['kontakte.firma'] = { recht = 'kunden.verwalten', fn = function(src, f, d)
    local z = F.liste[tonumber(d.firma) or 0]
    if not z or z.id == f.id then return false, 'Firma nicht gefunden.' end
    return anlegen(src, f, 'firma', tostring(z.id), z.name, nil, d)
end }

API['kontakte.speichern'] = { recht = 'kunden.verwalten', fn = function(src, f, d)
    local k = Kunden.kontakt(f, d.id)
    if not k then return false, 'NICHT_GEFUNDEN' end
    local tel = d.telefon and Validierung.text(d.telefon, 3, 20) or nil
    if tel and not tel:match('^[%d%s%+%-/]+$') then return false, 'Telefonnummer: nur Ziffern, Leerzeichen, + - /' end
    local kunde, lieferant = d.kunde == true, d.lieferant == true
    if not kunde and not lieferant then kunde = true end
    MySQL.update.await('UPDATE ds_firmen_kontakte SET notiz = ?, telefon = ?, kunde = ?, lieferant = ? WHERE id = ?',
        { Validierung.text(d.notiz, 1, 300), tel, kunde and 1 or 0, lieferant and 1 or 0, k.id })
    Audit.log(f.id, src, 'kunden.bearbeiten', { name = k.name })
    return true, 'Kontakt gespeichert.'
end }

API['kontakte.archivieren'] = { recht = 'kunden.verwalten', fn = function(src, f, d)
    local k = Kunden.kontakt(f, d.id)
    if not k then return false, 'NICHT_GEFUNDEN' end
    MySQL.update.await("UPDATE ds_firmen_kontakte SET status = 'archiviert' WHERE id = ?", { k.id })
    Audit.log(f.id, src, 'kunden.archivieren', { name = k.name })
    return true, ('%s entfernt.'):format(k.name)
end }

---------------------------------------------------------------------------
-- Angebote
---------------------------------------------------------------------------

local function angebot(f, id)
    id = tonumber(id)
    return id and MySQL.single.await('SELECT * FROM ds_firmen_angebote WHERE id = ? AND firma = ?', { id, f.id }) or nil
end

local function darfAngebote(src, f) return F.darf(src, f, 'angebote.erstellen') or F.darf(src, f, 'angebote.freigeben') end

local function positionenText(pos)
    local z = {}
    for _, p in ipairs(pos) do z[#z + 1] = ('%dx %s à %s = %s'):format(p.menge, p.text, F.money(p.preis), F.money(p.menge * p.preis)) end
    return table.concat(z, '\n')
end
Kunden.positionenText = positionenText

API['angebote.liste'] = { modus = 'buero', fn = function(src, f)
    if not darfAngebote(src, f) then return false, 'KEIN_RECHT' end
    MySQL.update.await("UPDATE ds_firmen_angebote SET status = 'abgelaufen' WHERE firma = ? AND status = 'gesendet' AND gueltig_bis < ?", { f.id, os.time() })
    local l = MySQL.query.await([[SELECT a.id, a.kontakt, k.name AS kunde, a.titel, a.positionen, a.summe, a.status, a.gueltig_bis, a.auftrag, a.erstellt_von,
        UNIX_TIMESTAMP(a.erstellt) AS erstellt FROM ds_firmen_angebote a LEFT JOIN ds_firmen_kontakte k ON k.id = a.kontakt
        WHERE a.firma = ? ORDER BY a.id DESC LIMIT 100]], { f.id }) or {}
    for _, a in ipairs(l) do a.positionen = F.dec(a.positionen) or {} end
    return true, { angebote = l, steuer = Config.Umsatzsteuer, maxPositionen = Config.Angebote.maxPositionen, gueltigTage = Config.Angebote.gueltigTage }
end }

API['angebote.speichern'] = { recht = 'angebote.erstellen', modus = 'buero', fn = function(src, f, d)
    local k = Kunden.kontakt(f, d.kontakt)
    if not k then return false, 'Kunden auswählen.' end
    local titel = Validierung.text(d.titel, 3, 80)
    if not titel then return false, 'Titel (3–80 Zeichen) angeben.' end
    local pos, summe = Status.positionen(d.positionen, Config.Angebote.maxPositionen)
    if not pos then return false, summe end
    local id = tonumber(d.id)
    if id then
        local a = angebot(f, id)
        if not a then return false, 'NICHT_GEFUNDEN' end
        if a.status ~= 'entwurf' then return false, 'Nur Entwürfe lassen sich ändern.' end
        MySQL.update.await("UPDATE ds_firmen_angebote SET kontakt = ?, titel = ?, positionen = ?, summe = ? WHERE id = ? AND status = 'entwurf'",
            { k.id, titel, json.encode(pos), summe, id })
    else
        id = MySQL.insert.await('INSERT INTO ds_firmen_angebote (firma, kontakt, titel, positionen, summe, erstellt_von) VALUES (?, ?, ?, ?, ?, ?)',
            { f.id, k.id, titel, json.encode(pos), summe, FW.name(src) })
    end
    Audit.log(f.id, src, 'angebote.speichern', { id = id, name = titel, betrag = summe })
    return true, ('Angebot #%d gespeichert (%s).'):format(id, F.money(summe))
end }

API['angebote.loeschen'] = { recht = 'angebote.erstellen', modus = 'buero', fn = function(src, f, d)
    local a = angebot(f, d.id)
    if not a or a.status ~= 'entwurf' then return false, 'Nur Entwürfe lassen sich löschen.' end
    MySQL.query.await("DELETE FROM ds_firmen_angebote WHERE id = ? AND firma = ? AND status = 'entwurf'", { a.id, f.id })
    Audit.log(f.id, src, 'angebote.loeschen', { id = a.id, name = a.titel })
    return true, 'Entwurf gelöscht.'
end }

API['angebote.senden'] = { recht = 'angebote.erstellen', modus = 'buero', fn = function(src, f, d)
    local a = angebot(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if not Status.pruefen(Status.Angebot, a.status, 'gesendet') then return false, 'Nur Entwürfe lassen sich senden.' end
    local k = Kunden.kontakt(f, a.kontakt)
    if not k then return false, 'Den Kunden gibt es nicht mehr.' end
    local tage = Validierung.zahl(d.tage or Config.Angebote.gueltigTage, 1, Config.Angebote.maxGueltigTage) or Config.Angebote.gueltigTage
    local bis = os.time() + tage * 86400
    if MySQL.update.await("UPDATE ds_firmen_angebote SET status = 'gesendet', gueltig_bis = ? WHERE id = ? AND status = 'entwurf'", { bis, a.id }) ~= 1 then
        return false, 'Das Angebot wurde inzwischen geändert.'
    end
    local pos = F.dec(a.positionen) or {}
    FW.mail(Kunden.mailAn(k), f.name, ('Angebot #%d: %s'):format(a.id, a.titel),
        ('Guten Tag %s,\n\nvielen Dank für Ihre Anfrage. Wir bieten Ihnen an:\n\n%s\n\nGesamt: %s (inkl. %d %% USt.)\nGültig bis: %s\n\nBitte geben Sie uns Bescheid, ob Sie das Angebot annehmen.\n\nMit freundlichen Grüßen\n%s, %s')
        :format(k.name, positionenText(pos), F.money(a.summe), math.floor(Config.Umsatzsteuer * 100 + 0.5), os.date('%d.%m.%Y', bis), FW.name(src), f.name))
    Audit.log(f.id, src, 'angebote.senden', { id = a.id, name = a.titel, kunde = k.name, betrag = a.summe })
    return true, ('Angebot #%d an %s gesendet.'):format(a.id, k.name)
end }

-- Kunde hat zu- oder abgesagt (erfasst vom Personal); bei Annahme optional gleich einen Auftrag anlegen
API['angebote.status'] = { recht = 'angebote.freigeben', modus = 'buero', fn = function(src, f, d)
    local a = angebot(f, d.id)
    if not a then return false, 'NICHT_GEFUNDEN' end
    if a.status == 'gesendet' and a.gueltig_bis < os.time() then return false, 'Das Angebot ist abgelaufen.' end
    local _, err = Status.pruefen(Status.Angebot, a.status, d.status)
    if err then return false, err end
    if MySQL.update.await('UPDATE ds_firmen_angebote SET status = ? WHERE id = ? AND status = ?', { d.status, a.id, a.status }) ~= 1 then
        return false, 'Das Angebot wurde inzwischen geändert.'
    end
    Audit.log(f.id, src, 'angebote.' .. d.status, { id = a.id, name = a.titel, betrag = a.summe })
    if d.status == 'angenommen' and d.auftrag == true then
        if not F.darf(src, f, 'auftraege.erstellen') then return true, 'Angebot angenommen. (Auftrag anlegen: dafür fehlt dir das Recht.)' end
        local ok, msg, aid = Auftraege.anlegen(src, f, { kontakt = a.kontakt, titel = a.titel, positionen = F.dec(a.positionen), angebot = a.id })
        if ok then MySQL.update.await('UPDATE ds_firmen_angebote SET auftrag = ? WHERE id = ?', { aid, a.id }) end
        return true, ok and ('Angebot angenommen – Auftrag #%d angelegt.'):format(aid) or ('Angebot angenommen. Auftrag: %s'):format(msg)
    end
    return true, d.status == 'angenommen' and 'Angebot angenommen.' or 'Angebot abgelehnt.'
end }
