local currentStep -- nil = nicht in der Einreise
local counterPoint

local function notify(msg, kind)
    lib.notify({ title = 'Einreise', description = msg, type = kind or 'inform', duration = 8000 })
end

local function teleport(coords)
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(0) end
    local ped = PlayerPedId()
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
    if coords.w then SetEntityHeading(ped, coords.w) end
    Wait(300)
    DoScreenFadeIn(300)
end

local function waitForFadeIn()
    while not IsScreenFadedIn() do Wait(100) end
end

-- Einreisebereich nicht verlassen, keine Waffen
local function startAreaGuard()
    CreateThread(function()
        while currentStep do
            local ped = PlayerPedId()
            DisablePlayerFiring(cache.playerId, true)
            if #(GetEntityCoords(ped) - Config.Spawn.xyz) > Config.Radius then
                notify(Config.Text.outOfArea, 'error')
                teleport(Config.Spawn)
            end
            Wait(0)
        end
    end)
end

local function runQuiz()
    local questions, cooldown = lib.callback.await('ds_einreise:server:getQuiz', false)
    if not questions then
        if cooldown then
            notify(('Du kannst es in %d Sekunden erneut versuchen.'):format(cooldown), 'error')
        end
        return
    end

    local fields = {}
    for i, q in ipairs(questions) do
        fields[i] = { type = 'select', label = ('%d. %s'):format(i, q.question), options = q.options, required = true }
    end

    local input = lib.inputDialog('Einreisebefragung', fields, { allowCancel = true, size = 'lg' })
    if not input then return end

    local answers = {}
    for i, q in ipairs(questions) do answers[q.id] = input[i] end

    local result = lib.callback.await('ds_einreise:server:submitQuiz', false, answers)
    if not result then return end

    if result.passed then
        notify(('Bestanden: %d von %d richtig.'):format(result.correct, result.total), 'success')
    else
        lib.alertDialog({
            header = 'Nicht bestanden',
            content = ('%d von %d richtig, benötigt: %d.\n\nLies dir das Regelwerk noch einmal durch. Neuer Versuch in %d Sekunden.')
                :format(result.correct, result.total, result.required, result.cooldown),
            centered = true,
        })
    end
end

local function removeCounter()
    if counterPoint then
        counterPoint:remove()
        counterPoint = nil
    end
    lib.hideTextUI()
end

local function createCounter()
    if counterPoint then return end
    counterPoint = lib.points.new({ coords = Config.Counter, distance = 2.5 })

    function counterPoint:onEnter() lib.showTextUI(Config.Text.counter, { icon = 'clipboard-question' }) end
    function counterPoint:onExit() lib.hideTextUI() end
    function counterPoint:nearby()
        if IsControlJustReleased(0, 38) and currentStep == 'quiz' then -- E
            lib.hideTextUI()
            runQuiz()
            if currentStep == 'quiz' and self.isClosest then lib.showTextUI(Config.Text.counter, { icon = 'clipboard-question' }) end
        end
    end
end

local steps = {
    aussehen = function()
        waitForFadeIn()
        lib.alertDialog({ header = Config.Text.welcomeTitle, content = Config.Text.welcome, centered = true })
        -- illenium-appearance öffnet den Editor für neue Charaktere
        TriggerEvent('qb-clothes:client:CreateFirstCharacter')
    end,
    quiz = function()
        createCounter()
        notify('Begib dich zum Schalter, um die Einreisebefragung zu starten.')
    end,
    pruefung = function()
        removeCounter()
        lib.showTextUI(Config.Text.waitingForStaff, { icon = 'hourglass-half' })
    end,
}

RegisterNetEvent('ds_einreise:client:step', function(step)
    if GetInvokingResource() then return end
    local wasActive = currentStep ~= nil
    currentStep = step
    if not wasActive then startAreaGuard() end
    if steps[step] then steps[step]() end
end)

RegisterNetEvent('ds_einreise:client:finished', function()
    if GetInvokingResource() then return end
    currentStep = nil
    removeCounter()
    teleport(Config.ReleaseSpawn)
    notify(Config.Text.finished, 'success')
end)

RegisterNetEvent('ds_einreise:client:sendBack', function()
    if GetInvokingResource() then return end
    teleport(Config.Spawn)
end)

RegisterNetEvent('ds_einreise:client:staffTeleport', function()
    if GetInvokingResource() then return end
    teleport(Config.Spawn)
end)

-- Nach jedem Charakter-Login beim Server melden
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    Wait(1000)
    TriggerServerEvent('ds_einreise:server:ready')
end)

RegisterNetEvent('qbx_core:client:playerLoggedOut', function()
    currentStep = nil
    removeCounter()
end)
