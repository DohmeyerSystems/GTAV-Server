-- Schrottplatz: Gebrauchtteile ausbauen (Mechaniker) und Fahrzeuge verschrotten (Halter bzw. Wracks über den Abschleppdienst)

local S = Config.Schrottplatz

local function notify(msg, kind) Notify(msg, kind, S.label) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function aufPlatz(coords) return #(coords - S.coords) <= S.radius end

local function teilAusbauen(veh, teil)
    local netId = VehToNet(veh)
    local ok, err = lib.callback.await('ds_mechaniker:server:ausbauStart', false, netId, teil.key)
    if not ok then return notify(err or 'Nicht möglich.', 'error') end
    local fertig = StarteArbeit(veh, 'ausbau', { werkstatt = true, teil = teil.key })
    if not fertig then
        lib.callback.await('ds_mechaniker:server:arbeitAbbruch', false)
        return notify('Ausbau abgebrochen.', 'inform')
    end
    local done, msg = lib.callback.await('ds_mechaniker:server:ausbau', false, netId, teil.key)
    notify(msg, done and 'success' or 'error')
end

local function ausbauMenue(veh)
    local info = lib.callback.await('ds_mechaniker:server:ausbauInfo', false, VehToNet(veh))
    if not info or info.fehler then return notify(info and info.fehler or 'Nicht möglich.', 'error') end
    local options = {}
    for _, t in ipairs(info.teile) do
        local brauchbar = t.zustand >= info.mindest
        options[#options + 1] = {
            title = ('%s ausbauen'):format(t.label),
            description = t.ausgebaut and 'Schon ausgebaut'
                or brauchbar and ('Zustand %d %% → %dx %s (gebraucht)'):format(t.zustand, t.menge, t.itemLabel)
                or ('Zustand %d %% → nur noch Schrott'):format(t.zustand),
            icon = brauchbar and 'screwdriver-wrench' or 'trash',
            disabled = t.ausgebaut,
            onSelect = function() CreateThread(function() teilAusbauen(veh, t) end) end,
        }
    end
    lib.registerContext({ id = 'ds_schrott_ausbau', title = 'Gebrauchtteile ausbauen', options = options })
    lib.showContext('ds_schrott_ausbau')
end

local function verschrotten()
    local veh = lib.getClosestVehicle(S.npc.coords.xyz, 20.0, false)
    if not veh or not aufPlatz(GetEntityCoords(veh)) then return notify('Stell das Fahrzeug auf dem Platz ab (vor der Presse).', 'error') end
    local info = lib.callback.await('ds_mechaniker:server:verschrottenInfo', false, VehToNet(veh))
    if not info or info.fehler then return notify(info and info.fehler or 'Nicht möglich.', 'error') end
    local text = info.eigen
        and ('Dein Fahrzeug **%s** wird gepresst und **abgemeldet** – es ist danach endgültig weg (auch aus der Garage).\n\nSchrottprämie: **%s** aufs Konto.'):format(info.kennzeichen, money(info.praemie))
        or ('Wrack **%s** zur Verwertung abgeben.\n\nVergütung: **%s** an das Werkstattkonto.'):format(info.kennzeichen, money(info.praemie))
    if lib.alertDialog({ header = 'Fahrzeug verschrotten', content = text, centered = true, cancel = true,
        labels = { confirm = 'Verschrotten', cancel = 'Abbrechen' } }) ~= 'confirm' then return end
    if not lib.progressBar({ duration = 6000, label = 'Papiere prüfen, Fahrzeug zur Presse …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c', flag = 49 } }) then return end
    local ok, msg = lib.callback.await('ds_mechaniker:server:verschrotten', false, VehToNet(veh))
    notify(msg, ok and 'success' or 'error')
end

-- Platzwart (NPC), Blip
do
    local npc, ped = S.npc, nil
    lib.points.new({
        coords = npc.coords.xyz, distance = 60.0,
        onEnter = function()
            local hash = lib.requestModel(npc.model)
            ped = CreatePed(4, hash, npc.coords.x, npc.coords.y, npc.coords.z - 1.0, npc.coords.w, false, true)
            SetModelAsNoLongerNeeded(hash)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
            exports.ox_target:addLocalEntity(ped, { { name = 'ds_schrott_npc', icon = 'fa-solid fa-car-burst', label = 'Fahrzeug verschrotten', distance = 3.0,
                onSelect = function() CreateThread(verschrotten) end } })
        end,
        onExit = function()
            if ped and DoesEntityExist(ped) then exports.ox_target:removeLocalEntity(ped) DeleteEntity(ped) end
            ped = nil
        end,
    })
    local blip = AddBlipForCoord(S.coords.x, S.coords.y, S.coords.z)
    SetBlipSprite(blip, S.blip.sprite)
    SetBlipColour(blip, S.blip.color)
    SetBlipScale(blip, 0.75)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(S.label)
    EndTextCommandSetBlipName(blip)
end

exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_schrott_ausbau', icon = 'fa-solid fa-screwdriver-wrench', label = 'Gebrauchtteile ausbauen', distance = 3.0,
        canInteract = function(entity) return IsMechanicOnDuty() and not cache.vehicle and not ArbeitAktiv() and aufPlatz(GetEntityCoords(entity)) end,
        onSelect = function(data) CreateThread(function() ausbauMenue(data.entity) end) end,
    },
})

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then exports.ox_target:removeGlobalVehicle({ 'ds_schrott_ausbau' }) end
end)
