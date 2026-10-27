-- Finanzen: Firmenkonto (Renewed-Banking), Staatskasse, Bezahlen durch Spieler.
-- Jede Bewegung des Firmenkontos läuft über Finanzen.buchen (Journal ds_firmen_buchungen).
Finanzen = {}
local F = Firmen
local bank = exports['Renewed-Banking']

local function bankDa() return FW.started('Renewed-Banking') end

function Finanzen.kontostand(f) return bankDa() and (tonumber(bank:getAccountMoney(F.konto(f))) or 0) or 0 end

function Finanzen.kontoAnlegen(f)
    if not bankDa() then return false end
    if bank:getAccountMoney(F.konto(f)) ~= false then return true end
    local ok, err = pcall(function() bank:CreateJobAccount({ name = F.konto(f), label = f.name }, 0) end)
    if not ok then FW.log(('Firmenkonto für „%s“ konnte nicht angelegt werden: %s'):format(f.name, tostring(err))) end
    return ok
end

---------------------------------------------------------------------------
-- Journal: jede Geldbewegung des Firmenkontos ist eine Buchung (ds_firmen_buchungen).
-- Ablauf: Buchung „offen“ eintragen (Schlüssel eindeutig → keine Doppelbuchung) → Geld bewegen → „ok“/„fehlgeschlagen“.
---------------------------------------------------------------------------

Finanzen.journalDa = {} -- [firmaId] = true, sobald es mindestens eine Buchung gibt

local function status(id, st) MySQL.update.await('UPDATE ds_firmen_buchungen SET status = ? WHERE id = ?', { st, id }) end

---@return integer|nil id, string|nil fehler ('DOPPELT' bei bekanntem Schlüssel)
local function eintragen(f, b, betrag, steuer, st)
    local g = b.gegen or {}
    local akteur, akteurName = b.akteurCid, b.akteurName
    if b.akteur then akteur, akteurName = FW.cid(b.akteur), FW.name(b.akteur) end
    local ok, id = pcall(MySQL.insert.await, [[INSERT INTO ds_firmen_buchungen
        (firma, richtung, betrag, steuer, kategorie, gegen_typ, gegen_id, gegen_name, zweck, schluessel, status, akteur, akteur_name)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]],
        { f.id, b.richtung, betrag, steuer, b.kategorie, g.typ, g.id and tostring(g.id) or nil, g.name and tostring(g.name):sub(1, 100) or nil,
          b.zweck and tostring(b.zweck):sub(1, 160) or nil, b.schluessel, st or 'offen', akteur, akteurName })
    if ok and id then return id end
    if b.schluessel and (MySQL.scalar.await('SELECT COUNT(*) FROM ds_firmen_buchungen WHERE schluessel = ?', { b.schluessel }) or 0) > 0 then return nil, 'DOPPELT' end
    FW.log(('Buchung für „%s“ konnte nicht gespeichert werden: %s'):format(f.name, tostring(id)))
    return nil, 'Buchung konnte nicht gespeichert werden.'
end

local function gutschrift(f, betrag)
    if bank:addAccountMoney(F.konto(f), betrag) then return true end
    Finanzen.kontoAnlegen(f)
    return bank:addAccountMoney(F.konto(f), betrag) == true
end

---Eine Buchung ausführen.
---@param b { firma: table, richtung: 'ein'|'aus', betrag: integer, kategorie: string, zweck?: string, gegen?: { typ: string, id: any, name: string },
---  schluessel?: string, akteur?: integer, akteurCid?: string, akteurName?: string, steuer?: integer, extern?: boolean, vorher?: fun(): boolean, bankTitel?: string }
---  steuer: Umsatzsteuer in „betrag“ enthalten (geht an die Staatskasse). extern: Geld ist schon auf dem Konto (z. B. ds_billing), nur verbuchen.
---  vorher: wird nach dem Eintragen und vor der Kontobewegung aufgerufen (z. B. Spieler zahlt ein); false → Buchung fehlgeschlagen.
---@return boolean ok, string|nil fehler, integer|nil buchungId
function Finanzen.buchen(b)
    local f = b.firma
    local betrag = math.floor(tonumber(b.betrag) or 0)
    if betrag <= 0 then return true end
    if betrag > Config.Finanzen.maxBetrag then return false, 'Betrag zu hoch.' end
    if not Config.Kategorien[b.kategorie] or (b.richtung ~= 'ein' and b.richtung ~= 'aus') then return false, 'Ungültige Buchung.' end
    if not bankDa() then return false, 'Die Bank ist gerade nicht erreichbar.' end
    local steuer = b.richtung == 'ein' and F.clamp(math.floor(tonumber(b.steuer) or 0), 0, betrag) or 0
    local id, err = eintragen(f, b, betrag, steuer)
    if not id then return false, err end
    if b.vorher and not b.vorher() then status(id, 'fehlgeschlagen') return false, 'Zahlung abgelehnt.' end
    local konto, titel = F.konto(f), b.bankTitel or Config.Kategorien[b.kategorie].label
    local gegenName = b.gegen and b.gegen.name or titel
    if b.richtung == 'aus' then
        if not bank:removeAccountMoney(konto, betrag) then
            status(id, 'fehlgeschlagen')
            return false, 'Das Firmenkonto reicht nicht.'
        end
        bank:handleTransaction(konto, titel, betrag, b.zweck or titel, f.name, gegenName, 'withdraw')
    else
        local ok
        if b.extern then ok = steuer == 0 or bank:removeAccountMoney(konto, steuer) == true
        else ok = gutschrift(f, betrag - steuer) end
        if not ok then
            status(id, 'fehlgeschlagen')
            FW.log(('Gutschrift %s an „%s“ fehlgeschlagen (%s)'):format(F.money(betrag), f.name, tostring(b.zweck)))
            return false, 'Gutschrift fehlgeschlagen.'
        end
        if not b.extern then bank:handleTransaction(konto, titel, betrag - steuer, b.zweck or titel, gegenName, f.name, 'deposit') end
        if steuer > 0 then Finanzen.anStaat(steuer, 'Umsatzsteuer', ('%s: %s'):format(f.name, b.zweck or titel), f.name) end
    end
    status(id, 'ok')
    Finanzen.journalDa[f.id] = true
    return true, nil, id
end

---Abgebuchtes Geld zurück aufs Firmenkonto (zweiter Schritt einer Zahlung ist gescheitert)
function Finanzen.zurueck(f, id, betrag)
    if gutschrift(f, betrag) then
        status(id, 'rueckgebucht')
        bank:handleTransaction(F.konto(f), 'Rückbuchung', betrag, ('Rückbuchung zu Buchung #%d'):format(id), 'Bank', f.name, 'deposit')
        return true
    end
    FW.log(('Rückbuchung %s an „%s“ (Buchung #%d) fehlgeschlagen – bitte prüfen'):format(F.money(betrag), f.name, id))
    return false
end

---Firma → Firma (beide Seiten im Journal; scheitert die Gutschrift, wird zurückgebucht)
---@param b { von: table, nach: table, betrag: integer, kategorie: string, kategorieEin?: string, steuerEin?: integer, zweck?: string, schluessel?: string, akteur?: integer }
function Finanzen.umbuchen(b)
    local ok, err, id = Finanzen.buchen({ firma = b.von, richtung = 'aus', betrag = b.betrag, kategorie = b.kategorie, zweck = b.zweck, akteur = b.akteur,
        gegen = { typ = 'firma', id = b.nach.id, name = b.nach.name }, schluessel = b.schluessel and (b.schluessel .. ':aus') })
    if not ok then return false, err end
    if not id then return true end -- Betrag 0
    local ok2 = Finanzen.buchen({ firma = b.nach, richtung = 'ein', betrag = b.betrag, kategorie = b.kategorieEin or b.kategorie, steuer = b.steuerEin, zweck = b.zweck,
        akteur = b.akteur, gegen = { typ = 'firma', id = b.von.id, name = b.von.name }, schluessel = b.schluessel and (b.schluessel .. ':ein') })
    if not ok2 then
        Finanzen.zurueck(b.von, id, b.betrag)
        return false, 'Die Gutschrift beim Empfänger ist fehlgeschlagen – der Betrag wurde zurückgebucht.'
    end
    return true, nil, id
end

---Saldo laut Journal (Einnahmen netto − Ausgaben)
function Finanzen.journalSaldo(f)
    return math.floor(tonumber(MySQL.scalar.await([[SELECT COALESCE(SUM(CASE WHEN richtung = 'ein' THEN betrag - steuer ELSE -betrag END), 0)
        FROM ds_firmen_buchungen WHERE firma = ? AND status = 'ok']], { f.id })) or 0)
end

---Eröffnungsbuchung: Firmen aus der Zeit vor dem Journal starten mit ihrem aktuellen Kontostand (einmalig)
function Finanzen.eroeffnen(f, vorhanden)
    if not bankDa() or Finanzen.journalDa[f.id] then return end
    if vorhanden and vorhanden[f.id] then Finanzen.journalDa[f.id] = true return end
    if bank:getAccountMoney(F.konto(f)) == false then return end
    local stand = Finanzen.kontostand(f)
    -- 0 kann auch „Konto noch nicht geladen“ heißen: dann beim nächsten Start erneut versuchen
    if stand <= 0 then return end
    local id = eintragen(f, { richtung = 'ein', kategorie = 'eroeffnung', zweck = 'Kontostand bei Einführung des Journals', schluessel = ('eroeffnung:%d'):format(f.id),
        akteurName = 'System' }, stand, 0, 'ok')
    if id then Finanzen.journalDa[f.id] = true end
end

---Alle Firmen mit Journal (ein Abfrage beim Start)
function Finanzen.mitJournal()
    local set = {}
    for _, r in ipairs(MySQL.query.await('SELECT DISTINCT firma FROM ds_firmen_buchungen') or {}) do set[r.firma] = true end
    return set
end

---------------------------------------------------------------------------
-- Bisherige Aufrufer (Lohn, Pacht, Einkauf, Gebühren, Startkapital, Auflösung, Verkauf)
---------------------------------------------------------------------------

---Vom Firmenkonto abbuchen (false, wenn das Guthaben nicht reicht)
---@return boolean ok, string|nil fehler, integer|nil buchungId
function Finanzen.abbuchen(f, betrag, titel, text, empfaenger, kategorie, opts)
    opts = opts or {}
    return Finanzen.buchen({ firma = f, richtung = 'aus', betrag = betrag, kategorie = kategorie or 'gebuehr', zweck = text, bankTitel = titel,
        gegen = opts.gegen or { typ = 'extern', name = empfaenger or titel }, akteur = opts.akteur, akteurCid = opts.akteurCid, akteurName = opts.akteurName or 'System',
        schluessel = opts.schluessel })
end

---Aufs Firmenkonto gutschreiben
function Finanzen.gutschreiben(f, betrag, titel, text, von, kategorie, opts)
    opts = opts or {}
    return Finanzen.buchen({ firma = f, richtung = 'ein', betrag = betrag, kategorie = kategorie or 'einzahlung', zweck = text, bankTitel = titel,
        gegen = opts.gegen or { typ = 'extern', name = von or titel }, akteur = opts.akteur, akteurName = opts.akteurName or 'System', schluessel = opts.schluessel })
end

function Finanzen.anStaat(betrag, titel, text, von)
    if betrag <= 0 or not bankDa() then return end
    if bank:getAccountMoney(Config.Staatskonto) == false then pcall(function() bank:CreateJobAccount({ name = Config.Staatskonto, label = 'Staatskasse' }, 0) end) end
    bank:addAccountMoney(Config.Staatskonto, betrag)
    bank:handleTransaction(Config.Staatskonto, titel, betrag, text, von or titel, 'Staatskasse', 'deposit')
end

function Finanzen.steuerVon(brutto) return math.floor(brutto * Config.Umsatzsteuer + 0.5) end

---Einnahme aus einem Verkauf: Umsatzsteuer an die Staatskasse, Rest aufs Firmenkonto
function Finanzen.einnahme(f, brutto, text, von, akteur)
    return Finanzen.buchen({ firma = f, richtung = 'ein', betrag = brutto, steuer = Finanzen.steuerVon(brutto), kategorie = 'verkauf', zweck = text,
        bankTitel = 'Umsatz', gegen = { typ = 'person', name = von }, akteur = akteur, akteurName = not akteur and 'Selbstbedienung' or nil })
end

---Spieler bezahlt: erst Bank, dann Bargeld
function Finanzen.spielerZahlt(src, betrag, grund)
    if betrag <= 0 then return true end
    if FW.geld(src, 'bank') >= betrag then return FW.abziehen(src, 'bank', betrag, grund) end
    if FW.geld(src, 'cash') >= betrag then return FW.abziehen(src, 'cash', betrag, grund) end
    return false
end

---Bezahlen an der Kasse: erst Bargeld, dann Karte
function Finanzen.kasseZahlt(src, betrag, grund)
    if FW.geld(src, 'cash') >= betrag then return FW.abziehen(src, 'cash', betrag, grund), 'bar' end
    if FW.geld(src, 'bank') >= betrag then return FW.abziehen(src, 'bank', betrag, grund), 'Karte' end
    return false
end

---------------------------------------------------------------------------
-- Zugriff auf das Firmenkonto in der Bank: Inhaber + Rollen mit „finanzen.konto“
---------------------------------------------------------------------------

function Finanzen.kontoZugriff(f)
    if not bankDa() then return end
    f.daten.bank = f.daten.bank or {}
    local berechtigt = { [f.inhaber] = true }
    for cid, m in pairs(F.mitglieder[f.id] or {}) do
        if RechteLib.hat(F.rollen[f.id] and F.rollen[f.id][m.rolle], 'finanzen.konto') then berechtigt[cid] = true end
    end
    local geaendert = false
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = FW.cid(src)
        if cid then
            if berechtigt[cid] and not f.daten.bank[cid] then
                bank:addAccountMember(F.konto(f), cid) -- Renewed-Banking erwartet die citizenid, nicht die Server-ID
                f.daten.bank[cid] = true
                geaendert = true
            elseif not berechtigt[cid] and f.daten.bank[cid] then
                bank:removeAccountMember(F.konto(f), cid)
                f.daten.bank[cid] = nil
                geaendert = true
            end
        end
    end
    if geaendert then F.speichern(f) end
end

function Finanzen.kontoZugriffEntziehen(f)
    if not bankDa() then return end
    f.daten.bank = f.daten.bank or {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = FW.cid(src)
        if cid and f.daten.bank[cid] then bank:removeAccountMember(F.konto(f), cid) end
    end
end
