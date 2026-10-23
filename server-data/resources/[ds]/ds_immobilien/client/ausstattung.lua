-- Eingebaute Ausstattung der Innenräume (Kleiderschrank, Schrank, Kühlschrank) + Team-Menü /ausstattung

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 6000 }) end

local zonen, fuer = {}, nil -- aktive ox_target-Zonen und für welche Vorlage/Revision
local zeigen = 0           -- bis wann die Punkte als Marker sichtbar sind (Team)

local function punkte() return Drin and (GlobalState.ds_immo_ausstattung or {})[Drin.vorlage] or {} end

local function zonenWeg()
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    zonen, fuer = {}, nil
end

local function zonenBauen()
    zonenWeg()
    if not Drin then return end
    for _, p in ipairs(punkte()) do
        local t = Config.Ausstattung[p.typ]
        if t then
            local opts = {}
            if t.lager then
                opts[#opts + 1] = { name = 'ds_immo_einbau_' .. p.id, icon = 'fa-solid fa-' .. (t.icon or 'box'), label = ('%s öffnen'):format(t.label), distance = 2.0,
                    onSelect = function()
                        local ok, msg = lib.callback.await('ds_immo:server:einbauOeffnen', false, p.id)
                        if not ok and msg then notify(msg, 'error') end
                    end }
            end
            if t.funktion and GetResourceState('ds_alltag') == 'started' then
                local aktion = exports.ds_alltag:Aktionen()[t.funktion]
                if aktion then
                    -- Blickrichtung: Toilette/Waschbecken = Blick des Teams beim Setzen; Dusche/Wanne: umgekehrt (hinein)
                    local ziel = (t.funktion == 'dusche' or t.funktion == 'badewanne') and vec3(p.x, p.y, p.z)
                        or vec3(p.x + math.sin(-math.rad(p.w or 0)) * 0.8, p.y + math.cos(math.rad(p.w or 0)) * 0.8, p.z)
                    opts[#opts + 1] = { name = 'ds_immo_einbau_fn_' .. p.id, icon = 'fa-solid fa-' .. aktion.icon, label = aktion.label, distance = 2.0,
                        onSelect = function() exports.ds_alltag:Benutzen(t.funktion, { coords = ziel, heading = (t.funktion == 'dusche' or t.funktion == 'badewanne') and ((p.w or 0) + 180.0) or p.w }) end }
                end
            end
            if t.outfits then
                opts[#opts + 1] = { name = 'ds_immo_einbau_outfit_' .. p.id, icon = 'fa-solid fa-shirt', label = 'Umziehen (Outfits)', distance = 2.0,
                    canInteract = function() return Drin and Drin.einrichten end,
                    onSelect = function() TriggerEvent('illenium-appearance:client:openOutfitMenu') end }
            end
            zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(p.x, p.y, p.z), radius = 0.9, options = opts })
        end
    end
    fuer = ('%s:%d:%s'):format(Drin.vorlage, Drin.id, json.encode(punkte()))
end

-- Zonen beim Betreten/Verlassen und bei Änderungen durch das Team neu aufbauen
CreateThread(function()
    while true do
        local soll = Drin and ('%s:%d:%s'):format(Drin.vorlage, Drin.id, json.encode(punkte())) or nil
        if soll ~= fuer then if soll then zonenBauen() else zonenWeg() end end
        if Drin and GetGameTimer() < zeigen then
            for _, p in ipairs(punkte()) do
                DrawMarker(28, p.x, p.y, p.z, 0, 0, 0, 0, 0, 0, 0.25, 0.25, 0.25, 255, 159, 10, 170, false, false, 2, false, nil, nil, false)
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

local function menue()
    if not Drin then return notify('Stell dich in einer Immobilie vor das Möbelstück.', 'error') end
    zeigen = GetGameTimer() + 60000
    local opts = {}
    for key, t in pairs(Config.Ausstattung) do
        opts[#opts + 1] = { title = ('%s hier setzen'):format(t.label), description = (key == 'dusche' or key == 'badewanne') and 'In die Dusche/Wanne stellen, Blick nach draußen (gilt für alle Objekte mit diesem Innenraum)'
                or 'Vor das vorhandene Möbelstück stellen und es ansehen (gilt für alle Objekte mit diesem Innenraum)', icon = t.icon or 'box',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:ausstattung', false, 'setzen', key)
                notify(msg or (ok and 'Gesetzt.' or 'Nicht möglich.'), ok and 'success' or 'error')
            end }
    end
    table.sort(opts, function(a, b) return a.title < b.title end)
    local c = GetEntityCoords(cache.ped)
    for _, p in ipairs(punkte()) do
        local t = Config.Ausstattung[p.typ]
        local d = #(c - vec3(p.x, p.y, p.z))
        opts[#opts + 1] = { title = ('Entfernen: %s'):format(t and t.label or p.typ), description = ('%.1f m entfernt'):format(d), icon = 'trash',
            onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:ausstattung', false, 'entfernen', p.id)
                notify(msg, ok and 'success' or 'error')
            end }
    end
    lib.registerContext({ id = 'ds_immo_ausstattung', title = ('Ausstattung: %s'):format(Config.Vorlagen[Drin.vorlage] and Config.Vorlagen[Drin.vorlage].label or Drin.vorlage), options = opts })
    lib.showContext('ds_immo_ausstattung')
end

RegisterCommand('ausstattung', function() menue() end, false)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then zonenWeg() end end)

-- Prüfen, welche Shell-Modelle das Spiel findet (fehlende werden im Makler-Menü ausgeblendet)
RegisterCommand('immo_shells', function()
    local da, fehlt = {}, {}
    for key, v in pairs(Config.Vorlagen) do
        if v.shell then
            local zeile = ('%s (%s)'):format(v.shell, key)
            if IsModelInCdimage(joaat(v.shell)) then da[#da + 1] = zeile else fehlt[#fehlt + 1] = zeile end
        end
    end
    table.sort(da) table.sort(fehlt)
    print(('^2[ds_immobilien] Gefunden (%d):^7\n  %s'):format(#da, table.concat(da, '\n  ')))
    print(('^1[ds_immobilien] Fehlt (%d):^7\n  %s'):format(#fehlt, table.concat(fehlt, '\n  ')))
    lib.notify({ title = 'Shells', description = ('%d gefunden, %d fehlen – Details in der F8-Konsole.'):format(#da, #fehlt), type = #fehlt > 0 and 'warning' or 'success', duration = 8000 })
end, false)
