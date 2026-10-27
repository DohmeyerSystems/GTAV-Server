-- Büro-PC/Tablet: Lager (Artikel, Journal, Inventur), Gewerbeflächen/Filialen, Einkauf (Großhandel, andere Firmen, Bestellungen).
local F = Firmen
local API = F.API
local ox = exports.ox_inventory

local function label(item) return ox:Items(item)?.label or item end

local function flaechen(f)
    local l = {}
    for _, s in ipairs(F.standorteVon(f)) do
        l[#l + 1] = { id = s.id, name = s.name, hauptsitz = F.istHauptsitz(f, s), regal = F.typVonStandort(s).regal == true, pacht = s.pacht, preis = s.preis,
            coords = s.punkte.theke or s.punkte.buero }
    end
    return l
end

---------------------------------------------------------------------------
-- Lager
---------------------------------------------------------------------------

-- Bestand und Artikel (im Tablet nur ansehen)
API['lager.daten'] = { recht = 'lager.ansehen', fn = function(_, f, d)
    local fl = flaechen(f)
    local s = d.standort and F.standortDerFirma(f, d.standort) or nil
    local bestand = {}
    for _, x in ipairs(F.standorteVon(f)) do
        if not s or x.id == s.id then
            for item, b in pairs(Lager.bestand(f, x)) do
                bestand[item] = bestand[item] or { lager = 0, regal = 0 }
                bestand[item].lager, bestand[item].regal = bestand[item].lager + b.lager, bestand[item].regal + b.regal
            end
        end
    end
    local gesamt = Lager.gesamt(f)
    local set, l = {}, {}
    for item in pairs(bestand) do set[item] = true end
    for item in pairs(f.artikel or {}) do set[item] = true end
    for item in pairs(set) do
        local a = Lager.artikel(f, item) or {}
        local b = bestand[item] or { lager = 0, regal = 0 }
        l[#l + 1] = { item = item, label = label(item), lager = b.lager, regal = b.regal, gesamt = gesamt[item] or 0, vk = a.vk, b2b = a.b2b, ek = a.ek,
            mindest = a.mindest or 0, unter = (a.mindest or 0) > 0 and (gesamt[item] or 0) < a.mindest, karte = a.karte == true, kategorie = a.kategorie }
    end
    table.sort(l, function(a, b) return a.label < b.label end)
    local vorschlaege = {}
    for _, k in ipairs(Config.Grosshandel[F.typOf(f).katalog or ''] or {}) do vorschlaege[k.item] = true end
    for _, r in ipairs(Config.Rezepte[F.typOf(f).rezepte or ''] or {}) do vorschlaege[r.item] = true end
    local vl = {}
    for item in pairs(vorschlaege) do if not set[item] then vl[#vl + 1] = { item = item, label = label(item) } end end
    table.sort(vl, function(a, b) return a.label < b.label end)
    return true, { flaechen = fl, standort = s and s.id or nil, artikel = l, vorschlaege = vl, gastro = F.hatModul(f, 'gastro') and Config.Gastro.kategorien or nil }
end }

API['lager.artikel'] = { recht = 'lager.verwalten', modus = 'buero', fn = function(src, f, d)
    local item = type(d.item) == 'string' and d.item or nil
    if not item or not ox:Items(item) then return false, 'Unbekannter Artikel.' end
    if item:sub(1, 7) == 'WEAPON_' then return false, 'Waffen gibt es nicht als Artikel.' end
    local felder = {}
    local mindest = Validierung.zahl(d.mindest or 0, 0, Config.Artikel.maxMindest)
    if not mindest then return false, ('Mindestbestand 0 bis %d.'):format(Config.Artikel.maxMindest) end
    felder.mindest = mindest
    local a = Lager.artikel(f, item) or {}
    local vk = Validierung.zahl(d.vk or 0, 0, Config.Artikel.maxVk)
    local b2b = Validierung.zahl(d.b2b or 0, 0, Config.Artikel.maxVk)
    if not vk or not b2b then return false, 'Preise 0 bis 1.000.000 (0 = nicht im Angebot).' end
    if (vk ~= (a.vk or 0) or b2b ~= (a.b2b or 0)) and not F.darf(src, f, 'preise.setzen') then return false, 'Preise ändern: dafür fehlt dir das Recht.' end
    felder.vk = vk > 0 and vk or false
    felder.b2b = b2b > 0 and b2b or false
    -- Speisekarte (Gastronomie): Preis = Ladenpreis
    if F.hatModul(f, 'gastro') then
        local karte = d.karte == true
        if karte ~= (a.karte == true) and not F.darf(src, f, 'preise.setzen') then return false, 'Speisekarte ändern: dafür fehlt dir das Recht.' end
        if karte and vk <= 0 then return false, 'Für die Speisekarte braucht der Artikel einen Ladenpreis.' end
        local kat
        for _, k in ipairs(Config.Gastro.kategorien) do if k.key == d.kategorie then kat = k.key end end
        felder.karte = karte
        felder.kategorie = kat or false
    end
    Lager.artikelSpeichern(f, item, felder)
    Lager.shopAktualisieren(f)
    Audit.log(f.id, src, 'lager.artikel', { item = item, preis = vk, betrag = b2b, name = ('Mindestbestand %d'):format(mindest) })
    return true, ('%s gespeichert.'):format(label(item))
end }

API['lager.journal'] = { recht = 'lager.ansehen', modus = 'buero', fn = function(_, f, d)
    local seite = Validierung.zahl(d.seite or 0, 0, 10000) or 0
    local n = Config.Artikel.journalSeite
    local where, p = 'firma = ?', { f.id }
    local s = d.standort and F.standortDerFirma(f, d.standort)
    if s then where = where .. ' AND standort = ?' p[#p + 1] = s.id end
    if type(d.item) == 'string' and d.item ~= '' then where = where .. ' AND item = ?' p[#p + 1] = d.item:sub(1, 60) end
    local rows = MySQL.query.await(('SELECT id, standort, item, menge, art, ref, akteur_name, UNIX_TIMESTAMP(zeit) AS zeit FROM ds_firmen_lagerjournal WHERE %s ORDER BY id DESC LIMIT %d OFFSET %d')
        :format(where, n + 1, seite * n), p) or {}
    local mehr = #rows > n
    if mehr then rows[#rows] = nil end
    for _, r in ipairs(rows) do
        r.label = r.item == '*' and '–' or label(r.item)
        local st = F.standorte[r.standort or 0]
        r.flaeche = st and st.name or '–'
    end
    return true, { eintraege = rows, seite = seite, mehr = mehr }
end }

---Inventur einer Fläche: Ist (ox_inventory) gegen Soll (Summe Lagerjournal). Differenzen werden gebucht.
---Die erste Inventur einer Fläche erfasst den Anfangsbestand.
function Lager.inventur(src, f, s)
    local ist = {}
    for item, b in pairs(Lager.bestand(f, s)) do ist[item] = b.lager + b.regal end
    local soll = {}
    for _, r in ipairs(MySQL.query.await('SELECT item, SUM(menge) AS soll FROM ds_firmen_lagerjournal WHERE firma = ? AND standort = ? GROUP BY item', { f.id, s.id }) or {}) do
        if r.item ~= '*' then soll[r.item] = math.floor(tonumber(r.soll) or 0) end
    end
    local erste = (MySQL.scalar.await("SELECT COUNT(*) FROM ds_firmen_lagerjournal WHERE firma = ? AND standort = ? AND art IN ('anfangsbestand', 'inventur')", { f.id, s.id }) or 0) == 0
    local set, l, wert, abweichungen = {}, {}, 0, 0
    for item in pairs(ist) do set[item] = true end
    for item in pairs(soll) do set[item] = true end
    for item in pairs(set) do
        local i, so = ist[item] or 0, soll[item] or 0
        local diff = i - so
        local a = Lager.artikel(f, item)
        local ek = a and a.ek
        if diff ~= 0 then
            Lager.journal(f, s, item, diff, erste and 'anfangsbestand' or 'inventur', ('Inventur %s'):format(os.date('%d.%m.%Y')), src)
            if not erste then abweichungen = abweichungen + 1 end
        end
        if i > 0 or so ~= 0 then
            l[#l + 1] = { item = item, label = label(item), soll = so, ist = i, diff = diff, ek = ek, wert = ek and i * ek or nil }
            wert = wert + (ek and i * ek or 0)
        end
    end
    if erste then
        MySQL.insert.await('INSERT INTO ds_firmen_lagerjournal (firma, standort, item, menge, art, ref, akteur, akteur_name) VALUES (?, ?, ?, 0, ?, ?, ?, ?)',
            { f.id, s.id, '*', 'anfangsbestand', 'Erste Inventur', FW.cid(src), FW.name(src) })
    end
    table.sort(l, function(a, b) return a.label < b.label end)
    Audit.log(f.id, src, 'lager.inventur', { name = s.name, betrag = wert, anzahl = abweichungen })
    return { positionen = l, lagerwert = wert, erste = erste, abweichungen = abweichungen, flaeche = s.name, zeit = os.time() }
end

API['lager.inventur'] = { recht = 'lager.inventur', modus = 'buero', schwer = true, fn = function(src, f, d)
    local s = F.standortDerFirma(f, d.standort)
    if not s then return false, 'Fläche wählen.' end
    return true, Lager.inventur(src, f, s)
end }

---------------------------------------------------------------------------
-- Gewerbeflächen / Filialen
---------------------------------------------------------------------------

API['standorte.liste'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'standorte.verwalten') or F.darf(src, f, 'lager.ansehen')) then return false, 'KEIN_RECHT' end
    local frei = F.darf(src, f, 'standorte.verwalten') and Standorte.freieFuer(f) or {}
    -- übernommene Betriebe (z. B. Werkstätten) sind auch Standorte der Firma – Rückgabe im Reiter „Betriebe“
    local betriebe = {}
    for _, b in ipairs(Betriebe.von(f)) do
        local _, c = Betriebe.verfuegbar(b)
        betriebe[#betriebe + 1] = { key = b.key, label = b.label, pacht = b.pacht, coords = c and { x = c.x, y = c.y } or nil }
    end
    return true, { eigene = flaechen(f), betriebe = betriebe, frei = frei, max = F.branche(f).limits.standorte or 3, rueckkauf = Config.RueckkaufStadt,
        pacht = Standorte.pacht(f), faellig = f.faellig, konto = Finanzen.kontostand(f) }
end }

API['standorte.kaufen'] = { recht = 'standorte.verwalten', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Standorte.filialeKaufen(src, f, d.standort, Buchhaltung.schluessel(src, d.key))
end }

API['standorte.rueckgabe'] = { recht = 'standorte.verwalten', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Standorte.filialeZurueckgeben(src, f, d.standort, Buchhaltung.schluessel(src, d.key))
end }

---------------------------------------------------------------------------
-- Einkauf
---------------------------------------------------------------------------

API['einkauf.daten'] = { modus = 'buero', fn = function(src, f)
    if not (F.darf(src, f, 'einkauf.bestellen') or F.darf(src, f, 'bestellungen.bearbeiten')) then return false, 'KEIN_RECHT' end
    return true, { katalog = Einkauf.katalog(f), flaechen = flaechen(f), konto = F.darf(src, f, 'finanzen.ansehen') and Finanzen.kontostand(f) or nil,
        aufschlag = Config.LieferungAufschlag, min = Config.LieferungMin, bestellungen = Einkauf.bestellungen(f), maxPositionen = Config.Bestellungen.maxPositionen }
end }

API['einkauf.grosshandel'] = { recht = 'einkauf.bestellen', modus = 'buero', schwer = true, fn = function(src, f, d)
    return Einkauf.grosshandel(src, f, d.index, d.gebinde, d.standort, Buchhaltung.schluessel(src, d.key))
end }

API['einkauf.lieferanten'] = { recht = 'einkauf.bestellen', modus = 'buero', fn = function(_, f, d)
    return true, Einkauf.lieferanten(f, type(d.q) == 'string' and d.q:sub(1, 40) or '')
end }

API['einkauf.bestellen'] = { recht = 'einkauf.bestellen', modus = 'buero', schwer = true, fn = function(src, f, d) return Einkauf.bestellen(src, f, d) end }
API['einkauf.stornieren'] = { recht = 'einkauf.bestellen', modus = 'buero', fn = function(src, f, d) return Einkauf.stornieren(src, f, d.id) end }
API['bestellungen.annehmen'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', fn = function(src, f, d) return Einkauf.annehmen(src, f, d.id) end }
API['bestellungen.ablehnen'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', fn = function(src, f, d) return Einkauf.ablehnen(src, f, d.id) end }
API['bestellungen.liefern'] = { recht = 'bestellungen.bearbeiten', modus = 'buero', schwer = true, fn = function(src, f, d) return Einkauf.liefern(src, f, d.id, d.standort) end }
