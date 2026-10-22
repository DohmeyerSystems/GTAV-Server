-- Treffer erkennen (Zone über den getroffenen Knochen, Art über die Waffe) und Auswirkungen der Verletzungen.

Zustand = nil

local function notify(msg, kind)
    lib.notify({ title = 'Körper', description = msg, type = kind or 'inform', duration = 6000 })
end

AddStateBagChangeHandler('ds_koerper', ('player:%s'):format(cache.serverId), function(_, _, value)
    Zustand = value
end)

CreateThread(function()
    Wait(3000)
    TriggerServerEvent('ds_koerper:server:bereit')
end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() TriggerServerEvent('ds_koerper:server:bereit') end)

RegisterNetEvent('ds_koerper:client:gesundheit', function(menge)
    if GetInvokingResource() then return end
    local ped = cache.ped
    if menge == 'voll' then
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
    else
        SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + (tonumber(menge) or 0)))
    end
end)

---------------------------------------------------------------------------
-- Treffer
---------------------------------------------------------------------------

local SCHNITT = {}
for _, w in ipairs({ 'WEAPON_KNIFE', 'WEAPON_DAGGER', 'WEAPON_MACHETE', 'WEAPON_SWITCHBLADE', 'WEAPON_BOTTLE', 'WEAPON_HATCHET', 'WEAPON_BATTLEAXE', 'WEAPON_STONE_HATCHET', 'WEAPON_ANIMAL', 'WEAPON_COUGAR' }) do SCHNITT[joaat(w)] = true end
local SCHUSS = {}
for _, g in ipairs({ 'GROUP_PISTOL', 'GROUP_SMG', 'GROUP_RIFLE', 'GROUP_MG', 'GROUP_SHOTGUN', 'GROUP_SNIPER', 'GROUP_HEAVY' }) do SCHUSS[joaat(g)] = true end
local FEUER = {}
for _, w in ipairs({ 'WEAPON_MOLOTOV', 'WEAPON_EXPLOSION', 'WEAPON_FIRE', 'WEAPON_FLARE', 'WEAPON_GRENADE', 'WEAPON_STICKYBOMB', 'WEAPON_RPG', 'WEAPON_PIPEBOMB' }) do FEUER[joaat(w)] = true end
local FAHRZEUG = { [joaat('WEAPON_RUN_OVER_BY_CAR')] = true, [joaat('WEAPON_RAMMED_BY_CAR')] = true }
local STURZ = joaat('WEAPON_FALL')
local TASER = joaat('WEAPON_STUNGUN')

local ALLE = { 'kopf', 'brust', 'bauch', 'arm_l', 'arm_r', 'bein_l', 'bein_r' }

local function artFuer(weapon, schaden)
    if SCHNITT[weapon] then return 'schnitt' end
    if SCHUSS[GetWeapontypeGroup(weapon)] then return 'schuss' end
    if FEUER[weapon] then return 'verbrennung' end
    if weapon == STURZ then return schaden >= 40 and 'bruch' or 'prellung' end
    if FAHRZEUG[weapon] then return schaden >= 50 and 'bruch' or 'prellung' end
    return 'prellung'
end

local function zoneFuer(weapon)
    if weapon == STURZ then return math.random() < 0.5 and 'bein_l' or 'bein_r' end
    if FEUER[weapon] then return ALLE[math.random(#ALLE)] end
    local ok, bone = GetPedLastDamageBone(cache.ped)
    if ok and Config.Knochen[bone] then return Config.Knochen[bone] end
    return ALLE[math.random(2, 3)]
end

local lastHealth, lastArmour = 200, 0
CreateThread(function()
    while true do
        local h = GetEntityHealth(cache.ped)
        if h > lastHealth then lastHealth = h end -- Heilung mitnehmen
        lastArmour = GetPedArmour(cache.ped)
        Wait(500)
    end
end)

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' or args[1] ~= cache.ped then return end
    local weapon = args[7]
    if weapon == TASER then return end
    local h, a = GetEntityHealth(cache.ped), GetPedArmour(cache.ped)
    local schaden = math.max(0, lastHealth - h)
    local weste = math.max(0, lastArmour - a)
    lastHealth, lastArmour = h, a
    if schaden < 3 and weste < 10 then return end
    local zone = zoneFuer(weapon)
    local art = artFuer(weapon, schaden)
    -- Schussweste: Treffer an Brust/Bauch werden zur Prellung
    if weste > 0 and schaden < 10 and (zone == 'brust' or zone == 'bauch') then art, schaden = 'prellung', weste end
    TriggerServerEvent('ds_koerper:server:schaden', zone, art, schaden)
end)

---------------------------------------------------------------------------
-- Auswirkungen
---------------------------------------------------------------------------

local function auswerten(z)
    local r = { beine = 0, arme = false, kopf = false, schmerz = 0, blutet = false, blut = 100 }
    if not z then return r end -- Zustand noch nicht geladen (z. B. direkt nach dem Einloggen)
    local schmerzmittel = (z.sm or 0) > GetCloudTimeAsInt()
    for zone, liste in pairs(z.z or {}) do
        for _, v in ipairs(liste) do
            local art = Config.Arten[v.a]
            local p = art and art.schmerz * v.s or 0
            if v.v then p = p * 0.4 end
            r.schmerz = r.schmerz + p
            if v.b and not v.v then r.blutet = true end
            local schwer = v.a == 'bruch' or (v.a == 'schuss' and not v.v) or v.s >= 3
            if zone == 'bein_l' or zone == 'bein_r' then
                if schwer then r.beine = math.max(r.beine, (v.g == 'gips' or v.g == 'schiene') and 1 or 2)
                elseif v.s >= 2 then r.beine = math.max(r.beine, 1) end
            elseif (zone == 'arm_l' or zone == 'arm_r') and schwer and v.g ~= 'gips' then
                r.arme = true
            elseif zone == 'kopf' and v.s >= 2 and not v.v then
                r.kopf = true
            end
        end
    end
    if schmerzmittel then r.schmerz = r.schmerz * 0.3 end
    r.blut = z.blut or 100
    return r
end

local wirkung = auswerten(nil)
local hinkt, zittert = false, false
local gewarnt = {}

local function warnung(key, text)
    if gewarnt[key] and GetGameTimer() - gewarnt[key] < 180000 then return end
    gewarnt[key] = GetGameTimer()
    notify(text, 'error')
end

-- Auswertung und seltene Effekte (Schwindel, Blutverlust) jede Sekunde
CreateThread(function()
    local naechsterSchwindel = 0
    while true do
        Wait(1000)
        wirkung = auswerten(Zustand)
        local ped = cache.ped
        local now = GetGameTimer()
        if IsEntityDead(ped) then goto weiter end

        if wirkung.blutet then warnung('blut', 'Du blutest! Verband anlegen oder Hilfe rufen.') end
        if wirkung.schmerz >= 60 then warnung('schmerz', 'Starke Schmerzen – du solltest dich behandeln lassen.') end
        if wirkung.beine == 2 then warnung('bein', 'Dein Bein ist schwer verletzt – du kannst kaum laufen.') end

        if (wirkung.kopf or wirkung.blut < Config.Blut.schwindel) and now > naechsterSchwindel then
            naechsterSchwindel = now + math.random(25000, 50000)
            AnimpostfxPlay('Dont_tazeme_bro', 0, false)
            ShakeGameplayCam('DRUNK_SHAKE', 0.6)
            SetTimeout(4000, function()
                AnimpostfxStop('Dont_tazeme_bro')
                StopGameplayCamShaking(false)
            end)
        end

        if wirkung.blut < Config.Blut.kritisch and GetEntityHealth(ped) > 105 then
            SetEntityHealth(ped, GetEntityHealth(ped) - 1)
        end
        if wirkung.blut < Config.Blut.ohnmacht then
            warnung('ohnmacht', 'Dir wird schwarz vor Augen …')
            SetEntityHealth(ped, 0)
        end
        ::weiter::
    end
end)

-- Pro-Frame-Effekte (Hinken, Zittern beim Zielen)
CreateThread(function()
    lib.requestAnimSet('move_m@injured')
    while true do
        local sleep = 500
        local ped = cache.ped
        if wirkung.beine > 0 and not cache.vehicle then
            sleep = 0
            DisableControlAction(0, 21, true) -- Sprinten
            if wirkung.beine == 2 then
                DisableControlAction(0, 22, true) -- Springen
                if not hinkt then SetPedMovementClipset(ped, 'move_m@injured', 1.0) hinkt = true end
            end
        elseif hinkt then
            ResetPedMovementClipset(ped, 1.0)
            hinkt = false
        end
        if wirkung.beine < 2 and hinkt then
            ResetPedMovementClipset(ped, 1.0)
            hinkt = false
        end
        if wirkung.arme and IsPlayerFreeAiming(cache.playerId) then
            sleep = 0
            if not zittert then ShakeGameplayCam('HAND_SHAKE', 1.2) zittert = true end
        elseif zittert then
            StopGameplayCamShaking(false)
            zittert = false
        end
        Wait(sleep)
    end
end)

function Wirkung() return wirkung end
