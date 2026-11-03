--[[
    Official server-side bridge for banking / MyHome / VIP apps.

    QS Housing remains the housing authority. External resources MUST use these
    exports instead of writing to player_houses, house_bills, or house_rents.

    Server-only. Do not expose these as net events.

    Read:
        exports['qs-housing']:GetPlayerHousingContracts(target)
        exports['qs-housing']:GetHouseContract(house, target?)

    Payments (quote then confirm):
        exports['qs-housing']:QuoteHousingPayment(target, house, kind)
        -- kind = 'mortgage' | 'rent' | 'bill'
        exports['qs-housing']:ConfirmHousingPayment(target, house, kind, {
            alreadyCollected = true, -- set when your banking already took the money
            rentId = number,         -- optional unpaid house_rents id
            billId = number,         -- optional unpaid house_bills id
            notify = boolean,
        })

    VIP:
        exports['qs-housing']:GrantVipHouse(target, house, { notify = true })
        exports['qs-housing']:RevokeVipHouse(house, { notify = true })
        exports['qs-housing']:SetVipExtraHouseSlots(identifier, extraSlots)
        exports['qs-housing']:GetVipExtraHouseSlots(identifier)

    Events (server, involved players only — never broadcast full contracts):
        AddEventHandler('qs-housing:server:contractUpdated', function(action, payload) end)
]]

local RESOURCE = GetCurrentResourceName()
local VIP_KVP_PREFIX = 'housing_vip_slots:'
local originals = {}
local mortgageSkipUntil = {}
local rentSkipUntil = {}
local allowedLookup

local function appsConfig()
    return Config.HousingApps or {}
end

local function buildAllowedLookup()
    local list = appsConfig().AllowedResources
    if type(list) ~= 'table' or #list == 0 then
        return nil
    end
    local map = {}
    for i = 1, #list do
        local name = list[i]
        if type(name) == 'string' and name ~= '' then
            map[name] = true
        end
    end
    if next(map) == nil then
        return nil
    end
    return map
end

local function isCallerAllowed()
    local invoker = GetInvokingResource()
    if not invoker or invoker == RESOURCE then
        return true
    end
    if allowedLookup == nil then
        allowedLookup = buildAllowedLookup()
        if allowedLookup == nil then
            allowedLookup = false
        end
    end
    if allowedLookup == false then
        return true
    end
    return allowedLookup[invoker] == true
end

local function denyIfNotAllowed()
    if isCallerAllowed() then
        return false
    end
    return true, { ok = false, error = 'resource_not_allowed' }
end

local function resolveTarget(target)
    if type(target) == 'number' then
        local identifier = GetIdentifier(target)
        if not identifier then return nil, nil end
        return identifier, target
    end
    if type(target) == 'string' and target ~= '' then
        local src = GetPlayerSourceFromIdentifier and GetPlayerSourceFromIdentifier(target)
        if src == false then src = nil end
        return target, src
    end
    return nil, nil
end

local function parseKeyholders(raw)
    if type(raw) == 'table' then
        return raw
    end
    if type(raw) ~= 'string' or raw == '' or raw == 'null' then
        return {}
    end
    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then
        return decoded
    end
    return {}
end

local function uniqueStrings(list)
    local out, seen = {}, {}
    for i = 1, #(list or {}) do
        local value = list[i]
        if type(value) == 'string' and value ~= '' and not seen[value] then
            seen[value] = true
            out[#out + 1] = value
        end
    end
    return out
end

local function inPlaceholders(count)
    local placeholders = {}
    for i = 1, count do
        placeholders[i] = '?'
    end
    return table.concat(placeholders, ',')
end

local function displayName(map, identifier)
    local row = map and identifier and map[identifier]
    if not row then return identifier or '' end
    local firstname = row.firstname or ''
    local lastname = row.lastname or ''
    local full = (firstname .. ' ' .. lastname):gsub('^%s+', ''):gsub('%s+$', '')
    if full == '' then return identifier or '' end
    return full
end

local function notifyPlayer(src, key, extra, ntype)
    if not src then return end
    if appsConfig().NotifyPlayerOnExternalPayment == false then return end
    if Notification and i18n and i18n.t then
        Notification(src, i18n.t(key, extra or {}), ntype or 'success')
    end
end

local function skipWindowSeconds(kind)
    if kind == 'mortgage' then
        return math.max(1, tonumber(Config.CreditTime) or 5) * 60
    end
    local scheduler = Config.RentScheduler
    if scheduler and scheduler.Enabled ~= false and scheduler.Mode == 'monthly_utc_anniversary' then
        return 0
    end
    return math.max(1, tonumber(Config.RentTime) or 5) * 60
end

local function markSkip(kind, house)
    if appsConfig().SkipAutoChargeOnExternalPay == false then return end
    local seconds = skipWindowSeconds(kind)
    if seconds <= 0 then return end
    local untilTs = os.time() + seconds
    if kind == 'mortgage' then
        mortgageSkipUntil[house] = untilTs
    else
        rentSkipUntil[house] = untilTs
    end
end

function HousingApps_ShouldSkipMortgageCharge(house)
    local untilTs = mortgageSkipUntil[house]
    if not untilTs then return false end
    if os.time() < untilTs then return true end
    mortgageSkipUntil[house] = nil
    return false
end

function HousingApps_ShouldSkipRentCharge(house)
    local untilTs = rentSkipUntil[house]
    if not untilTs then return false end
    if os.time() < untilTs then return true end
    rentSkipUntil[house] = nil
    return false
end

function HousingApps_GetVipExtraSlots(identifier)
    if type(identifier) ~= 'string' or identifier == '' then return 0 end
    return tonumber(GetResourceKvpInt(VIP_KVP_PREFIX .. identifier)) or 0
end

local function collectNotifySources(payload)
    local sources, seen = {}, {}
    local function add(src)
        src = tonumber(src)
        if src and src > 0 and not seen[src] then
            seen[src] = true
            sources[#sources + 1] = src
        end
    end
    add(payload and payload.source)
    if payload and payload.identifier and GetPlayerSourceFromIdentifier then
        add(GetPlayerSourceFromIdentifier(payload.identifier))
    end
    if payload and payload.targetIdentifier and GetPlayerSourceFromIdentifier then
        add(GetPlayerSourceFromIdentifier(payload.targetIdentifier))
    end
    return sources
end

function HousingApps_EmitContractEvent(action, payload)
    payload = payload or {}
    payload.origin = payload.origin or GetInvokingResource() or RESOURCE
    TriggerEvent('qs-housing:server:contractUpdated', action, payload)

    local clientPayload = {
        house = payload.house,
        action = action,
    }
    local targets = collectNotifySources(payload)
    for i = 1, #targets do
        TriggerClientEvent('qs-housing:client:contractUpdated', targets[i], clientPayload)
    end
end

function HousingApps_EmitKeysUpdated(house, action, actorIdentifier, targetIdentifier)
    HousingApps_EmitContractEvent('keys_updated', {
        house = house,
        identifier = actorIdentifier,
        targetIdentifier = targetIdentifier,
        keyAction = action,
        origin = RESOURCE,
        source = actorIdentifier and GetPlayerSourceFromIdentifier and GetPlayerSourceFromIdentifier(actorIdentifier) or nil,
    })
end

local function kvpVipSlots(identifier)
    return HousingApps_GetVipExtraSlots(identifier)
end

local function contractRole(row, identifier)
    local rented = tonumber(row.rented) == 1
    if row.owner == identifier then
        return rented and 'landlord' or 'owned'
    end
    if rented and row.citizenid == identifier then
        return 'tenant'
    end
    return 'keyholder'
end

local function housePublic(houseloc, house)
    local cfg = houseloc or (Config.Houses and Config.Houses[house]) or {}
    local enter = cfg.coords and cfg.coords.enter
    return {
        house = house,
        label = cfg.address or house,
        address = cfg.address or house,
        price = cfg.price,
        image = cfg.image,
        description = cfg.description,
        coords = enter and {
            x = enter.x,
            y = enter.y,
            z = enter.z,
            h = enter.h or enter.w or 0.0,
        } or nil,
    }
end

local function fetchHousesByNames(names)
    if not names or #names == 0 then return {} end
    local rows = MySQL.query.await(([[
        SELECT id, house, citizenid, owner, keyholders, credit, creditPrice,
               rented, rentable, rentPrice, purchasable, rentNextChargeAt
        FROM player_houses
        WHERE house IN (%s)
    ]]):format(inPlaceholders(#names)), names)
    return rows or {}
end

local function fetchRelatedHouses(identifier)
    local ownedOrOccupied = MySQL.query.await([[
        SELECT id, house, citizenid, owner, keyholders, credit, creditPrice,
               rented, rentable, rentPrice, purchasable, rentNextChargeAt
        FROM player_houses
        WHERE owner = ? OR citizenid = ?
    ]], { identifier, identifier }) or {}

    local found = {}
    for i = 1, #ownedOrOccupied do
        found[ownedOrOccupied[i].house] = true
    end

    local extraNames = {}
    for houseName, holders in pairs(HouseKeyholdersList or {}) do
        if type(holders) == 'table' and not found[houseName] then
            for i = 1, #holders do
                if holders[i] == identifier then
                    extraNames[#extraNames + 1] = houseName
                    break
                end
            end
        end
    end

    local extraRows = fetchHousesByNames(extraNames)
    for i = 1, #extraRows do
        ownedOrOccupied[#ownedOrOccupied + 1] = extraRows[i]
    end
    return ownedOrOccupied
end

local function fetchUnpaidByHouses(houses)
    local unpaidRents, unpaidBills = {}, {}
    if #houses == 0 then
        return unpaidRents, unpaidBills
    end

    local rentRows, billRows
    local pending = 2
    local done = promise.new()
    local function mark()
        pending = pending - 1
        if pending <= 0 then done:resolve(true) end
    end

    CreateThread(function()
        local ok, result = pcall(function()
            return MySQL.query.await(([[
                SELECT id, house, identifier, payed, date
                FROM house_rents
                WHERE payed = 0 AND house IN (%s)
                ORDER BY date ASC
            ]]):format(inPlaceholders(#houses)), houses)
        end)
        rentRows = (ok and result) or {}
        mark()
    end)
    CreateThread(function()
        local ok, result = pcall(function()
            return MySQL.query.await(([[
                SELECT id, house, total, payed, date
                FROM house_bills
                WHERE payed = 0 AND house IN (%s)
                ORDER BY date ASC
            ]]):format(inPlaceholders(#houses)), houses)
        end)
        billRows = (ok and result) or {}
        mark()
    end)
    Citizen.Await(done)

    for i = 1, #rentRows do
        local house = rentRows[i].house
        unpaidRents[house] = unpaidRents[house] or {}
        unpaidRents[house][#unpaidRents[house] + 1] = rentRows[i]
    end
    for i = 1, #billRows do
        local house = billRows[i].house
        unpaidBills[house] = unpaidBills[house] or {}
        unpaidBills[house][#unpaidBills[house] + 1] = billRows[i]
    end
    return unpaidRents, unpaidBills
end

local function collectNameIds(rows)
    local ids = {}
    for i = 1, #rows do
        local row = rows[i]
        ids[#ids + 1] = row.owner
        ids[#ids + 1] = row.citizenid
        local holders = parseKeyholders(HouseKeyholdersList[row.house] or row.keyholders)
        for h = 1, #holders do
            ids[#ids + 1] = holders[h]
        end
    end
    return uniqueStrings(ids)
end

local function buildPerson(identifier, names)
    return {
        identifier = identifier,
        name = displayName(names, identifier),
        online = identifier and GetPlayerSourceFromIdentifier and GetPlayerSourceFromIdentifier(identifier) and true or false,
    }
end

local function buildContract(row, identifier, names, unpaidRents, unpaidBills)
    local house = row.house
    local cfg = Config.Houses and Config.Houses[house] or {}
    local holders = parseKeyholders(HouseKeyholdersList[house] or row.keyholders)
    local rented = tonumber(row.rented) == 1
    local remaining = tonumber(row.credit) or 0
    local installment = tonumber(row.creditPrice) or 0
    local amountDue = 0
    if remaining > 0 and installment > 0 then
        amountDue = math.min(remaining, installment)
    elseif remaining > 0 then
        amountDue = remaining
    end
    local remainingInstallments = 0
    if remaining > 0 and installment > 0 then
        remainingInstallments = math.ceil(remaining / installment)
    end

    local keyholders = {}
    for i = 1, #holders do
        local cid = holders[i]
        if cid and cid ~= row.owner and cid ~= row.citizenid then
            keyholders[#keyholders + 1] = buildPerson(cid, names)
        end
    end

    local residents = {}
    if row.citizenid then
        residents[#residents + 1] = buildPerson(row.citizenid, names)
    end
    if row.owner and row.owner ~= row.citizenid then
        residents[#residents + 1] = buildPerson(row.owner, names)
    end
    for i = 1, #keyholders do
        residents[#residents + 1] = keyholders[i]
    end

    local rentUnpaid = unpaidRents[house] or {}
    local rentLedger = {}
    for i = 1, #rentUnpaid do
        local rent = rentUnpaid[i]
        rentLedger[#rentLedger + 1] = {
            id = rent.id,
            identifier = rent.identifier,
            date = rent.date,
            amount = tonumber(row.rentPrice) or 0,
        }
    end

    local billUnpaid = unpaidBills[house] or {}
    local bills = {}
    local billsTotal = 0
    for i = 1, #billUnpaid do
        local total = tonumber(billUnpaid[i].total) or 0
        billsTotal = billsTotal + total
        bills[#bills + 1] = {
            id = billUnpaid[i].id,
            total = total,
            date = billUnpaid[i].date,
        }
    end

    local mortgageSkip = mortgageSkipUntil[house]
    local info = housePublic(cfg, house)
    info.role = contractRole(row, identifier)
    info.owner = buildPerson(row.owner, names)
    info.occupant = buildPerson(row.citizenid, names)
    info.residents = residents
    info.keyholders = keyholders
    info.forSale = tonumber(row.purchasable) == 1 or row.purchasable == true
    info.listedForRent = tonumber(row.rentable) == 1 or row.rentable == true
    info.mortgage = {
        active = remaining > 0,
        remaining = remaining,
        installment = installment,
        amountDue = amountDue,
        remainingInstallments = remainingInstallments,
        intervalMinutes = tonumber(Config.CreditTime) or 5,
        skippedUntil = mortgageSkip,
    }
    info.rental = {
        active = rented,
        isTenant = rented and row.citizenid == identifier,
        isLandlord = row.owner == identifier and rented,
        rentPrice = tonumber(row.rentPrice) or 0,
        nextChargeAt = row.rentNextChargeAt,
        unpaid = rentLedger,
        overdueCount = #rentLedger,
    }
    info.bills = {
        unpaid = bills,
        total = billsTotal,
        count = #bills,
    }
    return info
end

local function GetPlayerHousingContracts(target)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end

    local identifier = resolveTarget(target)
    if not identifier then
        return { ok = false, error = 'invalid_target', contracts = {} }
    end

    local rows = fetchRelatedHouses(identifier)
    if #rows == 0 then
        return { ok = true, identifier = identifier, contracts = {} }
    end

    local houses = {}
    for i = 1, #rows do
        houses[i] = rows[i].house
    end

    local unpaidRents, unpaidBills = fetchUnpaidByHouses(houses)
    local names = GetCharactersFromIdentifiers and GetCharactersFromIdentifiers(collectNameIds(rows)) or {}

    local contracts = {}
    for i = 1, #rows do
        contracts[i] = buildContract(rows[i], identifier, names, unpaidRents, unpaidBills)
    end

    return {
        ok = true,
        identifier = identifier,
        contracts = contracts,
    }
end

local function GetHouseContract(house, target)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end
    if type(house) ~= 'string' or house == '' then
        return { ok = false, error = 'invalid_house' }
    end

    local rows = fetchHousesByNames({ house })
    if not rows[1] then
        return { ok = false, error = 'house_not_owned' }
    end

    local identifier = target and resolveTarget(target) or rows[1].owner
    local unpaidRents, unpaidBills = fetchUnpaidByHouses({ house })
    local names = GetCharactersFromIdentifiers and GetCharactersFromIdentifiers(collectNameIds(rows)) or {}
    return {
        ok = true,
        identifier = identifier,
        contract = buildContract(rows[1], identifier, names, unpaidRents, unpaidBills),
    }
end

local function QuoteHousingPayment(target, house, kind)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end

    local identifier, src = resolveTarget(target)
    if not identifier then
        return { ok = false, error = 'invalid_target' }
    end
    if type(house) ~= 'string' or house == '' then
        return { ok = false, error = 'invalid_house' }
    end

    kind = kind or 'mortgage'
    local snapshot = GetHouseContract(house, identifier)
    if not snapshot.ok then
        return snapshot
    end
    local contract = snapshot.contract

    if kind == 'mortgage' then
        if not contract.mortgage.active then
            return { ok = false, error = 'no_mortgage', amount = 0, contract = contract }
        end
        if contract.owner.identifier ~= identifier and contract.occupant.identifier ~= identifier then
            return { ok = false, error = 'not_mortgage_holder', amount = 0, contract = contract }
        end
        return {
            ok = true,
            kind = 'mortgage',
            house = house,
            amount = contract.mortgage.amountDue,
            remaining = contract.mortgage.remaining,
            installment = contract.mortgage.installment,
            remainingInstallments = contract.mortgage.remainingInstallments,
            dueAt = contract.mortgage.skippedUntil,
            currency = 'bank',
            contract = contract,
            source = src,
        }
    end

    if kind == 'rent' then
        if not contract.rental.active and contract.rental.overdueCount == 0 then
            return { ok = false, error = 'not_rented', amount = 0, contract = contract }
        end
        if not contract.rental.isTenant then
            return { ok = false, error = 'not_tenant', amount = 0, contract = contract }
        end
        local unpaid = contract.rental.unpaid[1]
        return {
            ok = true,
            kind = 'rent',
            house = house,
            amount = unpaid and unpaid.amount or contract.rental.rentPrice,
            rentId = unpaid and unpaid.id or nil,
            dueAt = unpaid and unpaid.date or contract.rental.nextChargeAt,
            overdueCount = contract.rental.overdueCount,
            nextChargeAt = contract.rental.nextChargeAt,
            currency = getHousePaymentMethod and getHousePaymentMethod(house) or Config.MoneyType,
            contract = contract,
            source = src,
        }
    end

    if kind == 'bill' then
        if contract.bills.count == 0 then
            return { ok = false, error = 'no_unpaid_bills', amount = 0, contract = contract }
        end
        local firstBill = contract.bills.unpaid[1]
        return {
            ok = true,
            kind = 'bill',
            house = house,
            amount = firstBill.total,
            billId = firstBill.id,
            totalUnpaid = contract.bills.total,
            count = contract.bills.count,
            currency = Config.MoneyType,
            contract = contract,
            source = src,
        }
    end

    return { ok = false, error = 'invalid_kind' }
end

local function collectMoney(identifier, src, house, amount, options)
    if options.alreadyCollected then
        return true
    end
    if amount <= 0 then
        return true
    end
    if src then
        local method = getHousePaymentMethod and getHousePaymentMethod(house) or 'bank'
        if GetAccountMoney(src, method) < amount then
            return false, 'insufficient_funds'
        end
        if removeHouseMoney then
            removeHouseMoney(src, house, amount)
        else
            RemoveAccountMoney(src, method, amount)
        end
        return true
    end
    if removeHouseMoneyFromIdentifier then
        local ok = removeHouseMoneyFromIdentifier(identifier, house, amount)
        if not ok then return false, 'insufficient_funds' end
        return true
    end
    return false, 'player_offline'
end

local function confirmMortgage(identifier, src, house, quote, options)
    local amount = quote.amount
    local taken, err = collectMoney(identifier, src, house, amount, options)
    if not taken then
        return { ok = false, error = err, amount = amount }
    end

    local remaining = math.max(0, (quote.remaining or 0) - amount)
    MySQL.update.await('UPDATE player_houses SET credit = ? WHERE house = ?', { remaining, house })
    markSkip('mortgage', house)

    if options.notify ~= false then
        notifyPlayer(src, 'rent.pay_mortgage', { price = amount, remaining = remaining }, 'success')
    end

    HousingApps_EmitContractEvent('mortgage_paid', {
        house = house,
        identifier = identifier,
        source = src,
        amount = amount,
        remaining = remaining,
        alreadyCollected = options.alreadyCollected and true or false,
    })

    return { ok = true, kind = 'mortgage', house = house, amount = amount, remaining = remaining }
end

local function isMonthlyRent()
    local scheduler = Config.RentScheduler
    return scheduler and scheduler.Enabled ~= false and scheduler.Mode == 'monthly_utc_anniversary'
end

local function confirmRent(identifier, src, house, quote, options)
    local amount = quote.amount
    local rentId = options.rentId or quote.rentId

    if rentId and src and not options.alreadyCollected and originals.HousingPayRent then
        local paid = originals.HousingPayRent(src, rentId, house)
        if not paid then
            return { ok = false, error = 'rent_payment_failed', amount = amount }
        end
        markSkip('rent', house)
        HousingApps_EmitContractEvent('rent_paid', {
            house = house,
            identifier = identifier,
            source = src,
            amount = amount,
            rentId = rentId,
            alreadyCollected = false,
        })
        return { ok = true, kind = 'rent', house = house, amount = amount, rentId = rentId }
    end

    local taken, err = collectMoney(identifier, src, house, amount, options)
    if not taken then
        return { ok = false, error = err, amount = amount }
    end

    if rentId then
        local updated = MySQL.update.await(
            'UPDATE house_rents SET payed = 1 WHERE id = ? AND house = ? AND payed = 0',
            { rentId, house }
        )
        if not updated or updated < 1 then
            return { ok = false, error = 'rent_not_found', amount = amount }
        end
    else
        if CreateHouseRent then
            CreateHouseRent(house, identifier, true)
        else
            MySQL.insert.await(
                'INSERT INTO house_rents (house, identifier, payed) VALUES (?, ?, 1)',
                { house, identifier }
            )
            HousingApps_EmitContractEvent('rent_paid', {
                house = house,
                identifier = identifier,
                source = src,
                amount = amount,
                alreadyCollected = options.alreadyCollected and true or false,
                advanced = true,
            })
        end
        if isMonthlyRent() then
            MySQL.update.await([[
                UPDATE player_houses
                SET rentNextChargeAt = DATE_ADD(COALESCE(rentNextChargeAt, UTC_TIMESTAMP()), INTERVAL 1 MONTH)
                WHERE house = ?
            ]], { house })
        end
    end

    markSkip('rent', house)
    if options.notify ~= false then
        notifyPlayer(src, 'rent.payment_success', { price = amount }, 'success')
    end

    if rentId then
        HousingApps_EmitContractEvent('rent_paid', {
            house = house,
            identifier = identifier,
            source = src,
            amount = amount,
            rentId = rentId,
            alreadyCollected = options.alreadyCollected and true or false,
            advanced = false,
        })
    end

    return { ok = true, kind = 'rent', house = house, amount = amount, rentId = rentId, advanced = rentId == nil }
end

local function confirmBill(identifier, src, house, quote, options)
    local billId = options.billId or quote.billId
    if not billId then
        return { ok = false, error = 'bill_not_found' }
    end

    if src and not options.alreadyCollected and originals.PayHouseBill then
        local paid = originals.PayHouseBill(src, billId)
        if not paid then
            return { ok = false, error = 'bill_payment_failed', amount = quote.amount }
        end
        return { ok = true, kind = 'bill', house = house, amount = quote.amount, billId = billId }
    end

    if not options.alreadyCollected then
        local taken, err = collectMoney(identifier, src, house, quote.amount, options)
        if not taken then
            return { ok = false, error = err, amount = quote.amount }
        end
    end

    if db and db.payBill then
        db:payBill(billId, house, identifier)
    else
        MySQL.update.await('UPDATE house_bills SET payed = 1, payed_by = ? WHERE id = ?', { identifier, billId })
    end
    if RefreshHouseCache then
        RefreshHouseCache(house, 'bills')
    end
    TriggerEvent('qs-housing:billPaid', src or 0, house, billId, quote.amount)
    return { ok = true, kind = 'bill', house = house, amount = quote.amount, billId = billId }
end

local function ConfirmHousingPayment(target, house, kind, options)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end

    options = type(options) == 'table' and options or {}
    kind = kind or 'mortgage'

    local identifier, src = resolveTarget(target)
    local quote = QuoteHousingPayment(target, house, kind)
    if not quote.ok then
        return quote
    end

    if kind == 'mortgage' then
        return confirmMortgage(identifier, src, house, quote, options)
    end
    if kind == 'rent' then
        return confirmRent(identifier, src, house, quote, options)
    end
    if kind == 'bill' then
        return confirmBill(identifier, src, house, quote, options)
    end
    return { ok = false, error = 'invalid_kind' }
end

local function GrantVipHouse(target, house, options)
    if not isCallerAllowed() then
        return false, 'resource_not_allowed'
    end

    options = type(options) == 'table' and options or {}
    if options.skipMaxLimit == nil then
        options.skipMaxLimit = true
    end

    local assignFn = originals.AssignHouseToPlayer or AssignHouseToPlayer
    if not assignFn then
        return false, 'assign_unavailable'
    end

    options.origin = options.origin or 'vip'
    local identifier, src = resolveTarget(target)
    local ok, assignErr = assignFn(target, house, options)
    if not ok then
        return false, assignErr
    end

    HousingApps_EmitContractEvent('assigned', {
        house = house,
        identifier = identifier,
        source = src,
        origin = options.origin,
        vip = true,
    })
    return true
end

local function RevokeVipHouse(house, options)
    if not isCallerAllowed() then
        return false, 'resource_not_allowed'
    end

    options = type(options) == 'table' and options or {}
    local clearFn = originals.ClearHouseOwnership or ClearHouseOwnership
    if not clearFn then
        return false, 'clear_unavailable'
    end
    options.origin = options.origin or 'vip'
    local owner = GetHouseOwner and GetHouseOwner(house) or nil
    local ok, clearErr = clearFn(house, options)
    if not ok then
        return false, clearErr
    end
    HousingApps_EmitContractEvent('cleared', {
        house = house,
        identifier = owner,
        origin = options.origin,
        vip = true,
    })
    return true
end

local function SetVipExtraHouseSlots(identifier, extraSlots)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end
    if type(identifier) ~= 'string' or identifier == '' then
        return { ok = false, error = 'invalid_target' }
    end
    extraSlots = math.max(0, math.floor(tonumber(extraSlots) or 0))
    SetResourceKvpInt(VIP_KVP_PREFIX .. identifier, extraSlots)
    HousingApps_EmitContractEvent('vip_slots_updated', {
        identifier = identifier,
        extraSlots = extraSlots,
        origin = 'vip',
    })
    return { ok = true, identifier = identifier, extraSlots = extraSlots }
end

exports('GetPlayerHousingContracts', GetPlayerHousingContracts)
exports('GetHouseContract', GetHouseContract)
exports('QuoteHousingPayment', QuoteHousingPayment)
exports('ConfirmHousingPayment', ConfirmHousingPayment)
exports('GrantVipHouse', GrantVipHouse)
exports('RevokeVipHouse', RevokeVipHouse)
exports('SetVipExtraHouseSlots', SetVipExtraHouseSlots)
exports('GetVipExtraHouseSlots', function(identifier)
    local blocked, err = denyIfNotAllowed()
    if blocked then return err end
    return kvpVipSlots(identifier)
end)
exports('PayHouseMortgage', function(target, house, options)
    return ConfirmHousingPayment(target, house, 'mortgage', options)
end)
exports('PayHouseRent', function(target, house, options)
    return ConfirmHousingPayment(target, house, 'rent', options)
end)

AddEventHandler('housing:handleRentPayment', function(house, identifier, payed)
    local action = (payed == 1 or payed == true) and 'rent_paid' or 'rent_failed'
    HousingApps_EmitContractEvent(action, {
        house = house,
        identifier = identifier,
        origin = RESOURCE,
        source = identifier and GetPlayerSourceFromIdentifier and GetPlayerSourceFromIdentifier(identifier) or nil,
    })
end)

AddEventHandler('qs-housing:billPaid', function(source, house, billId, total)
    local identifier = source and source > 0 and GetIdentifier(source) or nil
    HousingApps_EmitContractEvent('bill_paid', {
        house = house,
        source = source,
        identifier = identifier,
        billId = billId,
        amount = total,
        origin = RESOURCE,
    })
end)

CreateThread(function()
    local deadline = GetGameTimer() + 8000
    while (not AssignHouseToPlayer or not ClearHouseOwnership or not HousingBankHandover or not BuyHouse) and GetGameTimer() < deadline do
        Wait(50)
    end

    originals.AssignHouseToPlayer = AssignHouseToPlayer
    originals.ClearHouseOwnership = ClearHouseOwnership
    originals.HousingBankHandover = HousingBankHandover
    originals.HousingPayRent = HousingPayRent
    originals.PayHouseBill = PayHouseBill
    originals.BuyHouse = BuyHouse

    if originals.AssignHouseToPlayer then
        AssignHouseToPlayer = function(target, house, options)
            local ok, assignErr = originals.AssignHouseToPlayer(target, house, options)
            if ok then
                local identifier, src = resolveTarget(target)
                HousingApps_EmitContractEvent('assigned', {
                    house = house,
                    identifier = identifier,
                    source = src,
                    origin = options and options.origin or RESOURCE,
                })
            end
            return ok, assignErr
        end
        exports('AssignHouseToPlayer', AssignHouseToPlayer)
    end

    if originals.ClearHouseOwnership then
        ClearHouseOwnership = function(house, options)
            local owner = GetHouseOwner and GetHouseOwner(house) or nil
            local ok, clearErr = originals.ClearHouseOwnership(house, options)
            if ok then
                HousingApps_EmitContractEvent('cleared', {
                    house = house,
                    identifier = owner,
                    origin = options and options.origin or RESOURCE,
                    source = owner and GetPlayerSourceFromIdentifier and GetPlayerSourceFromIdentifier(owner) or nil,
                })
            end
            return ok, clearErr
        end
        exports('ClearHouseOwnership', ClearHouseOwnership)
    end

    if originals.HousingBankHandover then
        HousingBankHandover = function(house, identifier)
            local previous = GetHouseOwner and GetHouseOwner(house) or nil
            local ok = originals.HousingBankHandover(house, identifier)
            if ok then
                HousingApps_EmitContractEvent('handover', {
                    house = house,
                    identifier = identifier,
                    previous = previous,
                    origin = 'bank',
                })
            end
            return ok
        end
        exports('BankHandover', HousingBankHandover)
    end

    if originals.BuyHouse then
        BuyHouse = function(src, house, isCredit, realestate)
            originals.BuyHouse(src, house, isCredit, realestate)
            local identifier = src and GetIdentifier(src) or nil
            if identifier and OfficialHouseOwnerList and OfficialHouseOwnerList[house] == identifier then
                HousingApps_EmitContractEvent('bought', {
                    house = house,
                    source = src,
                    identifier = identifier,
                    isCredit = isCredit and true or false,
                    origin = RESOURCE,
                })
            end
        end
    end
end)
