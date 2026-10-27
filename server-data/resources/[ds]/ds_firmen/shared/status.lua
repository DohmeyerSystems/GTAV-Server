-- Statusmaschinen für Aufträge und Angebote (Server prüft jeden Wechsel; NUI zeigt nur erlaubte Knöpfe).
--   recht  = nötiges Recht (eigene Aufträge: auftraege.bearbeiten; fremde zusätzlich auftraege.zuweisen)
--   system = nur das System (Rechnung gestellt/bezahlt/storniert), nie per Knopf
Status = {}

Status.Auftrag = {
    labels = {
        offen = 'Offen', in_arbeit = 'In Arbeit', wartet_material = 'Wartet auf Material', wartet_freigabe = 'Wartet auf Freigabe',
        abnahme = 'Zur Abnahme', abgeschlossen = 'Abgeschlossen', abgerechnet = 'Abgerechnet', bezahlt = 'Bezahlt', storniert = 'Storniert',
    },
    wechsel = {
        offen = { in_arbeit = {}, storniert = { recht = 'auftraege.erstellen' } },
        in_arbeit = { wartet_material = {}, wartet_freigabe = {}, abnahme = {}, storniert = { recht = 'auftraege.erstellen' } },
        wartet_material = { in_arbeit = {}, storniert = { recht = 'auftraege.erstellen' } },
        wartet_freigabe = { in_arbeit = {}, storniert = { recht = 'auftraege.erstellen' } },
        abnahme = { abgeschlossen = { recht = 'auftraege.abschliessen' }, in_arbeit = {} },
        abgeschlossen = { abgerechnet = { system = true }, storniert = { recht = 'auftraege.erstellen' } },
        abgerechnet = { bezahlt = { system = true }, abgeschlossen = { system = true } },
        bezahlt = {},
        storniert = {},
    },
    -- Beschriftung der Knöpfe (Tätigkeit statt Zustand)
    knoepfe = {
        in_arbeit = 'In Arbeit nehmen', wartet_material = 'Wartet auf Material', wartet_freigabe = 'Wartet auf Freigabe', abnahme = 'Zur Abnahme',
        abgeschlossen = 'Abnehmen & abschließen', storniert = 'Stornieren',
    },
    -- zählt als „offen“ (Limit, Übersicht)
    aktiv = { offen = true, in_arbeit = true, wartet_material = true, wartet_freigabe = true, abnahme = true, abgeschlossen = true, abgerechnet = true },
}

Status.Angebot = {
    labels = { entwurf = 'Entwurf', gesendet = 'Gesendet', angenommen = 'Angenommen', abgelehnt = 'Abgelehnt', abgelaufen = 'Abgelaufen' },
    wechsel = {
        entwurf = { gesendet = { recht = 'angebote.erstellen' } },
        gesendet = { angenommen = { recht = 'angebote.freigeben' }, abgelehnt = { recht = 'angebote.freigeben' }, abgelaufen = { system = true } },
        angenommen = {}, abgelehnt = {}, abgelaufen = {},
    },
}

---Ist der Wechsel erlaubt? → regel | nil, fehler
---@param maschine table Status.Auftrag | Status.Angebot
---@param system boolean? vom System ausgelöst
function Status.pruefen(maschine, von, nach, system)
    local w = maschine.wechsel[von]
    if not w then return nil, 'Unbekannter Status.' end
    local regel = w[nach]
    if not regel then return nil, ('Von „%s“ geht es nicht nach „%s“.'):format(maschine.labels[von] or von, maschine.labels[nach] or nach) end
    if regel.system and not system then return nil, 'Dieser Status wird automatisch gesetzt (Rechnung/Zahlung).' end
    return regel
end

---Nächste mögliche Status per Knopf (für die Oberfläche)
function Status.moeglich(maschine, von)
    local l = {}
    for nach, regel in pairs(maschine.wechsel[von] or {}) do
        if not regel.system then l[#l + 1] = { status = nach, label = (maschine.knoepfe or {})[nach] or maschine.labels[nach], recht = regel.recht } end
    end
    -- Stornieren immer zuletzt
    table.sort(l, function(a, b)
        if (a.status == 'storniert') ~= (b.status == 'storniert') then return b.status == 'storniert' end
        return a.status < b.status
    end)
    return l
end

---Positionen prüfen und Summe berechnen (Server rechnet, nie die NUI)
---@return table|nil positionen, integer|string summe_oder_fehler
function Status.positionen(roh, max)
    if type(roh) ~= 'table' then return nil, 'Mindestens eine Position angeben.' end
    local out, summe = {}, 0
    for i, p in ipairs(roh) do
        if i > max then return nil, ('Höchstens %d Positionen.'):format(max) end
        if type(p) ~= 'table' then return nil, 'Ungültige Position.' end
        local text = type(p.text) == 'string' and p.text:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ') or ''
        local menge, preis = tonumber(p.menge), tonumber(p.preis)
        if #text < 2 or #text > 80 then return nil, ('Position %d: Beschreibung 2–80 Zeichen.'):format(i) end
        if not menge or menge ~= math.floor(menge) or menge < 1 or menge > 1000 then return nil, ('Position %d: Menge 1–1.000.'):format(i) end
        if not preis or preis ~= math.floor(preis) or preis < 0 or preis > 1000000 then return nil, ('Position %d: Einzelpreis 0–1.000.000.'):format(i) end
        out[#out + 1] = { text = text, menge = menge, preis = preis }
        summe = summe + menge * preis
    end
    if #out == 0 then return nil, 'Mindestens eine Position angeben.' end
    if summe < 1 then return nil, 'Die Summe muss mindestens $1 sein.' end
    return out, summe
end

return Status
