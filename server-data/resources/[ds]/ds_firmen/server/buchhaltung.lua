-- Buchhaltung am Büro-PC: Journal, GuV, Liquidität, Ein-/Auszahlen, Überweisen (Tageslimit je Rolle, Idempotenz-Schlüssel).
Buchhaltung = {}
local F = Firmen
local API = F.API
local sperre = {} -- ['firma:cid'] = true, solange eine Zahlung dieser Person läuft

---Idempotenz-Schlüssel aus der Oberfläche (je Formular-Absendung neu) → global eindeutig
function Buchhaltung.schluessel(src, key)
    if type(key) ~= 'string' or #key < 8 or #key > 40 or not key:match('^[%w%-]+$') then return nil end
    return ('nui:%s:%s'):format(FW.cid(src), key)
end

---Heute noch freies Tageslimit (Auszahlung, Überweisung, Eingangsrechnungen) – Inhaber unbegrenzt
function Buchhaltung.limitFrei(src, f)
    local r = F.rolle(src, f)
    if not r then return 0 end
    if r.inhaber then return math.huge end
    local p = { f.id, FW.cid(src) }
    for _, k in ipairs(Config.LimitKategorien) do p[#p + 1] = k end
    local heute = tonumber(MySQL.scalar.await(([[SELECT COALESCE(SUM(betrag), 0) FROM ds_firmen_buchungen WHERE firma = ? AND akteur = ? AND richtung = 'aus'
        AND status = 'ok' AND kategorie IN (%s) AND zeit >= CURDATE()]]):format(('?, '):rep(#Config.LimitKategorien):sub(1, -3)), p)) or 0
    return math.max(0, (r.limit or 0) - heute)
end

---Zahlung mit Sperre (eine laufende Zahlung je Person und Firma) und Limitprüfung
function Buchhaltung.zahlung(src, f, betrag, fn)
    local k = ('%d:%s'):format(f.id, FW.cid(src))
    if sperre[k] then return false, 'Eine Zahlung läuft noch.' end
    sperre[k] = true
    local ok, a, b = pcall(function()
        local frei = Buchhaltung.limitFrei(src, f)
        if betrag > frei then return false, ('Dein Tageslimit reicht nicht (heute noch %s frei).'):format(F.money(frei)) end
        return fn()
    end)
    sperre[k] = nil
    if not ok then error(a) end
    return a, b
end

local function betragAus(v)
    local n = tonumber(v)
    if not n or n ~= math.floor(n) or n < 1 or n > Config.Finanzen.maxBetrag then return nil end
    return n
end

local function zweckAus(v, standard) return Validierung.text(v, 2, 120) or standard end

local function fehlerText(err) return err == 'DOPPELT' and 'Diese Zahlung wurde schon ausgeführt.' or err end

---------------------------------------------------------------------------
-- Kennzahlen (nur aus echten Buchungen)
---------------------------------------------------------------------------

function Buchhaltung.guv(f)
    local n = Config.Finanzen.guvWochen
    local rows = MySQL.query.await([[SELECT YEARWEEK(zeit, 3) AS woche, richtung, kategorie, SUM(betrag) AS betrag, SUM(steuer) AS steuer
        FROM ds_firmen_buchungen WHERE firma = ? AND status = 'ok' AND zeit >= DATE_SUB(CURDATE(), INTERVAL ? WEEK)
        GROUP BY woche, richtung, kategorie]], { f.id, n }) or {}
    local wochen, kat = {}, {}
    for _, r in ipairs(rows) do
        local k = Config.Kategorien[r.kategorie]
        if k and k.guv then
            local w = wochen[r.woche] or { woche = r.woche, einnahmen = 0, steuer = 0, ausgaben = 0 }
            wochen[r.woche] = w
            local betrag, steuer = math.floor(tonumber(r.betrag) or 0), math.floor(tonumber(r.steuer) or 0)
            local key = r.richtung .. ':' .. r.kategorie
            kat[key] = kat[key] or { richtung = r.richtung, kategorie = r.kategorie, label = k.label, betrag = 0 }
            if r.richtung == 'ein' then
                w.einnahmen, w.steuer = w.einnahmen + betrag, w.steuer + steuer
                kat[key].betrag = kat[key].betrag + betrag
                if steuer > 0 then
                    kat['aus:steuer'] = kat['aus:steuer'] or { richtung = 'aus', kategorie = 'steuer', label = 'Umsatzsteuer', betrag = 0 }
                    kat['aus:steuer'].betrag = kat['aus:steuer'].betrag + steuer
                end
            else
                w.ausgaben = w.ausgaben + betrag
                kat[key].betrag = kat[key].betrag + betrag
            end
        end
    end
    local l, k = {}, {}
    for _, w in pairs(wochen) do
        w.ergebnis = w.einnahmen - w.steuer - w.ausgaben
        w.label = ('KW %02d/%d'):format(w.woche % 100, math.floor(w.woche / 100))
        l[#l + 1] = w
    end
    table.sort(l, function(a, b) return a.woche > b.woche end)
    for _, x in pairs(kat) do k[#k + 1] = x end
    table.sort(k, function(a, b) return a.richtung == b.richtung and a.betrag > b.betrag or a.richtung == 'ein' end)
    return { wochen = l, kategorien = k, anzahlWochen = n }
end

function Buchhaltung.liquiditaet(f)
    local forderungen, verbindlichkeiten = 0, 0
    if FW.started('ds_billing') then
        local ok, r = pcall(function() return exports.ds_billing:FirmaRechnungen(f.id, 200) end)
        if ok and r then
            for _, b in ipairs(r.ausgang or {}) do if b.status == 'offen' then forderungen = forderungen + b.betrag end end
            for _, b in ipairs(r.eingang or {}) do if b.status == 'offen' then verbindlichkeiten = verbindlichkeiten + b.betrag end end
        end
    end
    local lohn = 0
    for _, m in pairs(F.mitglieder[f.id] or {}) do
        local r = F.rollen[f.id] and F.rollen[f.id][m.rolle]
        lohn = lohn + (r and r.lohn or 0)
    end
    return { forderungen = forderungen, verbindlichkeiten = verbindlichkeiten, pacht = Standorte.pacht(f), faellig = f.faellig,
        lohnStunde = math.floor((lohn + Personal.lohnVon(f, { inhaber = true })) * 60 / Config.Lohn.intervallMin) }
end

---------------------------------------------------------------------------
-- Aktionen
---------------------------------------------------------------------------

API['finanzen.daten'] = { recht = 'finanzen.ansehen', modus = 'buero', fn = function(src, f)
    local stand = Finanzen.kontostand(f)
    local saldo = Finanzen.journalSaldo(f)
    local kat = {}
    for k, v in pairs(Config.Kategorien) do kat[k] = v.label end
    local frei = Buchhaltung.limitFrei(src, f)
    return true, { kontostand = stand, journalSaldo = saldo, ausserhalb = stand - saldo, guv = Buchhaltung.guv(f), liquiditaet = Buchhaltung.liquiditaet(f),
        limitFrei = frei == math.huge and -1 or frei, kategorien = kat }
end }

API['finanzen.journal'] = { recht = 'finanzen.ansehen', modus = 'buero', fn = function(_, f, d)
    local seite = Validierung.zahl(d.seite or 0, 0, 10000) or 0
    local kat = Config.Kategorien[d.kategorie or ''] and d.kategorie or nil
    local n = Config.Finanzen.journalSeite
    local rows = MySQL.query.await(([[SELECT id, richtung, betrag, steuer, kategorie, gegen_typ, gegen_name, zweck, status, akteur_name, UNIX_TIMESTAMP(zeit) AS zeit
        FROM ds_firmen_buchungen WHERE firma = ? %s ORDER BY id DESC LIMIT %d OFFSET %d]]):format(kat and 'AND kategorie = ?' or '', n + 1, seite * n),
        kat and { f.id, kat } or { f.id }) or {}
    local mehr = #rows > n
    if mehr then rows[#rows] = nil end
    return true, { buchungen = rows, seite = seite, mehr = mehr }
end }

API['finanzen.einzahlen'] = { recht = 'finanzen.einzahlen', modus = 'buero', schwer = true, fn = function(src, f, d)
    local betrag, art = betragAus(d.betrag), d.art == 'bar' and 'cash' or 'bank'
    local key = Buchhaltung.schluessel(src, d.key)
    if not betrag or not key then return false, 'UNGUELTIG' end
    if FW.geld(src, art) < betrag then return false, art == 'cash' and 'Nicht genug Bargeld.' or 'Nicht genug Geld auf deinem Bankkonto.' end
    local abgezogen = false
    local ok, err = Finanzen.buchen({ firma = f, richtung = 'ein', betrag = betrag, kategorie = 'einzahlung', zweck = zweckAus(d.zweck, 'Einzahlung'), akteur = src,
        gegen = { typ = 'person', id = FW.cid(src), name = FW.name(src) }, schluessel = key,
        vorher = function() abgezogen = FW.abziehen(src, art, betrag, ('Einzahlung %s'):format(f.name)) return abgezogen end })
    if not ok then
        if abgezogen then FW.gutschreiben(src, art, betrag, ('Rückbuchung Einzahlung %s'):format(f.name)) end
        return false, fehlerText(err)
    end
    Audit.log(f.id, src, 'finanzen.einzahlen', { betrag = betrag, art = art })
    FW.log(('%s zahlt %s auf „%s“ ein'):format(FW.name(src), F.money(betrag), f.name), { source = src })
    return true, ('%s eingezahlt.'):format(F.money(betrag))
end }

API['finanzen.auszahlen'] = { recht = 'finanzen.auszahlen', modus = 'buero', schwer = true, fn = function(src, f, d)
    local betrag, key = betragAus(d.betrag), Buchhaltung.schluessel(src, d.key)
    if not betrag or not key then return false, 'UNGUELTIG' end
    if Kredite.gruendungOffen(f) then return false, 'Solange der Gründungskredit läuft, sind Auszahlungen gesperrt (das Geld ist für den Betrieb).' end
    local zweck = zweckAus(d.zweck, 'Auszahlung')
    return Buchhaltung.zahlung(src, f, betrag, function()
        local ok, err, id = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = betrag, kategorie = 'auszahlung', zweck = zweck, akteur = src,
            gegen = { typ = 'person', id = FW.cid(src), name = FW.name(src) }, schluessel = key })
        if not ok then return false, fehlerText(err) end
        if not FW.gutschreiben(src, 'bank', betrag, ('Auszahlung %s'):format(f.name)) then
            Finanzen.zurueck(f, id, betrag)
            return false, 'Gutschrift auf dein Konto fehlgeschlagen – zurückgebucht.'
        end
        Audit.log(f.id, src, 'finanzen.auszahlen', { betrag = betrag, zweck = zweck })
        FW.log(('%s zahlt %s von „%s“ aus (%s)'):format(FW.name(src), F.money(betrag), f.name, zweck), { source = src })
        return true, ('%s auf dein Bankkonto ausgezahlt.'):format(F.money(betrag))
    end)
end }

API['finanzen.ueberweisen'] = { recht = 'finanzen.ueberweisen', modus = 'buero', schwer = true, fn = function(src, f, d)
    local betrag, key = betragAus(d.betrag), Buchhaltung.schluessel(src, d.key)
    local k = Kunden.kontakt(f, d.kontakt)
    if not betrag or not key then return false, 'UNGUELTIG' end
    if not k then return false, 'Empfänger nicht gefunden (nur Kunden/Lieferanten aus der Liste).' end
    -- Gründungskredit: kein Geld an den Inhaber oder seine eigenen Firmen (sonst wäre die Auszahlungssperre umgangen)
    if Kredite.gruendungOffen(f) then
        local zielFirma = k.typ == 'firma' and F.liste[tonumber(k.ref) or 0]
        if (k.typ ~= 'firma' and k.ref == f.inhaber) or (zielFirma and zielFirma.inhaber == f.inhaber) then
            return false, 'Solange der Gründungskredit läuft, gehen keine Überweisungen an den Inhaber oder seine eigenen Firmen.'
        end
    end
    local zweck = zweckAus(d.zweck, 'Überweisung')
    return Buchhaltung.zahlung(src, f, betrag, function()
        if k.typ == 'firma' then
            local ziel = F.liste[tonumber(k.ref) or 0]
            if not ziel or ziel.id == f.id then return false, 'Die Empfänger-Firma gibt es nicht mehr.' end
            local ok, err = Finanzen.umbuchen({ von = f, nach = ziel, betrag = betrag, kategorie = 'ueberweisung', zweck = zweck, schluessel = key, akteur = src })
            if not ok then return false, fehlerText(err) end
            FW.mail(ziel.inhaber, f.name, 'Zahlungseingang', ('„%s“ hat %s an „%s“ überwiesen.\n\nVerwendungszweck: %s'):format(f.name, F.money(betrag), ziel.name, zweck))
        else
            local ok, err, id = Finanzen.buchen({ firma = f, richtung = 'aus', betrag = betrag, kategorie = 'ueberweisung', zweck = zweck, akteur = src,
                gegen = { typ = 'person', id = k.ref, name = k.name }, schluessel = key })
            if not ok then return false, fehlerText(err) end
            if not FW.gutschreiben(k.ref, 'bank', betrag, ('Überweisung %s: %s'):format(f.name, zweck)) then
                Finanzen.zurueck(f, id, betrag)
                return false, 'Gutschrift beim Empfänger fehlgeschlagen – zurückgebucht.'
            end
            FW.mail(k.ref, f.name, 'Zahlungseingang', ('„%s“ hat dir %s überwiesen.\n\nVerwendungszweck: %s'):format(f.name, F.money(betrag), zweck))
            local p = FW.srcVonCid(k.ref)
            if p then FW.notify(p, ('„%s“ hat dir %s überwiesen.'):format(f.name, F.money(betrag)), 'success') end
        end
        Audit.log(f.id, src, 'finanzen.ueberweisen', { name = k.name, betrag = betrag, zweck = zweck })
        FW.log(('%s überweist %s von „%s“ an %s (%s)'):format(FW.name(src), F.money(betrag), f.name, k.name, zweck), { source = src })
        return true, ('%s an %s überwiesen.'):format(F.money(betrag), k.name)
    end)
end }

---------------------------------------------------------------------------
-- Team: Abgleich Kontostand ↔ Journal (Bewegungen außerhalb, z. B. direkt in der Bank-App)
---------------------------------------------------------------------------

lib.addCommand('firmenabgleich', { help = 'Firmenkonten mit dem Journal abgleichen (Team)' }, function(src)
    if src ~= 0 and not FW.istAdmin(src) then return FW.notify(src, 'Nicht erlaubt.', 'error') end
    local n, abw = 0, {}
    for _, f in pairs(F.liste) do
        n = n + 1
        local diff = Finanzen.kontostand(f) - Finanzen.journalSaldo(f)
        if diff ~= 0 then abw[#abw + 1] = ('#%d %s: %s'):format(f.id, f.name, F.money(diff)) end
    end
    local text = #abw == 0 and ('%d Firmen geprüft – alle Konten stimmen mit dem Journal überein.'):format(n)
        or ('%d von %d Firmen mit Bewegungen außerhalb des Journals: %s'):format(#abw, n, table.concat(abw, '; '))
    if src == 0 then print('[ds_firmen] ' .. text) else FW.notify(src, text, #abw == 0 and 'success' or 'warning') end
end)
