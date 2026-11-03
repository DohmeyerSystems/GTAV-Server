-- Makler-Agentur (Client): Inserat, Verkaufsauftrag, Privatverkauf-Angebot, Agentur-Übersicht (/agentur), Stempeluhr.

local function notify(msg, kind) lib.notify({ title = 'Agentur', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local AG = Config.Agentur

local function naheSpieler(radius)
    local list = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), radius or 8.0, false)) do
        local sid = GetPlayerServerId(p.id)
        list[#list + 1] = { value = tostring(sid), label = ('Person %d'):format(sid) }
    end
    return list
end

local function aufruf(name, ...)
    local ok, msg = lib.callback.await(name, false, ...)
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
    return ok
end

---Zusätzliche Punkte im Makler-Menü an der Tür
function ImmoMaklerExtras(id, o, options)
    options[#options + 1] = { title = 'Inserat schreiben', description = 'Text fürs Immobilienportal (leer = entfernen)', icon = 'newspaper', onSelect = function()
        local input = lib.inputDialog('Inserat', { { type = 'textarea', label = ('Text (max. %d Zeichen)'):format(AG.inseratLaenge), max = AG.inseratLaenge, autosize = true } })
        if input then aufruf('ds_immo:server:inserat', id, input[1] or '') end
    end }
    if not o.frei and o.art == 'kauf' then
        if o.verkauf then
            options[#options + 1] = { title = ('Privatverkauf: Angebot an Kunden (%s)'):format(money(o.verkauf.preis)), description = ('Auftrag des Eigentümers · Käufer zahlt %d %% Courtage'):format(math.floor(AG.auftragCourtage * 100)),
                icon = 'handshake', onSelect = function()
                    local leute = naheSpieler(10.0)
                    if #leute == 0 then return notify('Kein Kunde in der Nähe.', 'error') end
                    local input = lib.inputDialog('Angebot', { { type = 'select', label = 'Kunde', options = leute, required = true } })
                    if input then aufruf('ds_immo:server:maklerPrivatAngebot', id, tonumber(input[1])) end
                end }
            options[#options + 1] = { title = 'Verkaufsauftrag beenden', icon = 'xmark', onSelect = function() aufruf('ds_immo:server:auftragEnde', id) end }
        else
            options[#options + 1] = { title = 'Verkaufsauftrag anbieten', description = 'Eigentümer neben dir beauftragt die Agentur mit dem Verkauf', icon = 'file-signature', onSelect = function()
                local input = lib.inputDialog('Verkaufsauftrag', { { type = 'number', label = 'Verkaufspreis ($)', default = o.preis, min = 1000, required = true } })
                if input then aufruf('ds_immo:server:auftragAnbieten', id, input[1]) end
            end }
        end
    end
end

---Eigentümer: Auftrag zurückziehen (Verwaltung)
local alt = ImmoVerwaltungExtras
function ImmoVerwaltungExtras(options, e)
    if alt then alt(options, e) end
    local o = Objekte[e.id]
    if o and o.verkauf and e.rolle ~= 'Mieter' and e.rolle ~= 'Schlüssel' then
        options[#options + 1] = { title = ('Verkaufsauftrag zurückziehen (%s)'):format(money(o.verkauf.preis)), description = ('Makler: %s'):format(o.verkauf.makler or '?'), icon = 'file-circle-xmark',
            onSelect = function() aufruf('ds_immo:server:auftragEnde', e.id) end }
    end
end

---------------------------------------------------------------------------
-- Agentur-Übersicht
---------------------------------------------------------------------------

local function datum(t)
    local z = math.floor(t / 86400) + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    return ('%02d.%02d.'):format(doy - math.floor((153 * mp + 2) / 5) + 1, mp < 10 and mp + 3 or mp - 9)
end

local ART = { kauf = 'Verkauf', miete = 'Vermietung', privat = 'Privatverkauf' }

function AgenturMenue()
    local d = lib.callback.await('ds_immo:server:agentur', false)
    if not d then return notify('Nur für Makler.', 'error') end
    local options = {
        { title = d.betreiber and ('Betreiber: %s'):format(d.betreiber) or 'Staatsbetrieb (Stadt Los Santos)', icon = 'building', disabled = true,
            description = d.betreiber and 'Personal, Ränge, Finanzen: Tablet → Firma' or 'Personal und Ränge: Boss-Menü der Stadt' },
        { title = ('Provision: %d %% der Courtage'):format(math.floor(d.provision * 100)), icon = 'percent', disabled = true },
    }
    if d.konto then options[#options + 1] = { title = ('Agenturkonto: %s'):format(money(d.konto)), icon = 'building-columns', disabled = true } end
    if d.betreiber then
        options[#options + 1] = { title = d.imDienst and 'Im Dienst der Agentur' or 'Nicht im Agenturdienst', icon = 'clock', disabled = true,
            description = 'Stempeluhr im Büro' }
    end
    for _, m in ipairs(d.je or {}) do
        options[#options + 1] = { title = ('%s: %d Abschlüsse (30 Tage)'):format(m.name, m.n), description = ('Courtage %s · Provision %s'):format(money(m.courtage), money(m.provision)), icon = 'user-tie', disabled = true }
    end
    if #(d.auftraege or {}) > 0 then
        local sub = {}
        for _, a in ipairs(d.auftraege) do
            sub[#sub + 1] = { title = a.name, description = ('%s · Makler: %s'):format(money(a.preis), a.makler or '?'), icon = 'house', onSelect = function()
                SetNewWaypoint(a.tuer.x, a.tuer.y) notify('Route gesetzt.') end }
        end
        lib.registerContext({ id = 'ds_immo_auftraege', title = 'Verkaufsaufträge', menu = 'ds_immo_agentur', options = sub })
        options[#options + 1] = { title = ('Verkaufsaufträge (%d)'):format(#d.auftraege), icon = 'file-signature', menu = 'ds_immo_auftraege', arrow = true }
    end
    local liste = {}
    for _, r in ipairs(d.liste or {}) do
        liste[#liste + 1] = { title = ('%s · %s'):format(ART[r.art] or r.art, r.objekt), description = ('%s · %s · Courtage %s%s'):format(datum(r.zeit), r.kunde or '?', money(r.courtage),
            r.makler_name and (' · ' .. r.makler_name) or ''), icon = 'receipt', disabled = true }
    end
    if #liste > 0 then
        lib.registerContext({ id = 'ds_immo_abschluesse', title = 'Abschlüsse (30 Tage)', menu = 'ds_immo_agentur', options = liste })
        options[#options + 1] = { title = ('Abschlüsse (%d)'):format(#liste), icon = 'list', menu = 'ds_immo_abschluesse', arrow = true }
    end
    lib.registerContext({ id = 'ds_immo_agentur', title = 'Immobilienagentur', options = options })
    lib.showContext('ds_immo_agentur')
end

RegisterCommand('agentur', function() CreateThread(AgenturMenue) end, false)

-- Stempeluhr im Büro (nur relevant, wenn eine Firma die Agentur übernommen hat)
CreateThread(function()
    exports.ox_target:addSphereZone({ coords = AG.stempeluhr, radius = 1.0, options = {
        { name = 'ds_immo_agentur_dienst', icon = 'fa-solid fa-clock', label = 'Dienst in der Agentur (Stempeluhr)', distance = 2.0, onSelect = function()
            aufruf('ds_immo:server:agenturDienst')
        end },
        { name = 'ds_immo_agentur_menue', icon = 'fa-solid fa-building', label = 'Agentur-Übersicht', distance = 2.0,
            canInteract = function() local d = exports.qbx_core:GetPlayerData() return d and d.job and d.job.name == AG.betrieb.job end,
            onSelect = function() CreateThread(AgenturMenue) end },
    } })
end)
