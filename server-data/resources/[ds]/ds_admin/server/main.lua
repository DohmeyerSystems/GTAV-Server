-- Admin-Tablet: Jede Aktion läuft über den Server und wird dort gegen die Rangstufe geprüft.
-- Der Client zeigt nur an; was er schickt, gilt als unzuverlässig.

local startedAt = os.time()
local backPositions = {}   -- source -> { vector4, ... } für "Zurückschicken"
local spectating = {}      -- source -> ursprünglicher Routing-Bucket
local adminVehicles = {}   -- source -> zuletzt gespawntes Admin-Fahrzeug
local maintenance = GetResourceKvpInt('maintenance') == 1
local PERMANENT = 2147483647 -- höchster Wert der Spalte bans.expire

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local function started(resource) return GetResourceState(resource) == 'started' end

local function log(message, opts)
    if started('ds_logs') then
        exports.ds_logs:Log('admin', message, opts)
    else
        print(('[admin] %s'):format(message))
    end
end

local function getLevel(src)
    if src == 0 then return 99 end
    for i = #Config.Levels, 1, -1 do
        if IsPlayerAceAllowed(src, Config.Levels[i].ace) then return Config.Levels[i].level end
    end
    return 0
end

local function can(src, action)
    local need = Config.Actions[action]
    return need ~= nil and getLevel(src) >= need
end

local function notify(src, msg, kind, title)
    lib.notify(src, { title = title or 'Admin', description = msg, type = kind or 'inform', duration = 8000 })
end

local function cleanText(value, max)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' then return nil end
    return value:sub(1, max or 250)
end

local function formatMoney(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function charName(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return nil end
    local c = player.PlayerData.charinfo
    return ('%s %s'):format(c.firstname, c.lastname)
end

local function label(src)
    local name = charName(src)
    return name and ('[%d] %s (%s)'):format(src, GetPlayerName(src), name) or ('[%d] %s'):format(src, GetPlayerName(src))
end

local function onlineTarget(data)
    if type(data) ~= 'table' then return nil end
    local target = tonumber(data.target or data.id or data.source)
    if not target or not GetPlayerName(target) then return nil end
    return target
end

local function nichtGefunden(data)
    return ('Spieler nicht gefunden (ID %s).'):format(tostring(type(data) == 'table' and (data.target or data.id) or '–'))
end

local function decodeJson(value)
    if type(value) ~= 'string' then return value or {} end
    local ok, result = pcall(json.decode, value)
    return ok and result or {}
end

local function pedCoords(src)
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    return vec4(c.x, c.y, c.z, GetEntityHeading(ped))
end

local function pushBack(src)
    local list = backPositions[src] or {}
    list[#list + 1] = pedCoords(src)
    if #list > Config.MaxBackPositions then table.remove(list, 1) end
    backPositions[src] = list
end

local function teleport(src, coords, bucket)
    if bucket and GetPlayerRoutingBucket(src) ~= bucket then exports.qbx_core:SetPlayerBucket(src, bucket) end
    TriggerClientEvent('ds_admin:client:teleport', src, coords)
end

local function onDutyCounts()
    local police, ems = 0, 0
    for _, id in ipairs(GetPlayers()) do
        local player = exports.qbx_core:GetPlayer(tonumber(id))
        local job = player and player.PlayerData.job
        if job and job.onduty then
            if job.type == 'leo' then police = police + 1 elseif job.type == 'ems' then ems = ems + 1 end
        end
    end
    return police, ems
end

---Account-Kennung wie in der players-Tabelle von Qbox (license2 bevorzugt)
local function accountLicense(src)
    return GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license')
end

local function identifiers(src)
    return {
        account = accountLicense(src),
        license = GetPlayerIdentifierByType(src, 'license'),
        license2 = GetPlayerIdentifierByType(src, 'license2'),
        discord = GetPlayerIdentifierByType(src, 'discord'),
        fivem = GetPlayerIdentifierByType(src, 'fivem'),
        steam = GetPlayerIdentifierByType(src, 'steam'),
        ip = GetPlayerIdentifierByType(src, 'ip'),
    }
end

local function insertBan(name, ids, reason, hours, by)
    local expire = hours == 0 and PERMANENT or math.min(PERMANENT, os.time() + hours * 3600)
    MySQL.insert.await('INSERT INTO bans (name, license, discord, ip, reason, expire, bannedby) VALUES (?, ?, ?, ?, ?, ?, ?)', {
        name, ids.account or ids.license, ids.discord, ids.ip, reason, expire, by,
    })
    return expire
end

local function banText(reason, expire)
    if expire >= PERMANENT then return ('Du wurdest dauerhaft gebannt.\nGrund: %s'):format(reason) end
    return ('Du wurdest gebannt bis %s.\nGrund: %s'):format(os.date('%d.%m.%Y %H:%M', expire), reason)
end

local function validHours(hours)
    hours = tonumber(hours)
    if not hours then return nil end
    for _, d in ipairs(Config.BanDurations) do
        if d.hours == hours then return hours end
    end
end

---------------------------------------------------------------------------
-- Aktionen: handlers[name](src, data) -> ok, nachricht
---------------------------------------------------------------------------

local handlers = {}

-- Spieler ---------------------------------------------------------------

function handlers.teleportTo(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if target == src then return false, 'Das geht nicht bei dir selbst.' end
    pushBack(src)
    teleport(src, pedCoords(target), GetPlayerRoutingBucket(target))
    log(('Teleport zu %s'):format(label(target)), { source = src, target = target })
    return true, 'Teleportiert.'
end

function handlers.bring(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if target == src then return false, 'Das geht nicht bei dir selbst.' end
    pushBack(target)
    teleport(target, pedCoords(src), GetPlayerRoutingBucket(src))
    log(('%s geholt'):format(label(target)), { source = src, target = target })
    return true, 'Spieler geholt.'
end

function handlers.sendback(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    local list = backPositions[target]
    if not list or #list == 0 then return false, 'Keine frühere Position gespeichert.' end
    teleport(target, table.remove(list))
    log(('%s zurückgeschickt'):format(label(target)), { source = src, target = target })
    return true, 'Zurückgeschickt.'
end

local function heal(target)
    TriggerClientEvent('ds_admin:client:heal', target)
    if exports.qbx_core:GetPlayer(target) then
        exports.qbx_core:SetMetadata(target, 'hunger', 100)
        exports.qbx_core:SetMetadata(target, 'thirst', 100)
        exports.qbx_core:SetMetadata(target, 'stress', 0)
    end
end

function handlers.revive(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if started('ds_medical') and exports.ds_medical:IsDowned(target) then
        exports.ds_medical:Revive(target)
    end
    heal(target)
    log(('%s wiederbelebt'):format(label(target)), { source = src, target = target })
    return true, 'Wiederbelebt und geheilt.'
end

function handlers.heal(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    heal(target)
    log(('%s geheilt'):format(label(target)), { source = src, target = target })
    return true, 'Geheilt.'
end

function handlers.uncuff(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    Player(target).state:set('ds_cuffed', false, true)
    Player(target).state:set('ds_escortedBy', false, true)
    log(('%s entfesselt'):format(label(target)), { source = src, target = target })
    return true, 'Fesseln gelöst.'
end

function handlers.message(src, data)
    local target = onlineTarget(data)
    local text = cleanText(data.text, 300)
    if not target or not text then return false, 'Spieler oder Text fehlt.' end
    lib.notify(target, { title = 'Nachricht vom Team', description = text, type = 'inform', duration = 20000 })
    log(('Nachricht an %s: %s'):format(label(target), text), { source = src, target = target })
    return true, 'Nachricht gesendet.'
end

function handlers.warn(src, data)
    local target = onlineTarget(data)
    local reason = cleanText(data.reason, 250)
    if not target or not reason then return false, 'Spieler oder Grund fehlt.' end
    local player = exports.qbx_core:GetPlayer(target)
    MySQL.insert.await('INSERT INTO ds_admin_verwarnungen (license, citizenid, spieler, grund, von) VALUES (?, ?, ?, ?, ?)', {
        accountLicense(target), player and player.PlayerData.citizenid, GetPlayerName(target), reason, GetPlayerName(src) or 'Konsole',
    })
    TriggerClientEvent('ds_admin:client:warning', target, reason)
    log(('%s verwarnt'):format(label(target)), { source = src, target = target, fields = { { name = 'Grund', value = reason } } })
    return true, 'Verwarnung erteilt.'
end

function handlers.approveEntry(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if not started('ds_einreise') then return false, 'ds_einreise läuft nicht.' end
    if not exports.ds_einreise:IsPending(target) then return false, 'Spieler ist nicht in der Einreise.' end
    exports.ds_einreise:Approve(src, target)
    return true, 'Einreise freigegeben.'
end

function handlers.whitelistAdd(src, data)
    if not started('ds_whitelist') then return false, 'ds_whitelist läuft nicht.' end
    local target = onlineTarget(data)
    local identifier = target and (GetPlayerIdentifierByType(target, 'discord') or GetPlayerIdentifierByType(target, 'license'))
        or cleanText(data.identifier, 100)
    if not identifier then return false, 'Keine Kennung angegeben.' end
    if not exports.ds_whitelist:Add(src, identifier, cleanText(data.note, 200) or (target and GetPlayerName(target))) then
        return false, 'Ungültige Kennung (discord:…, license:…, license2:…, fivem:…).'
    end
    return true, 'Zur Whitelist hinzugefügt.'
end

function handlers.freeze(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    local frozen = not Player(target).state.ds_adminFrozen
    Player(target).state:set('ds_adminFrozen', frozen, true)
    log(('%s %s'):format(label(target), frozen and 'eingefroren' or 'aufgetaut'), { source = src, target = target })
    return true, frozen and 'Eingefroren.' or 'Aufgetaut.'
end

function handlers.spectate(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if target == src then return false, 'Das geht nicht bei dir selbst.' end
    if not spectating[src] then spectating[src] = GetPlayerRoutingBucket(src) end
    local bucket = GetPlayerRoutingBucket(target)
    if GetPlayerRoutingBucket(src) ~= bucket then exports.qbx_core:SetPlayerBucket(src, bucket) end
    TriggerClientEvent('ds_admin:client:spectate', src, target, pedCoords(target))
    log(('Beobachtet %s'):format(label(target)), { source = src, target = target })
    return true
end

function handlers.spectateStop(src)
    local bucket = spectating[src]
    spectating[src] = nil
    if bucket and GetPlayerRoutingBucket(src) ~= bucket then exports.qbx_core:SetPlayerBucket(src, bucket) end
    return true
end

function handlers.kick(src, data)
    local target = onlineTarget(data)
    local reason = cleanText(data.reason, 250)
    if not target or not reason then return false, 'Spieler oder Grund fehlt.' end
    if getLevel(target) > getLevel(src) then return false, 'Höherrangige Teammitglieder können nicht gekickt werden.' end
    log(('%s gekickt'):format(label(target)), { source = src, target = target, fields = { { name = 'Grund', value = reason } } })
    DropPlayer(tostring(target), ('Du wurdest vom Team gekickt.\nGrund: %s'):format(reason))
    return true, 'Gekickt.'
end

function handlers.ban(src, data)
    local target = onlineTarget(data)
    local reason = cleanText(data.reason, 250)
    local hours = validHours(data.hours)
    if not target or not reason or not hours then return false, 'Spieler, Grund oder Dauer fehlt.' end
    if hours == 0 and not can(src, 'banPermanent') then return false, 'Permanente Banns nur durch Admins.' end
    if getLevel(target) > getLevel(src) then return false, 'Höherrangige Teammitglieder können nicht gebannt werden.' end
    local expire = insertBan(GetPlayerName(target), identifiers(target), reason, hours, GetPlayerName(src) or 'Konsole')
    log(('%s gebannt (%s)'):format(label(target), hours == 0 and 'permanent' or hours .. ' h'), {
        source = src, target = target, fields = { { name = 'Grund', value = reason } },
    })
    DropPlayer(tostring(target), banText(reason, expire))
    return true, 'Gebannt.'
end

function handlers.openInventory(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    if target == src then
        -- eigenes Inventar: ox_inventory öffnet das eigene nicht als Fremd-Inventar
        TriggerClientEvent('ds_admin:client:eigenesInventar', src)
        return true
    end
    exports.ox_inventory:forceOpenInventory(src, 'player', target)
    log(('Inventar von %s geöffnet'):format(label(target)), { source = src, target = target })
    return true
end

local LICENCES = { id = 'Personalausweis', driver = 'Führerschein', weapon = 'Waffenschein' }

function handlers.licence(src, data)
    local target = onlineTarget(data)
    local key = type(data.licence) == 'string' and data.licence
    if not target or not LICENCES[key] or not exports.qbx_core:GetPlayer(target) then return false, 'Ungültige Angabe.' end
    local licences = lib.table.deepclone(exports.qbx_core:GetMetadata(target, 'licences') or {})
    licences[key] = not licences[key]
    exports.qbx_core:SetMetadata(target, 'licences', licences)
    log(('%s: %s %s'):format(label(target), LICENCES[key], licences[key] and 'erteilt' or 'entzogen'), { source = src, target = target })
    return true, ('%s %s.'):format(LICENCES[key], licences[key] and 'erteilt' or 'entzogen')
end

function handlers.setDuty(src, data)
    local target = onlineTarget(data)
    local player = target and exports.qbx_core:GetPlayer(target)
    if not player then return false, 'Spieler nicht gefunden.' end
    local duty = not player.PlayerData.job.onduty
    exports.qbx_core:SetJobDuty(target, duty)
    log(('%s %s'):format(label(target), duty and 'in den Dienst gesetzt' or 'aus dem Dienst genommen'), { source = src, target = target })
    return true, duty and 'Im Dienst.' or 'Außer Dienst.'
end

local function validGroup(groups, name, grade)
    local group = type(name) == 'string' and groups[name]
    grade = tonumber(grade)
    if not group or not grade or not group.grades[grade] then return nil end
    return group, grade
end

function handlers.setJob(src, data)
    local target = onlineTarget(data)
    if not target or not exports.qbx_core:GetPlayer(target) then return false, nichtGefunden(data) end
    local job, grade = validGroup(exports.qbx_core:GetJobs(), data.job, data.grade)
    if not job then return false, 'Job oder Rang ungültig.' end
    local ok, err = exports.qbx_core:SetJob(target, data.job, grade)
    if ok == false then return false, err and err.message or 'Job konnte nicht gesetzt werden.' end
    log(('%s: Job %s (%s)'):format(label(target), job.label, job.grades[grade].name), { source = src, target = target })
    return true, 'Job gesetzt.'
end

function handlers.setGang(src, data)
    local target = onlineTarget(data)
    if not target or not exports.qbx_core:GetPlayer(target) then return false, nichtGefunden(data) end
    local gang, grade = validGroup(exports.qbx_core:GetGangs(), data.gang, data.grade)
    if not gang then return false, 'Gang oder Rang ungültig.' end
    local ok, err = exports.qbx_core:SetGang(target, data.gang, grade)
    if ok == false then return false, err and err.message or 'Gang konnte nicht gesetzt werden.' end
    log(('%s: Gang %s (%s)'):format(label(target), gang.label, gang.grades[grade].name), { source = src, target = target })
    return true, 'Gang gesetzt.'
end

local function changeMoney(identifier, data)
    local kind = data.kind == 'cash' and 'cash' or data.kind == 'bank' and 'bank' or nil
    local amount = math.floor(tonumber(data.amount) or 0)
    local reason = cleanText(data.reason, 100) or 'Team-Korrektur'
    if not kind or amount == 0 or math.abs(amount) > 10000000 then return false, 'Betrag oder Art ungültig.' end
    local ok
    if amount > 0 then
        ok = exports.qbx_core:AddMoney(identifier, kind, amount, reason)
    else
        ok = exports.qbx_core:RemoveMoney(identifier, kind, -amount, reason)
    end
    if not ok then return false, 'Buchung fehlgeschlagen (Kontostand zu niedrig?).' end
    return true, ('%s %s (%s)'):format(amount > 0 and '+' or '-', formatMoney(math.abs(amount)), kind == 'cash' and 'Bar' or 'Bank'), reason
end

function handlers.money(src, data)
    local target = onlineTarget(data)
    if not target or not exports.qbx_core:GetPlayer(target) then return false, nichtGefunden(data) end
    local ok, msg, reason = changeMoney(target, data)
    if ok then log(('%s: Geld %s'):format(label(target), msg), { source = src, target = target, fields = { { name = 'Grund', value = reason } } }) end
    return ok, msg
end

function handlers.giveItem(src, data)
    local target = onlineTarget(data)
    local item = type(data.item) == 'string' and exports.ox_inventory:Items(data.item)
    local count = math.floor(tonumber(data.count) or 0)
    if not target or not item or count < 1 or count > 1000 then return false, 'Spieler, Item oder Anzahl ungültig.' end
    local ok, err = exports.ox_inventory:AddItem(target, data.item, count)
    if not ok then return false, ('Konnte nicht vergeben werden (%s).'):format(err or 'Inventar voll?') end
    log(('%s: %dx %s gegeben'):format(label(target), count, item.label), { source = src, target = target })
    return true, ('%dx %s gegeben.'):format(count, item.label)
end

function handlers.clearInventory(src, data)
    local target = onlineTarget(data)
    if not target then return false, nichtGefunden(data) end
    exports.ox_inventory:ClearInventory(target)
    log(('Inventar von %s geleert'):format(label(target)), { source = src, target = target })
    return true, 'Inventar geleert.'
end

function handlers.characterKill(src, data)
    if not started('ds_multichar') then return false, 'ds_multichar läuft nicht.' end
    local citizenid = cleanText(data.citizenid, 50)
    local reason = cleanText(data.reason, 250)
    if not citizenid or not reason then return false, 'Bürger-ID oder Grund fehlt.' end
    if data.confirm ~= citizenid then return false, 'Bestätigung stimmt nicht mit der Bürger-ID überein.' end
    if not exports.ds_multichar:CharacterKill(citizenid, src, reason) then return false, 'Charakter nicht gefunden oder Löschen fehlgeschlagen (siehe Server-Konsole).' end
    return true, 'Character Kill ausgeführt (archiviert).'
end

function handlers.giveVehicle(src, data)
    local target = onlineTarget(data)
    local player = target and exports.qbx_core:GetPlayer(target)
    local model = type(data.model) == 'string' and data.model:lower()
    if not player or not model then return false, 'Spieler oder Modell fehlt.' end
    local vehicle = exports.qbx_core:GetVehiclesByName()[model]
    if not vehicle then return false, 'Unbekanntes Fahrzeugmodell (nicht in qbx_core/shared/vehicles.lua).' end
    local id, err = exports.qbx_vehicles:CreatePlayerVehicle({ model = model, citizenid = player.PlayerData.citizenid, garage = Config.GiveVehicleGarage })
    if not id then return false, err and err.message or 'Fahrzeug konnte nicht angelegt werden.' end
    local plate = exports.qbx_vehicles:GetPlayerVehicle(id).props.plate
    if started('ds_vehiclekeys') then
        exports.ds_vehiclekeys:GiveKeyItem(target, plate, ('%s %s'):format(vehicle.brand or '', vehicle.name or model))
    end
    notify(target, ('Dir wurde ein Fahrzeug (%s) in die Garage gestellt.'):format(vehicle.name or model), 'success', 'Team')
    log(('%s: Fahrzeug %s geschenkt (%s)'):format(label(target), model, plate), { source = src, target = target })
    return true, ('%s mit Kennzeichen %s angelegt.'):format(vehicle.name or model, plate)
end

-- Team-Notizen ------------------------------------------------------------

function handlers.noteAdd(src, data)
    local text = cleanText(data.text, 500)
    local target = onlineTarget(data)
    local license = target and accountLicense(target) or cleanText(data.license, 80)
    if not text or not license then return false, 'Text oder Spieler fehlt.' end
    MySQL.insert.await('INSERT INTO ds_admin_notizen (license, text, von, von_license) VALUES (?, ?, ?, ?)', {
        license, text, GetPlayerName(src) or 'Konsole', accountLicense(src),
    })
    log(('Team-Notiz zu %s'):format(target and label(target) or license), { source = src, target = target, fields = { { name = 'Notiz', value = text } } })
    return true, 'Notiz gespeichert.'
end

function handlers.noteDelete(src, data)
    local id = tonumber(data.id)
    local row = id and MySQL.single.await('SELECT von_license, text FROM ds_admin_notizen WHERE id = ?', { id })
    if not row then return false, 'Notiz nicht gefunden.' end
    if row.von_license ~= accountLicense(src) and getLevel(src) < 3 then return false, 'Nur eigene Notizen (Admins: alle).' end
    MySQL.update.await('DELETE FROM ds_admin_notizen WHERE id = ?', { id })
    log('Team-Notiz gelöscht', { source = src, fields = { { name = 'Notiz', value = row.text } } })
    return true, 'Notiz gelöscht.'
end

-- Tickets (Support-Anfragen aus ds_tablet) ----------------------------------

local TICKET_OPS = { uebernehmen = true, antworten = true, notiz = true, erledigt = true, teleport = true, holen = true }

function handlers.ticket(src, data)
    if not started('ds_tablet') then return false, 'ds_tablet läuft nicht.' end
    if not TICKET_OPS[data.op] then return false, 'Unbekannte Aktion.' end
    local ok, err = exports.ds_tablet:ReportAction(src, data.id, data.op, type(data.text) == 'string' and data.text or nil)
    if not ok then return false, err end
    local messages = { uebernehmen = 'Ticket übernommen.', antworten = 'Antwort gesendet.', notiz = 'Interne Notiz gespeichert.',
        erledigt = 'Ticket geschlossen.', teleport = 'Zum Spieler teleportiert.', holen = 'Spieler geholt.' }
    return true, messages[data.op]
end

-- Offline-Charaktere -------------------------------------------------------

function handlers.offlineBan(src, data)
    local citizenid = cleanText(data.citizenid, 50)
    local reason = cleanText(data.reason, 250)
    local hours = validHours(data.hours)
    if not citizenid or not reason or not hours then return false, 'Bürger-ID, Grund oder Dauer fehlt.' end
    if hours == 0 and not can(src, 'banPermanent') then return false, 'Permanente Banns nur durch Admins.' end
    local row = MySQL.single.await('SELECT license, name FROM players WHERE citizenid = ?', { citizenid })
    if not row then return false, 'Charakter nicht gefunden.' end
    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    local ids = online and identifiers(online.PlayerData.source) or { license = row.license }
    local expire = insertBan(row.name, ids, reason, hours, GetPlayerName(src) or 'Konsole')
    if online then DropPlayer(tostring(online.PlayerData.source), banText(reason, expire)) end
    log(('Account %s (%s) gebannt (%s)'):format(row.name, row.license, hours == 0 and 'permanent' or hours .. ' h'), {
        source = src, fields = { { name = 'Grund', value = reason } },
    })
    return true, 'Account gebannt.'
end

function handlers.offlineMoney(src, data)
    local citizenid = cleanText(data.citizenid, 50)
    if not citizenid then return false, 'Bürger-ID fehlt.' end
    local ok, msg, reason = changeMoney(citizenid, data)
    if ok then log(('Geld %s bei %s'):format(msg, citizenid), { source = src, fields = { { name = 'Grund', value = reason } } }) end
    return ok, msg
end

-- Fahrzeuge -------------------------------------------------------------

local function nearVehicle(src, netId, maxDistance)
    local vehicle = tonumber(netId) and NetworkGetEntityFromNetworkId(tonumber(netId))
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    if #(GetEntityCoords(vehicle) - GetEntityCoords(GetPlayerPed(src))) > (maxDistance or 20.0) then return nil end
    return vehicle
end

local function ownedVehicleId(vehicle)
    local id = Entity(vehicle).state.vehicleid
    if not id and started('qbx_vehicles') then id = exports.qbx_vehicles:GetVehicleIdByPlate(GetVehicleNumberPlateText(vehicle)) end
    return id
end

---Fahrzeug entfernen. Spielerfahrzeuge kommen zurück in ihre letzte Garage (statt "unterwegs"
---hängen zu bleiben) und werden von der Qbox-Persistenz nicht neu gespawnt.
---@return boolean owned
local function removeVehicle(vehicle)
    local id = ownedVehicleId(vehicle)
    if id then
        exports.qbx_core:DisablePersistence(vehicle)
        MySQL.update.await('UPDATE player_vehicles SET state = 1 WHERE id = ? AND state = 0', { id })
    end
    DeleteEntity(vehicle)
    return id ~= nil
end

function handlers.vehicleSpawn(src, data)
    local model = type(data.model) == 'string' and data.model:lower()
    if not model or not model:match('^[%w_]+$') then return false, 'Ungültiges Modell.' end
    local ped = GetPlayerPed(src)
    -- nur das zuletzt gespawnte Admin-Fahrzeug ersetzen, nie ein fremdes
    local previous = adminVehicles[src]
    if previous and DoesEntityExist(previous) then DeleteEntity(previous) end
    local ok, netId, vehicle = pcall(qbx.spawnVehicle, { model = model, spawnSource = ped, warp = ped })
    if not ok or not netId then return false, 'Fahrzeug konnte nicht erzeugt werden (Modell vorhanden?).' end
    adminVehicles[src] = vehicle
    local plate = GetVehicleNumberPlateText(vehicle)
    if started('ds_vehiclekeys') then exports.ds_vehiclekeys:GiveTempKey(src, plate) end
    Entity(vehicle).state:set('fuel', 100.0, true)
    log(('Fahrzeug gespawnt: %s (%s)'):format(model, plate), { source = src })
    return true, ('%s gespawnt.'):format(model)
end

function handlers.vehicleDelete(src, data)
    local vehicle = nearVehicle(src, data.netId)
    if not vehicle then return false, 'Kein Fahrzeug in der Nähe.' end
    local plate = GetVehicleNumberPlateText(vehicle)
    if Entity(vehicle).state.ds_mietwagen and started('ds_mietwagen') and exports.ds_mietwagen:EndRentalByPlate(plate) then
        log(('Mietwagen %s abgeholt (Kaution regulär abgerechnet)'):format(plate), { source = src })
        return true, 'Mietwagen abgeholt – Kaution wurde regulär abgerechnet.'
    end
    local owned = removeVehicle(vehicle)
    log(('Fahrzeug gelöscht (%s)%s'):format(plate, owned and ' – Spielerfahrzeug, zurück in die Garage' or ''), { source = src })
    return true, owned and 'Spielerfahrzeug in seine Garage zurückgestellt.' or 'Fahrzeug gelöscht.'
end

local function ownerAction(src, data, event, message)
    local vehicle = nearVehicle(src, data.netId)
    if not vehicle then return false, 'Kein Fahrzeug in der Nähe.' end
    local owner = NetworkGetEntityOwner(vehicle)
    TriggerClientEvent(event, owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
    return true, message
end

function handlers.vehicleFix(src, data)
    local ok, msg = ownerAction(src, data, 'ds_admin:client:fixVehicle', 'Fahrzeug repariert.')
    if ok and started('ds_mechaniker') then exports.ds_mechaniker:ResetTeile(nearVehicle(src, data.netId)) end -- auch Verschleißteile
    if ok then log('Fahrzeug repariert', { source = src }) end
    return ok, msg
end

function handlers.vehicleFlip(src, data)
    return ownerAction(src, data, 'ds_admin:client:flipVehicle', 'Fahrzeug aufgestellt.')
end

function handlers.vehicleFuel(src, data)
    local vehicle = nearVehicle(src, data.netId)
    if not vehicle then return false, 'Kein Fahrzeug in der Nähe.' end
    Entity(vehicle).state:set('fuel', 100.0, true)
    return true, 'Vollgetankt.'
end

local function isOccupied(vehicle)
    for seat = -1, 6 do
        if GetPedInVehicleSeat(vehicle, seat) ~= 0 then return true end
    end
    return false
end

function handlers.vehicleCleanup(src, data)
    local radius = tonumber(data.radius)
    local allowed = false
    for _, r in ipairs(Config.CleanupRadius) do if r == radius then allowed = true end end
    if not allowed then return false, 'Ungültiger Radius.' end
    local origin = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local count, owned = 0, 0
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == bucket and #(GetEntityCoords(vehicle) - origin) <= radius and not isOccupied(vehicle)
            and not Entity(vehicle).state.ds_mietwagen then -- Mietwagen nicht wegräumen (Kaution des Mieters)
            if removeVehicle(vehicle) then owned = owned + 1 end
            count = count + 1
        end
    end
    log(('%d leere Fahrzeuge im Umkreis von %d m gelöscht (%d Spielerfahrzeuge in die Garage)'):format(count, radius, owned), { source = src })
    return true, ('%d Fahrzeuge entfernt, davon %d Spielerfahrzeuge in die Garage.'):format(count, owned)
end

-- Welt & Server -----------------------------------------------------------

function handlers.announce(src, data)
    local text = cleanText(data.text, 400)
    if not text then return false, 'Text fehlt.' end
    TriggerClientEvent('ds_admin:client:announce', -1, text)
    log(('Ankündigung: %s'):format(text), { source = src })
    return true, 'Ankündigung gesendet.'
end

local RAIN = { RAIN = true, THUNDER = true, CLEARING = true }

function handlers.weather(src, data)
    local weather
    for _, w in ipairs(Config.WeatherTypes) do if w == data.weather then weather = w end end
    if not weather then return false, 'Ungültiges Wetter.' end
    local current = GlobalState.weather or {}
    GlobalState.weather = {
        weather = weather, time = current.time or 30,
        windSpeed = current.windSpeed or 0.5, windDirection = current.windDirection or 0.0,
        isRain = RAIN[weather] == true,
    }
    log(('Wetter gesetzt: %s'):format(weather), { source = src })
    return true, 'Wetter gesetzt (bis zum nächsten geplanten Wetterwechsel).'
end

function handlers.time(src, data)
    local hour, minute = math.floor(tonumber(data.hour) or -1), math.floor(tonumber(data.minute) or 0)
    if hour < 0 or hour > 23 or minute < 0 or minute > 59 then return false, 'Ungültige Uhrzeit.' end
    GlobalState.currentTime = { hour = hour, minute = minute }
    log(('Uhrzeit gesetzt: %02d:%02d'):format(hour, minute), { source = src })
    return true, 'Uhrzeit gesetzt.'
end

function handlers.freezeTime(src, data)
    GlobalState.freezeTime = data.value == true
    log(('Zeit %s'):format(data.value and 'eingefroren' or 'läuft wieder'), { source = src })
    return true
end

function handlers.blackout(src, data)
    GlobalState.blackOut = data.value == true
    log(('Stromausfall %s'):format(data.value and 'an' or 'aus'), { source = src })
    return true
end

function handlers.maintenance(src, data)
    maintenance = data.value == true
    SetResourceKvpInt('maintenance', maintenance and 1 or 0)
    local kicked = 0
    if maintenance and data.kick then
        for _, id in ipairs(GetPlayers()) do
            if not IsPlayerAceAllowed(id, Config.Maintenance.bypassAce) then
                DropPlayer(id, Config.Maintenance.message)
                kicked = kicked + 1
            end
        end
    end
    log(('Wartungsmodus %s%s'):format(maintenance and 'AN' or 'AUS', kicked > 0 and (' (%d Spieler getrennt)'):format(kicked) or ''), { source = src })
    return true, maintenance and 'Wartungsmodus aktiv.' or 'Wartungsmodus beendet.'
end

function handlers.whitelistToggle(src, data)
    if not started('ds_whitelist') then return false, 'ds_whitelist läuft nicht.' end
    exports.ds_whitelist:SetEnabled(data.value == true)
    log(('Whitelist %s (bis zum Neustart)'):format(data.value and 'aktiviert' or 'deaktiviert'), { source = src })
    return true
end

function handlers.entryApprovalToggle(src, data)
    if not started('ds_einreise') then return false, 'ds_einreise läuft nicht.' end
    exports.ds_einreise:SetStaffApproval(data.value == true)
    log(('Einreise-Freigabe durch Team %s (bis zum Neustart)'):format(data.value and 'an' or 'aus'), { source = src })
    return true
end

function handlers.taxToggle(src, data)
    if not started('ds_steuern') then return false, 'ds_steuern läuft nicht.' end
    exports.ds_steuern:SetEnabled(data.value == true)
    log(('Kfz-Steuer %s (bis zum Neustart)'):format(data.value and 'an' or 'aus'), { source = src })
    return true
end

-- Wirtschaft ------------------------------------------------------------

function handlers.taxCollect(src)
    if not started('ds_steuern') then return false, 'ds_steuern läuft nicht.' end
    exports.ds_steuern:CollectNow()
    log('Fällige Kfz-Steuern manuell eingezogen', { source = src })
    return true, 'Fällige Steuern wurden eingezogen.'
end

function handlers.stateAccount(src, data)
    if not started('Renewed-Banking') then return false, 'Renewed-Banking läuft nicht.' end
    local amount = math.floor(tonumber(data.amount) or 0)
    local reason = cleanText(data.reason, 100)
    if amount == 0 or math.abs(amount) > 100000000 or not reason then return false, 'Betrag oder Grund fehlt.' end
    local bank = exports['Renewed-Banking']
    if not bank:GetJobAccount('staat') then bank:CreateJobAccount({ name = 'staat', label = 'Staatskasse' }, 0) end
    local ok
    if amount > 0 then ok = bank:addAccountMoney('staat', amount) else ok = bank:removeAccountMoney('staat', -amount) end
    if ok == false then return false, 'Buchung fehlgeschlagen.' end
    log(('Staatskasse %s%s'):format(amount > 0 and '+' or '-', formatMoney(math.abs(amount))), { source = src, fields = { { name = 'Grund', value = reason } } })
    return true, 'Staatskasse angepasst.'
end

-- Sanktionen ------------------------------------------------------------

function handlers.unban(src, data)
    local id = tonumber(data.id)
    local row = id and MySQL.single.await('SELECT name, reason FROM bans WHERE id = ?', { id })
    if not row then return false, 'Bann nicht gefunden.' end
    MySQL.update.await('DELETE FROM bans WHERE id = ?', { id })
    log(('Entbannt: %s'):format(row.name or '?'), { source = src, fields = { { name = 'Alter Grund', value = row.reason } } })
    return true, 'Bann aufgehoben.'
end

function handlers.warningDelete(src, data)
    local id = tonumber(data.id)
    if not id or MySQL.update.await('DELETE FROM ds_admin_verwarnungen WHERE id = ?', { id }) == 0 then return false, 'Nicht gefunden.' end
    log(('Verwarnung #%d gelöscht'):format(id), { source = src })
    return true, 'Verwarnung gelöscht.'
end

function handlers.whitelistRemove(src, data)
    if not started('ds_whitelist') then return false, 'ds_whitelist läuft nicht.' end
    if not exports.ds_whitelist:Remove(src, data.identifier) then return false, 'Ungültige Kennung.' end
    return true, 'Von der Whitelist entfernt.'
end

function handlers.gangsManage(src, data)
    if not started('ds_gangs') then return false, 'ds_gangs läuft nicht.' end
    return exports.ds_gangs:AdminEntscheiden(src, tonumber(data.id), data.annehmen == true, cleanText(data.grund, 500) or '')
end

function handlers.gangDissolve(src, data)
    if not started('ds_gangs') or type(data.name) ~= 'string' then return false, 'ds_gangs läuft nicht.' end
    return exports.ds_gangs:AdminAufloesen(src, data.name)
end

lib.callback.register('ds_admin:server:action', function(src, action, data)
    if type(action) ~= 'string' or not handlers[action] then return false, 'Unbekannte Aktion.' end
    local permission = action == 'spectateStop' and 'spectate' or action
    if not can(src, permission) then return false, 'Keine Berechtigung.' end
    local ok, result, msg = pcall(handlers[action], src, type(data) == 'table' and data or {})
    if not ok then
        lib.print.error(('Aktion %s: %s'):format(action, result))
        return false, 'Fehler bei der Ausführung (siehe Server-Konsole).'
    end
    return result, msg
end)

---------------------------------------------------------------------------
-- Daten für die Tabs
---------------------------------------------------------------------------

local function permissions(src)
    local list = {}
    for action in pairs(Config.Actions) do list[action] = can(src, action) end
    return list
end

local function groupList(groups)
    local list = {}
    for name, g in pairs(groups) do
        local grades = {}
        for grade, data in pairs(g.grades) do grades[#grades + 1] = { grade = grade, name = data.name, payment = data.payment } end
        table.sort(grades, function(a, b) return a.grade < b.grade end)
        list[#list + 1] = { name = name, label = g.label, type = g.type, grades = grades }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

lib.callback.register('ds_admin:server:open', function(src)
    local level = getLevel(src)
    if level < 1 then return nil end
    local levelLabel
    for _, l in ipairs(Config.Levels) do if l.level == level then levelLabel = l.label end end

    local items = {}
    for name, item in pairs(exports.ox_inventory:Items()) do items[#items + 1] = { name = name, label = item.label } end
    table.sort(items, function(a, b) return a.label < b.label end)

    local vehicles = {}
    for model in pairs(exports.qbx_core:GetVehiclesByName()) do vehicles[#vehicles + 1] = model end
    table.sort(vehicles)

    return {
        me = { id = src, name = GetPlayerName(src), level = level, levelLabel = levelLabel },
        permissions = permissions(src),
        banDurations = Config.BanDurations,
        weatherTypes = Config.WeatherTypes,
        quickVehicles = Config.QuickVehicles,
        cleanupRadius = Config.CleanupRadius,
        jobs = groupList(exports.qbx_core:GetJobs()),
        gangs = groupList(exports.qbx_core:GetGangs()),
        items = items,
        vehicles = vehicles,
    }
end)

lib.callback.register('ds_admin:server:can', function(src, action)
    return can(src, action)
end)

local function openReports()
    if not started('ds_tablet') then return {} end
    return MySQL.query.await([[
        SELECT id, citizenid, spieler, kategorie, text, status, bearbeiter, DATE_FORMAT(erstellt_am, '%d.%m. %H:%i') AS datum
        FROM ds_reports WHERE status <> 'erledigt' ORDER BY id ASC LIMIT 50
    ]]) or {}
end

lib.callback.register('ds_admin:server:dashboard', function(src)
    if getLevel(src) < 1 then return nil end
    local police, ems = onDutyCounts()
    local totals = MySQL.single.await([[
        SELECT COUNT(*) AS chars,
               COALESCE(SUM(JSON_EXTRACT(money, '$.cash')), 0) AS cash,
               COALESCE(SUM(JSON_EXTRACT(money, '$.bank')), 0) AS bank
        FROM players
    ]]) or {}
    local vehicles = MySQL.scalar.await('SELECT COUNT(*) FROM player_vehicles') or 0
    local reports = openReports()
    local logs = started('ds_logs') and exports.ds_logs:GetRecent(10) or {}
    return {
        online = #GetPlayers(),
        maxPlayers = GetConvarInt('sv_maxclients', 48),
        police = police, ems = ems,
        reports = #reports,
        state = started('Renewed-Banking') and exports['Renewed-Banking']:getAccountMoney('staat') or nil,
        chars = totals.chars, cash = totals.cash, bank = totals.bank,
        vehicles = vehicles,
        uptime = os.time() - startedAt,
        maintenance = maintenance,
        whitelist = started('ds_whitelist') and exports.ds_whitelist:IsEnabled() or false,
        logs = logs,
    }
end)

lib.callback.register('ds_admin:server:players', function(src)
    if getLevel(src) < 1 then return nil end
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id) --[[@as number]]
        local player = exports.qbx_core:GetPlayer(target)
        local pd = player and player.PlayerData
        list[#list + 1] = {
            id = target,
            name = GetPlayerName(target),
            char = pd and ('%s %s'):format(pd.charinfo.firstname, pd.charinfo.lastname) or nil,
            job = pd and pd.job.label or nil,
            onduty = pd and pd.job.onduty or false,
            ping = GetPlayerPing(id),
            dead = Player(target).state.dead == true,
            team = getLevel(target) > 0,
        }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

---@param licenses string[] alle Kennungen des Accounts (license, license2)
local function warningsFor(licenses)
    if #licenses == 0 then return {} end
    return MySQL.query.await([[
        SELECT id, grund, von, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_admin_verwarnungen WHERE license IN (?) ORDER BY id DESC LIMIT 20
    ]], { licenses }) or {}
end

local function onlineLicenses(src)
    local list = {}
    for _, kind in ipairs({ 'license', 'license2' }) do
        local id = GetPlayerIdentifierByType(src, kind)
        if id then list[#list + 1] = id end
    end
    return list
end

---------------------------------------------------------------------------
-- Zusatzinfos zu einem Account/Charakter (Spielzeit, Charaktere, Rechnungen, Akte, Notizen)
---------------------------------------------------------------------------

local sessionStart = {} -- source -> os.time() seit letzter Speicherung

local function playtimeFor(licenses, src)
    local row = #licenses > 0 and MySQL.single.await([[
        SELECT COALESCE(SUM(sekunden), 0) AS sekunden, DATE_FORMAT(MIN(erste), '%d.%m.%Y') AS erste,
               DATE_FORMAT(MAX(letzte), '%d.%m.%Y %H:%i') AS letzte
        FROM ds_admin_spielzeit WHERE license IN (?)
    ]], { licenses }) or {}
    local seconds = tonumber(row.sekunden) or 0
    if src and sessionStart[src] then seconds = seconds + (os.time() - sessionStart[src]) end
    return { seconds = seconds, first = row.erste, last = row.letzte }
end

local function savePlaytime(src)
    local start = sessionStart[src]
    local license = accountLicense(src)
    if not start or not license then return end
    local now = os.time()
    sessionStart[src] = now
    MySQL.insert('INSERT INTO ds_admin_spielzeit (license, sekunden) VALUES (?, ?) ON DUPLICATE KEY UPDATE sekunden = sekunden + VALUES(sekunden), letzte = NOW()', {
        license, now - start,
    })
end

local function charactersFor(licenses)
    if #licenses == 0 then return {} end
    local rows = MySQL.query.await([[
        SELECT citizenid, charinfo, job, DATE_FORMAT(last_logged_out, '%d.%m.%Y %H:%i') AS zuletzt
        FROM players WHERE license IN (?) ORDER BY cid
    ]], { licenses }) or {}
    local list = {}
    for _, r in ipairs(rows) do
        local c, job = decodeJson(r.charinfo), decodeJson(r.job)
        list[#list + 1] = {
            citizenid = r.citizenid, name = ('%s %s'):format(c.firstname or '?', c.lastname or '?'),
            job = job.label, lastSeen = r.zuletzt, online = exports.qbx_core:GetPlayerByCitizenId(r.citizenid) ~= nil,
        }
    end
    return list
end

local function billsFor(citizenid)
    if not started('ds_billing') then return nil end
    local list = {}
    for _, b in ipairs(exports.ds_billing:GetOpenBills(citizenid) or {}) do
        list[#list + 1] = { id = b.id, typ = b.typ, job = b.job_label, betrag = b.betrag, grund = b.grund }
    end
    return list
end

local function recordFor(citizenid)
    if not started('ds_mdt') then return nil end
    local rows = MySQL.query.await([[
        SELECT id, delikte, bussgeld, haft, haft_status, beamter, DATE_FORMAT(datum, '%d.%m.%Y') AS datum
        FROM ds_mdt_strafregister WHERE citizenid = ? ORDER BY id DESC LIMIT 15
    ]], { citizenid }) or {}
    for _, r in ipairs(rows) do
        local labels = {}
        for _, d in ipairs(decodeJson(r.delikte)) do labels[#labels + 1] = d.label or d.id end
        r.delikte = table.concat(labels, ', ')
    end
    return rows
end

local function notesFor(licenses)
    if #licenses == 0 then return {} end
    return MySQL.query.await([[
        SELECT id, text, von, von_license, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
        FROM ds_admin_notizen WHERE license IN (?) ORDER BY id DESC LIMIT 50
    ]], { licenses }) or {}
end

local function ticketsFor(citizenid)
    if not started('ds_tablet') then return nil end
    return exports.ds_tablet:GetReports({ status = 'alle', citizenid = citizenid })
end

local function vehiclesFor(citizenid)
    return MySQL.query.await('SELECT plate, vehicle, state, garage FROM player_vehicles WHERE citizenid = ? LIMIT 30', { citizenid }) or {}
end

lib.callback.register('ds_admin:server:player', function(src, target)
    target = tonumber(target)
    if getLevel(src) < 1 or not target or not GetPlayerName(target) then return nil end
    local player = exports.qbx_core:GetPlayer(target)
    local ids = identifiers(target)
    if getLevel(src) < 3 then ids.ip = nil end -- IP nur für Admins
    local data = {
        id = target,
        name = GetPlayerName(target),
        ping = GetPlayerPing(tostring(target)),
        bucket = GetPlayerRoutingBucket(tostring(target)),
        identifiers = ids,
        health = GetEntityHealth(GetPlayerPed(target)),
        armor = GetPedArmour(GetPlayerPed(target)),
        frozen = Player(target).state.ds_adminFrozen == true,
        cuffed = Player(target).state.ds_cuffed == true,
        dead = Player(target).state.dead == true,
        level = getLevel(target),
        warnings = warningsFor(onlineLicenses(target)),
        backPositions = backPositions[target] and #backPositions[target] or 0,
        account = ids.account,
        playtime = playtimeFor(onlineLicenses(target), target),
        characters = charactersFor(onlineLicenses(target)),
        notes = notesFor(onlineLicenses(target)),
        jail = tonumber(Player(target).state.jailTime) or 0,
        logs = started('ds_logs') and exports.ds_logs:GetRecent(15, nil, GetPlayerIdentifierByType(target, 'license')) or {},
    }
    if player then
        local pd = player.PlayerData
        data.character = {
            citizenid = pd.citizenid,
            name = ('%s %s'):format(pd.charinfo.firstname, pd.charinfo.lastname),
            birthdate = pd.charinfo.birthdate,
            phone = pd.charinfo.phone,
            cash = pd.money.cash or 0,
            bank = pd.money.bank or 0,
            job = { name = pd.job.name, label = pd.job.label, grade = pd.job.grade.level, gradeName = pd.job.grade.name, onduty = pd.job.onduty },
            gang = { name = pd.gang.name, label = pd.gang.label, grade = pd.gang.grade.level, gradeName = pd.gang.grade.name },
            licences = pd.metadata.licences or {},
            einreise = started('ds_einreise') and exports.ds_einreise:IsPending(target) or false,
            hunger = math.floor(pd.metadata.hunger or 0),
            thirst = math.floor(pd.metadata.thirst or 0),
        }
        data.vehicles = vehiclesFor(pd.citizenid)
        data.bills = billsFor(pd.citizenid)
        data.record = recordFor(pd.citizenid)
        data.tickets = ticketsFor(pd.citizenid)
        data.rental = started('ds_mietwagen') and exports.ds_mietwagen:GetRental(pd.citizenid) or nil
    end
    return data
end)

lib.callback.register('ds_admin:server:offlineSearch', function(src, query)
    if not can(src, 'offlineSearch') then return nil end
    query = cleanText(query, 50)
    if not query or #query < 2 then return {} end
    local like = '%' .. query:gsub('[%%_\\]', '\\%0') .. '%'
    local rows = MySQL.query.await([[
        SELECT citizenid, name, charinfo, job, DATE_FORMAT(last_logged_out, '%d.%m.%Y %H:%i') AS zuletzt
        FROM players
        WHERE citizenid = ? OR name LIKE ?
           OR CONCAT(JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')), ' ', JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname'))) LIKE ?
        ORDER BY last_updated DESC LIMIT 30
    ]], { query, like, like }) or {}
    local list = {}
    for _, row in ipairs(rows) do
        local c = decodeJson(row.charinfo)
        local online = exports.qbx_core:GetPlayerByCitizenId(row.citizenid)
        list[#list + 1] = {
            citizenid = row.citizenid, account = row.name,
            name = ('%s %s'):format(c.firstname or '?', c.lastname or '?'),
            job = decodeJson(row.job).label, lastSeen = row.zuletzt,
            online = online and online.PlayerData.source or nil,
        }
    end
    return list
end)

lib.callback.register('ds_admin:server:offlinePlayer', function(src, citizenid)
    if not can(src, 'offlineSearch') or type(citizenid) ~= 'string' then return nil end
    local row = MySQL.single.await([[
        SELECT citizenid, license, name, charinfo, money, job, gang, metadata,
               DATE_FORMAT(last_logged_out, '%d.%m.%Y %H:%i') AS zuletzt
        FROM players WHERE citizenid = ?
    ]], { citizenid })
    if not row then return nil end
    local c, m, job, gang = decodeJson(row.charinfo), decodeJson(row.money), decodeJson(row.job), decodeJson(row.gang)
    local meta = decodeJson(row.metadata)
    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    local bans = MySQL.query.await('SELECT id, reason, expire, bannedby FROM bans WHERE license = ?', { row.license }) or {}
    return {
        citizenid = row.citizenid, account = row.name, license = row.license, lastSeen = row.zuletzt,
        online = online and online.PlayerData.source or nil,
        name = ('%s %s'):format(c.firstname or '?', c.lastname or '?'),
        birthdate = c.birthdate, phone = c.phone,
        cash = m.cash or 0, bank = m.bank or 0,
        job = job.label and ('%s – %s'):format(job.label, job.grade and job.grade.name or '?') or '-',
        gang = gang.label and gang.name ~= 'none' and gang.label or nil,
        licences = meta.licences or {},
        vehicles = vehiclesFor(row.citizenid),
        warnings = warningsFor({ row.license }),
        banned = #bans > 0,
        playtime = playtimeFor({ row.license }),
        characters = charactersFor({ row.license }),
        notes = notesFor({ row.license }),
        bills = billsFor(row.citizenid),
        record = recordFor(row.citizenid),
        tickets = ticketsFor(row.citizenid),
    }
end)

lib.callback.register('ds_admin:server:reports', function(src)
    if getLevel(src) < 1 then return nil end
    local list = openReports()
    for _, r in ipairs(list) do
        local online = exports.qbx_core:GetPlayerByCitizenId(r.citizenid)
        r.online = online and online.PlayerData.source or nil
    end
    return list
end)

lib.callback.register('ds_admin:server:tickets', function(src, filter)
    if not can(src, 'ticket') or not started('ds_tablet') then return nil end
    filter = type(filter) == 'table' and filter or {}
    return {
        list = exports.ds_tablet:GetReports({ status = filter.status, query = cleanText(filter.query, 50) }),
        stats = exports.ds_tablet:GetStats(),
    }
end)

lib.callback.register('ds_admin:server:ticket', function(src, id)
    if not can(src, 'ticket') or not started('ds_tablet') then return nil end
    return exports.ds_tablet:GetReportDetail(id)
end)

lib.callback.register('ds_admin:server:world', function(src)
    if getLevel(src) < 1 then return nil end
    local weather = GlobalState.weather
    local time = GlobalState.currentTime
    return {
        weather = weather and weather.weather or '?',
        time = time and ('%02d:%02d'):format(time.hour or 0, time.minute or 0) or '?',
        freezeTime = GlobalState.freezeTime == true,
        blackout = GlobalState.blackOut == true,
        maintenance = maintenance,
        whitelist = started('ds_whitelist') and exports.ds_whitelist:IsEnabled() or false,
        entryApproval = started('ds_einreise') and exports.ds_einreise:GetStaffApproval() or false,
        tax = started('ds_steuern') and exports.ds_steuern:IsEnabled() or false,
    }
end)

lib.callback.register('ds_admin:server:economy', function(src)
    if not can(src, 'economyView') then return nil end
    local totals = MySQL.single.await([[
        SELECT COUNT(*) AS chars,
               COALESCE(SUM(JSON_EXTRACT(money, '$.cash')), 0) AS cash,
               COALESCE(SUM(JSON_EXTRACT(money, '$.bank')), 0) AS bank
        FROM players
    ]]) or {}
    local rich = MySQL.query.await([[
        SELECT citizenid, charinfo,
               COALESCE(JSON_EXTRACT(money, '$.cash'), 0) AS cash,
               COALESCE(JSON_EXTRACT(money, '$.bank'), 0) AS bank
        FROM players ORDER BY (COALESCE(JSON_EXTRACT(money, '$.cash'), 0) + COALESCE(JSON_EXTRACT(money, '$.bank'), 0)) DESC LIMIT 10
    ]]) or {}
    local top = {}
    for _, r in ipairs(rich) do
        local c = decodeJson(r.charinfo)
        top[#top + 1] = { citizenid = r.citizenid, name = ('%s %s'):format(c.firstname or '?', c.lastname or '?'), cash = tonumber(r.cash), bank = tonumber(r.bank) }
    end

    local accounts = {}
    if started('Renewed-Banking') then
        local jobs = exports.qbx_core:GetJobs()
        for _, row in ipairs(MySQL.query.await('SELECT id, amount FROM bank_accounts_new') or {}) do
            local live = exports['Renewed-Banking']:getAccountMoney(row.id)
            accounts[#accounts + 1] = { id = row.id, label = row.id == 'staat' and 'Staatskasse' or jobs[row.id] and jobs[row.id].label or row.id, amount = live or row.amount }
        end
        table.sort(accounts, function(a, b) return a.amount > b.amount end)
    end

    return {
        chars = totals.chars, cash = totals.cash, bank = totals.bank,
        vehicles = MySQL.scalar.await('SELECT COUNT(*) FROM player_vehicles') or 0,
        top = top,
        accounts = accounts,
        tax = started('ds_steuern') and exports.ds_steuern:GetSettings() or nil,
        jobs = groupList(exports.qbx_core:GetJobs()),
    }
end)

lib.callback.register('ds_admin:server:sanctions', function(src)
    if getLevel(src) < 1 then return nil end
    local data = {}
    if can(src, 'bansView') then
        data.bans = MySQL.query.await('SELECT id, name, license, discord, reason, expire, bannedby FROM bans ORDER BY id DESC LIMIT 200') or {}
        local now = os.time()
        for _, b in ipairs(data.bans) do
            b.permanent = b.expire >= PERMANENT
            b.until_ = b.permanent and 'permanent' or os.date('%d.%m.%Y %H:%M', b.expire)
            b.expired = not b.permanent and b.expire < now
        end
    end
    if can(src, 'warningsView') then
        data.warnings = MySQL.query.await([[
            SELECT id, spieler, citizenid, grund, von, DATE_FORMAT(erstellt_am, '%d.%m.%Y %H:%i') AS datum
            FROM ds_admin_verwarnungen ORDER BY id DESC LIMIT 200
        ]]) or {}
    end
    if can(src, 'whitelistView') and started('ds_whitelist') then
        data.whitelist = exports.ds_whitelist:GetEntries() or {}
    end
    return data
end)

lib.callback.register('ds_admin:server:gangs', function(src)
    if not can(src, 'gangsView') or not started('ds_gangs') then return nil end
    return exports.ds_gangs:AdminDaten()
end)

lib.callback.register('ds_admin:server:logs', function(src, category)
    if not can(src, 'logsView') or not started('ds_logs') then return nil end
    local list, categories = exports.ds_logs:GetRecent(150, type(category) == 'string' and category or nil)
    local cats = {}
    for name, c in pairs(categories or {}) do cats[#cats + 1] = { name = name, label = c.label } end
    table.sort(cats, function(a, b) return a.label < b.label end)
    return { entries = list, categories = cats }
end)

-- Für Spieler-Blips auf der Karte (auch außerhalb der Sichtweite)
lib.callback.register('ds_admin:server:positions', function(src)
    if not can(src, 'blips') then return nil end
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id) --[[@as number]]
        if target ~= src then
            local c = GetEntityCoords(GetPlayerPed(target))
            list[#list + 1] = { id = target, name = charName(target) or GetPlayerName(target), x = c.x, y = c.y, z = c.z }
        end
    end
    return list
end)

---------------------------------------------------------------------------
-- Wartungsmodus, Aufräumen, Tabelle
---------------------------------------------------------------------------

AddEventHandler('playerConnecting', function(_, _, deferrals)
    if not maintenance then return end
    local src = source
    if IsPlayerAceAllowed(src, Config.Maintenance.bypassAce) then return end
    deferrals.defer()
    Wait(0)
    deferrals.done(Config.Maintenance.message)
end)

AddEventHandler('playerJoining', function()
    sessionStart[source] = os.time()
    MySQL.insert('INSERT INTO ds_admin_spielzeit (license, sekunden) VALUES (?, 0) ON DUPLICATE KEY UPDATE letzte = NOW()', { accountLicense(source) })
end)

CreateThread(function()
    -- Nach einem Resource-Neustart laufende Sitzungen weiterzählen
    for _, id in ipairs(GetPlayers()) do sessionStart[tonumber(id)] = os.time() end
    while true do
        Wait(10 * 60000)
        for src in pairs(sessionStart) do savePlaytime(src) end
    end
end)

AddEventHandler('playerDropped', function()
    savePlaytime(source)
    sessionStart[source] = nil
    backPositions[source] = nil
    spectating[source] = nil
    adminVehicles[source] = nil
end)

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_admin_verwarnungen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `license` varchar(60) DEFAULT NULL,
            `citizenid` varchar(50) DEFAULT NULL,
            `spieler` varchar(100) NOT NULL,
            `grund` varchar(255) NOT NULL,
            `von` varchar(100) NOT NULL,
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `license` (`license`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_admin_notizen` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `license` varchar(60) NOT NULL,
            `text` varchar(500) NOT NULL,
            `von` varchar(100) NOT NULL,
            `von_license` varchar(60) DEFAULT NULL,
            `erstellt_am` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `license` (`license`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_admin_spielzeit` (
            `license` varchar(60) NOT NULL,
            `sekunden` int(11) NOT NULL DEFAULT 0,
            `erste` timestamp NOT NULL DEFAULT current_timestamp(),
            `letzte` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`license`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
    if maintenance then print('^3[ds_admin] Wartungsmodus ist AKTIV – nur das Team kann verbinden.^7') end
end)
