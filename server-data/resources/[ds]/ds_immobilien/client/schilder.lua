-- „Zu verkaufen“-Schilder: vom Makler gesetzt (Makler: verwalten → Verkaufsschild), stehen nur, solange das Objekt frei ist.
-- Modell aus [mlo]/[props]/housing-sign (qs_salesign_01), sonst ein GTA-Schild.

local MODELLE = { 'qs_salesign_01', 'prop_forsale_lrg_01', 'prop_forsale_sign_01' }
local SICHT = 120.0

local schilder = {} -- id -> { obj, key }

local function modell()
    for _, m in ipairs(MODELLE) do
        if IsModelInCdimage(joaat(m)) then return joaat(m) end
    end
end

local function weg(id)
    local s = schilder[id]
    if not s then return end
    if s.obj and DoesEntityExist(s.obj) then
        exports.ox_target:removeLocalEntity(s.obj)
        DeleteEntity(s.obj)
    end
    schilder[id] = nil
end

local function aufstellen(id, o, hash)
    local p = o.schild
    lib.requestModel(hash, 5000)
    local obj = CreateObjectNoOffset(hash, p.x, p.y, p.z - 1.0, false, false, false)
    SetEntityHeading(obj, (p.w or 0.0) + 0.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(hash)
    exports.ox_target:addLocalEntity(obj, {
        { name = 'ds_immo_schild_expose', icon = 'fa-solid fa-file-lines', label = ('Exposé: %s'):format(o.name), distance = 3.0,
            onSelect = function() ImmoExpose(id) end },
        { name = 'ds_immo_schild_route', icon = 'fa-solid fa-route', label = 'Zur Haustür', distance = 3.0,
            onSelect = function() SetNewWaypoint(o.tuer.x, o.tuer.y) end },
    })
    schilder[id] = { obj = obj, key = ('%.2f:%.2f:%.2f'):format(p.x, p.y, p.w or 0) }
end

CreateThread(function()
    local hash
    while true do
        Wait(2000)
        hash = hash or modell()
        if hash then
            local pos = GetEntityCoords(cache.ped)
            for id, o in pairs(Objekte or {}) do
                local p = o.schild
                local soll = p and o.frei and (o.preis > 0 or o.miete > 0) and #(pos - vec3(p.x, p.y, p.z)) < SICHT
                local s = schilder[id]
                if s and (not soll or s.key ~= ('%.2f:%.2f:%.2f'):format(p.x, p.y, p.w or 0)) then weg(id) s = nil end
                if soll and not s then aufstellen(id, o, hash) end
            end
            for id in pairs(schilder) do if not (Objekte or {})[id] then weg(id) end end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(schilder) do weg(id) end
end)
