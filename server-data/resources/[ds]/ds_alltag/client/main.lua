-- Alltag (Client): Aktionen mit Animation, Anstrengung, Getränke, Folgen (Fliegen, kein Sprinten), öffentliche Orte

local function notify(msg, kind) lib.notify({ title = 'Alltag', description = msg, type = kind or 'inform', duration = 6000 }) end
local function weiblich() return GetEntityModel(cache.ped) == `mp_f_freemode_01` end

---Erste vorhandene Animation aus einer Liste (Dict, Clip) laden
local function animWahl(liste)
    for _, a in ipairs(liste) do
        if DoesAnimDictExist(a[1]) then
            local ok, dict = pcall(lib.requestAnimDict, a[1], 3000)
            if not ok then dict = nil end
            if dict and GetAnimDuration(dict, a[2]) > 0 then return dict, a[2] end
        end
    end
end

local ANIMS = {
    toilette_m = { { 'misscarsteal2peeing', 'peeing_loop' } },
    toilette_w = { { 'missfbi3ig_0', 'shit_loop_trev' } },
    waschbecken = { { 'missheist_agency3aig_23', 'urinal_sink_loop' }, { 'amb@world_human_bum_wash@male@low@idle_a', 'idle_a' } },
    dusche_m = { { 'mp_safehouseshower@male@', 'male_shower_idle_a' }, { 'mp_safehouseshower@male@', 'male_shower_idle_b' } },
    dusche_w = { { 'mp_safehouseshower@female@', 'shower_idle_a' }, { 'mp_safehouseshower@male@', 'male_shower_idle_a' } },
    badewanne = { { 'amb@world_human_sunbathe@male@back@base', 'base' } },
}

local beschaeftigt = false

---Aktion ausführen. ort = { coords = vec3, heading = Zahl, ortId = öffentlicher Ort, boden = coords liegen am Boden (Möbel) statt auf Körperhöhe }
local function benutzen(art, ort)
    local a = Config.Aktionen[art]
    if a and a.geraet then return KochenMenue(art, ort) end -- Herd/Grill: client/kochen.lua
    if not a or beschaeftigt or cache.vehicle or LocalPlayer.state.dead then return end
    local ok, msg = lib.callback.await('ds_alltag:server:start', false, art, ort and ort.ortId)
    if not ok then if msg then notify(msg, 'error') end return end
    beschaeftigt = true
    local ped = cache.ped
    local c = ort and ort.coords
    -- Position: in Dusche/Wanne hineinstellen, sonst zum Objekt drehen
    if c and (art == 'dusche' or art == 'badewanne') then
        SetEntityCoords(ped, c.x, c.y, c.z + (ort.boden and 0.05 or -0.95), false, false, false, false) -- boden = Punkt liegt am Boden (Möbel)
        SetEntityHeading(ped, ((ort.heading or GetEntityHeading(ped)) + 180.0) % 360.0)
    elseif c then
        TaskTurnPedToFaceCoord(ped, c.x, c.y, c.z, 800)
        Wait(800)
        if art == 'toilette' and weiblich() then SetEntityHeading(ped, (GetEntityHeading(ped) + 180.0) % 360.0) end
    end
    local key = art == 'toilette' and (weiblich() and 'toilette_w' or 'toilette_m') or art == 'dusche' and (weiblich() and 'dusche_w' or 'dusche_m') or art
    local dict, clip = animWahl(ANIMS[key] or {})
    if dict then TaskPlayAnim(ped, dict, clip, 3.0, 3.0, -1, 1, 0, false, false, false) end
    -- Wasser in der Dusche
    local fx
    if art == 'dusche' and pcall(lib.requestNamedPtfxAsset, 'scr_mp_house', 3000) then
        local p = GetEntityCoords(ped)
        UseParticleFxAssetNextCall('scr_mp_house')
        fx = StartParticleFxLoopedAtCoord('ent_amb_shower', p.x, p.y, p.z + 1.2, 0.0, 0.0, 0.0, 1.0, false, false, false, false)
    end
    local fertig = lib.progressCircle({ duration = a.dauer, label = a.label .. ' …', position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true, sprint = true } })
    if fx then StopParticleFxLooped(fx, false) end
    if dict then StopAnimTask(ped, dict, clip, 2.0) RemoveAnimDict(dict) end
    ClearPedTasks(ped)
    beschaeftigt = false
    if not fertig then return end
    if lib.callback.await('ds_alltag:server:fertig', false, art) then
        if a.sauber then ClearPedBloodDamage(ped) ResetPedVisibleDamage(ped) ClearPedEnvDirt(ped) end
        notify(art == 'toilette' and 'Erleichtert.' or art == 'waschbecken' and 'Frisch gewaschen.' or 'Sauber und entspannt.', 'success')
    end
end

exports('Benutzen', benutzen)
exports('Aktionen', function() return Config.Aktionen end)

---------------------------------------------------------------------------
-- Anstrengung (Sprinten/Schwimmen) melden, Blase dringend = kein Sprinten
---------------------------------------------------------------------------

CreateThread(function()
    local sek, aktiv = 0, 0
    while true do
        Wait(1000)
        if LocalPlayer.state.isLoggedIn then
            sek = sek + 1
            if IsPedSprinting(cache.ped) or IsPedSwimming(cache.ped) then aktiv = aktiv + 1 end
            if sek >= 60 then
                if aktiv > 0 then TriggerServerEvent('ds_alltag:server:anstrengung', aktiv / 60) end
                sek, aktiv = 0, 0
            end
        end
    end
end)

CreateThread(function()
    while true do
        if (LocalPlayer.state.blase or 0) >= Config.Blase.dringend then
            DisableControlAction(0, 21, true) -- Sprinten
            Wait(0)
        else
            Wait(1000)
        end
    end
end)

-- Getränke (Items mit Durst-Wert) füllen die Blase
AddEventHandler('ox_inventory:usedItem', function(name)
    local ok, it = pcall(function() return exports.ox_inventory:Items(name) end)
    if not ok or type(it) ~= 'table' then return end
    local st = (it.client and it.client.status) or it.status
    if st and (tonumber(st.thirst) or 0) > 0 then TriggerServerEvent('ds_alltag:server:getrunken') end
end)

---------------------------------------------------------------------------
-- Fliegen um Spieler mit sehr schlechter Hygiene (für alle sichtbar)
---------------------------------------------------------------------------

local fliegen = {} -- [ped] = fx
CreateThread(function()
    while true do
        Wait(2000)
        local hier = GetEntityCoords(cache.ped)
        local sichtbar = {}
        for _, ply in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(ply)
            local stinkt = Player(GetPlayerServerId(ply)).state.stinkt
            if stinkt and #(GetEntityCoords(ped) - hier) < 30.0 then
                sichtbar[ped] = true
                if not fliegen[ped] and pcall(lib.requestNamedPtfxAsset, 'core', 2000) then
                    UseParticleFxAssetNextCall('core')
                    fliegen[ped] = StartParticleFxLoopedOnEntity('ent_amb_fly_swarm', ped, 0.0, 0.0, 0.2, 0.0, 0.0, 0.0, 0.6, false, false, false)
                end
            end
        end
        for ped, fx in pairs(fliegen) do
            if not sichtbar[ped] then StopParticleFxLooped(fx, false) fliegen[ped] = nil end
        end
    end
end)

---------------------------------------------------------------------------
-- Öffentliche Toiletten und Duschen
---------------------------------------------------------------------------

local zonen = {}
local function orteBauen()
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    zonen = {}
    for i, o in ipairs(GlobalState.ds_alltag_orte or {}) do
        local a = Config.Aktionen[o.art]
        if a then
            zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(o.x, o.y, o.z), radius = 1.0, options = { {
                name = 'ds_alltag_ort_' .. i, icon = 'fa-solid fa-' .. a.icon, distance = 2.0,
                label = (o.preis or 0) > 0 and ('%s ($%d)'):format(a.label, o.preis) or a.label,
                onSelect = function() benutzen(o.art, { coords = vec3(o.x, o.y, o.z), heading = o.w, ortId = i }) end,
            } } })
        end
    end
end
CreateThread(orteBauen)
AddStateBagChangeHandler('ds_alltag_orte', 'global', function() SetTimeout(0, orteBauen) end)

RegisterNetEvent('ds_alltag:client:menue', function()
    local opts = {}
    for _, art in ipairs({ 'toilette', 'dusche' }) do
        opts[#opts + 1] = { title = ('Öffentliche %s hier setzen'):format(art == 'toilette' and 'Toilette' or 'Dusche'), icon = Config.Aktionen[art].icon,
            description = ('Vor das Objekt stellen und es ansehen – Preis $%d'):format(Config.Preise[art]),
            onSelect = function()
                local ok, msg = lib.callback.await('ds_alltag:server:ort', false, 'setzen', art)
                notify(msg or (ok and 'Gesetzt.' or 'Nicht möglich.'), ok and 'success' or 'error')
            end }
    end
    local hier = GetEntityCoords(cache.ped)
    for i, o in ipairs(GlobalState.ds_alltag_orte or {}) do
        local d = #(hier - vec3(o.x, o.y, o.z))
        if d < 50.0 then
            opts[#opts + 1] = { title = ('Entfernen: %s'):format(Config.Aktionen[o.art].label), description = ('%.0f m entfernt'):format(d), icon = 'trash',
                onSelect = function()
                    local ok, msg = lib.callback.await('ds_alltag:server:ort', false, 'entfernen', i)
                    notify(msg or 'Nicht möglich.', ok and 'success' or 'error')
                end }
        end
    end
    lib.registerContext({ id = 'ds_alltag_orte', title = 'Öffentliche Toiletten & Duschen', options = opts })
    lib.showContext('ds_alltag_orte')
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for ped, fx in pairs(fliegen) do StopParticleFxLooped(fx, false) fliegen[ped] = nil end
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
end)
