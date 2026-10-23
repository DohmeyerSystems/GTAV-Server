-- Kochen (Client): Rezeptauswahl am Herd/Grill, Minigame (NUI), Animation

local function notify(msg, kind) lib.notify({ title = 'Küche', description = msg, type = kind or 'inform', duration = 6000 }) end
local function hat(item) return exports.ox_inventory:Search('count', item) or 0 end
local function itemLabel(item) local it = exports.ox_inventory:Items(item) return it and it.label or item end

local GERAET = { herd = 'Herd', grill = 'Grill' }
local aktiv -- promise des laufenden Minigames

RegisterNUICallback('fertig', function(d, cb)
    cb(1)
    if aktiv then local p = aktiv aktiv = nil p:resolve(d) end
end)

local function minigame(r, schritte, portionen)
    aktiv = promise.new()
    local p = aktiv
    SendNUIMessage({ typ = 'start', titel = r.label, bild = ('nui://ox_inventory/web/images/%s.png'):format(r.item), portionen = r.menge * portionen, schritte = schritte,
        grenzen = { schnitt = Config.Kochen.verbrannt.schnitt, heiss = Config.Kochen.verbrannt.heiss, sterne = Config.Kochen.sterne } })
    SetNuiFocus(true, false)
    local erg = Citizen.Await(p)
    SetNuiFocus(false, false)
    return erg
end

local function zubereiten(key, geraet, ort)
    local r = Config.Rezepte[key]
    local maxP = Config.Kochen.maxPortionen
    for item, n in pairs(r.zutaten) do maxP = math.min(maxP, math.floor(hat(item) / n)) end
    if maxP < 1 then return notify('Dir fehlen Zutaten.', 'error') end
    local portionen = 1
    if maxP > 1 then
        local i = lib.inputDialog(r.label, { { type = 'slider', label = ('Wie oft zubereiten? (je %d %s)'):format(r.menge, r.menge == 1 and 'Portion' or 'Portionen'), min = 1, max = maxP, default = 1 } })
        if not i then return end
        portionen = i[1]
    end
    local ok, schritte = lib.callback.await('ds_alltag:server:kochenStart', false, key, portionen, geraet, ort.coords)
    if not ok then return notify(schritte or 'Nicht möglich.', 'error') end

    local ped = cache.ped
    if ort.coords then
        TaskTurnPedToFaceCoord(ped, ort.coords.x, ort.coords.y, ort.coords.z, 700)
        Wait(700)
    end
    TaskStartScenarioInPlace(ped, 'PROP_HUMAN_BBQ', 0, true)
    LocalPlayer.state:set('ds_kocht', true, false)
    local erg = minigame(r, schritte, portionen)
    LocalPlayer.state:set('ds_kocht', false, false)
    ClearPedTasks(ped)
    lib.callback.await('ds_alltag:server:kochenFertig', false, erg or { abbruch = true })
end

---Rezeptauswahl für ein Gerät. ort = { coords = vec3 }
function KochenMenue(geraet, ort)
    if aktiv or cache.vehicle or LocalPlayer.state.dead then return end
    ort = ort or {}
    ort.coords = ort.coords or GetEntityCoords(cache.ped)
    local liste = {}
    for key, r in pairs(Config.Rezepte) do
        if r.geraete[geraet] then liste[#liste + 1] = key end
    end
    table.sort(liste, function(a, b) return Config.Rezepte[a].label < Config.Rezepte[b].label end)
    local opts = {}
    for _, key in ipairs(liste) do
        local r = Config.Rezepte[key]
        local teile, fehlt = {}, false
        for item, n in pairs(r.zutaten) do
            local h = hat(item)
            if h < n then fehlt = true end
            teile[#teile + 1] = ('%s %d/%d'):format(itemLabel(item), math.min(h, n), n)
        end
        table.sort(teile)
        opts[#opts + 1] = {
            title = r.label .. (r.menge > 1 and (' (%d Portionen)'):format(r.menge) or ''),
            description = (fehlt and 'Es fehlen Zutaten – ' or '') .. table.concat(teile, ' · '),
            icon = ('nui://ox_inventory/web/images/%s.png'):format(r.item),
            disabled = fehlt,
            onSelect = function() zubereiten(key, geraet, ort) end,
        }
    end
    lib.registerContext({ id = 'ds_alltag_kochen', title = GERAET[geraet] or 'Kochen', options = opts })
    lib.showContext('ds_alltag_kochen')
end

exports('Kochen', KochenMenue)

---Minigame für andere Resources (Gastro-Küchen): gibt { werte, heiss } oder { abbruch = true } zurück, nil wenn schon eines läuft
exports('Minigame', function(titel, item, schritte, portionen)
    if aktiv or type(schritte) ~= 'table' then return nil end
    return minigame({ label = titel, item = item, menge = 1 }, schritte, portionen or 1)
end)

-- Öffentliche Grills in der Welt (Strand, Parks). Möbel-Grills (Script-Objekte) haben eigene Optionen.
exports.ox_target:addModel(Config.Kochen.weltGrills, { {
    name = 'ds_alltag_weltgrill', icon = 'fa-solid fa-fire', label = 'Grillen', distance = 2.0,
    canInteract = function(entity) return not IsEntityAMissionEntity(entity) end,
    onSelect = function(d) KochenMenue('grill', { coords = GetEntityCoords(d.entity) }) end,
} })

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    exports.ox_target:removeModel(Config.Kochen.weltGrills, 'ds_alltag_weltgrill')
    if aktiv then SetNuiFocus(false, false) end
end)
