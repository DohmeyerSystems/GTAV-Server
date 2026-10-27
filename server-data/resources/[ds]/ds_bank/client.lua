-- Eigene Bank-Oberfläche. Konten, Buchungen und Prüfungen bleiben bei Renewed-Banking
-- (dessen Server-Callbacks werden direkt genutzt). Renewed ruft beim Öffnen 'ds_bank:client:open' auf.

local isOpen, isAtm = false, false

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    ClearPedTasks(cache.ped)
end

local function loadAccounts()
    return lib.callback.await('renewed-banking:server:initalizeBanking', false)
end

AddEventHandler('ds_bank:client:open', function(atm)
    if isOpen then return end
    local accounts = loadAccounts()
    if not accounts then
        return lib.notify({ title = 'Bank', description = 'Konto konnte nicht geladen werden.', type = 'error' })
    end
    isOpen, isAtm = true, atm == true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', atm = isAtm, accounts = accounts })
end)

RegisterNUICallback('close', function(_, cb)
    close()
    cb(true)
end)

local ACTIONS = { deposit = true, withdraw = true, transfer = true }

RegisterNUICallback('action', function(data, cb)
    if type(data) ~= 'table' or not ACTIONS[data.type] then return cb({ ok = false }) end
    if isAtm and data.type == 'transfer' then return cb({ ok = false, message = 'Überweisungen nur am Bankschalter.' }) end
    local amount = math.floor(tonumber(data.amount) or 0)
    if amount < 1 then return cb({ ok = false, message = 'Bitte einen Betrag eingeben.' }) end
    -- Empfänger: Bürger-IDs (Buchstaben + Ziffern) groß schreiben, Kontonamen (z. B. "police") unverändert
    local stateid = type(data.stateid) == 'string' and (data.stateid:gsub('%s+', '')) or ''
    if stateid:match('^%w+$') and stateid:find('%d') then stateid = stateid:upper() end
    local result = lib.callback.await('Renewed-Banking:server:' .. data.type, false, {
        fromAccount = tostring(data.fromAccount or ''),
        amount = amount,
        comment = type(data.comment) == 'string' and data.comment:sub(1, 120) or '',
        stateid = stateid,
    })
    if not result then return cb({ ok = false }) end
    PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    cb({ ok = true, accounts = result })
end)

-- Privatkredit der Staatsbank (ds_firmen prüft Ort, Rahmen und Zahlung)
local KREDIT = { daten = true, beantragen = true, tilgen = true }
RegisterNUICallback('kredit', function(data, cb)
    if isAtm or type(data) ~= 'table' or not KREDIT[data.aktion] then return cb({ ok = false, meldung = 'Kredite nur am Bankschalter.' }) end
    if GetResourceState('ds_firmen') ~= 'started' then return cb({ ok = false, meldung = 'Kredite sind gerade nicht verfügbar.' }) end
    cb(lib.callback.await('ds_firmen:server:privatkredit', false, data.aktion, {
        betrag = tonumber(data.betrag), wochen = tonumber(data.wochen), id = tonumber(data.id),
        zweck = type(data.zweck) == 'string' and data.zweck:sub(1, 120) or nil,
    }) or { ok = false, meldung = 'Keine Antwort.' })
end)

RegisterNUICallback('manage', function(_, cb)
    cb(true)
    close()
    TriggerEvent('Renewed-Banking:client:accountManagmentMenu')
end)

-- Fehlermeldungen von Renewed-Banking (z. B. "nicht genug Geld") in unserer Oberfläche anzeigen
RegisterNetEvent('Renewed-Banking:client:sendNotification', function(message)
    if isOpen and message then SendNUIMessage({ action = 'notify', text = message }) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and isOpen then SetNuiFocus(false, false) end
end)
