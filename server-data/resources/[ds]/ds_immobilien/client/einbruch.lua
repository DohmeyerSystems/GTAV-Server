-- Einbruch und Polizei (Client): Möbel abbauen, Tresor aufbohren, Rammbock, Beschlagnahme; Schlüssel- und Zugriffsmenü.

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function polizist()
    local d = exports.qbx_core:GetPlayerData()
    return d and d.job and d.job.type == Config.Polizei.jobTyp and d.job.onduty
end

---------------------------------------------------------------------------
-- Tür-Menü: Rammbock (Polizei)
---------------------------------------------------------------------------

function ImmoTuerExtras(id, info, options)
    local o = info.objekt
    if o.frei or not polizist() then return end
    local p = lib.callback.await('ds_immo:server:polizeiInfo', false, id)
    if not p then return end
    options[#options + 1] = { title = 'Tür aufbrechen (Rammbock)', icon = 'shield-halved', disabled = not p.rammbock or not o.abgeschlossen,
        description = not p.rammbock and 'Du brauchst einen Rammbock' or (p.befehl and ('Durchsuchungsbefehl: %s'):format(p.befehl.grund) or 'Kein Befehl – nur bei Gefahr im Verzug'),
        onSelect = function()
            local gefahr
            if p.befehl then
                if lib.alertDialog({ header = 'Durchsuchung', content = ('Befehl #%d gegen **%s**:\n\n%s\n\nTür jetzt aufbrechen?'):format(p.befehl.id, p.befehl.ziel, p.befehl.grund), cancel = true, centered = true }) ~= 'confirm' then return end
            else
                local input = lib.inputDialog('Gefahr im Verzug', { { type = 'textarea', label = 'Begründung (wird protokolliert, Bewohner bekommt eine Mail)', required = true, min = 10, max = 200 } })
                if not input then return end
                gefahr = input[1]
            end
            lib.requestAnimDict('missheistfbi3b_ig7', 3000)
            TaskPlayAnim(cache.ped, 'missheistfbi3b_ig7', 'lift_fibagent_loop', 3.0, 3.0, -1, 49, 0, false, false, false)
            local fertig = lib.progressCircle({ duration = 4000, label = 'Tür aufbrechen …', position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true } })
            ClearPedTasks(cache.ped)
            if not fertig then return end
            PlaySoundFromCoord(-1, 'Door_Open', o.tuer.x, o.tuer.y, o.tuer.z, 'Lester1A_Sounds', false, 0, false)
            local ok, msg = lib.callback.await('ds_immo:server:rammen', false, id, gefahr)
            notify(msg or (ok and 'Offen.' or 'Nicht möglich.'), ok and 'success' or 'error')
        end }
end

---------------------------------------------------------------------------
-- Möbel: abbauen (Einbrecher), beschlagnahmen (Polizei)
---------------------------------------------------------------------------

function ImmoMoebelExtras(opts, immo, m, k)
    if m.bereich == 'innen' and not Config.Diebstahl.nichtMitnehmbar[k.kat] then
        opts[#opts + 1] = { name = 'ds_immo_stehlen', icon = 'fa-solid fa-hand-holding', label = 'Abbauen und mitnehmen', distance = 2.0,
            canInteract = function() return Drin and Drin.id == immo and ImmoRolle(immo) == nil and not polizist() end,
            onSelect = function()
                local ok, dauer = lib.callback.await('ds_immo:server:stehlenStart', false, m.id)
                if not ok then return notify(dauer or 'Nicht möglich.', 'error') end
                lib.requestAnimDict('mini@repair', 3000)
                TaskPlayAnim(cache.ped, 'mini@repair', 'fixing_a_ped', 3.0, 3.0, -1, 1, 0, false, false, false)
                local fertig = lib.progressCircle({ duration = dauer * 1000, label = ('%s abbauen …'):format(k.label), position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true } })
                ClearPedTasks(cache.ped)
                if not fertig then return end
                local res, msg = lib.callback.await('ds_immo:server:stehlen', false)
                notify(msg or 'Nicht möglich.', res and 'success' or 'error')
            end }
    end
    if k.kat == 'hinterzimmer' then
        opts[#opts + 1] = { name = 'ds_immo_beschlagnahmen', icon = 'fa-solid fa-gavel', label = 'Beschlagnahmen', distance = 2.0,
            canInteract = function() return polizist() end,
            onSelect = function()
                if lib.alertDialog({ header = 'Beschlagnahmen?', content = ('%s wird entfernt und protokolliert.'):format(k.label), cancel = true, centered = true }) ~= 'confirm' then return end
                local ok, msg = lib.callback.await('ds_immo:server:beschlagnahmen', false, m.id)
                notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
            end }
    end
end

---------------------------------------------------------------------------
-- Wandtresor aufbohren
---------------------------------------------------------------------------

function ImmoTresorBohren()
    local ok, d = lib.callback.await('ds_immo:server:bohrenStart', false)
    if not ok then return notify(d or 'Nicht möglich.', 'error') end
    lib.requestAnimDict('anim@heists@fleeca_bank@drilling', 3000)
    TaskPlayAnim(cache.ped, 'anim@heists@fleeca_bank@drilling', 'drill_straight_idle', 3.0, 3.0, -1, 1, 0, false, false, false)
    local fertig = lib.progressCircle({ duration = d.dauer * 1000, label = 'Tresor aufbohren …', position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true } })
    ClearPedTasks(cache.ped)
    if not fertig then return lib.callback.await('ds_immo:server:bohren', false, false) end
    local erfolg = lib.skillCheck(d.check, { 'w', 'a', 's', 'd' })
    local res, msg = lib.callback.await('ds_immo:server:bohren', false, erfolg)
    if not res and msg then notify(msg, 'error') end
end

---------------------------------------------------------------------------
-- Schlüssel und Zugriff (Verwaltung)
---------------------------------------------------------------------------

local function zugriffMenue(id, zurueck)
    local ok, d = lib.callback.await('ds_immo:server:zugriff', false, id, 'liste')
    if not ok then return notify(d or 'Kein Zugriff.', 'error') end
    local options = {
        { title = 'Gruppe hinzufügen', description = 'Alle Mitglieder eines Jobs oder einer Gang ab einem Rang kommen hinein (wie mit Schlüssel)', icon = 'plus', onSelect = function()
            local a = lib.inputDialog('Zugriff für', { { type = 'select', label = 'Art', options = { { value = 'job', label = 'Job/Firma' }, { value = 'gang', label = 'Gang/Gruppierung' } }, required = true, default = 'job' } })
            if not a then return end
            local liste = a[1] == 'gang' and d.gangs or d.jobs
            local input = lib.inputDialog('Zugriff für', {
                { type = 'select', label = a[1] == 'gang' and 'Gang' or 'Job', options = liste, required = true, searchable = true },
                { type = 'number', label = 'Ab Rang (0 = alle)', default = 0, min = 0, max = 20 },
            })
            if not input then return end
            local res, msg = lib.callback.await('ds_immo:server:zugriff', false, id, 'neu', { art = a[1], name = input[1], grad = input[2] })
            if not res then notify(msg or 'Nicht möglich.', 'error') end
            zugriffMenue(id, zurueck)
        end },
    }
    for i, z in ipairs(d.liste or {}) do
        options[#options + 1] = { title = z.label, description = ('%s · ab Rang %d – klicken zum Entfernen'):format(z.art == 'gang' and 'Gang' or 'Job', z.grad or 0), icon = z.art == 'gang' and 'people-group' or 'briefcase',
            onSelect = function()
                lib.callback.await('ds_immo:server:zugriff', false, id, 'weg', i)
                zugriffMenue(id, zurueck)
            end }
    end
    lib.registerContext({ id = 'ds_immo_zugriff', title = 'Zugriff für Gruppen', menu = 'ds_immo_schluesselitem', options = options })
    lib.showContext('ds_immo_zugriff')
end

function ImmoSchluesselMenue(id, zurueck)
    local S = Config.Schluessel
    lib.registerContext({ id = 'ds_immo_schluesselitem', title = 'Schlüssel und Zugriff', menu = zurueck, options = {
        { title = ('Hausschlüssel nachmachen (%s)'):format(money(S.nachmachen)), description = 'Schlüssel als Gegenstand – wer ihn hat, kommt hinein (auch weitergeben, verlieren, gestohlen werden)', icon = 'key',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:schluesselNachmachen', false, id)
                notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
            end },
        { title = ('Schloss tauschen (%s)'):format(money(S.schlossTauschen)), description = 'Alle bisherigen Hausschlüssel passen nicht mehr', icon = 'lock',
            onSelect = function()
                if lib.alertDialog({ header = 'Schloss tauschen?', content = 'Alle Hausschlüssel (Gegenstände) werden ungültig.', cancel = true, centered = true }) ~= 'confirm' then return end
                local ok, msg = lib.callback.await('ds_immo:server:schlossTauschen', false, id)
                notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
            end },
        { title = 'Zugriff für Job/Gang', description = 'z. B. Firmensitz oder Versteck', icon = 'people-group', arrow = true, onSelect = function() CreateThread(function() zugriffMenue(id, zurueck) end) end },
    } })
    lib.showContext('ds_immo_schluesselitem')
end
