-- Fleeca Bank (Client): Schalter und Geldautomat öffnen (Renewed-Banking ruft 'ds_bank:client:open'), Brücke NUI ↔ Server,
-- PIN-Brief anzeigen. Alle Prüfungen (Karte, PIN, Berechtigung, Guthaben) macht der Server.
local isOpen, isAtm = false, false
local ATM_ANIM = { dict = 'amb@prop_human_atm@male@idle_a', clip = 'idle_b' }

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ aktion = 'close' })
    ClearPedTasks(cache.ped)
    lib.callback('ds_bank:server:abmelden', false, function() end)
end

AddEventHandler('ds_bank:client:open', function(atm)
    if isOpen then return end
    local start = lib.callback.await('ds_bank:server:start', false, atm == true)
    if not start then return lib.notify({ title = 'Bank', description = 'Konto konnte nicht geladen werden.', type = 'error' }) end
    isOpen, isAtm = true, atm == true
    if isAtm then
        lib.requestAnimDict(ATM_ANIM.dict)
        TaskPlayAnim(cache.ped, ATM_ANIM.dict, ATM_ANIM.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
    end
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'open', atm = isAtm, start = start })
end)

RegisterNUICallback('close', function(_, cb) close() cb(true) end)

-- Server-Aufrufe aus der Oberfläche (nur diese Namen)
local ERLAUBT = {
    start = true, anmelden = true, daten = true, empfaenger = true, ueberweisen = true, bargeld = true, rechnungZahlen = true,
    karteSperren = true, ersatzkarte = true, pinAendern = true, geschaeftKarte = true, orgEinfrieren = true, kontoWechseln = true, abmelden = true,
}

RegisterNUICallback('srv', function(d, cb)
    if type(d) ~= 'table' or not ERLAUBT[d.name] then return cb({}) end
    local args = type(d.args) == 'table' and d.args or {}
    if d.name == 'start' or d.name == 'anmelden' then args[#args + 1] = isAtm end
    local r = { lib.callback.await('ds_bank:server:' .. d.name, false, table.unpack(args, 1, 4)) }
    if (d.name == 'bargeld' or d.name == 'ueberweisen') and r[1] then PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true) end
    cb(r)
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

-- PIN-Brief (Item „bankbrief“): Notizzettel anzeigen
exports('brief', function(_, slot)
    local meta = slot and slot.metadata or {}
    if isOpen then return end
    isOpen, isAtm = true, false
    SetNuiFocus(true, true)
    SendNUIMessage({ aktion = 'brief', brief = { inhaber = meta.inhaber, konto = meta.konto, pin = meta.pin } })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and isOpen then SetNuiFocus(false, false) end
end)
