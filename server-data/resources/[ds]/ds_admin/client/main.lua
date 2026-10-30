local isOpen = false
local tools = { noclip = false, godmode = false, invisible = false, names = false, blips = false }
local spectate = nil -- { target = serverId, back = vector4 }

local SETTINGS_KEY = 'ds_admin:settings'
local defaultSettings = { accent = '#ef4444', scale = 100, noclipSpeed = 1.0, startTab = 'dashboard', confirmDanger = true }

local function loadSettings()
    local ok, saved = pcall(json.decode, GetResourceKvpString(SETTINGS_KEY) or '{}')
    local settings = {}
    for k, v in pairs(defaultSettings) do settings[k] = v end
    if ok and type(saved) == 'table' then
        for k, v in pairs(saved) do
            if defaultSettings[k] ~= nil and type(v) == type(defaultSettings[k]) then settings[k] = v end
        end
    end
    return settings
end

local settings = loadSettings()

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function open()
    if isOpen or IsPauseMenuActive() then return end
    local data = lib.callback.await('ds_admin:server:open', false)
    if not data then
        lib.notify({ title = 'Admin', description = 'Keine Berechtigung.', type = 'error' })
        return
    end
    data.settings = settings
    data.tools = tools
    data.spectating = spectate ~= nil
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
end

lib.addKeybind({
    name = 'ds_admin',
    description = 'Admin-Tablet öffnen',
    defaultKey = Config.Key,
    onPressed = function()
        if isOpen then close() else open() end
    end,
})

RegisterCommand(Config.Command, function() open() end, false)

local function action(name, data)
    return lib.callback.await('ds_admin:server:action', false, name, data or {})
end

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function notify(msg, kind)
    lib.notify({ title = 'Admin', description = msg, type = kind or 'inform' })
end

local function groundZ(x, y, fallback)
    for height = 1000.0, 0.0, -25.0 do
        RequestCollisionAtCoord(x, y, height)
        Wait(0)
        local found, z = GetGroundZFor_3dCoord(x, y, height, false)
        if found then return z end
    end
    return fallback
end

local function moveTo(coords, keepVehicle)
    local ped = cache.ped
    local entity = keepVehicle and cache.vehicle and cache.seat == -1 and cache.vehicle or ped
    DoScreenFadeOut(250)
    Wait(250)
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    SetEntityCoords(entity, coords.x, coords.y, coords.z, false, false, false, false)
    if coords.w then SetEntityHeading(entity, coords.w) end
    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(entity) and GetGameTimer() < timeout do Wait(0) end
    DoScreenFadeIn(250)
end

local function currentVehicle()
    local vehicle = cache.vehicle
    if not vehicle then
        vehicle = lib.getClosestVehicle(GetEntityCoords(cache.ped), 8.0, true)
    end
    if not vehicle or not NetworkGetEntityIsNetworked(vehicle) then return nil end
    return VehToNet(vehicle)
end

local function draw3dText(coords, text)
    local onScreen, x, y = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return end
    SetTextScale(0.32, 0.32)
    SetTextFont(4)
    SetTextCentre(true)
    SetTextOutline()
    SetTextColour(255, 255, 255, 230)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

---------------------------------------------------------------------------
-- Eigene Werkzeuge
---------------------------------------------------------------------------

local function applyVisibility()
    local hidden = tools.noclip or tools.invisible or spectate ~= nil
    SetEntityVisible(cache.ped, not hidden, false)
end

local function noclipLoop()
    local ped = cache.ped
    local entity = cache.vehicle and cache.seat == -1 and cache.vehicle or ped
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityInvincible(entity, true)
    applyVisibility()
    lib.showTextUI('[W/A/S/D] Bewegen  [Q/E] Hoch/Runter  [Shift] Schnell  [Strg] Langsam', { position = 'bottom-center' })

    while tools.noclip do
        local pos = GetEntityCoords(entity)
        local rot = GetGameplayCamRot(2)
        local pitch, yaw = math.rad(rot.x), math.rad(rot.z)
        local forward = vec3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
        local right = vec3(math.cos(yaw), math.sin(yaw), 0.0)
        local move = vec3(0.0, 0.0, 0.0)

        DisableControlAction(0, 30, true) -- Bewegung links/rechts
        DisableControlAction(0, 31, true) -- Bewegung vor/zurück
        DisableControlAction(0, 44, true) -- Deckung (Q)
        DisableControlAction(0, 36, true) -- Ducken (Strg)
        if IsDisabledControlPressed(0, 32) or IsControlPressed(0, 32) then move = move + forward end
        if IsDisabledControlPressed(0, 33) or IsControlPressed(0, 33) then move = move - forward end
        if IsDisabledControlPressed(0, 35) or IsControlPressed(0, 35) then move = move + right end
        if IsDisabledControlPressed(0, 34) or IsControlPressed(0, 34) then move = move - right end
        if IsControlPressed(0, 38) then move = move + vec3(0.0, 0.0, 1.0) end
        if IsDisabledControlPressed(0, 44) then move = move - vec3(0.0, 0.0, 1.0) end

        local speed = settings.noclipSpeed
        if IsControlPressed(0, 21) then speed = speed * 4.0 elseif IsDisabledControlPressed(0, 36) then speed = speed * 0.25 end
        SetEntityCoordsNoOffset(entity, pos.x + move.x * speed, pos.y + move.y * speed, pos.z + move.z * speed, true, true, true)
        SetEntityHeading(entity, rot.z)
        Wait(0)
    end

    FreezeEntityPosition(entity, false)
    SetEntityCollision(entity, true, true)
    SetEntityInvincible(entity, tools.godmode)
    applyVisibility()
    lib.hideTextUI()
end

local function namesLoop()
    while tools.names do
        local myCoords = GetEntityCoords(cache.ped)
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            local coords = GetEntityCoords(ped)
            if player ~= cache.playerId and #(coords - myCoords) < 80.0 then
                local text = ('[%d] %s'):format(GetPlayerServerId(player), GetPlayerName(player))
                if IsPedDeadOrDying(ped, true) then text = text .. ' ✝' end
                draw3dText(coords + vec3(0.0, 0.0, 1.1), text)
            end
        end
        Wait(0)
    end
end

local playerBlips = {}

local function clearBlips()
    for _, blip in pairs(playerBlips) do RemoveBlip(blip) end
    playerBlips = {}
end

local function blipsLoop()
    while tools.blips do
        local list = lib.callback.await('ds_admin:server:positions', false) or {}
        local seen = {}
        for _, p in ipairs(list) do
            seen[p.id] = true
            local blip = playerBlips[p.id]
            if not blip then
                blip = AddBlipForCoord(p.x, p.y, p.z)
                SetBlipSprite(blip, 1)
                SetBlipColour(blip, 1)
                SetBlipScale(blip, 0.8)
                SetBlipCategory(blip, 7)
                playerBlips[p.id] = blip
            else
                SetBlipCoords(blip, p.x, p.y, p.z)
            end
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(('[%d] %s'):format(p.id, p.name))
            EndTextCommandSetBlipName(blip)
        end
        for id, blip in pairs(playerBlips) do
            if not seen[id] then RemoveBlip(blip) playerBlips[id] = nil end
        end
        Wait(3000)
    end
    clearBlips()
end

local function godmodeLoop()
    while tools.godmode do
        SetEntityInvincible(cache.ped, true)
        SetPlayerInvincible(cache.playerId, true)
        Wait(500)
    end
    SetEntityInvincible(cache.ped, false)
    SetPlayerInvincible(cache.playerId, false)
end

local toolLoops = { noclip = noclipLoop, names = namesLoop, blips = blipsLoop, godmode = godmodeLoop }

local function setTool(name, value)
    if tools[name] == nil then return false end
    if value and not lib.callback.await('ds_admin:server:can', false, name) then
        notify('Keine Berechtigung.', 'error')
        return false
    end
    if value and name == 'noclip' and spectate then return false end
    tools[name] = value == true
    if tools[name] and toolLoops[name] then CreateThread(toolLoops[name]) end
    if name == 'invisible' then applyVisibility() end
    return true
end

local function teleportToWaypoint()
    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then return false, 'Kein Wegpunkt gesetzt.' end
    local c = GetBlipInfoIdCoord(blip)
    local z = groundZ(c.x, c.y, 100.0)
    moveTo(vec3(c.x, c.y, z + 1.0), true)
    return true, 'Zum Wegpunkt teleportiert.'
end

local function copyCoords()
    local c = GetEntityCoords(cache.ped)
    local text = ('vec4(%.2f, %.2f, %.2f, %.2f)'):format(c.x, c.y, c.z, GetEntityHeading(cache.ped))
    lib.setClipboard(text)
    return true, ('Kopiert: %s'):format(text)
end

---------------------------------------------------------------------------
-- Beobachten
---------------------------------------------------------------------------

local function stopSpectate()
    if not spectate then return end
    local ped = cache.ped
    local back = spectate.back
    spectate = nil
    NetworkSetInSpectatorMode(false, ped)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    SetEntityInvincible(ped, tools.godmode)
    lib.hideTextUI()
    action('spectateStop')
    moveTo(back)
    applyVisibility()
end

RegisterNetEvent('ds_admin:client:spectate', function(target, coords)
    local ped = cache.ped
    if not spectate then
        local c = GetEntityCoords(ped)
        spectate = { back = vec4(c.x, c.y, c.z, GetEntityHeading(ped)) }
    end
    spectate.target = target
    tools.noclip = false
    applyVisibility()
    SetEntityCollision(ped, false, false)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetEntityCoords(ped, coords.x, coords.y, coords.z - 20.0, false, false, false, false)

    local ok, targetPed = pcall(lib.waitFor, function()
        local player = GetPlayerFromServerId(target)
        if player ~= -1 then
            local p = GetPlayerPed(player)
            if p ~= 0 and DoesEntityExist(p) then return p end
        end
    end, nil, 5000)
    if not ok or not targetPed then
        notify('Spieler konnte nicht geladen werden.', 'error')
        return stopSpectate()
    end

    NetworkSetInSpectatorMode(true, targetPed)
    lib.showTextUI(('Beobachte [%d] – [Rücktaste] beenden'):format(target), { position = 'bottom-center' })

    CreateThread(function()
        local nextFollow = 0
        while spectate and spectate.target == target do
            local player = GetPlayerFromServerId(target)
            if player == -1 then
                notify('Spieler hat den Bereich/Server verlassen.', 'inform')
                return stopSpectate()
            end
            if GetGameTimer() > nextFollow then
                -- eigene (unsichtbare) Figur unter dem Ziel mitführen, damit es gestreamt bleibt
                local c = GetEntityCoords(GetPlayerPed(player))
                SetEntityCoordsNoOffset(cache.ped, c.x, c.y, c.z - 20.0, false, false, false)
                nextFollow = GetGameTimer() + 1000
            end
            if IsControlJustPressed(0, 177) then return stopSpectate() end
            Wait(0)
        end
    end)
end)

---------------------------------------------------------------------------
-- Vom Server ausgelöste Ereignisse
---------------------------------------------------------------------------

RegisterNetEvent('ds_admin:client:teleport', function(coords)
    moveTo(coords, true)
end)

RegisterNetEvent('ds_admin:client:heal', function()
    local ped = cache.ped
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    ResetPedVisibleDamage(ped)
end)

RegisterNetEvent('ds_admin:client:warning', function(reason)
    lib.alertDialog({
        header = 'Verwarnung durch das Team',
        content = ('Du hast eine Verwarnung erhalten.\n\n**Grund:** %s\n\nBei Fragen melde dich über das Spieler-Tablet (Support).'):format(reason),
        centered = true,
        size = 'md',
    })
end)

RegisterNetEvent('ds_admin:client:announce', function(text)
    PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
    SendNUIMessage({ action = 'announce', text = text })
end)

local function withVehicle(netId, fn)
    if not NetworkDoesEntityExistWithNetworkId(netId) then return end
    local vehicle = NetToVeh(netId)
    if vehicle ~= 0 then fn(vehicle) end
end

RegisterNetEvent('ds_admin:client:fixVehicle', function(netId)
    withVehicle(netId, function(vehicle)
        SetVehicleFixed(vehicle)
        SetVehicleDeformationFixed(vehicle)
        SetVehicleEngineHealth(vehicle, 1000.0)
        SetVehicleBodyHealth(vehicle, 1000.0)
        SetVehiclePetrolTankHealth(vehicle, 1000.0)
        SetVehicleDirtLevel(vehicle, 0.0)
        SetVehicleUndriveable(vehicle, false)
    end)
end)

RegisterNetEvent('ds_admin:client:flipVehicle', function(netId)
    withVehicle(netId, function(vehicle)
        local rot = GetEntityRotation(vehicle, 2)
        SetEntityRotation(vehicle, 0.0, 0.0, rot.z, 2, true)
        SetVehicleOnGroundProperly(vehicle)
    end)
end)

AddStateBagChangeHandler('ds_adminFrozen', ('player:%s'):format(cache.serverId), function(_, _, value)
    Wait(0)
    local entity = cache.vehicle and cache.seat == -1 and cache.vehicle or cache.ped
    FreezeEntityPosition(entity, value == true)
    if value then
        lib.notify({ title = 'Team', description = 'Du wurdest vom Team eingefroren.', type = 'warning', duration = 8000 })
    end
end)

---------------------------------------------------------------------------
-- NUI-Callbacks
---------------------------------------------------------------------------

local fetchable = {
    dashboard = true, players = true, player = true, offlineSearch = true, offlinePlayer = true,
    reports = true, world = true, economy = true, sanctions = true, logs = true,
    tickets = true, ticket = true, gangs = true,
}

-- Aufrufe der Oberfläche: eigene NUI (F10) und eingebettet im Tablet (Export NuiAufruf, eb = true).
-- zu(eb) schließt das, was gerade offen ist: eigene Oberfläche oder das Tablet.
local function zu(eb)
    if eb then exports.ds_tablet:Schliessen() else close() end
end

local H = {}

H.close = function() close() return true end

H.fetch = function(data)
    if not fetchable[data.name] then return false end
    return lib.callback.await('ds_admin:server:' .. data.name, false, data.arg) or false
end

-- Aktionen, nach denen das Tablet zugehen muss (sonst sieht man nichts)
local closeAfter = { spectate = true, openInventory = true, vehicleSpawn = true, teleportTo = true }
local vehicleActions = { vehicleFix = true, vehicleDelete = true, vehicleFlip = true, vehicleFuel = true }

H.action = function(data, eb)
    if type(data.name) ~= 'string' then return { ok = false } end
    local args = type(data.args) == 'table' and data.args or {}
    if vehicleActions[data.name] then
        args.netId = currentVehicle()
        if not args.netId then return { ok = false, message = 'Kein Fahrzeug in der Nähe.' } end
    end
    -- eigenes Inventar direkt öffnen (ox_inventory öffnet das eigene nicht als Fremd-Inventar)
    if data.name == 'openInventory' and tonumber(args.target) == cache.serverId then
        zu(eb)
        SetTimeout(350, function() exports.ox_inventory:openInventory() end)
        return { ok = true }
    end
    if closeAfter[data.name] then zu(eb) end
    local ok, message = action(data.name, args)
    if closeAfter[data.name] and message then notify(message, ok and 'success' or 'error') end
    return { ok = ok == true, message = message }
end

H.tool = function(data, eb)
    if data.name == 'waypoint' then
        zu(eb)
        local ok, msg = teleportToWaypoint()
        notify(msg, ok and 'success' or 'error')
        return { ok = ok }
    elseif data.name == 'coords' then
        local ok, msg = copyCoords()
        return { ok = ok, message = msg }
    elseif data.name == 'spectateStop' then
        stopSpectate()
        return { ok = true }
    end
    local ok = setTool(data.name, data.value == true)
    return { ok = ok, tools = tools }
end

H.command = function(data, eb)
    -- Öffnet die Menüs anderer Resources (Wetter-Planung, Report-Liste)
    local allowed = { weather = true, reports = true }
    if allowed[data.name] then
        zu(eb)
        ExecuteCommand(data.name)
    end
    return true
end

H.saveSettings = function(data)
    for k, v in pairs(data) do
        if defaultSettings[k] ~= nil and type(v) == type(defaultSettings[k]) then settings[k] = v end
    end
    settings.noclipSpeed = math.min(math.max(settings.noclipSpeed, 0.1), 10.0)
    settings.scale = math.min(math.max(math.floor(settings.scale), 70), 120)
    SetResourceKvp(SETTINGS_KEY, json.encode(settings))
    return settings
end

for name, fn in pairs(H) do
    RegisterNUICallback(name, function(d, cb) cb(fn(type(d) == 'table' and d or {}, false)) end)
end

-- Tablet (App „Admin“): Start mit denselben Daten wie F10
local function startDaten()
    local data = lib.callback.await('ds_admin:server:open', false)
    if not data then return nil end
    data.settings = settings
    data.tools = tools
    data.spectating = spectate ~= nil
    return data
end

exports('NuiAufruf', function(name, d)
    if name == '__start' then
        local data = startDaten()
        if not data then return { fehler = 'Keine Berechtigung', text = 'Das Admin-Tablet ist nur für das Team.' } end
        return { nachricht = { action = 'open', data = data } }
    end
    local fn = H[name]
    if not fn then return nil end
    return fn(type(d) == 'table' and d or {}, true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    tools.noclip, tools.names, tools.blips = false, false, false
    clearBlips()
    if spectate then NetworkSetInSpectatorMode(false, cache.ped) end
end)

-- Admin-Menü → eigenes Inventar (nach dem Schließen des Menüs, damit der Fokus beim Inventar landet)
RegisterNetEvent('ds_admin:client:eigenesInventar', function()
    if GetInvokingResource() then return end
    SetTimeout(350, function() exports.ox_inventory:openInventory() end)
end)
