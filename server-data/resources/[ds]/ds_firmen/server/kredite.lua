-- Kredite (Phase 7): Die Staatsbank verleiht Geld aus der Staatskasse an Firmen (Büro-PC) und Personen (Bankschalter).
-- Wöchentliche Rate (Tilgung + Zins) zurück an die Staatskasse; bei Verzug Mahnstufen, Verzugszins, Pfändung,
-- bei Firmen zuletzt Insolvenz. Große Kredite prüft das Team (/kredite).
Kredite = {}
local F = Firmen
local K = Config.Kredite
local bank = exports['Renewed-Banking']
local API = F.API
local WOCHE = 7 * 86400

local function staatStand() return tonumber(bank:getAccountMoney(Config.Staatskonto)) or 0 end

local function ausStaat(betrag, text)
    if not FW.started('Renewed-Banking') or staatStand() < betrag then return false end
    if not bank:removeAccountMoney(Config.Staatskonto, betrag) then return false end
    bank:handleTransaction(Config.Staatskonto, 'Kredit', betrag, text, 'Staatskasse', 'Staatsbank', 'withdraw')
    return true
end

---Zins, Gesamtbetrag und Wochenrate
function Kredite.berechnen(betrag, wochen)
    local zins = math.floor(betrag * K.zinsProWoche * wochen + 0.5)
    return { zins = zins, gesamt = betrag + zins, rate = math.ceil((betrag + zins) / wochen) }
end

local function offene(typ, id)
    return MySQL.query.await("SELECT * FROM ds_kredite WHERE schuldner_typ = ? AND schuldner = ? AND status IN ('pruefung', 'aktiv', 'inkasso') ORDER BY id",
        { typ, tostring(id) }) or {}
end

---Zahlungsausfall gespeichert? Gilt für die Person und alle Firmen, die ihr gehören oder gehört haben
---(sonst: Kredit mit Firma A nicht bedienen, Firma B gründen, neuer Kredit)
local function ausgefallen(typ, id)
    local cid = id
    if typ == 'firma' then
        local f = F.liste[tonumber(id)]
        if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_kredite WHERE schuldner_typ = 'firma' AND schuldner = ? AND status = 'abgeschrieben'", { tostring(id) })) or 0) > 0 then return true end
        if not f then return false end
        cid = f.inhaber
    end
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_kredite WHERE schuldner_typ = 'person' AND schuldner = ? AND status = 'abgeschrieben'", { cid })) or 0) > 0 then
        return true
    end
    -- Firmen der Person getrennt holen: ein JOIN über CAST(id AS CHAR) scheitert an unterschiedlichen Collations der Tabellen
    local ids = {}
    for _, r in ipairs(MySQL.query.await('SELECT id FROM ds_firmen WHERE inhaber = ?', { cid }) or {}) do ids[#ids + 1] = tostring(r.id) end
    if #ids == 0 then return false end
    return (tonumber(MySQL.scalar.await(("SELECT COUNT(*) FROM ds_kredite WHERE schuldner_typ = 'firma' AND status = 'abgeschrieben' AND schuldner IN (%s)")
        :format(('?, '):rep(#ids):sub(1, -3)), ids)) or 0) > 0
end

---Kreditrahmen → betrag, grund (wenn 0)
function Kredite.rahmen(typ, id)
    if #offene(typ, id) > 0 then return 0, 'Erst den laufenden Kredit tilgen.' end
    if ausgefallen(typ, id) then return 0, 'Nach einem Zahlungsausfall vergibt die Staatsbank keinen Kredit mehr.' end
    if typ == 'firma' then
        local f = F.liste[tonumber(id)]
        if not f then return 0, 'Firma nicht gefunden.' end
        local seit = tonumber(MySQL.scalar.await('SELECT UNIX_TIMESTAMP(erstellt) FROM ds_firmen WHERE id = ?', { f.id })) or os.time()
        if os.time() - seit < K.firma.mindestAlterTage * 86400 then return 0, ('Die Firma muss mindestens %d Tage bestehen.'):format(K.firma.mindestAlterTage) end
        local kat = K.firma.basis
        local p = { f.id }
        for _, k in ipairs(kat) do p[#p + 1] = k end
        -- Geld vom Inhaber selbst und von seinen eigenen Firmen (Überweisung: Firmen-ID, Rechnung: „firma:ID“) ist kein Umsatz
        local fremd = { f.inhaber }
        for _, g in pairs(F.liste) do
            if g.inhaber == f.inhaber then fremd[#fremd + 1] = tostring(g.id) fremd[#fremd + 1] = 'firma:' .. g.id end
        end
        for _, x in ipairs(fremd) do p[#p + 1] = x end
        local einnahmen = tonumber(MySQL.scalar.await(([[SELECT COALESCE(SUM(betrag - steuer), 0) FROM ds_firmen_buchungen WHERE firma = ? AND richtung = 'ein' AND status = 'ok'
            AND kategorie IN (%s) AND (gegen_id IS NULL OR gegen_id NOT IN (%s)) AND zeit >= NOW() - INTERVAL 28 DAY]]):format(('?, '):rep(#kat):sub(1, -3), ('?, '):rep(#fremd):sub(1, -3)), p)) or 0
        local r = math.min(K.firma.max, math.floor(einnahmen / 4 * K.firma.faktor / 100) * 100)
        if r < K.minBetrag then return 0, 'Zu wenig Einnahmen in den letzten vier Wochen (Kundenaufträge, Verkäufe, Rechnungen).' end
        return r
    end
    local p = FW.vonCid(id)
    if not p then return 0, 'Nur persönlich am Bankschalter.' end
    local job = p.PlayerData.job and p.PlayerData.job.name or 'unemployed'
    if job == 'unemployed' and #F.firmenVon(id) == 0 then return 0, 'Ohne Arbeit (Job oder Firma) gibt es keinen Kredit.' end
    local r = math.min(K.person.max, math.floor((K.person.grund + K.person.faktorBank * FW.geldCid(id, 'bank')) / 100) * 100)
    return r
end

local function mail(r, betreff, text)
    if r.schuldner_typ == 'firma' then
        local f = F.liste[tonumber(r.schuldner)]
        if f then FW.mail(f.inhaber, 'Staatsbank Los Santos', betreff, text) end
    else
        FW.mail(r.schuldner, 'Staatsbank Los Santos', betreff, text)
    end
end

local function zeile(id) return MySQL.single.await('SELECT * FROM ds_kredite WHERE id = ?', { tonumber(id) or 0 }) end

---------------------------------------------------------------------------
-- Antrag, Auszahlung, Entscheidung
---------------------------------------------------------------------------

local function beantragen(src, typ, schuldner, name, betrag, wochen, zweck)
    betrag, wochen = Validierung.zahl(betrag, K.minBetrag, 10000000), Validierung.zahl(wochen, K.laufzeit[1], K.laufzeit[2])
    if not betrag or not wochen then return false, ('Betrag ab %s, Laufzeit %d–%d Wochen.'):format(F.money(K.minBetrag), K.laufzeit[1], K.laufzeit[2]) end
    local rahmen, grund = Kredite.rahmen(typ, schuldner)
    if rahmen <= 0 then return false, grund end
    if betrag > rahmen then return false, ('Höchstens %s.'):format(F.money(rahmen)) end
    local c = Kredite.berechnen(betrag, wochen)
    zweck = Validierung.text(zweck, 0, 120) or ''
    local id = MySQL.insert.await([[INSERT INTO ds_kredite (schuldner_typ, schuldner, name, antragsteller, betrag, wochen, zins, rate, rest, status, zweck)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'pruefung', ?)]], { typ, tostring(schuldner), name, FW.cid(src), betrag, wochen, c.zins, c.rate, c.gesamt, zweck })
    if not id then return false, 'Antrag konnte nicht gespeichert werden.' end
    FW.log(('Kreditantrag #%d: %s, %s über %d Wochen (%s)'):format(id, name, F.money(betrag), wochen, FW.name(src)), { source = src })
    if betrag > K.freigabeAb then
        return true, ('Antrag #%d eingereicht – Kredite über %s prüft die Bank persönlich (Team). Du bekommst eine Mail.'):format(id, F.money(K.freigabeAb))
    end
    return Kredite.auszahlen(id, 'Automatische Prüfung')
end

---Je Schuldner ein Antrag gleichzeitig (sonst bestehen mehrere parallele Anträge die Rahmenprüfung, bevor einer gespeichert ist)
---@return boolean ok, string meldung
function Kredite.beantragen(src, typ, schuldner, name, betrag, wochen, zweck)
    return F.exklusiv(('kredit:%s:%s'):format(typ, schuldner), beantragen, src, typ, schuldner, name, betrag, wochen, zweck)
end

function Kredite.auszahlen(id, entscheider)
    local r = zeile(id)
    if not r or r.status ~= 'pruefung' then return false, 'Antrag nicht mehr offen.' end
    if MySQL.update.await("UPDATE ds_kredite SET status = 'aktiv', faellig = ?, entschieden_von = ? WHERE id = ? AND status = 'pruefung'",
        { os.time() + WOCHE, entscheider, r.id }) ~= 1 then return false, 'Antrag nicht mehr offen.' end
    local function abbruch(text)
        MySQL.update.await("UPDATE ds_kredite SET status = 'abgelehnt', entschieden_von = ? WHERE id = ?", { text, r.id })
        mail(r, ('Kreditantrag #%d abgelehnt'):format(r.id), text)
        return false, text
    end
    if not ausStaat(r.betrag, ('Kredit #%d an %s'):format(r.id, r.name)) then return abbruch('Die Staatsbank kann gerade keine Kredite vergeben (Staatskasse).') end
    local ok
    if r.schuldner_typ == 'firma' then
        local f = F.liste[tonumber(r.schuldner)]
        ok = f ~= nil and Finanzen.buchen({ firma = f, richtung = 'ein', betrag = r.betrag, kategorie = 'kredit', zweck = ('Kredit #%d ausgezahlt'):format(r.id),
            bankTitel = 'Kredit', gegen = { typ = 'staat', name = 'Staatsbank' }, schluessel = ('kredit:%d'):format(r.id), akteurName = 'Staatsbank' })
    else
        ok = FW.gutschreiben(r.schuldner, 'bank', r.betrag, ('Kredit #%d'):format(r.id))
    end
    if not ok then
        Finanzen.anStaat(r.betrag, 'Kredit', ('Rückbuchung Kredit #%d'):format(r.id), 'Staatsbank')
        return abbruch('Die Auszahlung ist fehlgeschlagen.')
    end
    mail(r, ('Kredit #%d bewilligt'):format(r.id), ('%s wurden ausgezahlt. Rückzahlung: %d Wochenraten zu %s (gesamt %s inkl. %s Zinsen). Die erste Rate ist in 7 Tagen fällig.')
        :format(F.money(r.betrag), r.wochen, F.money(r.rate), F.money(r.betrag + r.zins), F.money(r.zins)))
    FW.log(('Kredit #%d an %s ausgezahlt: %s (%s)'):format(r.id, r.name, F.money(r.betrag), entscheider))
    return true, ('Kredit #%d über %s ausgezahlt. Wochenrate %s, erste Rate in 7 Tagen.'):format(r.id, F.money(r.betrag), F.money(r.rate))
end

function Kredite.ablehnen(id, entscheider, grund)
    local r = zeile(id)
    if not r or r.status ~= 'pruefung' then return false, 'Antrag nicht mehr offen.' end
    MySQL.update.await("UPDATE ds_kredite SET status = 'abgelehnt', entschieden_von = ? WHERE id = ? AND status = 'pruefung'", { entscheider, r.id })
    mail(r, ('Kreditantrag #%d abgelehnt'):format(r.id), grund and grund ~= '' and grund or 'Die Bank hat den Antrag abgelehnt.')
    return true, 'Abgelehnt.'
end

---------------------------------------------------------------------------
-- Raten, Verzug, Pfändung, Insolvenz
---------------------------------------------------------------------------

---Betrag vom Schuldner an die Staatskasse (Firma: Tilgung und Zins getrennt im Journal)
local function zahlen(r, betrag, art)
    if betrag <= 0 then return true end
    if r.schuldner_typ == 'firma' then
        local f = F.liste[tonumber(r.schuldner)]
        if not f or Finanzen.kontostand(f) < betrag then return false end
        local zinsAnteil = math.floor(betrag * r.zins / (r.betrag + r.zins))
        local ok = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = betrag - zinsAnteil, kategorie = 'kredit', zweck = ('%s Kredit #%d (Tilgung)'):format(art, r.id),
            bankTitel = 'Kredit', gegen = { typ = 'staat', name = 'Staatsbank' }, akteurName = 'Staatsbank' })
        if not ok then return false end
        Finanzen.buchen({ firma = f, richtung = 'aus', betrag = zinsAnteil, kategorie = 'zinsen', zweck = ('%s Kredit #%d (Zins)'):format(art, r.id),
            bankTitel = 'Kreditzinsen', gegen = { typ = 'staat', name = 'Staatsbank' }, akteurName = 'Staatsbank' })
    else
        if FW.geldCid(r.schuldner, 'bank') < betrag or not FW.abziehenCid(r.schuldner, 'bank', betrag, ('%s Kredit #%d'):format(art, r.id)) then return false end
    end
    Finanzen.anStaat(betrag, 'Kredit', ('%s Kredit #%d (%s)'):format(art, r.id, r.name), r.name)
    return true
end

---Pfändung: was da ist (höchstens die Restschuld)
local function pfaenden(r)
    local verfuegbar
    if r.schuldner_typ == 'firma' then
        local f = F.liste[tonumber(r.schuldner)]
        verfuegbar = f and Finanzen.kontostand(f) or 0
    else
        verfuegbar = FW.geldCid(r.schuldner, 'bank')
    end
    local betrag = math.max(0, math.min(math.floor(verfuegbar), r.rest))
    local weg = betrag > 0 and zahlen(r, betrag, 'Pfändung') and betrag or 0
    -- Person: auch das Bargeld (Gerichtsvollzieher) – sonst entzieht man sich durch Abheben
    if r.schuldner_typ ~= 'firma' and weg < r.rest then
        local bar = math.max(0, math.min(math.floor(FW.geldCid(r.schuldner, 'cash')), r.rest - weg))
        if bar > 0 and FW.abziehenCid(r.schuldner, 'cash', bar, ('Pfändung Kredit #%d'):format(r.id)) then
            Finanzen.anStaat(bar, 'Kredit', ('Pfändung Kredit #%d (%s, Bargeld)'):format(r.id, r.name), r.name)
            weg = weg + bar
        end
    end
    return weg
end

---Eine fällige Rate verarbeiten (Kredit-Zeile)
function Kredite.rate(r)
    local rate = math.min(r.rate, r.rest)
    local rest, gezahlt, stufe, status = r.rest, r.gezahlt, r.mahnstufe, r.status
    if zahlen(r, rate, 'Rate') then
        rest, gezahlt, stufe, status = rest - rate, gezahlt + rate, 0, 'aktiv'
        if rest <= 0 then
            status = 'getilgt'
            mail(r, ('Kredit #%d getilgt'):format(r.id), 'Vielen Dank – der Kredit ist vollständig zurückgezahlt.')
        end
    else
        stufe = stufe + 1
        rest = rest + math.ceil(rest * K.verzugszins)
        local text = ('Die Rate über %s für Kredit #%d konnte nicht eingezogen werden. Mahnstufe %d, Verzugszins %d %%, Restschuld jetzt %s.')
            :format(F.money(rate), r.id, stufe, math.floor(K.verzugszins * 100), F.money(rest))
        if stufe >= K.inkassoAb then
            status = 'inkasso'
            local weg = pfaenden({ id = r.id, schuldner_typ = r.schuldner_typ, schuldner = r.schuldner, name = r.name, betrag = r.betrag, zins = r.zins, rest = rest })
            rest, gezahlt = rest - weg, gezahlt + weg
            text = text .. (' Inkasso: %s gepfändet.'):format(F.money(weg))
        end
        if r.schuldner_typ == 'firma' and stufe >= K.insolvenzAb and rest > 0 then
            local f = F.liste[tonumber(r.schuldner)]
            status = 'abgeschrieben'
            MySQL.update.await('UPDATE ds_kredite SET rest = ?, gezahlt = ?, mahnstufe = ?, status = ? WHERE id = ?', { rest, gezahlt, stufe, status, r.id })
            mail(r, ('Kredit #%d: Insolvenz'):format(r.id), text .. ' Die Firma wird wegen Zahlungsunfähigkeit aufgelöst.')
            if f then F.aufloesen(f, ('Insolvenz – Kredit #%d nicht bedient'):format(r.id), false) end
            return
        end
        if rest <= 0 then status = 'getilgt' end
        mail(r, ('Mahnung Kredit #%d (Stufe %d)'):format(r.id, stufe), text)
    end
    MySQL.update.await('UPDATE ds_kredite SET rest = ?, gezahlt = ?, mahnstufe = ?, status = ?, faellig = ? WHERE id = ? AND faellig = ?',
        { math.max(0, rest), gezahlt, stufe, status, r.faellig + WOCHE, r.id, r.faellig })
end

function Kredite.faellige()
    Takt.jeweils('Kreditraten', MySQL.query.await("SELECT * FROM ds_kredite WHERE status IN ('aktiv', 'inkasso') AND faellig <= ? ORDER BY faellig", { os.time() }) or {}, Kredite.rate)
end

Takt.neu('Kreditraten', 5 * 60000, Kredite.faellige)

---Firma wird aufgelöst (vor der Verteilung des Restguthabens): Anträge verfallen, laufende Kredite werden aus dem Firmenkonto
---abgelöst, soweit es reicht; der Rest wird abgeschrieben. So kann niemand Kreditgeld über die Auflösung auszahlen.
function Kredite.firmaAufgeloest(f)
    Takt.jeweils('Kredite bei Auflösung', offene('firma', f.id), function(r)
        if r.status == 'pruefung' then
            MySQL.update.await("UPDATE ds_kredite SET status = 'abgelehnt', entschieden_von = ? WHERE id = ? AND status = 'pruefung'", { 'Auflösung', r.id })
            return
        end
        local betrag = math.max(0, math.min(math.floor(Finanzen.kontostand(f)), r.rest))
        if betrag > 0 and not zahlen(r, betrag, 'Ablösung') then betrag = 0 end
        local rest = r.rest - betrag
        MySQL.update.await('UPDATE ds_kredite SET rest = ?, gezahlt = ?, mahnstufe = ?, status = ? WHERE id = ?', { rest, r.gezahlt + betrag, r.mahnstufe, rest > 0 and 'abgeschrieben' or 'getilgt', r.id })
        mail(r, ('Kredit #%d: Firma aufgelöst'):format(r.id), rest > 0
            and ('Aus dem Firmenkonto wurden %s abgelöst, %s sind ausgefallen. Die Staatsbank vergibt an diese Firma keine Kredite mehr.'):format(F.money(betrag), F.money(rest))
            or ('Der Kredit wurde mit %s aus dem Firmenkonto vollständig abgelöst.'):format(F.money(betrag)))
        FW.log(('Kredit #%d bei Auflösung von „%s“: %s abgelöst, %s ausgefallen'):format(r.id, f.name, F.money(betrag), F.money(rest)))
    end)
end

---Offene Kredite (Antrag, laufend, Inkasso) eines Schuldners → Restschuld gesamt, Anzahl
function Kredite.offenSumme(typ, id)
    local n, s = 0, 0
    for _, r in ipairs(offene(typ, id)) do n, s = n + 1, s + (r.status == 'pruefung' and 0 or r.rest) end
    return s, n
end

---Restschuld auf einmal zahlen
function Kredite.tilgen(src, r)
    if not r or (r.status ~= 'aktiv' and r.status ~= 'inkasso') then return false, 'Kein laufender Kredit.' end
    if not zahlen(r, r.rest, 'Sondertilgung') then return false, ('Dafür fehlen %s auf dem Konto.'):format(F.money(r.rest)) end
    MySQL.update.await("UPDATE ds_kredite SET gezahlt = gezahlt + rest, rest = 0, status = 'getilgt', mahnstufe = 0 WHERE id = ?", { r.id })
    FW.log(('Kredit #%d vollständig getilgt (%s, %s)'):format(r.id, r.name, F.money(r.rest)), { source = src })
    return true, ('Kredit #%d getilgt (%s).'):format(r.id, F.money(r.rest))
end

local function liste(typ, id)
    local l = {}
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ds_kredite WHERE schuldner_typ = ? AND schuldner = ? ORDER BY id DESC LIMIT 10', { typ, tostring(id) }) or {}) do
        l[#l + 1] = { id = r.id, betrag = r.betrag, wochen = r.wochen, zins = r.zins, rate = r.rate, rest = r.rest, gezahlt = r.gezahlt, faellig = r.faellig,
            mahnstufe = r.mahnstufe, status = r.status, zweck = r.zweck }
    end
    return l
end

local function bedingungen()
    return { zinsProWoche = K.zinsProWoche, laufzeit = K.laufzeit, minBetrag = K.minBetrag, freigabeAb = K.freigabeAb, verzugszins = K.verzugszins,
        inkassoAb = K.inkassoAb, insolvenzAb = K.insolvenzAb }
end

---------------------------------------------------------------------------
-- Firmen (Büro-PC)
---------------------------------------------------------------------------

API['kredite.liste'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'finanzen.kredit') or F.darf(src, f, 'finanzen.ansehen')) then return false, 'KEIN_RECHT' end
    local rahmen, grund = Kredite.rahmen('firma', f.id)
    return true, { kredite = liste('firma', f.id), rahmen = rahmen, grund = grund, bedingungen = bedingungen(), darf = F.darf(src, f, 'finanzen.kredit'),
        konto = Finanzen.kontostand(f) }
end }
API['kredite.beantragen'] = { recht = 'finanzen.kredit', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Kredite.beantragen(src, 'firma', f.id, f.name, d.betrag, d.wochen, d.zweck)
end }
API['kredite.tilgen'] = { recht = 'finanzen.kredit', modus = 'buero', schwer = true, fn = function(src, f, d)
    local r = zeile(d.id)
    if not r or r.schuldner_typ ~= 'firma' or tonumber(r.schuldner) ~= f.id then return false, 'NICHT_GEFUNDEN' end
    if r.rest > Buchhaltung.limitFrei(src, f) then return false, 'Dein Tageslimit reicht dafür nicht.' end
    return Kredite.tilgen(src, r)
end }

---------------------------------------------------------------------------
-- Personen (Bankschalter, ds_bank)
---------------------------------------------------------------------------

local function amSchalter(src)
    local pos = FW.pos(src)
    for _, b in ipairs(K.banken) do if #(pos - b) <= K.bankRadius then return true end end
    return false
end

lib.callback.register('ds_firmen:server:privatkredit', function(src, aktion, d)
    if not F.geladen then return { ok = false, meldung = 'Die Bank startet noch.' } end
    if not amSchalter(src) then return { ok = false, meldung = 'Kredite gibt es nur am Bankschalter.' } end
    if not F.drossel(src, 'privatkredit', 1000) then return { ok = false, meldung = 'Einen Moment …' } end
    local cid = FW.cid(src)
    d = type(d) == 'table' and d or {}
    if aktion == 'daten' then
        local rahmen, grund = Kredite.rahmen('person', cid)
        return { ok = true, kredite = liste('person', cid), rahmen = rahmen, grund = grund, bedingungen = bedingungen() }
    elseif aktion == 'beantragen' then
        local ok, msg = Kredite.beantragen(src, 'person', cid, FW.name(src), d.betrag, d.wochen, d.zweck)
        return { ok = ok, meldung = msg }
    elseif aktion == 'tilgen' then
        local r = zeile(d.id)
        if not r or r.schuldner_typ ~= 'person' or r.schuldner ~= cid then return { ok = false, meldung = 'Nicht gefunden.' } end
        local ok, msg = Kredite.tilgen(src, r)
        return { ok = ok, meldung = msg }
    end
    return { ok = false, meldung = 'Ungültig.' }
end)

---------------------------------------------------------------------------
-- Team: Anträge über dem Freigabebetrag
---------------------------------------------------------------------------

lib.callback.register('ds_firmen:server:kreditAntraege', function(src)
    if not FW.istAdmin(src) then return nil end
    return MySQL.query.await("SELECT id, schuldner_typ, name, betrag, wochen, rate, zweck, UNIX_TIMESTAMP(erstellt) AS erstellt FROM ds_kredite WHERE status = 'pruefung' ORDER BY id") or {}
end)

lib.callback.register('ds_firmen:server:kreditEntscheiden', function(src, id, ja, grund)
    if not FW.istAdmin(src) then return false, 'Keine Berechtigung.' end
    local wer = ('Team: %s'):format(FW.name(src))
    FW.log(('%s %s Kreditantrag #%s'):format(FW.name(src), ja and 'bewilligt' or 'lehnt ab:', tostring(id)), { source = src })
    if ja then return Kredite.auszahlen(id, wer) end
    return Kredite.ablehnen(id, wer, type(grund) == 'string' and grund:sub(1, 200) or nil)
end)
