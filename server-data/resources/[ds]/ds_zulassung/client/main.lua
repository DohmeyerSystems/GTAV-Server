local function notify(msg, kind)
    lib.notify({ title = Config.Office.label, description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

local openOffice
local openVehicle

local function papiereText(info)
    local zul = info.zugelassen and '✅ zugelassen' or (info.kurzzeit and ('⏳ Kurzzeitkennzeichen bis %s'):format(info.kurzzeit) or '❌ nicht zugelassen')
    local ver = info.versicherung and ('✅ %s'):format(info.versicherung) or '❌ keine'
    local hu = (info.huGueltig and '✅ bis ' or '❌ abgelaufen seit ') .. info.hu
    return zul, ver, hu
end

local function openPapiere(v, fees)
    local info, tarife, gebuehr, intervall = lib.callback.await('ds_zulassung:server:papiere', false, v.id)
    if not info then return notify('Du bist zu weit vom Schalter entfernt.', 'error') end
    local zul, ver, hu = papiereText(info)
    local options = {
        { title = 'Zulassung', description = zul, icon = 'id-card', readOnly = true },
        { title = 'Versicherung', description = ver, icon = 'shield-halved', readOnly = true },
        { title = 'Hauptuntersuchung (HU)', description = hu .. ' · HU in der Werkstatt oder an der Prüfstelle (LS Customs)', icon = 'clipboard-check', readOnly = true },
    }
    for _, t in ipairs(tarife) do
        options[#options + 1] = {
            title = (info.tarif == t.key and '✓ ' or '') .. ('Versicherung: %s'):format(t.label),
            description = ('%s alle %d Tage · %s'):format(formatMoney(t.beitrag), intervall, t.leistung),
            icon = 'shield', disabled = info.tarif == t.key,
            onSelect = function()
                local ok, msg = lib.callback.await('ds_zulassung:server:versichern', false, v.id, t.key)
                notify(msg, ok and 'success' or 'error')
                openPapiere(v, fees)
            end,
        }
    end
    if info.zugelassen then
        options[#options + 1] = { title = 'Fahrzeug abmelden (stilllegen)', description = 'Keine Kfz-Steuer mehr, Fahren nicht erlaubt', icon = 'ban', onSelect = function()
            local ok, msg = lib.callback.await('ds_zulassung:server:abmelden', false, v.id)
            notify(msg, ok and 'success' or 'error')
            openPapiere(v, fees)
        end }
    else
        options[#options + 1] = { title = 'Fahrzeug zulassen', description = ('Gebühr %s · braucht Versicherung und gültige HU'):format(formatMoney(gebuehr)), icon = 'stamp', onSelect = function()
            local ok, msg = lib.callback.await('ds_zulassung:server:zulassen', false, v.id)
            notify(msg, ok and 'success' or 'error')
            openPapiere(v, fees)
        end }
        if info.tarif then
            options[#options + 1] = { title = 'Versicherung kündigen', icon = 'file-circle-xmark', onSelect = function()
                local ok, msg = lib.callback.await('ds_zulassung:server:kuendigen', false, v.id)
                notify(msg, ok and 'success' or 'error')
                openPapiere(v, fees)
            end }
        end
    end
    lib.registerContext({ id = 'ds_zulassung_papiere', title = ('Papiere · %s'):format(v.plate), menu = 'ds_zulassung_vehicle', options = options })
    lib.showContext('ds_zulassung_papiere')
end

openVehicle = function(v, fees)
    lib.registerContext({
        id = 'ds_zulassung_vehicle',
        title = ('%s · %s'):format(v.label, v.plate),
        menu = 'ds_zulassung_main',
        options = {
            { title = 'Status', description = v.state, icon = 'circle-info', readOnly = true },
            { title = 'Zulassung, Versicherung & HU', description = 'Zulassen, abmelden, Versicherung abschließen', icon = 'file-contract', arrow = true, onSelect = function() openPapiere(v, fees) end },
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

---------------------------------------------------------------------------
-- Polizei: Fahrzeugpapiere am Fahrzeug prüfen
---------------------------------------------------------------------------

local function isCopOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job and job.type == 'leo' and job.onduty
end

exports.ox_target:addGlobalVehicle({
    {
        name = 'ds_zulassung_kontrolle', icon = 'fa-solid fa-file-contract', label = 'Fahrzeugpapiere prüfen', distance = 3.0,
        canInteract = function() return isCopOnDuty() and not cache.vehicle end,
        onSelect = function(data)
            local res = lib.callback.await('ds_zulassung:server:kontrolle', false, VehToNet(data.entity))
            if not res then return end
            local content
            if res.owner and res.owner.papiere then
                local zul, ver, hu = papiereText(res.owner.papiere)
                content = ('**%s** – %s  \nHalter: %s (%s)\n\nZulassung: %s  \nVersicherung: %s  \nHU: %s'):format(
                    res.plate, res.owner.vehicle, res.owner.name, res.owner.citizenid, zul, ver, hu)
            else
                content = ('**%s**\n\nKein Eintrag im Fahrzeugregister (NPC-Fahrzeug oder gestohlenes Kennzeichen?).'):format(res.plate)
            end
            lib.alertDialog({ header = 'Fahrzeugkontrolle', content = content, centered = true })
        end,
    },
})
