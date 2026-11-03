-- Verwaltung: Vermietung durch Eigentümer an Spieler, Versorgung (Strom/Wasser nach Verbrauch, Internet, Licht, Sperre),
-- Fernzugriff („Meine Immobilien“), Finanzierung (Hypothek über die Staatsbank, Raten zieht ds_firmen ein, ds_bank zeigt sie).

local I = ImmoIntern
local V, VM, H = Config.Versorgung, Config.Vermietung, Config.Hypothek
local WOCHE = Config.Kosten.intervallTage * 86400
local money = I.money
local bankRB = exports['Renewed-Banking']

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function vs(o) o.versorgung = o.versorgung or {} return o.versorgung end
local function r1(x) return math.floor((x or 0) * 10 + 0.5) / 10 end

local function meineNeu(cid)
    local p = cid and exports.qbx_core:GetPlayerByCitizenId(cid)
    if p then TriggerClientEvent('ds_immo:client:meineNeu', p.PlayerData.source) end
end

local function hinweis(cid, msg, kind)
    local p = cid and exports.qbx_core:GetPlayerByCitizenId(cid)
    if p then I.notify(p.PlayerData.source, msg, kind) end
end

---------------------------------------------------------------------------
-- Versorgung
---------------------------------------------------------------------------

local geaendert = {}

---Offene Wochen dessen, der die Versorgung zahlt (Mieter bzw. Eigentümer/Firmenmieter)
local function zahlerRueckstand(o) return o.vermietung and (o.vermietung.rueckstand or 0) or (o.rueckstand or 0) end

---Strom und Wasser gesperrt (Rückstand beim Bewohner)?
function VersorgungGesperrt(o) return o.besitzer ~= nil and zahlerRueckstand(o) >= V.sperreAb end

local function internetAn(o) return vs(o).internetAb ~= nil end
local function lichtAn(o) return o.vorlage ~= nil and vs(o).licht ~= false and not VersorgungGesperrt(o) end

local function verbrauchen(o, strom, wasser)
    local v = vs(o)
    v.strom = (v.strom or 0) + (strom or 0)
    v.wasser = (v.wasser or 0) + (wasser or 0)
    geaendert[o.id] = true
end
VersorgungVerbrauch = verbrauchen -- server/alltag.lua (Klima)

---Internet-Tage seit der letzten Abrechnung (anteilig)
local function internetTage(v, jetzt)
    return (v.internetTage or 0) + (v.internetAb and math.max(0, jetzt - v.internetAb) / 86400 or 0)
end

---Zählerstand seit der letzten Abrechnung (mit anteiliger Grundlast) und voraussichtliche Kosten
local function zaehler(o, jetzt)
    local v = vs(o)
    local tage = math.min(28, math.max(0, (jetzt - (v.seit or (jetzt - WOCHE))) / 86400))
    local strom = (v.strom or 0) + (V.grundlast[o.typ] or 3) * tage
    local wasser = v.wasser or 0
    local inet = math.floor(V.internet.preis * math.min(internetTage(v, jetzt), 28) / 7 + 0.5)
    return { strom = r1(strom), wasser = math.floor(wasser), internet = inet, tage = r1(tage),
        betrag = math.floor(strom * V.preis.strom + wasser * V.preis.wasser + inet + 0.5) }
end

---Abrechnung Stadtwerke (setzt die Zähler zurück) → { betrag, text }
function VersorgungAbrechnen(o, jetzt)
    local v = vs(o)
    local z = zaehler(o, jetzt)
    v.letzte = { strom = z.strom, wasser = z.wasser, internet = z.internet, betrag = z.betrag, zeit = jetzt }
    v.strom, v.wasser, v.seit, v.internetTage = 0, 0, jetzt, 0
    if v.internetAb then v.internetAb = jetzt end
    geaendert[o.id] = nil
    return { betrag = z.betrag, text = ('Stadtwerke %s (%s kWh, %d l%s)'):format(o.name, tostring(z.strom), z.wasser, z.internet > 0 and ', Internet' or '') }
end

-- Verbrauch: Anwesenheit und eingeschaltetes Licht (jede Minute), Speichern alle 10 Minuten
CreateThread(function()
    local n = 0
    while true do
        Wait(60000)
        for id, o in pairs(I.objekte) do
            if o.besitzer then
                local leute = 0
                for _ in pairs(I.insassen[id] or {}) do leute = leute + 1 end
                local strom = leute * V.anwesend / 60
                if lichtAn(o) then strom = strom + (V.licht[o.typ] or 0.3) / 60 end
                if strom > 0 then verbrauchen(o, strom, 0) end
            end
        end
        n = n + 1
        if n % 10 == 0 then
            for id in pairs(geaendert) do
                local o = I.objekte[id]
                if o then MySQL.update('UPDATE ds_immobilien SET versorgung = ? WHERE id = ?', { json.encode(o.versorgung or {}), id }) end
            end
            geaendert = {}
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(geaendert) do
        local o = I.objekte[id]
        if o then MySQL.update.await('UPDATE ds_immobilien SET versorgung = ? WHERE id = ?', { json.encode(o.versorgung or {}), id }) end
    end
end)

---Dusche, Toilette, Herd … im Objekt: Verbrauch zählen; bei Sperre geht es nicht
lib.callback.register('ds_immo:server:funktion', function(src, funktion)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local f = V.funktion[funktion]
    if not o or not o.besitzer or not f then return true end -- draußen/öffentlich: nicht gezählt
    if VersorgungGesperrt(o) then
        if (f.wasser or 0) > 0 then return false, 'Kein Wasser – die Stadtwerke haben wegen offener Rechnungen gesperrt.' end
        if (f.strom or 0) > 0 then return false, 'Kein Strom – die Stadtwerke haben wegen offener Rechnungen gesperrt.' end
    end
    verbrauchen(o, f.strom, f.wasser)
    if DreckPlus then DreckPlus(o, Config.Alltag.dreck.funktion[funktion]) end
    return true
end)

---Darf der Spieler aus der Ferne steuern (Schlüssel + Internet im Objekt)?
local function fernOk(src, o)
    if not I.hatSchluessel(src, o) then return false, 'Dafür brauchst du einen Schlüssel.' end
    if not internetAn(o) then return false, 'Fernzugriff braucht einen Internetanschluss im Objekt.' end
    return true
end

lib.callback.register('ds_immo:server:licht', function(src, id, an)
    local o = ob(id)
    if not o or not o.besitzer or not o.vorlage then return false, 'Nicht möglich.' end
    if I.drinnen[src] ~= o.id then
        local ok, msg = fernOk(src, o)
        if not ok then return false, msg end
    end
    if VersorgungGesperrt(o) then return false, 'Kein Strom – gesperrt wegen offener Rechnungen.' end
    vs(o).licht = an == true
    geaendert[o.id] = true
    I.senden(o)
    return true, an and 'Licht an.' or 'Licht aus.'
end)

lib.callback.register('ds_immo:server:fernSchloss', function(src, id)
    local o = ob(id)
    if not o or not o.besitzer then return false, 'Nicht möglich.' end
    local ok, msg = fernOk(src, o)
    if not ok then return false, msg end
    if VersorgungGesperrt(o) then return false, 'Das smarte Schloss hat keinen Strom.' end
    o.abgeschlossen = not o.abgeschlossen
    I.speichern(o)
    I.senden(o)
    I.log(('%s schließt %s (#%d) aus der Ferne %s'):format(I.charName(src), o.name, o.id, o.abgeschlossen and 'ab' or 'auf'), { source = src })
    return true, o.abgeschlossen and 'Abgeschlossen (Fernzugriff).' or 'Aufgeschlossen (Fernzugriff).'
end)

lib.callback.register('ds_immo:server:internet', function(src, id, an)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Den Anschluss bestellt, wer dort wohnt.' end
    local v = vs(o)
    local jetzt = os.time()
    if an and not v.internetAb then
        v.internetAb = jetzt
    elseif not an and v.internetAb then
        v.internetTage = internetTage(v, jetzt)
        v.internetAb = nil
    else
        return false, 'Unverändert.'
    end
    geaendert[o.id] = true
    I.speichern(o)
    return true, an and ('%s bestellt (%s/Woche, anteilig mit den Nebenkosten).'):format(V.internet.label, money(V.internet.preis)) or 'Internetanschluss gekündigt.'
end)

---Offene Beträge sofort bezahlen (hebt die Sperre auf)
lib.callback.register('ds_immo:server:nachzahlen', function(src, id)
    local o = ob(id)
    if not o then return false end
    local cid = I.cidOf(src)
    local vm = o.vermietung
    if vm and vm.cid == cid then
        local summe = (vm.offenMiete or 0) + (vm.offenNK or 0)
        if summe <= 0 then return false, 'Nichts offen.' end
        if not I.bankAbbuchen(src, summe, ('Nachzahlung Miete %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(summe)) end
        if (vm.offenMiete or 0) > 0 then exports.qbx_core:AddMoney(o.besitzer, 'bank', vm.offenMiete, ('Mietnachzahlung %s'):format(o.name)) end
        I.staatskasse(vm.offenNK or 0, ('Nebenkosten %s'):format(o.name), I.charName(src))
        vm.offenMiete, vm.offenNK, vm.rueckstand = 0, 0, 0
        I.speichern(o)
        I.senden(o)
        hinweis(o.besitzer, ('%s hat die offene Miete für %s nachgezahlt.'):format(vm.name, o.name), 'success')
        return true, ('%s nachgezahlt. Strom und Wasser sind wieder frei.'):format(money(summe))
    end
    if o.besitzer ~= cid then return false, 'Nicht dein Objekt.' end
    local offen = vs(o).offen or 0
    if offen <= 0 then return false, 'Nichts offen.' end
    if not I.bankAbbuchen(src, offen, ('Nachzahlung %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(offen)) end
    if o.art == 'miete' then I.firmenkonto(offen, ('Nachzahlung %s'):format(o.name), o.besitzerName)
    else I.staatskasse(offen, ('Nachzahlung %s'):format(o.name), o.besitzerName) end
    vs(o).offen, o.rueckstand = 0, 0
    I.speichern(o)
    I.senden(o)
    return true, ('%s nachgezahlt. Der Rückstand ist ausgeglichen.'):format(money(offen))
end)

---------------------------------------------------------------------------
-- Vermietung durch den Eigentümer
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:vermieten', function(src, id, ziel, miete, kautionWochen)
    local o = ob(id)
    if not o or not I.istBesitzer(src, o) or o.art ~= 'kauf' then return false, 'Nur Eigentümer können vermieten.' end
    if o.vermietung then return false, 'Das Objekt ist schon vermietet.' end
    if not o.vorlage then return false, 'Garagen ohne Innenraum lassen sich nicht vermieten.' end
    ziel = I.spielerInNaehe(src, ziel)
    if not ziel then return false, 'Der Mieter muss neben dir stehen.' end
    miete = math.floor(tonumber(miete) or 0)
    if miete < VM.minMiete or miete > VM.maxMiete then return false, ('Miete zwischen %s und %s pro Woche.'):format(money(VM.minMiete), money(VM.maxMiete)) end
    kautionWochen = math.max(VM.kautionWochen[1], math.min(VM.kautionWochen[2], math.floor(tonumber(kautionWochen) or 0)))
    local kaution = miete * kautionWochen
    local nk = I.nebenkosten(o)
    I.angebotSenden(src, ziel, { typ = 'vermietung', objekt = o.id, preis = miete, kaution = kaution,
        text = ('%s bietet dir einen Mietvertrag für **%s** an:\n\nKaltmiete **%s/Woche**, Grundgebühren %s/Woche, Strom/Wasser nach Verbrauch.\nKaution: %s (liegt bei der Hausverwaltung).\n\nFällig jetzt: erste Wochenmiete + Kaution = **%s**.'):format(
            I.charName(src), o.name, money(miete), money(nk), money(kaution), money(miete + kaution)) })
    return true, 'Mietangebot gesendet – warte auf die Unterschrift.'
end)

function VermietungAngenommen(src, a, o)
    local vermieter = a.von
    if not I.getPlayer(vermieter) or not I.istBesitzer(vermieter, o) or o.vermietung then return false, 'Das Angebot gilt nicht mehr.' end
    local cid = I.cidOf(src)
    if I.anzahlObjekte(cid) >= Config.MaxObjekte then return false, ('Du hast schon %d Immobilien (Maximum).'):format(Config.MaxObjekte) end
    if not I.bankAbbuchen(src, a.preis + a.kaution, ('Miete + Kaution %s'):format(o.name)) then
        return false, ('Dein Konto reicht nicht (%s).'):format(money(a.preis + a.kaution))
    end
    exports.qbx_core:AddMoney(o.besitzer, 'bank', a.preis, ('Miete %s'):format(o.name))
    local jetzt = os.time()
    o.vermietung = { cid = cid, name = I.charName(src), miete = a.preis, kaution = a.kaution, seit = jetzt, faellig = jetzt + WOCHE, rueckstand = 0, offenMiete = 0, offenNK = 0 }
    -- Mieter übernimmt Schloss und Zähler: bisherige Schlüssel ungültig, neue Zählerperiode
    I.schluessel[o.id] = {}
    MySQL.query.await('DELETE FROM ds_immo_schluessel WHERE immo_id = ?', { o.id })
    if SchlossTauschen then SchlossTauschen(o) end
    local v = vs(o)
    v.strom, v.wasser, v.seit, v.internetAb, v.internetTage, v.licht = 0, 0, jetzt, nil, 0, false
    o.abgeschlossen = true
    I.speichern(o)
    I.senden(o)
    TriggerClientEvent('ds_immo:client:meineNeu', src)
    TriggerClientEvent('ds_immo:client:meineNeu', vermieter)
    I.notify(vermieter, ('%s hat den Mietvertrag für %s unterschrieben (%s/Woche).'):format(o.vermietung.name, o.name, money(a.preis)), 'success')
    I.mail(cid, ('Vermieter %s'):format(o.besitzerName or ''), ('Mietvertrag %s'):format(o.name),
        ('Mietvertrag\n\nObjekt: %s%s\nKaltmiete: %s pro Woche (Abbuchung wöchentlich)\nGrundgebühren: %s pro Woche, Strom und Wasser nach Verbrauch\nKaution: %s (treuhänderisch bei der Hausverwaltung)\n\nKündigung durch den Mieter jederzeit, durch den Vermieter mit %d Tagen Frist; bei %d offenen Mieten fristlos.'):format(
            o.name, I.adresseVon(o) and (' · ' .. I.adresseVon(o)) or '', money(a.preis), money(I.nebenkosten(o)), money(a.kaution), VM.kuendigungsfristTage, VM.fristlosAb))
    I.log(('%s vermietet %s (#%d) an %s für %s/Woche, Kaution %s'):format(o.besitzerName, o.name, o.id, o.vermietung.name, money(a.preis), money(a.kaution)), { source = src })
    return true, ('Mietvertrag unterschrieben. %s gehört jetzt zu deinen Immobilien.'):format(o.name)
end

---Mietverhältnis beenden: Kaution verrechnen, Möbel des Mieters ins Möbellager, alle raus, Schloss getauscht
function VermietungBeenden(o, grund, ohneRaussetzen)
    local vm = o.vermietung
    if not vm then return end
    local kaution = vm.kaution or 0
    local anEigentuemer = math.min(kaution, vm.offenMiete or 0)
    local anStaat = math.min(kaution - anEigentuemer, vm.offenNK or 0)
    local zurueck = kaution - anEigentuemer - anStaat
    if anEigentuemer > 0 and o.besitzer then exports.qbx_core:AddMoney(o.besitzer, 'bank', anEigentuemer, ('Kaution einbehalten %s'):format(o.name)) end
    I.staatskasse(anStaat, ('Nebenkosten aus Kaution %s'):format(o.name), vm.name)
    if zurueck > 0 then exports.qbx_core:AddMoney(vm.cid, 'bank', zurueck, ('Mietkaution zurück %s'):format(o.name)) end
    I.moebelZurueck(o, o.besitzer, vm.cid)
    if not ohneRaussetzen then
        for s in pairs(I.insassen[o.id] or {}) do
            I.rausSetzen(s, o.id)
            TriggerClientEvent('ds_immo:client:vorDieTuer', s, o.tuer)
        end
    end
    o.vermietung = nil
    if SchlossTauschen then SchlossTauschen(o) end
    I.schluessel[o.id] = {}
    MySQL.query.await('DELETE FROM ds_immo_schluessel WHERE immo_id = ?', { o.id })
    local v = vs(o)
    v.strom, v.wasser, v.seit, v.internetAb, v.internetTage = 0, 0, os.time(), nil, 0
    o.abgeschlossen = true
    I.speichern(o)
    I.senden(o)
    I.mail(vm.cid, 'Hausverwaltung Los Santos', ('Mietende %s'):format(o.name),
        ('Guten Tag,\n\ndas Mietverhältnis für %s ist beendet (%s).\n\nKaution: %s – davon einbehalten %s, zurück auf Ihr Konto %s.\nIhre Möbel liegen in Ihrem Möbellager.\n\nMit freundlichen Grüßen'):format(
            o.name, grund, money(kaution), money(anEigentuemer + anStaat), money(zurueck)))
    if o.besitzer then
        I.mail(o.besitzer, 'Hausverwaltung Los Santos', ('Mietende %s'):format(o.name),
            ('Guten Tag,\n\ndas Mietverhältnis mit %s für %s ist beendet (%s).%s\n\nMit freundlichen Grüßen'):format(vm.name, o.name, grund,
                anEigentuemer > 0 and ('\n\nAus der Kaution an Sie: %s.'):format(money(anEigentuemer)) or ''))
    end
    meineNeu(vm.cid)
    meineNeu(o.besitzer)
    I.log(('Mietverhältnis %s (#%d) mit %s beendet: %s'):format(o.name, o.id, vm.name, grund))
end

---Wöchentliche Mietabrechnung des Mieters und Kündigungstermin
function VermietungPruefen(o, jetzt)
    local vm = o.vermietung
    if vm.ende and vm.ende <= jetzt then return VermietungBeenden(o, 'Ende der Kündigungsfrist') end
    if (vm.faellig or 0) > jetzt then return end
    vm.faellig = vm.faellig + WOCHE
    local nk = I.nebenkosten(o)
    local strom = VersorgungAbrechnen(o, jetzt)
    local nkGesamt = nk + strom.betrag
    local offen = (vm.offenMiete or 0) + (vm.offenNK or 0)
    local betrag = vm.miete + nkGesamt + offen
    local text = ('Miete + Nebenkosten %s'):format(o.name)
    local aufstellung = ('- Kaltmiete: %s\n- Grundgebühren: %s\n- %s: %s%s'):format(money(vm.miete), money(nk), strom.text, money(strom.betrag),
        offen > 0 and ('\n- Rückstand: %s'):format(money(offen)) or '')
    if (exports.qbx_core:GetMoney(vm.cid, 'bank') or 0) >= betrag and exports.qbx_core:RemoveMoney(vm.cid, 'bank', betrag, text) then
        exports.qbx_core:AddMoney(o.besitzer, 'bank', vm.miete + (vm.offenMiete or 0), ('Mieteingang %s (%s)'):format(o.name, vm.name))
        I.staatskasse(nk + strom.betrag + (vm.offenNK or 0), ('Nebenkosten %s'):format(o.name), vm.name)
        vm.offenMiete, vm.offenNK, vm.rueckstand = 0, 0, 0
        hinweis(vm.cid, ('%s abgebucht: %s'):format(text, money(betrag)))
        I.mail(vm.cid, 'Hausverwaltung Los Santos', ('Abrechnung %s'):format(o.name),
            ('Guten Tag,\n\nfür %s wurden %s abgebucht:\n\n%s\n\nNächste Abbuchung: %s\n\nMit freundlichen Grüßen'):format(o.name, money(betrag), aufstellung, os.date('%d.%m.%Y', vm.faellig)))
        I.speichern(o)
        I.senden(o)
        return
    end
    vm.rueckstand = (vm.rueckstand or 0) + 1
    vm.offenMiete = (vm.offenMiete or 0) + vm.miete
    vm.offenNK = (vm.offenNK or 0) + nkGesamt
    hinweis(vm.cid, ('%s konnte nicht abgebucht werden (%s). Rückstand: %d Woche(n).'):format(text, money(betrag), vm.rueckstand), 'error')
    hinweis(o.besitzer, ('Mietausfall %s: %s ist %d Woche(n) im Rückstand.'):format(o.name, vm.name, vm.rueckstand), 'error')
    I.mail(vm.cid, 'Hausverwaltung Los Santos', ('Zahlungserinnerung %s'):format(o.name),
        ('Guten Tag,\n\n%s über %s konnte nicht abgebucht werden:\n\n%s\n\nRückstand: %d Woche(n). Ab %d Wochen sperren die Stadtwerke Strom und Wasser, ab %d darf der Vermieter fristlos kündigen, ab %d wird geräumt.\n\nMit freundlichen Grüßen'):format(
            text, money(betrag), aufstellung, vm.rueckstand, V.sperreAb, VM.fristlosAb, VM.raeumungAb))
    if vm.rueckstand >= VM.raeumungAb then return VermietungBeenden(o, ('Räumung wegen %d offener Mieten'):format(vm.rueckstand)) end
    I.speichern(o)
    I.senden(o)
end

lib.callback.register('ds_immo:server:mietKuendigen', function(src, id)
    local o = ob(id)
    local vm = o and o.vermietung
    if not vm then return false, 'Kein Mietverhältnis.' end
    local cid = I.cidOf(src)
    if vm.cid == cid then
        VermietungBeenden(o, 'Kündigung durch den Mieter')
        hinweis(o.besitzer, ('%s hat den Mietvertrag für %s gekündigt.'):format(vm.name, o.name), 'inform')
        return true, 'Mietvertrag gekündigt. Deine Möbel sind im Möbellager.'
    end
    if o.besitzer ~= cid then return false, 'Nicht dein Objekt.' end
    if (vm.rueckstand or 0) >= VM.fristlosAb then
        VermietungBeenden(o, ('Fristlose Kündigung wegen %d offener Mieten'):format(vm.rueckstand))
        return true, 'Fristlos gekündigt – das Objekt ist geräumt.'
    end
    if vm.ende then return false, ('Bereits gekündigt zum %s.'):format(os.date('%d.%m.%Y', vm.ende)) end
    vm.ende = os.time() + VM.kuendigungsfristTage * 86400
    I.speichern(o)
    I.mail(vm.cid, ('Vermieter %s'):format(o.besitzerName or ''), ('Kündigung %s'):format(o.name),
        ('Guten Tag,\n\nhiermit kündige ich das Mietverhältnis für %s fristgerecht zum %s.\n\nBitte räumen Sie bis dahin Ihre Schränke aus; Ihre Möbel kommen beim Auszug in Ihr Möbellager.\n\nMit freundlichen Grüßen\n%s'):format(
            o.name, os.date('%d.%m.%Y', vm.ende), o.besitzerName or ''))
    hinweis(vm.cid, ('Dein Vermieter hat %s zum %s gekündigt.'):format(o.name, os.date('%d.%m.%Y', vm.ende)), 'error')
    return true, ('Gekündigt zum %s (%d Tage Frist).'):format(os.date('%d.%m.%Y', vm.ende), VM.kuendigungsfristTage)
end)

---------------------------------------------------------------------------
-- Hypothek (Staatsbank, ds_kredite mit art = 'hypothek')
---------------------------------------------------------------------------

local function kreditZeile(id) return id and MySQL.single.await('SELECT * FROM ds_kredite WHERE id = ?', { id }) or nil end
local function laufend(r) return r and (r.status == 'aktiv' or r.status == 'inkasso') end

local function staatStand()
    if not I.started('Renewed-Banking') then return 0 end
    return tonumber(bankRB:getAccountMoney(Config.Kosten.staatskonto)) or 0
end

---Restschuld der Hypothek auf dem Objekt (0 = keine); räumt erledigte Verweise auf
function HypothekRest(o)
    if not o.hypothek then return 0 end
    local r = kreditZeile(o.hypothek)
    if not laufend(r) then
        o.hypothek = nil
        I.speichern(o)
        return 0
    end
    return r.rest
end

---Betrag an die Staatsbank (aus einem Verkaufserlös o. ä., also schon vorhandenes Geld) und Hypothek schließen
function HypothekAbloesen(o, betrag, art)
    local r = kreditZeile(o.hypothek)
    o.hypothek = nil
    I.speichern(o)
    if not laufend(r) then return end
    local zahlung = math.max(0, math.min(math.floor(betrag), r.rest))
    if zahlung > 0 then I.staatskasse(zahlung, ('%s Hypothek #%d (%s)'):format(art, r.id, o.name), r.name) end
    local rest = r.rest - zahlung
    MySQL.update.await('UPDATE ds_kredite SET rest = ?, gezahlt = gezahlt + ?, status = ?, mahnstufe = ? WHERE id = ?',
        { math.max(0, rest), zahlung, rest > 0 and 'abgeschrieben' or 'getilgt', rest > 0 and r.mahnstufe or 0, r.id })
    I.mail(r.schuldner, 'Staatsbank Los Santos', ('Hypothek #%d %s'):format(r.id, rest > 0 and 'ausgefallen' or 'abgelöst'),
        rest > 0 and ('%s: %s wurden aus dem Erlös für %s getilgt, %s sind ausgefallen. Die Staatsbank vergibt Ihnen keine Kredite mehr.'):format(art, money(zahlung), o.name, money(rest))
        or ('%s: Die Hypothek auf %s ist mit %s vollständig abgelöst.'):format(art, o.name, money(zahlung)))
end

---Laufend prüfen: getilgt → Verweis weg; Inkasso ab Mahnstufe X → Zwangsversteigerung
function HypothekPruefen(o)
    local r = kreditZeile(o.hypothek)
    if not laufend(r) then
        o.hypothek = nil
        I.speichern(o)
        return
    end
    if r.status ~= 'inkasso' or (r.mahnstufe or 0) < H.versteigerungAb then return end
    local alt = o.besitzer
    local erloes = math.floor(o.preis * H.versteigerungQuote)
    local abgeloest = math.min(erloes, r.rest)
    HypothekAbloesen(o, abgeloest, 'Zwangsversteigerung')
    local ueber = erloes - abgeloest
    I.mail(alt, 'Amtsgericht Los Santos', ('Zwangsversteigerung %s'):format(o.name),
        ('Guten Tag,\n\nweil die Hypothek #%d nicht bedient wurde (Mahnstufe %d), wurde %s zwangsversteigert. Erlös %s, davon an die Staatsbank %s.%s\n\nAmtsgericht Los Santos'):format(
            r.id, r.mahnstufe, o.name, money(erloes), money(abgeloest), ueber > 0 and (' Überschuss an Sie: %s.'):format(money(ueber)) or ''))
    I.freigeben(o, ('Zwangsversteigerung (Hypothek #%d)'):format(r.id))
    if ueber > 0 then exports.qbx_core:AddMoney(alt, 'bank', ueber, ('Überschuss Zwangsversteigerung %s'):format(o.name)) end
end

---Bedingungen für eine Finanzierung → { moeglich, grund, minEigen, laufzeit, zins }
local function finanzierungInfo(src, o)
    local cid = I.cidOf(src)
    local d = { minEigen = math.ceil(o.preis * H.eigenkapital), laufzeit = H.laufzeit, zins = H.zinsProWoche, steuer = math.floor(o.preis * Config.Kosten.grunderwerbsteuer) }
    local function nein(g) d.grund = g return d end
    if not I.started('ds_firmen') then return nein('Die Staatsbank ist gerade nicht erreichbar.') end
    local p = I.getPlayer(src)
    if not p or p.PlayerData.job.name == 'unemployed' then return nein('Ohne Arbeit gibt es keine Finanzierung.') end
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_kredite WHERE schuldner_typ = 'person' AND schuldner = ? AND status = 'abgeschrieben'", { cid })) or 0) > 0 then
        return nein('Nach einem Zahlungsausfall finanziert die Staatsbank nichts mehr.')
    end
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM ds_kredite WHERE schuldner_typ = 'person' AND schuldner = ? AND art = 'hypothek' AND status IN ('aktiv', 'inkasso')", { cid })) or 0) >= H.maxAktiv then
        return nein(('Höchstens %d laufende Hypotheken.'):format(H.maxAktiv))
    end
    d.moeglich = true
    return d
end

lib.callback.register('ds_immo:server:finanzieren', function(src, id, eigen, wochen)
    local o = ob(id)
    if not o or o.besitzer or o.preis <= 0 then return false, 'Nicht möglich.' end
    if #(I.pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 5.0 then return false, 'Zu weit entfernt.' end
    local f = finanzierungInfo(src, o)
    if not f.moeglich then return false, f.grund end
    local cid = I.cidOf(src)
    if I.anzahlObjekte(cid) >= Config.MaxObjekte then return false, ('Du hast schon %d Immobilien (Maximum).'):format(Config.MaxObjekte) end
    eigen = math.floor(tonumber(eigen) or 0)
    wochen = math.floor(tonumber(wochen) or 0)
    if eigen < f.minEigen or eigen >= o.preis then return false, ('Eigenkapital zwischen %s und %s.'):format(money(f.minEigen), money(o.preis - 1)) end
    if wochen < H.laufzeit[1] or wochen > H.laufzeit[2] then return false, ('Laufzeit %d–%d Wochen.'):format(H.laufzeit[1], H.laufzeit[2]) end
    local darlehen = o.preis - eigen
    local zins = math.floor(darlehen * H.zinsProWoche * wochen + 0.5)
    local rate = math.ceil((darlehen + zins) / wochen)
    if staatStand() < darlehen then return false, 'Die Staatsbank kann gerade nicht finanzieren (Staatskasse).' end
    if not I.bankAbbuchen(src, eigen + f.steuer, ('Eigenkapital + Grunderwerbsteuer %s'):format(o.name)) then
        return false, ('Dein Konto reicht nicht (%s Eigenkapital + %s Grunderwerbsteuer).'):format(money(eigen), money(f.steuer))
    end
    if not bankRB:removeAccountMoney(Config.Kosten.staatskonto, darlehen) then
        I.getPlayer(src).Functions.AddMoney('bank', eigen + f.steuer, ('Rückbuchung %s'):format(o.name))
        return false, 'Die Staatsbank kann gerade nicht finanzieren (Staatskasse).'
    end
    bankRB:handleTransaction(Config.Kosten.staatskonto, 'Hypothek', darlehen, ('Hypothek %s'):format(o.name), 'Staatskasse', 'Staatsbank', 'withdraw')
    I.staatskasse(f.steuer, ('Grunderwerbsteuer %s'):format(o.name), I.charName(src))
    I.firmenkonto(o.preis, ('Verkauf %s (finanziert)'):format(o.name), I.charName(src))
    local kid = MySQL.insert.await([[INSERT INTO ds_kredite (schuldner_typ, schuldner, name, antragsteller, betrag, wochen, zins, rate, rest, status, zweck, art, faellig, entschieden_von)
        VALUES ('person', ?, ?, ?, ?, ?, ?, ?, ?, 'aktiv', ?, 'hypothek', ?, 'Immobilienfinanzierung')]],
        { cid, I.charName(src), cid, darlehen, wochen, zins, rate, darlehen + zins, ('Hypothek %s'):format(o.name):sub(1, 120), os.time() + WOCHE })
    I.uebergeben(o, src, 'kauf', o.preis)
    o.hypothek = kid
    I.speichern(o)
    I.mail(cid, 'Staatsbank Los Santos', ('Hypothek #%d bewilligt'):format(kid),
        ('Finanzierung %s\n\nKaufpreis: %s\nEigenkapital: %s\nDarlehen: %s über %d Wochen\nZinsen: %s\nWochenrate: %s (erste in 7 Tagen, Abbuchung vom Bankkonto)\n\nDie Immobilie dient als Sicherheit: Ab Mahnstufe %d wird sie zwangsversteigert. Sondertilgung jederzeit über „Meine Immobilien“.'):format(
            o.name, money(o.preis), money(eigen), money(darlehen), wochen, money(zins), money(rate), H.versteigerungAb))
    I.log(('%s kauft %s (#%d) finanziert: Eigenkapital %s, Hypothek #%d %s über %d Wochen'):format(I.charName(src), o.name, o.id, money(eigen), kid, money(darlehen), wochen), { source = src })
    return true, ('Glückwunsch! %s gehört jetzt dir. Hypothek #%d: %s Wochenrate über %d Wochen.'):format(o.name, kid, money(rate), wochen)
end)

lib.callback.register('ds_immo:server:hypothekTilgen', function(src, id)
    local o = ob(id)
    if not o or not I.istBesitzer(src, o) then return false, 'Nicht dein Objekt.' end
    local rest = HypothekRest(o)
    if rest <= 0 then return false, 'Keine laufende Hypothek.' end
    if not I.bankAbbuchen(src, rest, ('Sondertilgung Hypothek %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(rest)) end
    HypothekAbloesen(o, rest, 'Sondertilgung')
    return true, ('Hypothek vollständig getilgt (%s).'):format(money(rest))
end)

---------------------------------------------------------------------------
-- Infos für Tür-Menü und „Meine Immobilien“
---------------------------------------------------------------------------

function VerwaltungInfo(src, o)
    local r = {}
    local besitzer, bewohner = I.istBesitzer(src, o), I.istBewohner(src, o)
    local jetzt = os.time()
    if bewohner or besitzer then
        local v = vs(o)
        r.versorgung = { licht = vs(o).licht ~= false, internet = internetAn(o), gesperrt = VersorgungGesperrt(o), zaehler = (bewohner or not o.vermietung) and zaehler(o, jetzt) or nil,
            letzte = (bewohner or not o.vermietung) and v.letzte or nil, offen = besitzer and v.offen or nil, preise = V.preis, internetPreis = V.internet.preis, internetLabel = V.internet.label }
    end
    if o.vermietung and (besitzer or bewohner) then
        local vm = o.vermietung
        r.vermietung = { name = vm.name, miete = vm.miete, kaution = vm.kaution, faellig = vm.faellig, rueckstand = vm.rueckstand or 0, ende = vm.ende,
            offen = (vm.offenMiete or 0) + (vm.offenNK or 0), fristlos = (vm.rueckstand or 0) >= VM.fristlosAb, ichMieter = bewohner and not besitzer }
    end
    if besitzer and o.hypothek then
        local k = kreditZeile(o.hypothek)
        if laufend(k) then r.hypothek = { id = k.id, betrag = k.betrag, rest = k.rest, rate = k.rate, faellig = k.faellig, mahnstufe = k.mahnstufe, status = k.status, ab = H.versteigerungAb } end
    end
    if not o.besitzer and o.preis > 0 then r.finanzierung = finanzierungInfo(src, o) end
    r.vermietungRegeln = besitzer and { kaution = VM.kautionWochen, min = VM.minMiete, max = VM.maxMiete, frist = VM.kuendigungsfristTage } or nil
    return r
end

lib.callback.register('ds_immo:server:meineVerwaltung', function(src)
    local cid = I.cidOf(src)
    local list = {}
    for _, o in pairs(I.objekte) do
        local rolle
        if o.besitzer == cid then rolle = o.art == 'miete' and 'Mieter' or (o.vermietung and 'Vermieter' or 'Eigentümer')
        elseif o.vermietung and o.vermietung.cid == cid then rolle = 'Mieter'
        elseif I.schluessel[o.id] and I.schluessel[o.id][cid] then rolle = 'Schlüssel' end
        if rolle then
            list[#list + 1] = { id = o.id, name = o.name, adresse = I.adresseVon(o), typ = o.typ, rolle = rolle, tuer = o.tuer, innen = o.vorlage ~= nil,
                abgeschlossen = o.abgeschlossen, art = o.art, preis = o.preis, miete = o.miete, faellig = o.faellig, rueckstand = o.rueckstand,
                nebenkosten = I.nebenkosten(o), grundsteuer = I.grundsteuer(o), info = VerwaltungInfo(src, o) }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

---------------------------------------------------------------------------
-- Immobilienportal (Tablet-App „Immobilien“): freie Objekte mit Eckdaten
---------------------------------------------------------------------------

lib.callback.register('ds_immo:server:portal', function(src)
    local list = {}
    for _, o in pairs(I.objekte) do
        local auftrag = VerkaufsAuftrag and VerkaufsAuftrag(o)
        if (not o.besitzer and (o.preis > 0 or o.miete > 0)) or auftrag then
            local v = o.vorlage and Config.Vorlagen[o.vorlage]
            local ins = o.grundstueck and o.grundstueck.inserat
            list[#list + 1] = {
                privat = auftrag and { makler = auftrag.maklerName, vermietet = o.vermietung ~= nil } or nil,
                inserat = ins and { text = ins.text, makler = ins.makler, telefon = ins.telefon } or nil,
                id = o.id, name = o.name, adresse = I.adresseVon(o), typ = o.typ, typLabel = (Config.Typen[o.typ] or {}).label or o.typ,
                innen = v and v.label or nil, moebliert = v and not (v.shell and not v.moebliert) or false,
                preis = auftrag and auftrag.preis or o.preis, miete = auftrag and 0 or o.miete, x = o.tuer.x, y = o.tuer.y, z = o.tuer.z,
                garage = o.garage and ((o.garage.plaetze) or (Config.Typen[o.typ] or {}).stellplaetze or 1) or 0,
                flaeche = o.garten and math.floor(o.garten.flaeche or Grenze.flaeche(o.garten.punkte)) or 0,
                nebenkosten = I.nebenkosten(o), grundsteuer = I.grundsteuer(o),
                steuer = math.floor((auftrag and auftrag.preis or o.preis) * Config.Kosten.grunderwerbsteuer), kaution = o.miete * Config.Kosten.kautionWochen,
            }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    local cid = I.cidOf(src)
    return { liste = list, anzahl = cid and I.anzahlObjekte(cid) or 0, max = Config.MaxObjekte,
        hypothek = { eigenkapital = H.eigenkapital, laufzeit = H.laufzeit, zins = H.zinsProWoche } }
end)
