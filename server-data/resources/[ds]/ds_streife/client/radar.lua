-- Streife (Client): Radar vorn/hinten. Ziel = nächstes Fahrzeug im Messkegel, dazu das schnellste im Kegel.
-- Festhalten friert die Messung des Ziels ein (vorn, sonst hinten); sie geht automatisch ins Kontrollprotokoll.

local R = Config.Radar
local an = false
local sperre -- { kmh, plate, seite, zeit (GetGameTimer) }

local function imDienst()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job ~= nil and job.type == 'leo' and job.onduty == true
end
local function bereit()
    local veh = cache.vehicle
    return veh and Config.Fahrzeugklassen[GetVehicleClass(veh)] and (cache.seat == -1 or cache.seat == 0) and imDienst() and veh or nil
end
local function kennzeichen(veh) return ((GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '')):upper() end
local function kmh(e) return math.floor(GetEntitySpeed(e) * 3.6 + 0.5) end

local function messen(eigen)
    local pos, fwd = GetEntityCoords(eigen), GetEntityForwardVector(eigen)
    local erg = { vorn = {}, hinten = {} }
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if v ~= eigen then
            local d = GetEntityCoords(v) - pos
            local dist = #d
            if dist > 3.0 and dist <= R.reichweite then
                local dot = (d.x * fwd.x + d.y * fwd.y + d.z * fwd.z) / dist
                local seite = dot >= R.kegel and erg.vorn or dot <= -R.kegel and erg.hinten or nil
                if seite then
                    local s = kmh(v)
                    if not seite.dist or dist < seite.dist then seite.dist, seite.ziel, seite.plate, seite.veh = dist, s, kennzeichen(v), v end
                    if not seite.max or s > seite.max then seite.max = s end
                end
            end
        end
    end
    -- nur mit Sichtlinie zum Ziel
    for _, k in ipairs({ 'vorn', 'hinten' }) do
        local s = erg[k]
        if s.veh and not HasEntityClearLosToEntity(eigen, s.veh, 17) then erg[k] = {} end
        erg[k].veh = nil
    end
    return erg
end

CreateThread(function()
    while true do
        local veh = an and bereit()
        if veh then
            local m = messen(veh)
            SendNUIMessage({ aktion = 'radar', an = true, eigen = kmh(veh), vorn = m.vorn, hinten = m.hinten,
                sperre = sperre and { kmh = sperre.kmh, plate = sperre.plate, seite = sperre.seite } or nil,
                tasten = { an = R.tasten.an, festhalten = R.tasten.festhalten } })
            StreifeRadarLetzte = m
            Wait(R.intervall)
        else
            if StreifeRadarLetzte then StreifeRadarLetzte = nil SendNUIMessage({ aktion = 'radar', an = false }) end
            Wait(600)
        end
    end
end)

local function notify(msg, kind) lib.notify({ title = 'Radar', description = msg, type = kind or 'inform' }) end

local function umschalten()
    if not bereit() then return notify('Radar: ' .. (StreifeGrund() or 'nicht verfügbar.'), 'error') end
    an = not an
    if not an then sperre = nil end
    notify(an and 'Radar an.' or 'Radar aus.', an and 'success' or 'inform')
end

local function festhalten()
    if not an or not bereit() then return end
    if sperre then sperre = nil return notify('Messung gelöst.') end
    local m = StreifeRadarLetzte
    local s = m and (m.vorn.plate and m.vorn or m.hinten.plate and m.hinten)
    if not s then return notify('Kein Fahrzeug im Messbereich.', 'error') end
    sperre = { kmh = s.ziel, plate = s.plate, seite = s == m.vorn and 'vorn' or 'hinten', zeit = GetGameTimer() }
    notify(('Messung festgehalten: %s – %d km/h (%s).'):format(s.plate, s.ziel, sperre.seite), 'success')
end

lib.addKeybind({ name = 'ds_streife_radar', description = 'Streife: Radar an/aus', defaultKey = R.tasten.an,
    onPressed = function() if StreifeImEinsatzfahrzeug() then umschalten() end end })
lib.addKeybind({ name = 'ds_streife_radar_fest', description = 'Streife: Radar-Messung festhalten/lösen', defaultKey = R.tasten.festhalten,
    onPressed = function() if StreifeImEinsatzfahrzeug() then festhalten() end end })

function StreifeRadar(aktion) if aktion == 'fest' then festhalten() else umschalten() end end

---Für die Verkehrskontrolle: festgehaltene Messung zu diesem Kennzeichen (noch gültig)
function StreifeMessung(plate)
    if sperre and sperre.plate == plate and GetGameTimer() - sperre.zeit < R.festhaltenGueltig * 1000 then
        return ('Radar: %d km/h (%s gemessen)'):format(sperre.kmh, sperre.seite)
    end
end
