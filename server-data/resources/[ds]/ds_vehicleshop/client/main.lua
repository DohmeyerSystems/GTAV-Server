local catalog
local previewVehicle, previewCam
local testDriveEndsAt

local function notify(msg, kind)
    lib.notify({ title = Config.Shop.label, description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

local function label(entry)
    return entry.brand and ('%s %s'):format(entry.brand, entry.name) or entry.name
end

local function getCatalog()
    catalog = catalog or lib.callback.await('ds_vehicleshop:server:getCatalog', false)
    return catalog
end

---@return table<string, table[]> category -> sortierte Fahrzeugliste
local function byCategory()
    local result = {}
    for _, entry in pairs(getCatalog()) do
        result[entry.category] = result[entry.category] or {}
        table.insert(result[entry.category], entry)
    end
    for _, list in pairs(result) do
        table.sort(list, function(a, b) return a.price < b.price end)
    end
    return result
end

---------------------------------------------------------------------------
-- Vorschau
---------------------------------------------------------------------------

-- Die eigene Figur steht während der Vorschau unsichtbar an der Kamera: GTA zeichnet die Objekte eines
-- MLO-Raums (Einrichtung, das Vorschau-Auto) nur, wenn der Spieler im selben Raum ist – eine Skript-Kamera allein reicht nicht.
local geparkt -- { coords, heading } Position vor der Vorschau

local function figurZurueck()
    if not geparkt then return end
    local ped = cache.ped
    SetEntityCoords(ped, geparkt.coords.x, geparkt.coords.y, geparkt.coords.z - 0.98, false, false, false, false)
    SetEntityHeading(ped, geparkt.heading)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    SetEntityVisible(ped, true, false)
    geparkt = nil
end

---@return number interior, number raum (Raum an der Kamera, 0 = unbekannt)
local function figurParken(c)
    local ped = cache.ped
    if not geparkt then geparkt = { coords = GetEntityCoords(ped), heading = GetEntityHeading(ped) } end
    SetEntityVisible(ped, false, false)
    SetEntityCoords(ped, c.x, c.y, c.z - 0.98, false, false, false, false)
    -- mit Kollision kurz stehen lassen, bis GTA den Raum erkennt (ohne Kollision bleibt der Raum unbekannt)
    local interior, raum = 0, 0
    local t = GetGameTimer()
    while GetGameTimer() - t < 1500 do
        interior, raum = GetInteriorFromEntity(ped), GetRoomKeyFromEntity(ped)
        if interior ~= 0 and raum ~= 0 then break end
        Wait(50)
    end
    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, false, false)
    return interior, raum
end

local function clearPreview()
    if previewVehicle and DoesEntityExist(previewVehicle) then DeleteEntity(previewVehicle) end
    previewVehicle = nil
    if previewCam then
        RenderScriptCams(false, true, 500, true, true)
        DestroyCam(previewCam, true)
        previewCam = nil
        ClearRoomForGameViewport()
    end
    figurZurueck()
end

-- Absicherung: Ist kein Menü/Dialog mehr offen (Fenster ohne Rückruf geschlossen), Vorschau beenden und Figur zurückholen
CreateThread(function()
    local seit
    while true do
        if geparkt and not IsNuiFocused() then
            seit = seit or GetGameTimer()
            if GetGameTimer() - seit > 1500 then clearPreview() seit = nil end
        else
            seit = nil
        end
        Wait(250)
    end
end)

local function showPreview(model)
    clearPreview()
    local hash = joaat(model)
    if not IsModelInCdimage(hash) then return end
    lib.requestModel(hash, 10000)

    local p, c = Config.Shop.preview, Config.Shop.previewCam
    local vorher = { GetInteriorFromEntity(cache.ped), GetRoomKeyFromEntity(cache.ped) }
    local interior, raum = figurParken(c)
    previewVehicle = CreateVehicle(hash, p.x, p.y, p.z, p.w, false, false) -- nur lokal
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(previewVehicle, true)
    SetVehicleDoorsLocked(previewVehicle, 2)
    SetVehicleOnGroundProperly(previewVehicle) -- Vorschau-Punkt kann (per /orte) auf Hüfthöhe gesetzt sein
    FreezeEntityPosition(previewVehicle, true)
    SetVehicleDirtLevel(previewVehicle, 0.0)
    if interior ~= 0 and raum ~= 0 then ForceRoomForEntity(previewVehicle, interior, raum) end
    -- Diagnose (F8-Konsole), falls die Vorschau im MLO nicht richtig gezeichnet wird
    print(('[ds_vehicleshop] Vorschau: Verkäufer-Raum %s/%s · Kamera-Raum %s/%s · Interior an Kamera %s, am Auto %s'):format(
        vorher[1], vorher[2], interior, raum, GetInteriorAtCoords(c.x, c.y, c.z), GetInteriorAtCoords(p.x, p.y, p.z)))

    previewCam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c.x, c.y, c.z, 0.0, 0.0, 0.0, 50.0, false, 0)
    PointCamAtCoord(previewCam, p.x, p.y, p.z + 0.5)
    SetCamActive(previewCam, true)
    if interior ~= 0 and raum ~= 0 then ForceRoomForGameViewport(interior, raum) end
    RenderScriptCams(true, true, 500, true, true)

    CreateThread(function()
        local vehicle = previewVehicle
        local licht = Config.Shop.previewLicht
        while previewVehicle == vehicle and DoesEntityExist(vehicle) do
            SetEntityHeading(vehicle, (GetEntityHeading(vehicle) + 0.3) % 360)
            if licht then
                -- Ausstellungsbeleuchtung: Deckenlicht über dem Auto und Strahler von der Kamera aus
                DrawLightWithRange(p.x, p.y, p.z + 3.0, 255, 250, 240, licht.reichweite, licht.decke)
                local dx, dy, dz = p.x - c.x, p.y - c.y, p.z - c.z
                local len = math.sqrt(dx * dx + dy * dy + dz * dz)
                if len > 0.1 then
                    DrawSpotLight(c.x, c.y, c.z, dx / len, dy / len, dz / len, 255, 250, 240, len + 5.0, licht.strahler, 0.0, 35.0, 30.0)
                end
            end
            Wait(0)
        end
    end)
end

---------------------------------------------------------------------------
-- Katalog (Kunde)
---------------------------------------------------------------------------

local openCatalog

local openVehicle

---Firmen, für die der Spieler Fahrzeuge kaufen darf (ds_firmen: Recht „Fuhrpark verwalten“)
local function firmenMitFuhrpark()
    if GetResourceState('ds_firmen') ~= 'started' then return {} end
    local ok, meine = pcall(function() return exports.ds_firmen:Meine() end)
    local l = {}
    for _, f in ipairs(ok and meine and meine.firmen or {}) do
        if f.rechte and f.rechte['fuhrpark.verwalten'] then l[#l + 1] = { value = f.id, label = f.name } end
    end
    return l
end

---Menüpunkt „Auf Firma kaufen“ (nil, wenn keine passende Firma)
local function firmenKauf(entry, category)
    local firmen = firmenMitFuhrpark()
    if #firmen == 0 then return nil end
    return {
        title = 'Auf Firma kaufen',
        description = 'Zahlt das Firmenkonto (Tageslimit deiner Rolle). Halter wird der Inhaber, das Fahrzeug kommt in den Fuhrpark.',
        icon = 'building',
        onSelect = function()
            local input = lib.inputDialog(('%s für die Firma'):format(label(entry)), {
                { type = 'select', label = 'Firma', options = firmen, default = firmen[1].value, required = true },
            })
            if not input then return openVehicle(entry, category) end
            local confirm = lib.alertDialog({
                header = ('%s auf Firma kaufen?'):format(label(entry)),
                content = ('Preis: **%s** vom Firmenkonto'):format(formatMoney(entry.price)),
                centered = true, cancel = true, labels = { confirm = 'Kaufen', cancel = 'Abbrechen' },
            })
            if confirm ~= 'confirm' then return openVehicle(entry, category) end
            clearPreview()
            local key = ('%08x%06x'):format(GetGameTimer(), math.random(0, 0xFFFFFF))
            local ok, result = lib.callback.await('ds_vehicleshop:server:buyFirma', false, entry.model, input[1], key)
            notify(ok and ('Firmenfahrzeug gekauft! Kennzeichen %s, Schlüssel im Inventar. Zulassung und Versicherung an der Zulassungsstelle.'):format(result) or result, ok and 'success' or 'error')
        end,
    }
end

function openVehicle(entry, category)
    showPreview(entry.model)
    lib.registerContext({
        id = 'ds_vehicleshop_vehicle',
        title = label(entry),
        menu = 'ds_vehicleshop_category',
        onBack = clearPreview,
        onExit = clearPreview,
        options = {
            { title = 'Preis', description = formatMoney(entry.price), icon = 'tag', readOnly = true },
            {
                title = 'Probefahrt',
                description = ('%d Sekunden, kostenlos'):format(Config.TestDrive.duration),
                icon = 'road',
                onSelect = function()
                    clearPreview()
                    local ok, duration = lib.callback.await('ds_vehicleshop:server:testDrive', false, entry.model)
                    if not ok then return notify('Probefahrt gerade nicht möglich.', 'error') end
                    testDriveEndsAt = GetGameTimer() + duration * 1000
                    CreateThread(function()
                        while testDriveEndsAt do
                            local left = math.max(0, math.ceil((testDriveEndsAt - GetGameTimer()) / 1000))
                            lib.showTextUI(('Probefahrt: %02d:%02d · /probefahrt zum Beenden'):format(left // 60, left % 60), { icon = 'road' })
                            Wait(1000)
                        end
                        lib.hideTextUI()
                    end)
                end,
            },
            {
                title = 'Kaufen',
                description = 'Bezahlung per Bankkonto, Schlüssel inklusive. Danach: Versicherung + Zulassung an der Zulassungsstelle',
                icon = 'cart-shopping',
                onSelect = function()
                    local confirm = lib.alertDialog({
                        header = ('%s kaufen?'):format(label(entry)),
                        content = ('Preis: **%s** (Bankkonto)'):format(formatMoney(entry.price)),
                        centered = true,
                        cancel = true,
                        labels = { confirm = 'Kaufen', cancel = 'Abbrechen' },
                    })
                    if confirm ~= 'confirm' then return openVehicle(entry, category) end
                    clearPreview()
                    local ok, result = lib.callback.await('ds_vehicleshop:server:buy', false, entry.model)
                    notify(ok and ('Gekauft! Kurzzeitkennzeichen %s (3 Tage gültig), Schlüssel im Inventar. Jetzt zur Zulassungsstelle: Versicherung abschließen und zulassen.'):format(result) or result, ok and 'success' or 'error')
                end,
            },
            firmenKauf(entry, category),
        },
    })
    lib.showContext('ds_vehicleshop_vehicle')
end

local function openCategory(category, list, onVehicle, menuId)
    local options = {}
    for _, entry in ipairs(list) do
        options[#options + 1] = {
            title = label(entry),
            description = formatMoney(entry.price),
            icon = 'car',
            arrow = true,
            onSelect = function() onVehicle(entry, category) end,
        }
    end
    lib.registerContext({ id = 'ds_vehicleshop_category', title = Config.Categories[category], menu = menuId, options = options })
    lib.showContext('ds_vehicleshop_category')
end

openCatalog = function(onVehicle, title)
    local grouped = byCategory()
    local options = {}
    for category, name in pairs(Config.Categories) do
        local list = grouped[category]
        if list then
            options[#options + 1] = {
                title = name,
                description = ('%d Fahrzeuge ab %s'):format(#list, formatMoney(list[1].price)),
                icon = category == 'motorcycles' and 'motorcycle' or category == 'cycles' and 'bicycle' or 'car-side',
                arrow = true,
                onSelect = function() openCategory(category, list, onVehicle, 'ds_vehicleshop_main') end,
            }
        end
    end
    table.sort(options, function(a, b) return a.title < b.title end)
    lib.registerContext({ id = 'ds_vehicleshop_main', title = title, options = options })
    lib.showContext('ds_vehicleshop_main')
end

RegisterCommand('probefahrt', function()
    if testDriveEndsAt then TriggerServerEvent('ds_vehicleshop:server:endTestDrive') end
end, false)

RegisterNetEvent('ds_vehicleshop:client:testDriveEnded', function(reason)
    if GetInvokingResource() then return end
    testDriveEndsAt = nil
    notify(('Probefahrt %s.'):format(reason))
end)

---------------------------------------------------------------------------
-- Händler: Verkauf an Spieler
---------------------------------------------------------------------------

local function isDealerOnDuty()
    local job = exports.qbx_core:GetPlayerData()?.job
    return job and job.name == Config.Dealer.job and job.onduty
end

local function dealerSell(targetId)
    openCatalog(function(entry)
        local input = lib.inputDialog(('%s verkaufen'):format(label(entry)), {
            { type = 'number', label = ('Rabatt in %% (max. %d)'):format(Config.Dealer.maxDiscount), default = 0, min = 0, max = Config.Dealer.maxDiscount, icon = 'percent' },
        })
        if not input then return end
        local discount = math.floor(input[1] or 0)
        local price = math.floor(entry.price * (100 - discount) / 100)
        notify(('Angebot über %s gesendet – warte auf den Kunden …'):format(formatMoney(price)))
        local ok, msg = lib.callback.await('ds_vehicleshop:server:dealerSell', false, targetId, entry.model, discount)
        notify(msg, ok and 'success' or 'error')
    end, 'Fahrzeug für Kunden wählen')
end

exports.ox_target:addGlobalPlayer({
    {
        name = 'ds_vehicleshop_sell',
        icon = 'fa-solid fa-car',
        label = 'Fahrzeug verkaufen',
        distance = 3.0,
        canInteract = function()
            return isDealerOnDuty() and #(GetEntityCoords(cache.ped) - Config.Shop.blip.coords) < Config.Shop.dealerRadius
        end,
        onSelect = function(data)
            dealerSell(GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity)))
        end,
    },
})

-- Angebot eines Händlers annehmen/ablehnen (30 Sekunden Zeit)
lib.callback.register('ds_vehicleshop:client:offer', function(offer)
    local open = true
    SetTimeout(30000, function() if open then lib.closeAlertDialog() end end)
    local discountText = offer.price < offer.listPrice and (' (statt %s)'):format(formatMoney(offer.listPrice)) or ''
    local answer = lib.alertDialog({
        header = 'Angebot vom Autohaus',
        content = ('%s bietet dir einen **%s** für **%s**%s an.\n\nBezahlung per Bankkonto.'):format(offer.dealer, offer.label, formatMoney(offer.price), discountText),
        centered = true,
        cancel = true,
        labels = { confirm = 'Kaufen', cancel = 'Ablehnen' },
    })
    open = false
    return answer == 'confirm'
end)

---------------------------------------------------------------------------
-- Blip und Verkäufer-NPC
---------------------------------------------------------------------------

CreateThread(function()
    local b = Config.Shop.blip
    local blip = AddBlipForCoord(b.coords.x, b.coords.y, b.coords.z)
    SetBlipSprite(blip, b.sprite)
    SetBlipColour(blip, b.color)
    SetBlipScale(blip, b.scale)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Shop.label)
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

interactionPoint(Config.Shop.salesman.coords.xyz, 'Fahrzeugkatalog', 'car', function() openCatalog(openVehicle, Config.Shop.label) end)

local salesman
local point = lib.points.new({ coords = Config.Shop.salesman.coords.xyz, distance = 60.0 })

function point:onEnter()
    local s = Config.Shop.salesman
    local model = joaat(s.model)
    lib.requestModel(model, 10000)
    salesman = CreatePed(4, model, s.coords.x, s.coords.y, s.coords.z, s.coords.w, false, true)
    SetModelAsNoLongerNeeded(model)
    FreezeEntityPosition(salesman, true)
    SetEntityInvincible(salesman, true)
    SetBlockingOfNonTemporaryEvents(salesman, true)
    exports.ox_target:addLocalEntity(salesman, {
        {
            name = 'ds_vehicleshop_catalog',
            icon = 'fa-solid fa-book-open',
            label = 'Fahrzeugkatalog ansehen',
            distance = 2.5,
            onSelect = function() openCatalog(openVehicle, Config.Shop.label) end,
        },
    })
end

function point:onExit()
    if salesman and DoesEntityExist(salesman) then
        exports.ox_target:removeLocalEntity(salesman)
        DeleteEntity(salesman)
    end
    salesman = nil
    clearPreview()
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    clearPreview()
    if salesman and DoesEntityExist(salesman) then DeleteEntity(salesman) end
end)
