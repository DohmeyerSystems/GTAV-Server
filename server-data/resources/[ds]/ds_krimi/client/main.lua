-- Kriminalität (Client): Team-Menü /krimi (Orte), Geldwäscher (NPC), gemeinsame Hilfen

Krimi = {}

function Krimi.notify(msg, kind) lib.notify({ title = 'Unterwelt', description = msg, type = kind or 'inform', duration = 7000 }) end

function Krimi.anim(dict, clip, flag)
    if pcall(lib.requestAnimDict, dict, 2000) then TaskPlayAnim(cache.ped, dict, clip, 3.0, 3.0, -1, flag or 1, 0, false, false, false) end
end

local ARTEN = {
    { key = 'waescher', label = 'Geldwäscher (NPC hier, Blickrichtung zählt)' },
    { key = 'hehler', label = 'Hehler-Abgabe (Fahrzeuge abliefern)' },
    { key = 'banken', label = 'Bank: Hacking-Panel an der Tresortür' },
    { key = 'juweliere', label = 'Juwelier: Mitte des Ladens (danach Vitrinen setzen)' },
}

RegisterNetEvent('ds_krimi:client:admin', function()
    local orte = GlobalState.ds_krimi_orte or {}
    local hier = GetEntityCoords(cache.ped)
    local opts = {}
    for _, a in ipairs(ARTEN) do
        opts[#opts + 1] = { title = ('Neu: %s'):format(a.label), icon = 'plus', onSelect = function()
            local name
            if a.key == 'banken' or a.key == 'juweliere' then
                local i = lib.inputDialog(a.key == 'banken' and 'Bank' or 'Juwelier', { { type = 'input', label = 'Name', placeholder = a.key == 'banken' and 'Fleeca Legion Square' or 'Vangelico Rockford Hills', required = true } })
                if not i then return end
                name = i[1]
            end
            local ok, msg = lib.callback.await('ds_krimi:server:ort', false, 'setzen', a.key, name)
            Krimi.notify(msg or (ok and 'Gesetzt.' or 'Nicht möglich.'), ok and 'success' or 'error')
        end }
    end
    for _, a in ipairs(ARTEN) do
        for i, o in ipairs(orte[a.key] or {}) do
            local d = #(hier - vec3(o.x, o.y, o.z))
            if d < 80.0 then
                opts[#opts + 1] = { title = ('%s %d%s'):format(a.key == 'banken' and 'Bank' or a.key == 'juweliere' and 'Juwelier' or a.label:match('^[^%(]+'):gsub('%s+$', ''), i, o.name and (' · ' .. o.name) or ''),
                    description = ('%.0f m entfernt%s'):format(d, o.beute and (' · %d %s'):format(#o.beute, a.key == 'juweliere' and 'Vitrinen' or 'Schließfächer') or ''), icon = 'location-dot', arrow = true,
                    onSelect = function()
                        local sub = {
                            { title = 'Entfernen', icon = 'trash', onSelect = function()
                                local ok, msg = lib.callback.await('ds_krimi:server:ort', false, 'entfernen', a.key, i)
                                Krimi.notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
                            end },
                        }
                        if a.key == 'banken' or a.key == 'juweliere' then
                            local j = a.key == 'juweliere'
                            table.insert(sub, 1, { title = j and 'Vitrine hier hinzufügen' or 'Schließfach hier hinzufügen',
                                description = j and 'Direkt vor die Vitrine stellen und sie ansehen' or 'Vor das Schließfach/den Tresorwagen stellen und ansehen', icon = j and 'gem' or 'box', onSelect = function()
                                local ok, msg = lib.callback.await('ds_krimi:server:ort', false, 'beute', a.key, i)
                                Krimi.notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
                            end })
                        end
                        lib.registerContext({ id = 'ds_krimi_ort', title = 'Ort bearbeiten', menu = 'ds_krimi_admin', options = sub })
                        lib.showContext('ds_krimi_ort')
                    end }
            end
        end
    end
    lib.registerContext({ id = 'ds_krimi_admin', title = 'Kriminalität: Orte', options = opts })
    lib.showContext('ds_krimi_admin')
end)

---------------------------------------------------------------------------
-- Geldwäscher (NPC an den gesetzten Orten)
---------------------------------------------------------------------------

local waescherPeds = {}

local function waschen()
    local info = lib.callback.await('ds_krimi:server:waescheInfo', false)
    if not info then return end
    if info.schwarz < Config.Waesche.mindestens then return Krimi.notify(('Komm wieder, wenn du mindestens $%d hast.'):format(Config.Waesche.mindestens), 'error') end
    local rest = math.max(0, info.limit - info.heute)
    if rest <= 0 then return Krimi.notify('Für heute nehme ich nichts mehr an.', 'error') end
    local i = lib.inputDialog('Geldwäsche', {
        { type = 'number', label = ('Betrag (du hast $%d, heute noch $%d)'):format(info.schwarz, rest), min = Config.Waesche.mindestens, max = math.min(info.schwarz, rest), default = math.min(info.schwarz, rest), required = true },
    }, { allowCancel = true })
    if not i then return end
    local ok, dauer = lib.callback.await('ds_krimi:server:waescheStart', false, i[1])
    if not ok then return Krimi.notify(dauer or 'Nicht möglich.', 'error') end
    local fertig = lib.progressBar({ duration = dauer, label = ('Geld zählen … (%d %% Gebühr)'):format(math.floor(info.gebuehr * 100)), canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mp_common', clip = 'givetake1_a' } })
    local ok2, r = lib.callback.await('ds_krimi:server:waescheFertig', false, not fertig)
    Krimi.notify(ok2 and ('Sauber: $%d in bar.'):format(r) or (r or 'Abgebrochen.'), ok2 and 'success' or 'error')
end

local function wareKaufen()
    local ok, liste, schwarz = lib.callback.await('ds_krimi:server:wareListe', false)
    if not ok then return end
    local opts = {}
    for _, w in ipairs(liste) do
        opts[#opts + 1] = { title = w.label, description = ('$%d Schwarzgeld je Stück · heute noch %d'):format(w.preis, w.rest), icon = 'box',
            image = ('nui://ox_inventory/web/images/%s.png'):format(w.item), disabled = w.rest < 1 or schwarz < w.preis,
            onSelect = function()
                local menge = 1
                if w.rest > 1 then
                    local i = lib.inputDialog(w.label, { { type = 'slider', label = 'Menge', min = 1, max = math.min(w.rest, math.max(1, math.floor(schwarz / w.preis))), default = 1 } })
                    if not i then return end
                    menge = i[1]
                end
                local ok2, msg = lib.callback.await('ds_krimi:server:wareKaufen', false, w.item, menge)
                Krimi.notify(ok2 and ('%dx %s gekauft.'):format(menge, w.label) or (msg or 'Nicht möglich.'), ok2 and 'success' or 'error')
            end }
    end
    lib.registerContext({ id = 'ds_krimi_ware', title = ('Ware · du hast $%d Schwarzgeld'):format(schwarz), options = opts })
    lib.showContext('ds_krimi_ware')
end

local function waescherBauen()
    for _, p in ipairs(waescherPeds) do if DoesEntityExist(p) then exports.ox_target:removeLocalEntity(p) DeleteEntity(p) end end
    waescherPeds = {}
    local orte = (GlobalState.ds_krimi_orte or {}).waescher or {}
    if #orte == 0 then return end
    local model = joaat(Config.Waesche.ped)
    if not pcall(lib.requestModel, model, 5000) then return end
    for _, o in ipairs(orte) do
        local ped = CreatePed(4, model, o.x, o.y, o.z - 1.0, o.w or 0.0, false, true)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING', 0, true)
        exports.ox_target:addLocalEntity(ped, { {
            name = 'ds_krimi_waesche', icon = 'fa-solid fa-sack-dollar', label = 'Geld waschen lassen', distance = 2.5,
            canInteract = function() return (exports.ox_inventory:Search('count', Config.Schwarzgeld) or 0) > 0 end,
            onSelect = waschen,
        }, {
            name = 'ds_krimi_ware', icon = 'fa-solid fa-box', label = 'Ware kaufen', distance = 2.5,
            onSelect = wareKaufen,
        } })
        waescherPeds[#waescherPeds + 1] = ped
    end
    SetModelAsNoLongerNeeded(model)
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    waescherBauen()
end)
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(200, waescherBauen) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, p in ipairs(waescherPeds) do if DoesEntityExist(p) then DeleteEntity(p) end end
end)
