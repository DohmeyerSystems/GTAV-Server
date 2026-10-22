-- Karriere-Tablet (eigene NUI): Stellenmarkt, Bewerbung, eigene Laufbahn, Personal.
-- Öffnen: Tablet (F6) → "Jobs & Karriere", /karriere oder [E] am Empfang einer Firma.

local isOpen = false

local function open(tab, job)
    if isOpen then return end
    local data = lib.callback.await('ds_karriere:server:daten', false)
    if not data then return end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data, tab = tab, job = job })
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

AddEventHandler('ds_karriere:client:open', function(tab, job) open(tab, job) end)
RegisterCommand(Config.Befehl, function() open() end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.Befehl, 'Jobs, Bewerbungen und Karriere')

RegisterNUICallback('close', function(_, cb) close() cb(true) end)

-- Einfache Weiterleitungen an Server-Callbacks: { name = Argumente aus data }
local FORWARD = {
    daten = function() return {} end,
    personal = function() return {} end,
    bewerben = function(d) return { d.job, d.text } end,
    zurueckziehen = function(d) return { d.id } end,
    bewerbungAntwort = function(d) return { d.id, d.aktion, d.text } end,
    stelle = function(d) return { d.text, d.offen } end,
    praxis = function(d) return { d.citizenid, d.bestanden, d.bemerkung } end,
    befoerdern = function(d) return { d.citizenid } end,
    theorieStart = function() return {} end,
    dienst = function() return {} end,
    theorieAbgeben = function(d) return { d.antworten } end,
}

for name, args in pairs(FORWARD) do
    RegisterNUICallback(name, function(data, cb)
        local a, b = lib.callback.await('ds_karriere:server:' .. name, false, table.unpack(args(data or {})))
        cb({ ok = a == nil and false or a, res = b }) -- benannte Felder: {nil, x} würde kein JSON-Array
    end)
end

-- [E] am Empfang: Bewerbung vor Ort
for job, cfg in pairs(Config.Laufbahnen) do
    if cfg.empfang then
        local shown = false
        lib.points.new({
            coords = cfg.empfang,
            distance = 3.0,
            nearby = function(self)
                local show = self.currentDistance < 2.0 and not cache.vehicle and not isOpen
                if show and not shown then lib.showTextUI(('[E] %s – Bewerbung abgeben'):format(cfg.label), { icon = 'file-signature' }) shown = true end
                if not show and shown then lib.hideTextUI() shown = false end
                if show and IsControlJustReleased(0, 38) then
                    lib.hideTextUI()
                    shown = false
                    CreateThread(function() open('stellen', job) end)
                end
            end,
            onExit = function() if shown then lib.hideTextUI() shown = false end end,
        })
    end
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then SetNuiFocus(false, false) end
end)
