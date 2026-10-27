-- Hintergrundtakte (Phase 9): Jeder Takt läuft geschützt – ein Lua-Fehler (z. B. eine kaputte Firma) beendet ihn nicht,
-- sondern wird gemeldet, und der nächste Durchlauf kommt wie geplant. Laufzeiten und Fehler zeigt /firmenstatus.
Takt = { liste = {} }
local F = Firmen

local function fehler(name, err)
    local t = Takt.liste[name]
    if t then
        t.fehler = t.fehler + 1
        t.letzterFehler = tostring(err):sub(1, 300)
        t.fehlerZeit = os.time()
    end
    print(('^1[ds_firmen] Fehler im Takt „%s“: %s^0'):format(name, tostring(err)))
    FW.log(('Fehler im Hintergrundtakt „%s“: %s'):format(name, tostring(err):sub(1, 300)))
end

---Element für Element geschützt ausführen (pairs-Tabelle oder Liste); ein Fehler betrifft nur dieses Element
function Takt.jeweils(name, liste, fn)
    for k, v in pairs(liste or {}) do
        local ok, err = pcall(fn, v, k)
        if not ok then fehler(name, err) end
    end
end

---Takt anlegen: fn alle `ms` Millisekunden (erst wenn die Firmen geladen sind)
---@param opts? { sofort: boolean } sofort = erster Lauf direkt nach dem Laden
function Takt.neu(name, ms, fn, opts)
    local t = { name = name, intervall = ms, laeufe = 0, fehler = 0, dauerMs = 0, maxMs = 0, zuletzt = 0 }
    Takt.liste[name] = t
    CreateThread(function()
        while not F.geladen do Wait(1000) end
        if not (opts and opts.sofort) then Wait(ms) end
        while true do
            local start = GetGameTimer()
            local ok, err = pcall(fn)
            local dauer = GetGameTimer() - start
            t.laeufe, t.zuletzt, t.dauerMs = t.laeufe + 1, os.time(), dauer
            if dauer > t.maxMs then t.maxMs = dauer end
            if not ok then fehler(name, err) end
            Wait(ms)
        end
    end)
    return t
end

---Zustand aller Takte (für /firmenstatus und Tests)
function Takt.status()
    local l = {}
    for _, t in pairs(Takt.liste) do l[#l + 1] = t end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end
