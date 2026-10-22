-- Rucksack sichtbar auf dem Rücken, solange einer im Inventar ist

local namen = {}
for name in pairs(Config.Rucksaecke) do namen[#namen + 1] = name end

local prop

local function entfernen()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
end

local function anlegen()
    local p = Config.Prop
    local hash = lib.requestModel(p.model, 5000)
    if not hash then return end
    local pos = GetEntityCoords(cache.ped)
    prop = CreateObject(hash, pos.x, pos.y, pos.z + 0.2, true, true, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(prop, false, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, p.bone), p.pos.x, p.pos.y, p.pos.z, p.rot.x, p.rot.y, p.rot.z, true, true, false, true, 1, true)
end

if Config.Prop.aktiv then
    CreateThread(function()
        while true do
            local traegt = LocalPlayer.state.isLoggedIn ~= false and exports.ox_inventory:Search('count', namen) or 0
            if type(traegt) == 'table' then
                local n = 0
                for _, c in pairs(traegt) do n = n + c end
                traegt = n
            end
            local sichtbar = traegt > 0 and not IsPedInAnyVehicle(cache.ped, false)
            if sichtbar and (not prop or not DoesEntityExist(prop) or not IsEntityAttachedToEntity(prop, cache.ped)) then
                entfernen()
                anlegen()
            elseif not sichtbar and prop then
                entfernen()
            end
            Wait(1000)
        end
    end)
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then entfernen() end
end)
