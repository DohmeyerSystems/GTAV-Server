-- Streife (Client): /streifecheck – zeigt, warum Blaulicht, Numpad-Tasten oder Ausrüstung gerade nicht gehen.
-- Ausgabe als Meldung und ausführlich in der F8-Konsole.

local TASTEN = {
    { 'ds_streife_blaulicht', 'Blaulicht' }, { 'ds_streife_sirene', 'Sirene' }, { 'ds_streife_horn', 'Presslufthorn' },
    { 'ds_streife_takedown', 'Flutlicht' }, { 'ds_streife_such', 'Suchscheinwerfer' }, { 'ds_streife_seiten', 'Seitenlicht' },
    { 'ds_streife_scanner', 'Scanner' }, { 'ds_streife_abfrage', 'Abfrage' }, { 'ds_streife_kontrolle', 'Kontrolle' },
    { 'ds_streife_radar', 'Radar' }, { 'ds_streife_radar_fest', 'Radar festhalten' },
}

local function taste(name)
    local t = GetControlInstructionalButton(0, joaat('+' .. name) | 0x80000000, true) or ''
    return t:sub(1, 2) == 't_' and t:sub(3) or t
end

RegisterCommand('streifecheck', function()
    local zeilen = {}
    local function z(fmt, ...) zeilen[#zeilen + 1] = fmt:format(...) end

    local job = exports.qbx_core:GetPlayerData()?.job
    z('Job: %s (Typ %s, Dienst %s)', job and job.name or '-', job and job.type or '-', job and (job.onduty and 'an' or 'aus') or '-')
    local veh = cache.vehicle
    if veh then
        local st = Entity(veh).state
        z('Fahrzeug: %s, Klasse %d, Sitz %d', GetDisplayNameFromVehicleModel(GetEntityModel(veh)), GetVehicleClass(veh), cache.seat or -99)
        z('Dienstfahrzeug aus dem Fuhrpark: %s', st.ds_dutyVehicle and 'ja' or 'nein')
        local s = st.ds_signal
        z('Signal-Zustand: %s', s and ('Blaulicht %s, Ton %s'):format(s.l and 'an' or 'aus', s.t or 0) or 'noch keiner')
    else
        z('Fahrzeug: keins')
    end
    z('Blaulicht/Sirene: %s', StreifeGrund(true, true) or 'bereit')
    z('Scanner/Radar/Kontrolle: %s', StreifeGrund() or 'bereit')

    local belegt = {}
    for _, t in ipairs(TASTEN) do belegt[#belegt + 1] = ('%s=%s'):format(t[2], taste(t[1])) end
    z('Tasten: %s', table.concat(belegt, ', '))

    print('[ds_streife] /streifecheck\n  ' .. table.concat(zeilen, '\n  '))
    lib.notify({ title = 'Streife – Prüfung', description = table.concat(zeilen, '  \n'), type = 'inform', duration = 15000 })
end, false)
