-- Umgebung: [E]-Hinweise und ox_target für Geldautomaten, Bankschalter, Getränkeautomaten und Sitzgelegenheiten.

local atms, vending, seats = {}, {}, {}
for _, m in ipairs(Config.Atms) do atms[joaat(m)] = true end
for _, v in ipairs(Config.Vending) do
    for _, m in ipairs(v.models) do vending[joaat(m)] = v end
end
for m, data in pairs(Config.Seats) do seats[joaat(m)] = data end

local nearby = nil   -- { kind, entity, label }
local sitting = nil  -- { coords }
local hint = nil

local function showHint(text)
    if hint == text then return end
    hint = text
    if text then lib.showTextUI(text, { icon = 'hand-pointer' }) else lib.hideTextUI() end
end

---------------------------------------------------------------------------
-- Aktionen
---------------------------------------------------------------------------

local function openAtm()
    if GetResourceState('Renewed-Banking') ~= 'started' then return end
    TriggerEvent('Renewed-Banking:client:openBankUI', { atm = true })
end

local function openBank(bank)
    if GetResourceState('Renewed-Banking') ~= 'started' then return end
    if not bank.manage then return TriggerEvent('Renewed-Banking:client:openBankUI', { atm = false }) end
    lib.registerContext({
        id = 'ds_interaktion_bank',
        title = 'Bank',
        options = {
            { title = 'Konto ansehen', description = 'Einzahlen, Abheben, Überweisen', icon = 'money-check', onSelect = function() TriggerEvent('Renewed-Banking:client:openBankUI', { atm = false }) end },
            { title = 'Konten verwalten', description = 'Gemeinschaftskonten anlegen und verwalten', icon = 'users', onSelect = function() TriggerEvent('Renewed-Banking:client:accountManagmentMenu') end },
        },
    })
    lib.showContext('ds_interaktion_bank')
end

local function openVending(entry)
    exports.ox_inventory:openInventory('shop', { type = entry.shop })
end

---Freier Sitzplatz am Objekt (bei Bänken der Platz, an dem man steht)
local function seatPosition(entity, data)
    local x = 0.0
    if data.bench then
        local min, max = GetModelDimensions(GetEntityModel(entity))
        local local_ = GetOffsetFromEntityGivenWorldCoords(entity, GetEntityCoords(cache.ped))
        x = math.max(min.x + 0.4, math.min(max.x - 0.4, local_.x))
    end
    local pos = GetOffsetFromEntityInWorldCoords(entity, x, data.y or 0.0, data.z or 0.5)
    local heading = (GetEntityHeading(entity) + (data.heading or 180.0)) % 360.0
    return pos, heading
end

local function seatTaken(pos)
    for _, ped in ipairs(GetGamePool('CPed')) do
        if ped ~= cache.ped and #(GetEntityCoords(ped) - pos) < 0.6 then return true end
    end
    return false
end

local function standUp()
    if not sitting then return end
    ClearPedTasks(cache.ped)
    sitting = nil
    showHint(nil)
end

local function sit(entity)
    local data = seats[GetEntityModel(entity)]
    if not data or sitting or cache.vehicle then return end
    local pos, heading = seatPosition(entity, data)
    if seatTaken(pos) then
        return lib.notify({ description = 'Der Platz ist besetzt.', type = 'error' })
    end
    TaskStartScenarioAtPosition(cache.ped, data.bench and Config.SitScenario or Config.ChairScenario, pos.x, pos.y, pos.z, heading, 0, true, true)
    sitting = { coords = pos, since = GetGameTimer() }
end

---------------------------------------------------------------------------
-- Objekte in der Nähe finden (alle paar hundert ms)
---------------------------------------------------------------------------

CreateThread(function()
    while true do
        local found = nil
        if not cache.vehicle and not sitting and not IsPauseMenuActive() then
            local me = GetEntityCoords(cache.ped)
            local best = Config.Distance
            for _, obj in ipairs(GetGamePool('CObject')) do
                local model = GetEntityModel(obj)
                local kind = atms[model] and 'atm' or vending[model] and 'vending' or seats[model] and not seats[model].noPrompt and 'seat'
                if kind then
                    local dist = #(GetEntityCoords(obj) - me)
                    if dist < best then
                        best = dist
                        found = { kind = kind, entity = obj, vending = vending[model] or nil }
                    end
                end
            end
            if not found then
                for _, bank in ipairs(Config.Banks) do
                    if #(bank.coords - me) < 2.5 then found = { kind = 'bank', bank = bank } break end
                end
            end
        end
        nearby = found
        Wait(Config.ScanInterval)
    end
end)

local LABELS = { atm = '[E] Geldautomat benutzen', vending = '[E] Getränkeautomat', seat = '[E] Hinsetzen', bank = '[E] Bankschalter' }

CreateThread(function()
    while true do
        local sleep = 250
        if sitting then
            sleep = 0
            showHint('[E] Aufstehen')
            -- Nach 4 s (Hinlaufen) gilt: kein Szenario mehr und weggegangen = aufgestanden
            local walkedAway = GetGameTimer() - sitting.since > 4000 and not IsPedUsingAnyScenario(cache.ped)
                and #(GetEntityCoords(cache.ped) - sitting.coords) > 1.5
            if IsControlJustReleased(0, 38) or walkedAway then
                standUp()
            end
        elseif nearby then
            sleep = 0
            showHint(nearby.vending and ('[E] %s'):format(nearby.vending.label) or LABELS[nearby.kind])
            if IsControlJustReleased(0, 38) then
                local target = nearby
                showHint(nil)
                if target.kind == 'atm' then openAtm()
                elseif target.kind == 'vending' then openVending(target.vending)
                elseif target.kind == 'seat' then sit(target.entity)
                elseif target.kind == 'bank' then openBank(target.bank) end
                Wait(500)
            end
        elseif hint then
            showHint(nil)
        end
        Wait(sleep)
    end
end)

---------------------------------------------------------------------------
-- ox_target: Hinsetzen (Geldautomat/Automat/Bank liefern Renewed-Banking und ox_inventory selbst)
---------------------------------------------------------------------------

local seatModels = {}
for m in pairs(Config.Seats) do seatModels[#seatModels + 1] = m end
exports.ox_target:addModel(seatModels, {
    { name = 'ds_sitzen', icon = 'fa-solid fa-chair', label = 'Hinsetzen', distance = 2.0, onSelect = function(data) sit(data.entity) end },
})

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    exports.ox_target:removeModel(seatModels, 'ds_sitzen')
    if sitting then ClearPedTasks(cache.ped) end
    if hint then lib.hideTextUI() end
end)
