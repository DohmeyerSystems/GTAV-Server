-- Phase 12: Ingame-Testprotokoll der Firmen-Checkliste (O–W). Ergebnisse gelten für das ganze Team; Bericht mit /testbericht.

local STATUS = {
    ok = { label = 'bestanden', icon = 'circle-check', farbe = '#30d158' },
    fehler = { label = 'Fehler', icon = 'circle-xmark', farbe = '#ff453a' },
    uebersprungen = { label = 'übersprungen', icon = 'forward', farbe = '#8e8e93' },
    offen = { label = 'offen', icon = 'circle', farbe = '#8e8e93' },
}

local zeigeAbschnitt

local function punktMenue(p, abschnitt)
    local function setzen(status, notiz)
        local ok, msg = lib.callback.await('ds_firmen:server:testErgebnis', false, p.id, status, notiz)
        lib.notify({ title = 'Testprotokoll', description = msg or '', type = ok and 'success' or 'error' })
        zeigeAbschnitt(abschnitt)
    end
    local options = { { title = p.text, readOnly = true } }
    if p.notiz and p.notiz ~= '' then options[#options + 1] = { title = 'Notiz', description = ('%s (%s)'):format(p.notiz, p.tester or '?'), readOnly = true } end
    for _, o in ipairs({
        { title = 'Bestanden', icon = 'circle-check', iconColor = STATUS.ok.farbe, onSelect = function() setzen('ok') end },
        { title = 'Fehler melden', description = 'Was ist passiert? (geht in den Testbericht)', icon = 'circle-xmark', iconColor = STATUS.fehler.farbe, onSelect = function()
            local i = lib.inputDialog(('Fehler bei %s'):format(p.id), { { type = 'textarea', label = 'Beobachtung (was erwartet, was passiert)', required = true, max = 300, autosize = true } })
            if i then setzen('fehler', i[1]) end
        end },
        { title = 'Übersprungen', description = 'z. B. zweite Person fehlt', icon = 'forward', onSelect = function() setzen('uebersprungen') end },
        { title = 'Zurücksetzen (offen)', icon = 'rotate-left', onSelect = function() setzen('offen') end },
    }) do options[#options + 1] = o end
    lib.registerContext({ id = 'ds_firmen_testpunkt', title = p.id, menu = 'ds_firmen_testabschnitt', options = options })
    lib.showContext('ds_firmen_testpunkt')
end

zeigeAbschnitt = function(abschnitt)
    local d = lib.callback.await('ds_firmen:server:testprotokoll', false)
    if not d then return end
    local options = {}
    for _, p in ipairs(d.punkte) do
        if p.abschnitt == abschnitt then
            local s = STATUS[p.status] or STATUS.offen
            options[#options + 1] = { title = ('%s · %s'):format(p.id, s.label), description = p.text, icon = s.icon, iconColor = s.farbe,
                onSelect = function() punktMenue(p, abschnitt) end }
        end
    end
    lib.registerContext({ id = 'ds_firmen_testabschnitt', title = ('Testprotokoll %s'):format(abschnitt), menu = 'ds_firmen_testprotokoll', options = options })
    lib.showContext('ds_firmen_testabschnitt')
end

RegisterCommand('testprotokoll', function()
    local d = lib.callback.await('ds_firmen:server:testprotokoll', false)
    if not d then return lib.notify({ title = 'Testprotokoll', description = 'Nur für das Team.', type = 'error' }) end
    local options = {}
    for _, a in ipairs(d.abschnitte) do
        local z = { ok = 0, fehler = 0, n = 0 }
        for _, p in ipairs(d.punkte) do
            if p.abschnitt == a.id then
                z.n = z.n + 1
                if p.status == 'ok' then z.ok = z.ok + 1 elseif p.status == 'fehler' then z.fehler = z.fehler + 1 end
            end
        end
        options[#options + 1] = { title = ('%s · %s'):format(a.id, a.titel), description = ('%d von %d bestanden%s'):format(z.ok, z.n, z.fehler > 0 and (', %d Fehler'):format(z.fehler) or ''),
            icon = z.fehler > 0 and 'triangle-exclamation' or (z.ok == z.n and 'circle-check' or 'list-check'), iconColor = z.fehler > 0 and STATUS.fehler.farbe or (z.ok == z.n and STATUS.ok.farbe or nil),
            progress = z.n > 0 and math.floor(z.ok * 100 / z.n) or 0, colorScheme = z.fehler > 0 and 'red' or 'green', arrow = true,
            onSelect = function() zeigeAbschnitt(a.id) end }
    end
    options[#options + 1] = { title = 'Bericht speichern', description = 'resources/[ds]/ds_firmen/testbericht.md – diese Datei an die Entwicklung schicken', icon = 'file-export',
        onSelect = function() ExecuteCommand('testbericht') end }
    lib.registerContext({ id = 'ds_firmen_testprotokoll', title = 'Testprotokoll Firmen 2.0', options = options })
    lib.showContext('ds_firmen_testprotokoll')
end, false)
TriggerEvent('chat:addSuggestion', '/testprotokoll', 'Ingame-Testprotokoll der Firmen-Checkliste (Team)')
