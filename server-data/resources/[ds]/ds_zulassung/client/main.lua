local function notify(msg, kind)
    lib.notify({ title = Config.Office.label, description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

local openOffice

local function openVehicle(v, fees)
    lib.registerContext({
        id = 'ds_zulassung_vehicle',
        title = ('%s · %s'):format(v.label, v.plate),
        menu = 'ds_zulassung_main',
        options = {
            { title = 'Status', description = v.state, icon = 'circle-info', readOnly = true },
            {
                title = 'Wunschkennzeichen',
                description = v.inGarage and ('Gebühr %s – alte Schlüssel werden ungültig'):format(formatMoney(fees.wunschkennzeichen))
                    or 'Nur möglich, wenn das Fahrzeug in einer Garage steht',
                icon = 'id-card',
                disabled = not v.inGarage,
                onSelect = function()
                    local input = lib.inputDialog('Wunschkennzeichen', {
                        { type = 'input', label = ('Kennzeichen (%d–%d Zeichen, A–Z, 0–9)'):format(Config.PlateMin, Config.PlateMax), required = true, min = Config.PlateMin, max = Config.PlateMax },
                    })
                    if not input then return openVehicle(v, fees) end
                    local ok, result = lib.callback.await('ds_zulassung:server:changePlate', false, v.id, input[1])
                    notify(ok and ('Neues Kennzeichen: %s – neuer Schlüssel im Inventar.'):format(result) or result, ok and 'success' or 'error')
                    openOffice()
                end,
            },
            {
                title = 'Nachschlüssel anfertigen',
                description = ('Gebühr %s'):format(formatMoney(fees.nachschluessel)),
                icon = 'key',
                onSelect = function()
                    local ok, err = lib.callback.await('ds_zulassung:server:copyKey', false, v.id)
                    notify(ok and 'Nachschlüssel ist in deinem Inventar.' or err, ok and 'success' or 'error')
                end,
            },
            {
                title = 'An anderen Spieler verkaufen (Halterwechsel)',
                description = ('Käufer muss dabei sein; Ummeldegebühr %s zahlt der Käufer'):format(formatMoney(fees.halterwechsel)),
                icon = 'handshake',
                onSelect = function()
                    local input = lib.inputDialog('Halterwechsel', {
                        { type = 'number', label = 'Server-ID des Käufers', required = true, min = 1, icon = 'user' },
                        { type = 'number', label = 'Verkaufspreis ($)', required = true, min = 0, icon = 'dollar-sign' },
                    })
                    if not input then return openVehicle(v, fees) end
                    notify('Angebot gesendet – warte auf den Käufer …')
                    local ok, msg = lib.callback.await('ds_zulassung:server:transfer', false, v.id, input[1], input[2])
                    notify(msg, ok and 'success' or 'error')
                end,
            },
        },
    })
    lib.showContext('ds_zulassung_vehicle')
end

openOffice = function()
    local vehicles, fees = lib.callback.await('ds_zulassung:server:getVehicles', false)
    if not vehicles then return notify('Du bist zu weit vom Schalter entfernt.', 'error') end

    local options = {}
    for _, v in ipairs(vehicles) do
        options[#options + 1] = {
            title = ('%s · %s'):format(v.label, v.plate),
            description = v.state,
            icon = 'car',
            arrow = true,
            onSelect = function() openVehicle(v, fees) end,
        }
    end
    if #options == 0 then options[1] = { title = 'Keine Fahrzeuge auf dich zugelassen', icon = 'circle-xmark', disabled = true } end

    lib.registerContext({ id = 'ds_zulassung_main', title = 'Zulassungsstelle & Schlüsseldienst', options = options })
    lib.showContext('ds_zulassung_main')
end

-- Angebot eines Verkäufers annehmen (30 Sekunden Zeit)
lib.callback.register('ds_zulassung:client:offer', function(offer)
    local open = true
    SetTimeout(30000, function() if open then lib.closeAlertDialog() end end)
    local answer = lib.alertDialog({
        header = 'Fahrzeugkauf mit Halterwechsel',
        content = ('%s verkauft dir den **%s** (%s) für **%s**.\nDazu kommt die Ummeldegebühr von %s.\n\nBezahlung per Bankkonto.')
            :format(offer.seller, offer.label, offer.plate, formatMoney(offer.price), formatMoney(offer.fee)),
        centered = true,
        cancel = true,
        labels = { confirm = 'Kaufen', cancel = 'Ablehnen' },
    })
    open = false
    return answer == 'confirm'
end)

---------------------------------------------------------------------------
-- Blip und Sachbearbeiter-NPC
---------------------------------------------------------------------------

CreateThread(function()
    local c, b = Config.Office.clerk.coords, Config.Office.blip
    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, b.sprite)
    SetBlipColour(blip, b.color)
    SetBlipScale(blip, b.scale)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Office.label)
    EndTextCommandSetBlipName(blip)
end)

---[E]-Interaktion zusätzlich zu ox_target (Alt). `visible` optional.
local function interactionPoint(coords, label, icon, onSelect, visible)
    local shown = false
    lib.points.new({
        coords = coords,
        distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.2 and not cache.vehicle and (not visible or visible())
            if show and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
            if not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(onSelect) end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

interactionPoint(Config.Office.clerk.coords.xyz, Config.Office.label, 'id-card', openOffice)

local clerk
local point = lib.points.new({ coords = Config.Office.clerk.coords.xyz, distance = 50.0 })

function point:onEnter()
    local s = Config.Office.clerk
    local model = joaat(s.model)
    lib.requestModel(model, 10000)
    clerk = CreatePed(4, model, s.coords.x, s.coords.y, s.coords.z, s.coords.w, false, true)
    SetModelAsNoLongerNeeded(model)
    FreezeEntityPosition(clerk, true)
    SetEntityInvincible(clerk, true)
    SetBlockingOfNonTemporaryEvents(clerk, true)
    exports.ox_target:addLocalEntity(clerk, {
        { name = 'ds_zulassung_open', icon = 'fa-solid fa-id-card', label = 'Zulassungsstelle', distance = 2.5, onSelect = openOffice },
    })
end

function point:onExit()
    if clerk and DoesEntityExist(clerk) then
        exports.ox_target:removeLocalEntity(clerk)
        DeleteEntity(clerk)
    end
    clerk = nil
end

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource and clerk and DoesEntityExist(clerk) then DeleteEntity(clerk) end
end)
