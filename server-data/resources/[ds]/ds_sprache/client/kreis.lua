-- Reichweiten-Kreis: zeigt beim Umschalten der Sprechlautstärke (pma-voice, Taste ^), wie weit man zu hören ist.
-- Beim Megafon/Bühnen-Mikrofon bleibt er sichtbar, solange die Taste gehalten wird.

-- pma-voice-Namen kommen schon deutsch (overrides/[voice]/pma-voice/shared.lua); die englischen nur, falls jemand ohne Override startet
local NAMEN = { Whisper = 'Flüstern', Normal = 'Normal', Shouting = 'Rufen' }
local MODI = { megafon = 'Megafon', mikrofon = 'Mikrofon', geknebelt = 'Geknebelt' }

local radius, bis, letzte = 0.0, 0, nil

local function zeigen(dist)
    radius, bis = dist + 0.0, GetGameTimer() + Config.Kreis.dauer
end

CreateThread(function()
    local k = Config.Kreis
    while true do
        local dauerhaft = LocalPlayer.state.ds_sprache == 'megafon' or LocalPlayer.state.ds_sprache == 'mikrofon'
        local rest = bis - GetGameTimer()
        if radius > 0 and (dauerhaft or rest > 0) then
            local c = GetEntityCoords(cache.ped)
            -- letzte 600 ms ausblenden
            local a = dauerhaft and k.alpha or math.floor(k.alpha * math.min(1.0, rest / 600))
            local boden = c.z - (cache.vehicle and 0.6 or 0.98)
            DrawMarker(1, c.x, c.y, boden, 0, 0, 0, 0, 0, 0, radius * 2, radius * 2, k.hoehe,
                k.farbe[1], k.farbe[2], k.farbe[3], a, false, false, 2, false, nil, nil, false)
            Wait(0)
        else
            Wait(150)
        end
    end
end)

AddStateBagChangeHandler('proximity', ('player:%s'):format(cache.serverId), function(_, _, wert)
    if type(wert) ~= 'table' or not wert.distance then return end
    local erste = letzte == nil
    if wert.distance == letzte then return end
    letzte = wert.distance
    if erste then return end -- Setzen beim Einloggen nicht anzeigen

    local modus = LocalPlayer.state.ds_sprache
    if modus == 'stumm' then return end
    zeigen(wert.distance)
    local name = MODI[modus] or NAMEN[wert.mode] or wert.mode or 'Sprechen'
    lib.notify({ id = 'ds_sprache_reichweite', title = 'Sprechlautstärke', description = ('%s · %s m'):format(name, (('%.1f'):format(wert.distance)):gsub('%.0$', ''):gsub('%.', ',')), type = 'inform', duration = 2000 })
end)
