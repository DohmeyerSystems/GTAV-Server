-- Verwaltung (Client): „Meine Immobilien“ (/zuhause, auch aus der Ferne), Vermieten, Versorgung (Zähler, Internet, Licht,
-- Nachzahlen), Hypothek, finanzierter Kauf; Licht im Innenraum; Verbrauch bei Dusche, Herd usw.

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function tageBis(t) return t and t > 0 and math.max(0, math.ceil((t - GetCloudTimeAsInt()) / 86400)) or '?' end

---Datum aus Unix-Zeit (im Client gibt es kein os.date)
local function datum(t)
    if not t or t <= 0 then return '?' end
    local z = math.floor(t / 86400) + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    return ('%02d.%02d.%d'):format(d, m, yoe + era * 400 + (m <= 2 and 1 or 0))
end

local function naheSpieler(radius)
    local list = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), radius or 5.0, false)) do
        local sid = GetPlayerServerId(p.id)
        list[#list + 1] = { value = tostring(sid), label = ('Person %d'):format(sid) }
    end
    return list
end

local function aufruf(name, ...)
    local ok, msg = lib.callback.await(name, false, ...)
    if msg then notify(msg, ok and 'success' or 'error') end
    return ok
end

---------------------------------------------------------------------------
-- Verbrauch bei ds_alltag-Funktionen (Dusche, Toilette, Herd …)
---------------------------------------------------------------------------

---Funktion benutzen: erst Stadtwerke fragen (Sperre, Zähler), dann ds_alltag
function ImmoFunktion(funktion, opts)
    local ok, msg = lib.callback.await('ds_immo:server:funktion', false, funktion)
    if not ok then return notify(msg or 'Geht gerade nicht.', 'error') end
    exports.ds_alltag:Benutzen(funktion, opts)
end

---------------------------------------------------------------------------
-- Licht im Innenraum (aus = künstliche Lichter aus, nur für Spieler in diesem Objekt)
---------------------------------------------------------------------------

local lichtAus = false
CreateThread(function()
    while true do
        Wait(500)
        local o = Drin and Objekte[Drin.id]
        local soll = o ~= nil and (o.licht == false or o.stromAus == true)
        if soll ~= lichtAus then
            lichtAus = soll
            SetArtificialLightsState(soll or GlobalState.blackout == true)
            SetArtificialLightsStateAffectsVehicles(false)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and lichtAus then SetArtificialLightsState(GlobalState.blackout == true) end
end)

---Licht schalten (drinnen oder per Fernzugriff)
function ImmoLicht(id)
    local o = Objekte[id]
    if not o then return end
    aufruf('ds_immo:server:licht', id, o.licht == false)
end

---------------------------------------------------------------------------
-- Finanzierter Kauf (Tür-Menü eines freien Objekts)
---------------------------------------------------------------------------

function ImmoFinanzieren(id, o, f)
    if not f or not f.moeglich then return notify(f and f.grund or 'Finanzierung nicht möglich.', 'error') end
    local input = lib.inputDialog(('Finanzierung: %s'):format(o.name), {
        { type = 'number', label = ('Eigenkapital ($, mind. %s)'):format(money(f.minEigen)), default = f.minEigen, min = f.minEigen, max = o.preis - 1, required = true },
        { type = 'slider', label = 'Laufzeit (Wochen)', default = math.floor((f.laufzeit[1] + f.laufzeit[2]) / 2), min = f.laufzeit[1], max = f.laufzeit[2], step = 1 },
    })
    if not input then return end
    local eigen, wochen = math.floor(tonumber(input[1]) or 0), math.floor(tonumber(input[2]) or 0)
    local darlehen = o.preis - eigen
    local zins = math.floor(darlehen * f.zins * wochen + 0.5)
    local rate = math.ceil((darlehen + zins) / wochen)
    if lib.alertDialog({ header = 'Kaufvertrag mit Finanzierung', centered = true, cancel = true, labels = { confirm = 'Unterschreiben' },
        content = ('**%s** für **%s**\n\nJetzt vom Konto: %s Eigenkapital + %s Grunderwerbsteuer\n\nDarlehen der Staatsbank: **%s** über %d Wochen\nZinsen gesamt: %s\n**Wochenrate: %s**\n\nDie Immobilie dient als Sicherheit – bei Zahlungsausfall droht die Zwangsversteigerung.'):format(
            o.name, money(o.preis), money(eigen), money(f.steuer), money(darlehen), wochen, money(zins), money(rate)) }) ~= 'confirm' then return end
    aufruf('ds_immo:server:finanzieren', id, eigen, wochen)
end

---------------------------------------------------------------------------
-- Verwaltungsmenü eines Objekts
---------------------------------------------------------------------------

local function vermietenDialog(e)
    local leute = naheSpieler(5.0)
    if #leute == 0 then return notify('Der Mieter muss neben dir stehen.', 'error') end
    local r = e.info.vermietungRegeln
    local kOpts = {}
    for w = r.kaution[1], r.kaution[2] do kOpts[#kOpts + 1] = { value = tostring(w), label = w == 0 and 'Keine Kaution' or ('%d Wochenmiete(n)'):format(w) } end
    local input = lib.inputDialog(('Vermieten: %s'):format(e.name), {
        { type = 'select', label = 'Mieter', options = leute, required = true },
        { type = 'number', label = 'Kaltmiete pro Woche ($)', default = math.max(r.min, e.miete or 0), min = r.min, max = r.max, required = true },
        { type = 'select', label = 'Kaution', options = kOpts, default = kOpts[#kOpts].value, required = true },
    })
    if not input then return end
    aufruf('ds_immo:server:vermieten', e.id, tonumber(input[1]), input[2], tonumber(input[3]))
end

local function kostenText(e)
    local i = e.info or {}
    local vm, v = i.vermietung, i.versorgung or {}
    local z = v.zaehler
    local zeilen = {}
    if vm and vm.ichMieter then
        zeilen[#zeilen + 1] = '**Mietvertrag** mit dem Eigentümer'
        zeilen[#zeilen + 1] = ('Kaltmiete: %s/Woche · Grundgebühren: %s/Woche'):format(money(vm.miete), money(e.nebenkosten))
        zeilen[#zeilen + 1] = ('Kaution: %s (bei der Hausverwaltung)'):format(money(vm.kaution))
        zeilen[#zeilen + 1] = ('Nächste Abbuchung: %s (in %s Tag(en))'):format(datum(vm.faellig), tageBis(vm.faellig))
        if vm.ende then zeilen[#zeilen + 1] = ('**Gekündigt zum %s**'):format(datum(vm.ende)) end
        if vm.rueckstand > 0 then zeilen[#zeilen + 1] = ('**Rückstand: %d Woche(n), offen %s**'):format(vm.rueckstand, money(vm.offen)) end
    else
        zeilen[#zeilen + 1] = e.art == 'miete' and ('**Mietvertrag** (Hausverwaltung) · Miete %s/Woche'):format(money(e.miete)) or ('**Eigentum** · Kaufpreis %s'):format(money(e.preis))
        if e.art ~= 'miete' then zeilen[#zeilen + 1] = ('Grundsteuer: %s/Woche'):format(money(e.grundsteuer)) end
        if vm then
            zeilen[#zeilen + 1] = ('Vermietet an **%s**: %s/Woche (Grundgebühren und Verbrauch zahlt der Mieter)'):format(vm.name, money(vm.miete))
            if vm.rueckstand > 0 then zeilen[#zeilen + 1] = ('Mieter im Rückstand: %d Woche(n)'):format(vm.rueckstand) end
        else
            zeilen[#zeilen + 1] = ('Grundgebühren: %s/Woche · Strom/Wasser nach Verbrauch'):format(money(e.nebenkosten))
        end
        zeilen[#zeilen + 1] = ('Nächste Abbuchung: %s (in %s Tag(en))'):format(datum(e.faellig), tageBis(e.faellig))
        if (v.offen or 0) > 0 then zeilen[#zeilen + 1] = ('**Offen: %s (%d Woche(n) Rückstand)**'):format(money(v.offen), e.rueckstand or 0) end
    end
    if z then
        zeilen[#zeilen + 1] = ''
        zeilen[#zeilen + 1] = ('**Zähler seit %s Tag(en):** %s kWh Strom, %d l Wasser%s → bisher ca. %s'):format(tostring(z.tage), tostring(z.strom), z.wasser,
            z.internet > 0 and (', Internet ' .. money(z.internet)) or '', money(z.betrag))
        zeilen[#zeilen + 1] = ('Preise: %s/kWh, %s/1.000 l'):format(('$%.2f'):format(v.preise.strom), money(v.preise.wasser * 1000))
        if v.letzte then zeilen[#zeilen + 1] = ('Letzte Abrechnung: %s kWh, %d l, gesamt %s'):format(tostring(v.letzte.strom), v.letzte.wasser, money(v.letzte.betrag)) end
    end
    if v.gesperrt then zeilen[#zeilen + 1] = '\n**Strom und Wasser sind gesperrt** (offene Rechnungen).' end
    local h = i.hypothek
    if h then
        zeilen[#zeilen + 1] = ''
        zeilen[#zeilen + 1] = ('**Hypothek #%d:** Restschuld %s, Wochenrate %s, nächste Rate %s%s'):format(h.id, money(h.rest), money(h.rate), datum(h.faellig),
            h.mahnstufe > 0 and (' · **Mahnstufe %d** (Zwangsversteigerung ab %d)'):format(h.mahnstufe, h.ab) or '')
    end
    return table.concat(zeilen, '\n')
end

local verwaltungMenue -- forward

local function eintragLaden(id)
    for _, e in ipairs(lib.callback.await('ds_immo:server:meineVerwaltung', false) or {}) do
        if e.id == id then return e end
    end
end

verwaltungMenue = function(id, zurueck)
    local e = type(id) == 'table' and id or eintragLaden(id)
    if not e then return notify('Kein Zugriff auf dieses Objekt.', 'error') end
    local i = e.info or {}
    local v = i.versorgung or {}
    local drin = Drin and Drin.id == e.id
    local fern = not drin and v.internet
    local o = Objekte[e.id] or {}
    local options = {
        { title = e.adresse or e.name, description = ('%s · %s'):format(e.rolle, (Config.Typen[e.typ] or {}).label or e.typ), icon = 'house-user', disabled = true },
        { title = 'Kosten & Vertrag', description = v.gesperrt and 'Strom und Wasser gesperrt!' or 'Abbuchungen, Zähler, Rückstände', icon = 'file-invoice-dollar',
            onSelect = function()
                lib.alertDialog({ header = e.name, content = kostenText(e), centered = true, size = 'lg', labels = { confirm = 'OK' } })
                verwaltungMenue(e.id, zurueck)
            end },
    }
    local offen = (v.offen or 0) + ((i.vermietung and i.vermietung.ichMieter) and i.vermietung.offen or 0)
    if offen > 0 then
        options[#options + 1] = { title = ('Rückstand bezahlen (%s)'):format(money(offen)), description = 'Vom Bankkonto – hebt eine Sperre sofort auf', icon = 'money-bill-transfer',
            onSelect = function() aufruf('ds_immo:server:nachzahlen', e.id) end }
    end
    if e.rolle ~= 'Vermieter' then
        options[#options + 1] = { title = e.abgeschlossen and 'Aufschließen' or 'Abschließen', icon = e.abgeschlossen and 'lock-open' or 'lock',
            description = drin and nil or (v.internet and 'Smartes Schloss (Fernzugriff)' or 'Fernzugriff nur mit Internetanschluss'),
            disabled = not drin and not v.internet, onSelect = function()
                if drin then aufruf('ds_immo:server:abschliessen', e.id) else aufruf('ds_immo:server:fernSchloss', e.id) end
            end }
        if e.innen then
            options[#options + 1] = { title = o.licht == false and 'Licht einschalten' or 'Licht ausschalten', icon = 'lightbulb',
                description = v.gesperrt and 'Kein Strom' or (drin and nil or (v.internet and 'Fernzugriff' or 'Fernzugriff nur mit Internetanschluss')),
                disabled = v.gesperrt or (not drin and not fern), onSelect = function() ImmoLicht(e.id) end }
        end
    end
    if i.versorgung and e.rolle ~= 'Vermieter' and e.rolle ~= 'Schlüssel' then
        options[#options + 1] = { title = v.internet and 'Internet kündigen' or ('Internet bestellen (%s/Woche)'):format(money(v.internetPreis)),
            description = v.internet and v.internetLabel or ('%s – nötig für Fernzugriff auf Schloss und Licht'):format(v.internetLabel), icon = 'wifi',
            onSelect = function() aufruf('ds_immo:server:internet', e.id, not v.internet) end }
    end
    if i.vermietungRegeln and not i.vermietung and e.art == 'kauf' and e.innen then
        options[#options + 1] = { title = 'Vermieten', description = 'Mietvertrag mit einer Person neben dir (Miete und Kaution frei wählbar)', icon = 'file-signature',
            onSelect = function() vermietenDialog(e) end }
    end
    local vm = i.vermietung
    if vm then
        local titel = vm.ichMieter and 'Mietvertrag kündigen' or (vm.fristlos and 'Fristlos kündigen (Mietrückstand)' or ('Mieter kündigen (%d Tage Frist)'):format(i.vermietungRegeln and i.vermietungRegeln.frist or 7))
        options[#options + 1] = { title = titel, description = vm.ende and ('Gekündigt zum %s'):format(datum(vm.ende)) or (vm.ichMieter and 'Sofort; Kaution kommt zurück, wenn nichts offen ist' or ('Mieter: %s'):format(vm.name)),
            icon = 'door-closed', disabled = vm.ende ~= nil and not vm.ichMieter and not vm.fristlos, onSelect = function()
                if lib.alertDialog({ header = titel .. '?', content = vm.ichMieter and 'Deine Möbel kommen ins Möbellager. Vorher Schränke ausräumen!' or 'Der Mieter bekommt eine Mail.', cancel = true, centered = true }) ~= 'confirm' then return end
                aufruf('ds_immo:server:mietKuendigen', e.id)
            end }
    end
    if i.hypothek then
        local h = i.hypothek
        options[#options + 1] = { title = ('Hypothek tilgen (%s)'):format(money(h.rest)), description = ('Restschuld auf einmal vom Konto · Rate %s/Woche'):format(money(h.rate)), icon = 'building-columns',
            onSelect = function()
                if lib.alertDialog({ header = 'Sondertilgung', content = ('Restschuld **%s** jetzt vom Bankkonto zahlen?'):format(money(h.rest)), cancel = true, centered = true }) ~= 'confirm' then return end
                aufruf('ds_immo:server:hypothekTilgen', e.id)
            end }
    end
    if e.rolle == 'Eigentümer' or e.rolle == 'Mieter' then
        options[#options + 1] = { title = 'Schlüssel und Zugriff', description = 'Hausschlüssel nachmachen, Schloss tauschen, Zugriff für Job/Gang', icon = 'key', arrow = true,
            onSelect = function() ImmoSchluesselMenue(e.id, 'ds_immo_verwaltung') end }
    end
    if o.tuerKaputt and e.rolle ~= 'Schlüssel' then
        options[#options + 1] = { title = ('Tür reparieren (%s)'):format(money(Config.Polizei.reparatur)), description = 'Die Tür wurde aufgebrochen und lässt sich nicht abschließen', icon = 'hammer',
            onSelect = function() aufruf('ds_immo:server:tuerReparieren', e.id) end }
    end
    if e.rolle == 'Eigentümer' or e.rolle == 'Vermieter' or e.rolle == 'Mieter' then
        options[#options + 1] = { title = 'Ausbauten', description = 'Kameras, Bewegungsmelder, Wandtresor, Codeschlösser, Stellfläche, Klingelton', icon = 'screwdriver-wrench', arrow = true,
            onSelect = function() ImmoAusbauten(e.id, 'ds_immo_verwaltung') end }
    end
    if o.upgrades and o.upgrades.kamera and e.rolle ~= 'Vermieter' then
        options[#options + 1] = { title = 'Kameras ansehen', description = drin and nil or (v.internet and 'Fernzugriff' or 'Von unterwegs nur mit Internet'), icon = 'video',
            onSelect = function() ImmoKameras(e.id) end }
    end
    if ImmoVerwaltungExtras then ImmoVerwaltungExtras(options, e) end
    if not drin then
        options[#options + 1] = { title = 'Route zur Tür', icon = 'route', onSelect = function() SetNewWaypoint(e.tuer.x, e.tuer.y) notify('Route gesetzt.') end }
    end
    lib.registerContext({ id = 'ds_immo_verwaltung', title = ('Verwaltung: %s'):format(e.name), menu = zurueck, options = options })
    lib.showContext('ds_immo_verwaltung')
end

---@param id number Objekt-ID
---@param zurueck string|nil Kontextmenü, zu dem „Zurück“ führt
function VerwaltungMenue(id, zurueck) CreateThread(function() verwaltungMenue(id, zurueck) end) end

---„Meine Immobilien“: alle Objekte mit Rolle, auch aus der Ferne
function MeineImmobilien()
    local list = lib.callback.await('ds_immo:server:meineVerwaltung', false) or {}
    if #list == 0 then return notify('Du hast keine Immobilien und keine Schlüssel.', 'inform') end
    local options = {}
    for _, e in ipairs(list) do
        local v = e.info and e.info.versorgung or {}
        local warn = v.gesperrt and ' · Strom/Wasser gesperrt' or (((v.offen or 0) > 0 or (e.info.vermietung and e.info.vermietung.rueckstand > 0)) and ' · Rückstand' or '')
        options[#options + 1] = { title = e.name, description = ('%s · %s%s%s'):format(e.rolle, e.abgeschlossen and 'abgeschlossen' or 'offen', warn, e.adresse and ('\n' .. e.adresse) or ''),
            icon = v.gesperrt and 'triangle-exclamation' or (e.rolle == 'Vermieter' and 'file-signature' or 'house-user'), arrow = true,
            onSelect = function() VerwaltungMenue(e, 'ds_immo_meine') end }
    end
    lib.registerContext({ id = 'ds_immo_meine', title = 'Meine Immobilien', options = options })
    lib.showContext('ds_immo_meine')
end

RegisterCommand('zuhause', function() CreateThread(MeineImmobilien) end, false)
TriggerEvent('chat:addSuggestion', '/zuhause', 'Meine Immobilien: Schloss, Licht, Kosten, Vermietung, Hypothek')
exports('MeineImmobilien', function() CreateThread(MeineImmobilien) end)

---------------------------------------------------------------------------
-- Tablet-App „Immobilien“ (ds_tablet, html/apps/immobilien.js): Portal und Fernzugriff
---------------------------------------------------------------------------

local API = {}

function API.portal()
    local d = lib.callback.await('ds_immo:server:portal', false) or {}
    local pos = GetEntityCoords(cache.ped)
    for _, o in ipairs(d.liste or {}) do o.entfernung = math.floor(#(pos - vec3(o.x, o.y, o.z))) end
    return d
end

function API.meine() return lib.callback.await('ds_immo:server:meineVerwaltung', false) or {} end

function API.wegpunkt(d)
    local o = Objekte[tonumber(d and d.id) or 0]
    if not o then return false end
    SetNewWaypoint(o.tuer.x, o.tuer.y)
    return true
end

local function ergebnis(name, ...)
    local ok, msg = lib.callback.await(name, false, ...)
    return { ok = ok == true, msg = msg }
end

function API.schloss(d) return ergebnis('ds_immo:server:fernSchloss', tonumber(d.id)) end
function API.licht(d) return ergebnis('ds_immo:server:licht', tonumber(d.id), d.an == true) end
function API.internet(d) return ergebnis('ds_immo:server:internet', tonumber(d.id), d.an == true) end
function API.nachzahlen(d) return ergebnis('ds_immo:server:nachzahlen', tonumber(d.id)) end
function API.hypothekTilgen(d) return ergebnis('ds_immo:server:hypothekTilgen', tonumber(d.id)) end

---Ausführliche Verwaltung (Vermieten, Kündigen …) im Menü: Tablet schließen, Menü öffnen
function API.menue(d)
    if GetResourceState('ds_tablet') == 'started' then exports.ds_tablet:Schliessen() end
    SetTimeout(300, function() VerwaltungMenue(tonumber(d.id)) end)
    return true
end

exports('PortalApi', function(name, d)
    local f = API[name]
    if not f then return false end
    return f(type(d) == 'table' and d or {})
end)
