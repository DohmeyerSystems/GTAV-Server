-- Logs: Konsole + Discord über ds_logs (falls gestartet)
local function log(category, message, opts)
    if GetResourceState('ds_logs') == 'started' then
        exports.ds_logs:Log(category, message, opts)
    else
        print(('[%s] %s'):format(category, message))
    end
end

-- Ablauf (gespeichert im Charakter-Metadatum "einreise"):
--   'aussehen' -> 'quiz' -> ['pruefung'] -> 'abgeschlossen'
-- Charaktere ohne Metadatum (vor Installation erstellt) gelten als abgeschlossen.

local STEP_LOOKS, STEP_QUIZ, STEP_REVIEW, STEP_DONE = 'aussehen', 'quiz', 'pruefung', 'abgeschlossen'

local issuedQuestions = {} -- source -> { [questionIndex] = true }
local cooldowns = {}       -- citizenid -> os.time(), ab wann ein neuer Versuch erlaubt ist
local staffInArea = {}     -- source -> true

---@param src number
---@return string? step
local function getStep(src)
    local step = exports.qbx_core:GetMetadata(src, 'einreise')
    if step == nil or step == STEP_DONE then return nil end
    return step
end

---@param src number
---@param step string
local function setStep(src, step)
    exports.qbx_core:SetMetadata(src, 'einreise', step)
    TriggerClientEvent('ds_einreise:client:step', src, step)
end

local function isStaff(src)
    return IsPlayerAceAllowed(src, 'ds.einreise.admin')
end

local function notifyStaff(msg)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id) --[[@as number]]
        if isStaff(src) then
            lib.notify(src, { title = 'Einreise', description = msg, type = 'inform', duration = 10000 })
        end
    end
end

local function playerLabel(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return ('[%d] %s'):format(src, GetPlayerName(src)) end
    local c = player.PlayerData.charinfo
    return ('[%d] %s %s (%s)'):format(src, c.firstname, c.lastname, GetPlayerName(src))
end

---@param src number
local function giveItems(src)
    local player = exports.qbx_core:GetPlayer(src)
    local c = player.PlayerData.charinfo
    for _, item in ipairs(ServerConfig.Items) do
        local metadata
        if item.idCard then
            metadata = {
                citizenid = player.PlayerData.citizenid,
                firstname = c.firstname,
                lastname = c.lastname,
                birthdate = c.birthdate,
                gender = c.gender,
                nationality = c.nationality,
                description = ('Name: %s %s  \nGeburtsdatum: %s  \nNationalität: %s  \nBürger-ID: %s'):format(
                    c.firstname, c.lastname, c.birthdate, c.nationality, player.PlayerData.citizenid),
            }
        end
        local ok, err
        if item.idCard and GetResourceState('ds_dokumente') == 'started' then
            ok = exports.ds_dokumente:GiveDocument(src, 'id_card') -- einheitliches Ausweis-Format
        else
            ok, err = exports.ox_inventory:AddItem(src, item.name, item.amount, metadata)
        end
        if not ok then
            lib.print.warn(('Einreise: %s konnte %s nicht erhalten (%s)'):format(playerLabel(src), item.name, err))
        end
    end
end

---@param src number
---@param approvedBy? number
local function finish(src, approvedBy)
    exports.qbx_core:SetMetadata(src, 'einreise', STEP_DONE)
    issuedQuestions[src] = nil
    giveItems(src)
    exports.qbx_core:SetPlayerBucket(src, 0)
    TriggerClientEvent('ds_einreise:client:finished', src)
    log('einreise', approvedBy and 'Einreise durch das Team freigegeben' or 'Einreise abgeschlossen (Befragung bestanden)', {
        source = approvedBy, target = src,
    })
end

-- Wird von ds_multichar vor dem Spawn aufgerufen.
-- Gibt den Einreise-Spawn zurück, wenn die Einreise noch offen ist.
exports('PrepareSpawn', function(src)
    if not getStep(src) then return nil end
    exports.qbx_core:SetPlayerBucket(src, Config.Bucket)
    return Config.Spawn
end)

exports('IsPending', function(src)
    return getStep(src) ~= nil
end)

AddEventHandler('ds_multichar:server:characterCreated', function(src)
    exports.qbx_core:SetMetadata(src, 'einreise', STEP_LOOKS)
end)

-- Client meldet sich nach dem Spawn -> aktuellen Schritt schicken
RegisterNetEvent('ds_einreise:server:ready', function()
    local src = source
    local step = getStep(src)
    if not step then return end
    exports.qbx_core:SetPlayerBucket(src, Config.Bucket)
    TriggerClientEvent('ds_einreise:client:step', src, step)
end)

-- illenium-appearance speichert das Aussehen -> nächster Schritt
RegisterNetEvent('illenium-appearance:server:saveAppearance', function()
    local src = source
    if getStep(src) ~= STEP_LOOKS then return end
    exports.qbx_core:SetMetadata(src, 'einreise', STEP_QUIZ)
    -- illenium setzt den Bucket danach auf 0 zurück; kurz warten und wieder einsperren
    SetTimeout(1000, function()
        if not getStep(src) then return end
        exports.qbx_core:SetPlayerBucket(src, Config.Bucket)
        TriggerClientEvent('ds_einreise:client:step', src, STEP_QUIZ)
    end)
end)

RegisterNetEvent('illenium-appearance:server:ResetRoutingBucket', function()
    local src = source
    if not getStep(src) then return end
    SetTimeout(500, function()
        if getStep(src) then exports.qbx_core:SetPlayerBucket(src, Config.Bucket) end
    end)
end)

---Fisher-Yates
local function shuffled(n)
    local list = {}
    for i = 1, n do list[i] = i end
    for i = n, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

lib.callback.register('ds_einreise:server:getQuiz', function(src)
    if getStep(src) ~= STEP_QUIZ then return nil end

    local citizenid = exports.qbx_core:GetPlayer(src).PlayerData.citizenid
    local waitUntil = cooldowns[citizenid]
    if waitUntil and waitUntil > os.time() then
        return nil, waitUntil - os.time()
    end

    local order = shuffled(#ServerConfig.Questions)
    local count = math.min(ServerConfig.QuestionsPerAttempt, #order)
    local issued, questions = {}, {}
    for i = 1, count do
        local index = order[i]
        local q = ServerConfig.Questions[index]
        local options = {}
        for a = 1, #q.answers do options[a] = { value = tostring(a), label = q.answers[a] } end
        issued[index] = true
        questions[i] = { id = index, question = q.question, options = options }
    end
    issuedQuestions[src] = issued
    return questions
end)

lib.callback.register('ds_einreise:server:submitQuiz', function(src, answers)
    if getStep(src) ~= STEP_QUIZ or type(answers) ~= 'table' then return end
    local issued = issuedQuestions[src]
    if not issued then return end
    issuedQuestions[src] = nil

    local total, correct = 0, 0
    for index in pairs(issued) do
        total = total + 1
        -- Schlüssel können je nach Serialisierung als Zahl oder String ankommen
        local given = answers[index] or answers[tostring(index)]
        if tonumber(given) == ServerConfig.Questions[index].correct then
            correct = correct + 1
        end
    end

    local required = math.min(ServerConfig.RequiredCorrect, total)
    local passed = correct >= required
    if not passed then
        local citizenid = exports.qbx_core:GetPlayer(src).PlayerData.citizenid
        cooldowns[citizenid] = os.time() + ServerConfig.RetryCooldown
        return { passed = false, correct = correct, total = total, required = required, cooldown = ServerConfig.RetryCooldown }
    end

    if ServerConfig.StaffApproval then
        setStep(src, STEP_REVIEW)
        notifyStaff(('%s wartet auf Einreise-Freigabe (/einreise freigeben %d)'):format(playerLabel(src), src))
    else
        finish(src)
    end
    return { passed = true, correct = correct, total = total, required = required }
end)

---------------------------------------------------------------------------
-- Team-Befehle
---------------------------------------------------------------------------

local function reply(src, msg, kind)
    if src == 0 then print(msg) return end
    lib.notify(src, { title = 'Einreise', description = msg, type = kind or 'inform', duration = 10000 })
end

local commands = {
    liste = function(src)
        local lines = {}
        for _, id in ipairs(GetPlayers()) do
            local target = tonumber(id) --[[@as number]]
            local step = exports.qbx_core:GetPlayer(target) and getStep(target)
            if step then lines[#lines + 1] = ('%s – %s'):format(playerLabel(target), step) end
        end
        reply(src, #lines > 0 and table.concat(lines, '\n') or 'Niemand in der Einreise.')
    end,

    freigeben = function(src, target)
        if not target or not exports.qbx_core:GetPlayer(target) then
            return reply(src, 'Spieler nicht gefunden.', 'error')
        end
        if not getStep(target) then
            return reply(src, 'Dieser Spieler ist nicht in der Einreise.', 'error')
        end
        finish(target, src ~= 0 and src or nil)
        reply(src, ('%s freigegeben.'):format(playerLabel(target)), 'success')
    end,

    zuruecksetzen = function(src, target)
        if not target or not exports.qbx_core:GetPlayer(target) then
            return reply(src, 'Spieler nicht gefunden.', 'error')
        end
        exports.qbx_core:SetMetadata(target, 'einreise', STEP_QUIZ)
        exports.qbx_core:SetPlayerBucket(target, Config.Bucket)
        TriggerClientEvent('ds_einreise:client:sendBack', target)
        TriggerClientEvent('ds_einreise:client:step', target, STEP_QUIZ)
        reply(src, ('%s zurück in die Einreise geschickt.'):format(playerLabel(target)), 'success')
    end,

    bereich = function(src)
        if src == 0 then return print('Nur ingame möglich.') end
        if staffInArea[src] then
            staffInArea[src] = nil
            exports.qbx_core:SetPlayerBucket(src, 0)
            reply(src, 'Einreisebereich verlassen.')
        else
            staffInArea[src] = true
            exports.qbx_core:SetPlayerBucket(src, Config.Bucket)
            TriggerClientEvent('ds_einreise:client:staffTeleport', src)
            reply(src, 'Du bist im Einreisebereich. Erneut /einreise bereich zum Verlassen.')
        end
    end,
}

lib.addCommand('einreise', {
    help = 'Einreise verwalten: liste | freigeben <id> | zuruecksetzen <id> | bereich',
    params = {
        { name = 'aktion', type = 'string', help = 'liste | freigeben | zuruecksetzen | bereich' },
        { name = 'id', type = 'playerId', help = 'Spieler-ID', optional = true },
    },
    restricted = 'group.support',
}, function(src, args)
    local fn = commands[args.aktion and args.aktion:lower()]
    if not fn then return reply(src, 'Unbekannte Aktion.', 'error') end
    fn(src, args.id)
end)

AddEventHandler('playerDropped', function()
    issuedQuestions[source] = nil
    staffInArea[source] = nil
end)

-- Für ds_admin: Team-Freigabe nach der Befragung an/aus
exports('GetStaffApproval', function() return ServerConfig.StaffApproval end)
exports('SetStaffApproval', function(value) ServerConfig.StaffApproval = value == true end)
exports('Approve', function(src, target) commands.freigeben(src, target) end)
