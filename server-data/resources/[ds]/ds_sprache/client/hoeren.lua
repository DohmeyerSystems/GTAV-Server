-- Sprache (Client, Zuhörer-Seite): Stimmen aus einem geschlossenen Auto, durch eine Hauswand oder wenn ich
-- selbst unter Wasser bin, klingen gedämpft und leiser. Wer mit mir im selben Auto/Raum ist, klingt normal.
-- Funk/Telefonat mit mir und Megafon/Knebel bleiben unberührt – das regeln pma-voice bzw. client/main.lua.

local gesetzt = {} -- [serverId] = true, solange wir Dämpfung gesetzt haben

---Ist das Fahrzeug rundum zu (Dach, Scheiben, Türen)?
local function geschlossen(veh)
    local klasse = GetVehicleClass(veh)
    if klasse == 8 or klasse == 13 or klasse == 14 or klasse == 21 or klasse == 22 then return false end -- Motorrad, Fahrrad, Boot, Zug, Formel
    if IsVehicleAConvertible(veh, false) and GetConvertibleRoofState(veh) ~= 0 then return false end
    local offen = Entity(veh).state.ds_fenster or {}
    for i = 0, 3 do
        if offen[tostring(i)] or (DoesVehicleHaveDoor(veh, i) and not IsVehicleWindowIntact(veh, i)) then return false end
    end
    for tuer = 0, 5 do
        if GetVehicleDoorAngleRatio(veh, tuer) > 0.08 then return false end
    end
    return true
end

---Trennt eine Scheibe oder Wand mich vom Sprecher?
local function getrennt(ich, er)
    if IsPedSwimmingUnderWater(ich) then return true end
    local va, vb = GetVehiclePedIsIn(ich, false), GetVehiclePedIsIn(er, false)
    if va ~= 0 and va == vb then return false end
    if (va ~= 0 and geschlossen(va)) or (vb ~= 0 and geschlossen(vb)) then return true end
    return GetInteriorFromEntity(ich) ~= GetInteriorFromEntity(er)
end

local function zuruecksetzen(src)
    if not gesetzt[src] then return end
    gesetzt[src] = nil
    local eigen = Player(src).state.submix
    MumbleSetSubmixForServerId(src, eigen and SUBMIX[eigen] or -1)
    MumbleSetVolumeOverrideByServerId(src, -1.0)
end

CreateThread(function()
    while true do
        local ich = cache.ped
        local hier = GetEntityCoords(ich)
        local meinKanal = LocalPlayer.state.radioChannel or 0
        local meinAnruf = LocalPlayer.state.callChannel or 0
        local gesehen = {}
        for _, ply in ipairs(GetActivePlayers()) do
            local src = GetPlayerServerId(ply)
            if src ~= cache.serverId then
                local er = GetPlayerPed(ply)
                local st = Player(src).state
                local funk = (meinKanal > 0 and st.radioActive and st.radioChannel == meinKanal)
                    or (meinAnruf > 0 and st.callChannel == meinAnruf) -- Telefonat mit mir
                local eigenerKlang = st.submix == 'ds_megafon' or st.submix == 'ds_knebel'
                if er ~= 0 and not funk and not eigenerKlang and MumbleIsPlayerTalking(ply)
                    and #(hier - GetEntityCoords(er)) <= Config.Gedaempft.nur and getrennt(ich, er) then
                    gesehen[src] = true
                    if not gesetzt[src] then
                        gesetzt[src] = true
                        MumbleSetSubmixForServerId(src, SUBMIX.ds_gedaempft)
                        MumbleSetVolumeOverrideByServerId(src, Config.Gedaempft.lautstaerke)
                    end
                end
            end
        end
        for src in pairs(gesetzt) do
            if not gesehen[src] then zuruecksetzen(src) end
        end
        Wait(200)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(gesetzt) do zuruecksetzen(src) end
end)
