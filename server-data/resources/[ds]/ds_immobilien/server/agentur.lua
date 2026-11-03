-- Makler-Agentur: Courtage/Vermittlung mit Provision für den Makler, Geld an die Agentur (Firmenkonto, wenn eine Firma den
-- Betrieb realestate:agentur in ds_firmen übernommen hat, sonst Job-Konto), Inserate, Verkaufsaufträge von Eigentümern
-- (Privatverkauf über Makler), Abschluss-Statistik, Stempeluhr.

local I = ImmoIntern
local AG = Config.Agentur
local money = I.money

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function grund(o) o.grundstueck = o.grundstueck or {} return o.grundstueck end
local function makler(src) return I.istMakler(src) or I.istAdmin(src) end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_immo_abschluesse` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `makler` varchar(50) DEFAULT NULL,
            `makler_name` varchar(100) DEFAULT NULL,
            `kunde` varchar(100) DEFAULT NULL,
            `immo_id` int(11) NOT NULL,
            `objekt` varchar(100) NOT NULL,
            `art` varchar(12) NOT NULL,
            `preis` int(11) NOT NULL DEFAULT 0,
            `courtage` int(11) NOT NULL DEFAULT 0,
            `provision` int(11) NOT NULL DEFAULT 0,
            `zeit` int(11) NOT NULL,
            PRIMARY KEY (`id`), KEY `zeit` (`zeit`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local function betreiber()
    if not I.started('ds_firmen') then return nil end
    local ok, b = pcall(function() return exports.ds_firmen:BetriebsBetreiber(AG.betrieb.job, AG.betrieb.kennung) end)
    return ok and b or nil
end

local function imBetriebsdienst(src)
    if not src or not I.started('ds_firmen') then return false end
    local ok, d = pcall(function() return exports.ds_firmen:BetriebsDienst(src) end)
    return ok and d and d.job == AG.betrieb.job and d.kennung == AG.betrieb.kennung
end

---Courtage/Vermittlung verbuchen: Provision an den Makler, Rest an die Agentur. Wird von server/main.lua aufgerufen.
function CourtageBuchen(maklerSrc, betrag, text, kunde, o, art, preis)
    betrag = math.floor(betrag or 0)
    if betrag <= 0 then return end
    local p = maklerSrc and I.getPlayer(maklerSrc)
    local provision = p and math.floor(betrag * AG.provision) or 0
    if provision > 0 then p.Functions.AddMoney('bank', provision, ('Provision %s'):format(o and o.name or text)) end
    local rest = betrag - provision
    local gebucht = false
    if betreiber() and imBetriebsdienst(maklerSrc) then
        local ok = pcall(function() gebucht = exports.ds_firmen:BetriebBuchen(maklerSrc, 'ein', rest, 'verkauf', text, kunde) == true end)
        gebucht = ok and gebucht
    end
    if not gebucht then I.firmenkontoBuchen(rest, text, kunde) end
    MySQL.insert('INSERT INTO ds_immo_abschluesse (makler, makler_name, kunde, immo_id, objekt, art, preis, courtage, provision, zeit) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { p and p.PlayerData.citizenid or nil, p and I.charName(maklerSrc) or nil, kunde, o and o.id or 0, o and o.name or '', art or 'kauf', math.floor(preis or 0), betrag, provision, os.time() })
    if provision > 0 then I.notify(maklerSrc, ('Provision: %s'):format(money(provision)), 'success', 'Agentur') end
end

---------------------------------------------------------------------------
-- Inserate
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:inserat', function(src, id, text)
    local o = ob(id)
    if not o or not makler(src) then return false, 'Nur Makler im Dienst.' end
    text = type(text) == 'string' and text:gsub('[<>]', ''):sub(1, AG.inseratLaenge) or ''
    if text == '' then grund(o).inserat = nil
    else
        local p = I.getPlayer(src)
        grund(o).inserat = { text = text, makler = I.charName(src), telefon = p and p.PlayerData.charinfo.phone or nil, datum = os.time() }
    end
    I.speichern(o)
    return true, text == '' and 'Inserat entfernt.' or 'Inserat veröffentlicht (Immobilienportal im Tablet).'
end)

---------------------------------------------------------------------------
-- Verkaufsauftrag (Eigentümer beauftragt Makler) und Privatverkauf über Makler
---------------------------------------------------------------------------

local function auftrag(o)
    local v = o.grundstueck and o.grundstueck.verkauf
    if v and o.besitzer and v.besitzer == o.besitzer and o.art == 'kauf' then return v end
end
VerkaufsAuftrag = auftrag

lib.callback.register('ds_immo:server:auftragAnbieten', function(src, id, preis)
    local o = ob(id)
    if not o or not makler(src) then return false, 'Nur Makler im Dienst.' end
    if not o.besitzer or o.art ~= 'kauf' then return false, 'Nur Eigentum lässt sich über einen Makler verkaufen.' end
    local besitzer = exports.qbx_core:GetPlayerByCitizenId(o.besitzer)
    local ziel = besitzer and I.spielerInNaehe(src, besitzer.PlayerData.source, 8.0)
    if not ziel then return false, 'Der Eigentümer muss neben dir stehen.' end
    preis = math.floor(tonumber(preis) or 0)
    if preis < 1000 or preis > 50000000 then return false, 'Ungültiger Preis.' end
    I.angebotSenden(src, ziel, { typ = 'auftrag', objekt = o.id, preis = preis, maklerCid = I.cidOf(src), maklerName = I.charName(src),
        text = ('Makler %s bietet an, **%s** für **%s** zu verkaufen.\n\nDer Käufer zahlt %d %% Courtage an die Agentur, du bekommst den vollen Preis (abzüglich einer offenen Hypothek). Du kannst den Auftrag jederzeit in der Verwaltung zurückziehen.'):format(
            I.charName(src), o.name, money(preis), math.floor(AG.auftragCourtage * 100)) })
    return true, 'Auftrag an den Eigentümer gesendet.'
end)

lib.callback.register('ds_immo:server:auftragEnde', function(src, id)
    local o = ob(id)
    if not o or not (I.istBesitzer(src, o) or makler(src)) then return false, 'Nicht möglich.' end
    if not auftrag(o) then return false, 'Kein Verkaufsauftrag.' end
    o.grundstueck.verkauf = nil
    I.speichern(o)
    return true, 'Verkaufsauftrag beendet.'
end)

lib.callback.register('ds_immo:server:maklerPrivatAngebot', function(src, id, ziel)
    local o = ob(id)
    local v = o and auftrag(o)
    if not v or not makler(src) then return false, 'Kein Verkaufsauftrag.' end
    ziel = I.spielerInNaehe(src, ziel, 10.0)
    if not ziel or I.cidOf(ziel) == o.besitzer then return false, 'Kunde muss in der Nähe sein.' end
    local courtage = math.floor(v.preis * AG.auftragCourtage)
    I.angebotSenden(src, ziel, { typ = 'maklerPrivat', objekt = o.id, preis = v.preis, courtage = courtage,
        text = ('Makler %s bietet dir **%s** zum Kauf an (Privatverkauf): **%s** + %s Grunderwerbsteuer + %s Courtage.%s'):format(
            I.charName(src), o.name, money(v.preis), money(v.preis * Config.Kosten.grunderwerbsteuer), money(courtage),
            o.vermietung and ('\n\nDas Objekt ist vermietet (%s/Woche) – der Mietvertrag läuft weiter.'):format(money(o.vermietung.miete)) or '') })
    return true, 'Angebot gesendet.'
end)

---Antworten auf Agentur-Angebote (aus server/main.lua)
function AgenturAngebot(src, a, o)
    if a.typ == 'auftrag' then
        if not I.istBesitzer(src, o) or o.art ~= 'kauf' then return false, 'Nicht mehr dein Objekt.' end
        grund(o).verkauf = { preis = a.preis, besitzer = o.besitzer, makler = a.maklerCid, maklerName = a.maklerName, seit = os.time() }
        I.speichern(o)
        I.notify(a.von, ('%s hat den Verkaufsauftrag für %s erteilt.'):format(I.charName(src), o.name), 'success', 'Agentur')
        return true, ('Verkaufsauftrag erteilt: %s für %s.'):format(o.name, money(a.preis))
    end
    -- Privatverkauf über Makler
    local v = auftrag(o)
    if not v or v.preis ~= a.preis then return false, 'Das Angebot gilt nicht mehr.' end
    local cid = I.cidOf(src)
    if cid == o.besitzer then return false, 'Das ist schon deins.' end
    if I.anzahlObjekte(cid) >= Config.MaxObjekte then return false, ('Du hast schon %d Immobilien (Maximum).'):format(Config.MaxObjekte) end
    local rest = HypothekRest and HypothekRest(o) or 0
    if rest > a.preis then return false, 'Auf dem Objekt liegt eine höhere Hypothek als der Preis.' end
    local steuer = math.floor(a.preis * Config.Kosten.grunderwerbsteuer)
    local gesamt = a.preis + steuer + a.courtage
    if not I.bankAbbuchen(src, gesamt, ('Kauf %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(gesamt)) end
    local alt, altName = o.besitzer, o.besitzerName
    if rest > 0 then HypothekAbloesen(o, rest, 'Ablösung aus Verkauf') end
    if a.preis - rest > 0 then exports.qbx_core:AddMoney(alt, 'bank', a.preis - rest, ('Verkauf %s (über Makler)'):format(o.name)) end
    I.staatskasse(steuer, ('Grunderwerbsteuer %s'):format(o.name), I.charName(src))
    CourtageBuchen(a.von, a.courtage, ('Courtage %s'):format(o.name), I.charName(src), o, 'privat', a.preis)
    -- Möbel des Verkäufers zurück (vermietet: Möbel des Mieters bleiben), alle raus
    I.moebelZurueckAlle(o, alt, o.vermietung and alt or nil)
    for s in pairs(I.insassen[o.id] or {}) do
        if not (o.vermietung and I.cidOf(s) == o.vermietung.cid) then
            I.rausSetzenAlle(s, o.id)
            TriggerClientEvent('ds_immo:client:vorDieTuer', s, o.tuer)
        end
    end
    o.grundstueck.verkauf = nil
    I.uebergeben(o, src, 'kauf', a.preis)
    local ap = exports.qbx_core:GetPlayerByCitizenId(alt)
    if ap then TriggerClientEvent('ds_immo:client:meineNeu', ap.PlayerData.source) I.notify(ap.PlayerData.source, ('%s wurde verkauft (%s).'):format(o.name, money(a.preis)), 'success') end
    I.mail(alt, 'Immobilienagentur Los Santos', ('Verkauft: %s'):format(o.name),
        ('Guten Tag %s,\n\n%s wurde für %s verkauft.%s Der Betrag ist auf Ihrem Konto. Ihre Möbel liegen im Möbellager.\n\nMit freundlichen Grüßen'):format(
            altName or '', o.name, money(a.preis), rest > 0 and (' Davon wurden %s Hypothek abgelöst.'):format(money(rest)) or ''))
    I.notify(a.von, ('%s hat %s gekauft.'):format(I.charName(src), o.name), 'success', 'Agentur')
    I.log(('Privatverkauf über Makler: %s (#%d) von %s an %s für %s (Courtage %s)'):format(o.name, o.id, altName or alt, I.charName(src), money(a.preis), money(a.courtage)), { source = src })
    return true, ('Glückwunsch! %s gehört jetzt dir (bezahlt %s).'):format(o.name, money(gesamt))
end

---------------------------------------------------------------------------
-- Agentur-Übersicht (Makler) und Stempeluhr
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:agentur', function(src)
    local p = I.getPlayer(src)
    if not p or p.PlayerData.job.name ~= AG.betrieb.job then return nil end
    local b = betreiber()
    local chef = p.PlayerData.job.isboss or (p.PlayerData.job.grade and p.PlayerData.job.grade.level or 0) >= 3
    local konto
    if b and imBetriebsdienst(src) then
        local ok, k = pcall(function() return exports.ds_firmen:BetriebKontostand(src) end)
        konto = ok and k or nil
    elseif not b and chef and I.started('Renewed-Banking') then
        konto = tonumber(exports['Renewed-Banking']:getAccountMoney(AG.betrieb.job)) or nil
    end
    local seit = os.time() - 30 * 86400
    local ich = p.PlayerData.citizenid
    local liste = MySQL.query.await(chef and 'SELECT * FROM ds_immo_abschluesse WHERE zeit >= ? ORDER BY id DESC LIMIT 25'
        or 'SELECT * FROM ds_immo_abschluesse WHERE zeit >= ? AND makler = ? ORDER BY id DESC LIMIT 25', chef and { seit } or { seit, ich }) or {}
    local je = {}
    for _, r in ipairs(MySQL.query.await('SELECT makler_name, COUNT(*) AS n, SUM(courtage) AS c, SUM(provision) AS p FROM ds_immo_abschluesse WHERE zeit >= ? GROUP BY makler_name ORDER BY c DESC', { seit }) or {}) do
        if chef or r.makler_name == I.charName(src) then je[#je + 1] = { name = r.makler_name or 'Ohne Makler', n = r.n, courtage = tonumber(r.c) or 0, provision = tonumber(r.p) or 0 } end
    end
    local auftraege = {}
    for _, o in pairs(I.objekte) do
        local v = auftrag(o)
        if v then auftraege[#auftraege + 1] = { id = o.id, name = o.name, preis = v.preis, makler = v.maklerName, tuer = o.tuer } end
    end
    return { betreiber = b and b.name or nil, imDienst = imBetriebsdienst(src), chef = chef, konto = konto, liste = liste, je = je, auftraege = auftraege, provision = AG.provision }
end)

lib.callback.register('ds_immo:server:agenturDienst', function(src)
    if not betreiber() then return false, 'Die Agentur ist ein Staatsbetrieb – Dienst wie gewohnt über das Karriere-Tablet.' end
    if not I.started('ds_firmen') then return false, 'Firmensystem nicht erreichbar.' end
    if #(I.pedPos(src) - AG.stempeluhr) > 4.0 then return false, 'Zu weit von der Stempeluhr.' end
    local ok, a, b = pcall(function() return exports.ds_firmen:BetriebDienst(src, AG.betrieb.job, AG.betrieb.kennung) end)
    if not ok then return false, 'Fehler.' end
    return a, b
end)
