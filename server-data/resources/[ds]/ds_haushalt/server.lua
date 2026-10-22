-- Stadthaushalt: Startkapital (einmalig) und Wochenbudget der Behörden – alles über die Staatskasse

local bank = exports['Renewed-Banking']
local STAAT = Config.Staat.konto

local function log(message)
    if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('wirtschaft', message) else print('[ds_haushalt] ' .. message) end
end

local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function kontostand(konto)
    local v = bank:getAccountMoney(konto)
    return v ~= false and tonumber(v) or nil
end

---Hat das Konto schon einmal ein Startkapital bekommen? (auch aus früheren Versionen, z. B. ds_mechaniker)
local function hatteStartkapital(konto)
    if GetResourceKvpInt('start:' .. konto) == 1 then return true end
    local t = MySQL.scalar.await('SELECT transactions FROM bank_accounts_new WHERE id = ?', { konto })
    return type(t) == 'string' and t:find('Startkapital', 1, true) ~= nil
end

---Von der Staatskasse auf ein Konto überweisen; zahlt höchstens, was in der Staatskasse liegt
---@return number gezahlt
local function ausStaatskasse(nach, betrag, titel, text)
    betrag = math.floor(betrag)
    local stand = kontostand(STAAT) or 0
    local zahlung = math.min(betrag, stand)
    if zahlung <= 0 or not bank:removeAccountMoney(STAAT, zahlung) then return 0 end
    bank:addAccountMoney(nach, zahlung)
    bank:handleTransaction(STAAT, titel, zahlung, text, Config.Staat.label, nach, 'withdraw')
    bank:handleTransaction(nach, titel, zahlung, text, Config.Staat.label, nach, 'deposit')
    return zahlung
end

---------------------------------------------------------------------------
-- Startkapital
---------------------------------------------------------------------------

local function startkapital()
    -- Staatskasse anlegen und einmalig ausstatten
    if not kontostand(STAAT) then
        local ok, err = pcall(function() return bank:CreateJobAccount({ name = STAAT, label = Config.Staat.label }, 0) end)
        if not ok or not kontostand(STAAT) then return log(('Staatskasse konnte nicht angelegt werden: %s'):format(tostring(err))) end
    end
    if not hatteStartkapital(STAAT) and (Config.StaatStartkapital or 0) > 0 then
        bank:addAccountMoney(STAAT, Config.StaatStartkapital)
        bank:handleTransaction(STAAT, 'Startkapital', Config.StaatStartkapital, 'Haushalt der Stadt Los Santos', 'Stadt Los Santos', STAAT, 'deposit')
        log(('Staatskasse: Startkapital %s'):format(money(Config.StaatStartkapital)))
    end
    SetResourceKvpInt('start:' .. STAAT, 1)

    for konto, betrag in pairs(Config.Startkapital) do
        if kontostand(konto) == nil then
            log(('Startkapital %s: Konto existiert nicht (Job in qbx_core vorhanden?)'):format(konto))
        elseif not hatteStartkapital(konto) then
            local gezahlt = ausStaatskasse(konto, betrag, 'Startkapital', 'Startkapital aus der Staatskasse')
            if gezahlt > 0 then
                SetResourceKvpInt('start:' .. konto, 1)
                log(('Startkapital %s: %s%s'):format(konto, money(gezahlt), gezahlt < betrag and (' (Staatskasse reichte nicht für %s)'):format(money(betrag)) or ''))
            else
                log(('Startkapital %s: Staatskasse leer – wird beim nächsten Start erneut versucht'):format(konto))
            end
        else
            SetResourceKvpInt('start:' .. konto, 1)
        end
    end
end

---------------------------------------------------------------------------
-- Wochenbudget (auffüllen bis zum Zielbetrag)
---------------------------------------------------------------------------

local function budgetAuszahlen()
    local summe, zeilen = 0, {}
    for konto, ziel in pairs(Config.Budget.konten) do
        local stand = kontostand(konto)
        if stand == nil then
            zeilen[#zeilen + 1] = ('%s: Konto fehlt'):format(konto)
        else
            local fehlt = ziel - stand
            if fehlt > 0 then
                local gezahlt = ausStaatskasse(konto, fehlt, 'Haushaltsmittel', ('Wochenbudget (aufgefüllt auf %s)'):format(money(ziel)))
                summe = summe + gezahlt
                zeilen[#zeilen + 1] = ('%s: +%s%s'):format(konto, money(gezahlt), gezahlt < fehlt and ' (Staatskasse reicht nicht!)' or '')
            else
                zeilen[#zeilen + 1] = ('%s: voll'):format(konto)
            end
        end
    end
    SetResourceKvpInt('budget:letzte', os.time())
    log(('Wochenbudget ausgezahlt: %s gesamt – %s. Staatskasse jetzt %s'):format(money(summe), table.concat(zeilen, ', '), money(kontostand(STAAT))))
    return summe, zeilen
end

CreateThread(function()
    while GetResourceState('Renewed-Banking') ~= 'started' do Wait(1000) end
    Wait(15000) -- Renewed-Banking legt die Job-Konten an
    startkapital()
    while true do
        local letzte = GetResourceKvpInt('budget:letzte')
        if os.time() - letzte >= Config.Budget.intervallTage * 86400 then budgetAuszahlen() end
        Wait(30 * 60000)
    end
end)

---------------------------------------------------------------------------
-- Team: /haushalt [auszahlen]
---------------------------------------------------------------------------

lib.addCommand('haushalt', {
    help = 'Stadthaushalt anzeigen (Team) – „auszahlen“ zahlt das Wochenbudget sofort',
    params = { { name = 'aktion', type = 'string', help = 'auszahlen', optional = true } },
    restricted = Config.Recht,
}, function(src, args)
    local text
    if args.aktion == 'auszahlen' then
        local summe, zeilen = budgetAuszahlen()
        text = ('Budget ausgezahlt: %s\n%s'):format(money(summe), table.concat(zeilen, '\n'))
    else
        local zeilen = { ('Staatskasse: %s'):format(money(kontostand(STAAT))) }
        for konto, ziel in pairs(Config.Budget.konten) do
            zeilen[#zeilen + 1] = ('%s: %s von %s'):format(konto, money(kontostand(konto)), money(ziel))
        end
        local letzte = GetResourceKvpInt('budget:letzte')
        zeilen[#zeilen + 1] = letzte > 0 and ('Nächstes Budget: %s'):format(os.date('%d.%m.%Y %H:%M', letzte + Config.Budget.intervallTage * 86400)) or 'Budget noch nie ausgezahlt'
        text = table.concat(zeilen, '\n')
    end
    if src == 0 then return print(text) end
    TriggerClientEvent('ox_lib:notify', src, { title = 'Haushalt', description = text, type = 'inform', duration = 15000 })
end)
