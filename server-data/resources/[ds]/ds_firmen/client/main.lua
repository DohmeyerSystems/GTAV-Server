-- Firmen in Spielerhand: Punkte am Standort, Büro (Verwaltung), Kasse, Herstellung, Gewerbeamt, Team-Menü

local standorte = {} -- [id] = öffentliche Daten
local meine = { firmen = {}, dienst = nil } -- eigene Mitgliedschaften (mehrere Firmen möglich) und Firma im Dienst
local punkte = {}    -- [standortId] = { points/zones }
local blips = {}

local function notify(msg, kind) lib.notify({ title = 'Firma', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function v3(t) return vec3(t.x, t.y, t.z) end
local function itemLabel(name) local i = exports.ox_inventory:Items(name) return i and i.label or name end
local function typ(s) return Config.Typen[s.typ] or {} end

local function antwort(ok, msg) if msg then notify(msg, ok and 'success' or 'error') end return ok end

local function call(name, ...)
    local ok, msg, extra = lib.callback.await('ds_firmen:server:' .. name, false, ...)
    return ok, msg, extra
end

---Mitgliedschaft in einer Firma (nil, wenn nicht Mitglied)
local function mitglied(firmaId)
    for _, m in ipairs(meine.firmen or {}) do if m.id == firmaId then return m end end
end
local function meinStandort(s) return s.firma ~= nil and mitglied(s.firma) ~= nil end
local function darf(firmaId, key) local m = mitglied(firmaId) return m ~= nil and m.rechte ~= nil and m.rechte[key] == true end
local function imDienst(firmaId) return meine.dienst == firmaId end

local function naheSpieler(radius)
    local list = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), radius or 4.0, false)) do
        list[#list + 1] = { value = GetPlayerServerId(p.id), label = ('Person %d (%.1f m)'):format(GetPlayerServerId(p.id), #(p.coords - GetEntityCoords(cache.ped))) }
    end
    return list
end

lib.callback.register('ds_firmen:client:zustimmung', function(frage)
    SetTimeout(20000, function() lib.closeAlertDialog() end)
    return lib.alertDialog({ header = 'Anfrage', content = frage, centered = true, cancel = true, labels = { confirm = 'Ja', cancel = 'Nein' } }) == 'confirm'
end)

---------------------------------------------------------------------------
-- Einkaufen (Selbstbedienung) und Kasse
---------------------------------------------------------------------------

---@param shopTyp string „firma_<id>“ (Hauptsitz) oder „firma_<id>_<standort>“ (Filiale)
local function einkaufen(shopTyp)
    if type(shopTyp) ~= 'string' or not shopTyp:match('^firma_%d+') then return end
    exports.ox_inventory:openInventory('shop', { type = shopTyp, id = 1 })
end

RegisterNetEvent('ds_firmen:client:laden', function(shopTyp)
    if GetInvokingResource() then return end
    einkaufen(shopTyp)
end)

local function kassieren(firmaId)
    local leute = naheSpieler(4.0)
    if #leute == 0 then return notify('Kein Kunde vor dir.', 'error') end
    local input = lib.inputDialog('Kassieren', {
        { type = 'select', label = 'Kunde', options = leute, required = true, default = leute[1].value },
        { type = 'number', label = 'Betrag ($)', min = 1, max = 100000, required = true },
        { type = 'input', label = 'Wofür', placeholder = 'z. B. 2x Burger, 1x eCola', required = true },
    })
    if not input then return end
    antwort(call('kassieren', firmaId, input[1], input[2], input[3]))
end

---------------------------------------------------------------------------
-- Herstellung
---------------------------------------------------------------------------

local function zutatenText(r)
    local t = {}
    for item, n in pairs(r.zutaten) do t[#t + 1] = ('%dx %s'):format(n, itemLabel(item)) end
    table.sort(t)
    return table.concat(t, ', ')
end

local function herstellen(s)
    local rezepte = Config.Rezepte[typ(s).rezepte or ''] or {}
    local options = {}
    for i, r in ipairs(rezepte) do
        options[#options + 1] = {
            title = ('%s → %dx %s'):format(r.label, r.menge, itemLabel(r.item)), description = zutatenText(r) .. (r.schritte and ' · Kochen mit Qualität' or ''), icon = 'utensils',
            onSelect = function()
                local input = lib.inputDialog(r.label, { { type = 'slider', label = 'Wie oft?', min = 1, max = Config.MaxProDurchgang, default = 1 } })
                if not input then return end
                local ok, dauer, schritte = call('herstellenStart', s.firma, i, input[1])
                if not ok then return notify(dauer or 'Nicht möglich.', 'error') end
                if schritte then
                    -- Koch-Minigame (ds_alltag): ein Durchgang für die ganze Menge, danach anrichten
                    lib.requestAnimDict(r.anim.dict)
                    TaskPlayAnim(cache.ped, r.anim.dict, r.anim.clip, 3.0, 3.0, -1, 1, 0, false, false, false)
                    local erg = exports.ds_alltag:Minigame(r.label, r.item, schritte, r.menge * input[1])
                    if erg and not erg.abbruch and input[1] > 1 then
                        lib.progressBar({ duration = (input[1] - 1) * 1000, label = ('Anrichten (%dx) …'):format(r.menge * input[1]), canCancel = false,
                            disable = { move = true, car = true, combat = true } })
                    end
                    ClearPedTasks(cache.ped)
                    RemoveAnimDict(r.anim.dict)
                    return antwort(call('herstellen', erg or { abbruch = true }))
                end
                local fertig = lib.progressBar({ duration = dauer, label = ('%s (%dx) …'):format(r.label, input[1]), canCancel = true,
                    disable = { move = true, car = true, combat = true }, anim = { dict = r.anim.dict, clip = r.anim.clip, flag = 1 } })
                if not fertig then return notify('Abgebrochen.', 'inform') end
                antwort(call('herstellen'))
            end,
        }
    end
    lib.registerContext({ id = 'ds_firma_herstellen', title = typ(s).station or 'Herstellen', options = options })
    lib.showContext('ds_firma_herstellen')
end

---------------------------------------------------------------------------
-- Preise und Großhandel (Kontextmenüs, aus dem Büro-PC aufgerufen)
---------------------------------------------------------------------------

function FirmaPreiseMenue(firmaId)
    local regal = lib.callback.await('ds_firmen:server:regal', false, firmaId)
    if not regal then return notify('Dafür fehlt dir das Recht.', 'error') end
    local options = {}
    for _, r in ipairs(regal) do
        options[#options + 1] = { title = r.label, description = ('%d im Regal · %s'):format(r.anzahl, r.preis and money(r.preis) or 'kein Preis – wird nicht verkauft'),
            icon = 'tag', onSelect = function()
                local input = lib.inputDialog(('Preis: %s'):format(r.label), { { type = 'number', label = 'Preis je Stück ($, 0 = nicht verkaufen)', default = r.preis or 0, min = 0 } })
                if input then antwort(call('preis', firmaId, r.item, input[1])) end
                FirmaPreiseMenue(firmaId)
            end }
    end
    if #options == 0 then options[1] = { title = 'Das Regal ist leer', description = 'Ware aus dem Lager ins Regal am Tresen legen', disabled = true } end
    lib.registerContext({ id = 'ds_firma_preise', title = 'Preise (Regal)', options = options })
    lib.showContext('ds_firma_preise')
end

function FirmaGrosshandelMenue(firmaId)
    local k = lib.callback.await('ds_firmen:server:katalog', false, firmaId)
    if not k or #k.katalog == 0 then return notify('Für diese Firma gibt es keinen Großhandel.', 'inform') end
    local options = {}
    for _, e in ipairs(k.katalog) do
        options[#options + 1] = { title = ('%dx %s'):format(e.menge, e.label), description = ('%s je Gebinde (%s/Stück)'):format(money(e.preis), ('$%.2f'):format(e.preis / e.menge):gsub('%.', ',')),
            icon = 'truck', onSelect = function()
                local input = lib.inputDialog(('%dx %s'):format(e.menge, e.label), { { type = 'number', label = 'Gebinde', default = 1, min = 1, max = 50, required = true } })
                if not input then return end
                local ware = e.preis * input[1]
                local lieferung = math.max(k.min, math.floor(ware * k.aufschlag))
                if lib.alertDialog({ header = 'Bestellen', centered = true, cancel = true,
                    content = ('%dx %s\n\nWare: %s\nLieferung: %s\n**Gesamt: %s** (Firmenkonto: %s)'):format(e.menge * input[1], e.label, money(ware), money(lieferung), money(ware + lieferung), money(k.konto)) }) == 'confirm' then
                    antwort(call('bestellen', firmaId, e.index, input[1]))
                end
            end }
    end
    lib.registerContext({ id = 'ds_firma_bestellen', title = 'Großhandel (Lieferung ins Lager)', options = options })
    lib.showContext('ds_firma_bestellen')
end

RegisterCommand('firma', function()
    if #(meine.firmen or {}) == 0 then return notify('Du gehörst zu keiner Firma. Gründen kannst du im Gewerbeamt (Rathaus).', 'inform') end
    FirmaNUI.oeffnen({})
end, false)

---------------------------------------------------------------------------
-- Punkte am Standort
---------------------------------------------------------------------------

local function punktErstellen(liste, coords, label, icon, onSelect, sichtbar, nurTarget)
    local shown = false
    if not nurTarget then
        liste[#liste + 1] = lib.points.new({
            coords = coords, distance = 3.0,
            nearby = function(self)
                local show = self.currentDistance < 1.8 and not cache.vehicle and not LocalPlayer.state.invOpen and sichtbar()
                if show and not shown then lib.showTextUI(('[E] %s'):format(label), { icon = icon }) shown = true end
                if not show and shown then lib.hideTextUI() shown = false end
                if show and IsControlJustReleased(0, 38) then CreateThread(onSelect) end
            end,
            onExit = function() if shown then lib.hideTextUI() shown = false end end,
        })
    end
    liste[#liste + 1] = { zone = exports.ox_target:addSphereZone({ coords = coords, radius = 1.2, options = {
        { name = 'ds_firma', icon = 'fa-solid fa-' .. icon, label = label, canInteract = sichtbar, onSelect = function() CreateThread(onSelect) end },
    } }) }
end

local function punkteEntfernen(id)
    for _, p in ipairs(punkte[id] or {}) do
        if p.zone then exports.ox_target:removeZone(p.zone) elseif p.remove then p:remove() end
    end
    punkte[id] = nil
end

local function blipSetzen(s)
    if blips[s.id] then RemoveBlip(blips[s.id]) blips[s.id] = nil end
    if not s.firma or not s.punkte.theke then return end
    local b = typ(s).blip or { sprite = 52, color = 0 }
    local c = s.punkte.theke
    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, b.sprite)
    SetBlipColour(blip, b.color)
    SetBlipScale(blip, 0.7)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(s.firmaName or s.name)
    EndTextCommandSetBlipName(blip)
    blips[s.id] = blip
end

local function punkteSetzen(s)
    punkteEntfernen(s.id)
    blipSetzen(s)
    if not s.firma then return end
    local liste = {}
    local p = s.punkte
    local t = typ(s)
    local mitglied = function() return meinStandort(s) end
    -- Theke: Kunden kaufen ein (bei übernommenen NPC-Läden macht das der Verkäufer)
    if p.theke and t.regal and not s.shop then
        punktErstellen(liste, v3(p.theke), ('Einkaufen: %s'):format(s.firmaName or s.name), 'basket-shopping', function() einkaufen(s.shopTyp) end,
            function() return not meinStandort(s) end)
    end
    if p.theke then
        punktErstellen(liste, v3(p.theke), 'Tresen (Personal)', 'cash-register', function()
            local options = {}
            if darf(s.firma, 'kasse.kassieren') then options[#options + 1] = { title = 'Kassieren', description = imDienst(s.firma) and nil or 'Nur im Dienst', disabled = not imDienst(s.firma), icon = 'cash-register', onSelect = function() kassieren(s.firma) end } end
            if t.regal and darf(s.firma, 'lager.verwalten') then options[#options + 1] = { title = 'Regal einräumen', icon = 'boxes-stacked', onSelect = function() antwort(call('lagerOeffnen', s.firma, 'regal', s.id)) end } end
            if t.regal then options[#options + 1] = { title = 'Selbst einkaufen', icon = 'basket-shopping', onSelect = function() einkaufen(s.shopTyp) end } end
            if #options == 0 then options[1] = { title = 'Keine Rechte am Tresen', disabled = true } end
            lib.registerContext({ id = 'ds_firma_tresen', title = s.firmaName or s.name, options = options })
            lib.showContext('ds_firma_tresen')
        end, mitglied, s.shop ~= nil)
    end
    if p.lager then
        punktErstellen(liste, v3(p.lager), 'Lager', 'warehouse', function() antwort(call('lagerOeffnen', s.firma, 'lager', s.id)) end,
            function() return meinStandort(s) and darf(s.firma, 'lager.verwalten') end, s.shop ~= nil)
    end
    if p.buero then
        punktErstellen(liste, v3(p.buero), 'Büro-PC', 'computer', function() FirmaNUI.oeffnen({ firma = s.firma }) end, mitglied, s.shop ~= nil)
    end
    if p.station and t.station then
        punktErstellen(liste, v3(p.station), t.station, 'utensils', function()
            if not imDienst(s.firma) then return notify('Erst den Dienst beginnen (Büro-PC oder Tablet).', 'error') end
            herstellen(s)
        end, function() return meinStandort(s) and darf(s.firma, 'produktion.herstellen') end)
    end
    punkte[s.id] = liste
end

local function alleSetzen() for _, s in pairs(standorte) do punkteSetzen(s) end end

RegisterNetEvent('ds_firmen:client:standort', function(s)
    if GetInvokingResource() then return end
    standorte[s.id] = s
    punkteSetzen(s)
    FirmaToreAktualisieren(s.id, s.tore)
end)

RegisterNetEvent('ds_firmen:client:standortWeg', function(id)
    if GetInvokingResource() then return end
    punkteEntfernen(id)
    if blips[id] then RemoveBlip(blips[id]) blips[id] = nil end
    standorte[id] = nil
    FirmaToreAktualisieren(id, nil)
end)

RegisterNetEvent('ds_firmen:client:meine', function(d)
    if GetInvokingResource() then return end
    meine = d or { firmen = {} }
    FirmaNUI.meineGeaendert()
end)

function FirmaMeine() return meine end
function FirmaStandorte() return standorte end
exports('Meine', function() return meine end)

local function laden()
    local d = lib.callback.await('ds_firmen:server:daten', false)
    if not d then return end
    for id in pairs(standorte) do punkteEntfernen(id) end
    standorte = {}
    for _, s in ipairs(d.standorte) do standorte[s.id] = s end
    meine = d.meine or { firmen = {} }
    alleSetzen()
    for id, st in pairs(standorte) do FirmaToreAktualisieren(id, st.tore) end
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() CreateThread(laden) end)
AddEventHandler('onClientResourceStart', function(res)
    if res == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then CreateThread(laden) end
end)

---------------------------------------------------------------------------
-- Gewerbeamt (NPC im Rathaus)
---------------------------------------------------------------------------

local function gewerbeamt()
    -- Gründungsassistent und Business-Center (Büro-PC für alle eigenen Firmen) in der Firmen-Oberfläche
    FirmaNUI.oeffnen({ gewerbeamt = true })
end

-- Ort aus GlobalState (ingame per /firmenadmin gesetzt), sonst aus der Config
local gw = { punkte = {}, blip = nil, ped = nil, shown = false }

local function gewerbeamtBauen()
    for _, p in ipairs(gw.punkte) do p:remove() end
    gw.punkte = {}
    if gw.ped and DoesEntityExist(gw.ped) then exports.ox_target:removeLocalEntity(gw.ped) DeleteEntity(gw.ped) end
    gw.ped = nil
    if gw.shown then lib.hideTextUI() gw.shown = false end
    if gw.blip then RemoveBlip(gw.blip) end
    local o = GlobalState.ds_firmen_gewerbeamt
    local c = o and vec4(o.x, o.y, o.z, o.w or 0.0) or Config.Gewerbeamt.npc.coords
    local model = Config.Gewerbeamt.npc.model
    gw.punkte[1] = lib.points.new({
        coords = c.xyz, distance = 40.0,
        onEnter = function()
            local hash = lib.requestModel(model)
            gw.ped = CreatePed(4, hash, c.x, c.y, c.z - 1.0, c.w, false, true)
            SetModelAsNoLongerNeeded(hash)
            FreezeEntityPosition(gw.ped, true)
            SetEntityInvincible(gw.ped, true)
            SetBlockingOfNonTemporaryEvents(gw.ped, true)
            TaskStartScenarioInPlace(gw.ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
            exports.ox_target:addLocalEntity(gw.ped, { { name = 'ds_firma_gewerbeamt', icon = 'fa-solid fa-file-signature', label = 'Gewerbeamt & Business-Center', distance = 3.0, onSelect = function() CreateThread(gewerbeamt) end } })
        end,
        onExit = function()
            if gw.ped and DoesEntityExist(gw.ped) then exports.ox_target:removeLocalEntity(gw.ped) DeleteEntity(gw.ped) end
            gw.ped = nil
        end,
    })
    gw.punkte[2] = lib.points.new({
        coords = c.xyz, distance = 3.0,
        nearby = function(self)
            local show = self.currentDistance < 2.2 and not cache.vehicle
            if show and not gw.shown then lib.showTextUI('[E] Gewerbeamt & Business-Center', { icon = 'file-signature' }) gw.shown = true end
            if not show and gw.shown then lib.hideTextUI() gw.shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(gewerbeamt) end
        end,
        onExit = function() if gw.shown then lib.hideTextUI() gw.shown = false end end,
    })
    local b = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(b, Config.Gewerbeamt.blip.sprite)
    SetBlipColour(b, Config.Gewerbeamt.blip.color)
    SetBlipScale(b, 0.75)
    SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Gewerbeamt.label)
    EndTextCommandSetBlipName(b)
    gw.blip = b
end

gewerbeamtBauen()
AddStateBagChangeHandler('ds_firmen_gewerbeamt', 'global', function() SetTimeout(200, gewerbeamtBauen) end)

---------------------------------------------------------------------------
-- Team: Standorte verwalten (/firmenadmin)
---------------------------------------------------------------------------

local PUNKTE = {
    { key = 'theke', label = 'Tresen/Theke (Kunden, Kasse, Regal)' },
    { key = 'lager', label = 'Lager' },
    { key = 'buero', label = 'Büro (Verwaltung, Dienst)' },
    { key = 'station', label = 'Arbeitsplatz (Küche, Backstube …)' },
    { key = 'garage', label = 'Firmenparkplatz (Zugang)' },
    { key = 'garageSpawn', label = 'Ausparkplatz (im Fahrzeug sitzend)' },
}

local adminMenue

-- Teleport zur Vorlage (Team): Kollision laden, dann auf den Boden stellen
local function teleport(c)
    local ped = cache.ped
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(0) end
    RequestCollisionAtCoord(c.x, c.y, c.z)
    SetEntityCoords(ped, c.x, c.y, c.z + 1.0, false, false, false, false)
    local ende = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < ende do Wait(0) end
    local ok, boden = GetGroundZFor_3dCoord(c.x, c.y, c.z + 50.0, false)
    if ok then SetEntityCoords(ped, c.x, c.y, boden, false, false, false, false) end
    DoScreenFadeIn(300)
end

local function adminStandort(s, d)
    local options = {}
    local pr = s.pruefung or {}
    if s.status == 'entwurf' then
        options[#options + 1] = { title = pr.ok and 'Bereit zur Freigabe' or 'Entwurf – noch nicht kaufbar', icon = pr.ok and 'circle-check' or 'pen-ruler',
            description = #(pr.fehlt or {}) > 0 and ('Fehlt: %s'):format(table.concat(pr.fehlt, ', ')) or (pr.fehler or {})[1] or (pr.hinweise or {})[1], readOnly = true }
    elseif not pr.ok and (#(pr.fehlt or {}) > 0 or #(pr.fehler or {}) > 0) then
        options[#options + 1] = { title = 'Mängel', icon = 'triangle-exclamation', readOnly = true,
            description = #(pr.fehlt or {}) > 0 and ('Fehlt: %s'):format(table.concat(pr.fehlt, ', ')) or pr.fehler[1] }
    end
    if s.notiz then options[#options + 1] = { title = 'Notiz', description = s.notiz, icon = 'note-sticky', readOnly = true } end
    local anker = s.punkte.anker
    if anker then
        options[#options + 1] = { title = 'Zur Vorlage teleportieren', icon = 'person-walking-arrow-right',
            description = anker.genau == 'mittel' and 'Lage bekannt (± 30 m)' or 'Lage ungefähr – Gebäude vor Ort suchen',
            onSelect = function() teleport(anker) end }
    end
    for _, p in ipairs(PUNKTE) do
        local gesetzt = s.punkte[p.key] ~= nil
        options[#options + 1] = { title = ('%s hierher'):format(p.label), description = gesetzt and 'gesetzt' or 'nicht gesetzt', icon = 'location-crosshairs',
            onSelect = function() antwort(call('adminBearbeiten', s.id, 'punkt', p.key)) end }
    end
    for _, k in ipairs({ 'station', 'garage', 'garageSpawn' }) do
        if s.punkte[k] then options[#options + 1] = { title = ('%s entfernen'):format(k), icon = 'eraser', onSelect = function() antwort(call('adminBearbeiten', s.id, 'punktEntfernen', k)) end } end
    end
    options[#options + 1] = { title = 'Name ändern', icon = 'pen', onSelect = function()
        local i = lib.inputDialog('Name', { { type = 'input', label = 'Name', default = s.name, required = true } })
        if i then antwort(call('adminBearbeiten', s.id, 'name', i[1])) end
    end }
    options[#options + 1] = { title = ('Kaufpreis: %s'):format(money(s.preis)), icon = 'tag', onSelect = function()
        local i = lib.inputDialog('Kaufpreis', { { type = 'number', label = '$', default = s.preis, min = 0 } })
        if i then antwort(call('adminBearbeiten', s.id, 'preis', i[1])) end
    end }
    options[#options + 1] = { title = ('Wochenpacht: %s'):format(money(s.pacht)), icon = 'calendar', onSelect = function()
        local i = lib.inputDialog('Wochenpacht', { { type = 'number', label = '$', default = s.pacht, min = 0 } })
        if i then antwort(call('adminBearbeiten', s.id, 'pacht', i[1])) end
    end }
    options[#options + 1] = { title = ('Tore (%d)'):format(#(s.tore or {})), icon = 'warehouse', arrow = true, description = 'Rolltore und Einfahrten eintragen (vor Ort)',
        onSelect = function() FirmaToreMenue(s.id, 'ds_firma_admin_standort') end }
    local ziel = s.punkte.theke or s.punkte.buero
    if ziel then options[#options + 1] = { title = 'Hinfahren (Wegpunkt)', icon = 'location-dot', onSelect = function() SetNewWaypoint(ziel.x, ziel.y) end } end
    if s.status == 'entwurf' then
        options[#options + 1] = { title = 'Freigeben (im Gewerbeamt kaufbar)', icon = 'circle-check', disabled = not pr.ok, onSelect = function()
            antwort(call('adminFreigeben', s.id))
        end }
    elseif not s.firma and not s.shop then
        options[#options + 1] = { title = 'Zurück auf Entwurf (nicht kaufbar)', icon = 'pen-ruler', onSelect = function() antwort(call('adminZurueckstellen', s.id)) end }
    end
    if s.firma then
        options[#options + 1] = { title = ('Firma „%s“ entziehen'):format(s.firmaName or '?'), icon = 'ban', onSelect = function()
            if lib.alertDialog({ header = 'Firma entziehen', content = 'Lager/Regal werden geräumt, Personal entlassen, Restguthaben geht an den Inhaber.', cancel = true, centered = true }) == 'confirm' then
                antwort(call('adminEntziehen', s.id))
            end
        end }
    elseif not s.shop then
        options[#options + 1] = { title = 'Standort löschen', icon = 'trash', onSelect = function() antwort(call('adminBearbeiten', s.id, 'loeschen')) end }
    end
    lib.registerContext({ id = 'ds_firma_admin_standort', title = s.name, menu = 'ds_firma_admin', options = options })
    lib.showContext('ds_firma_admin_standort')
end

adminMenue = function()
    local d = lib.callback.await('ds_firmen:server:adminListe', false)
    if not d then return notify('Keine Berechtigung.', 'error') end
    local options = {
        { title = 'Gewerbeamt hier hinstellen', description = 'Mitarbeiter (NPC) und Blip an deine Position, Blick in deine Richtung', icon = 'file-signature', onSelect = function()
            antwort(call('adminGewerbeamt'))
        end },
        { title = ('Vorlagen importieren (%d neu)'):format(d.vorlagenNeu or 0), description = 'Vorgeschlagene Gewerbeflächen (Gastro-MLOs, Hof, Mühle, Weingut …) als Entwurf anlegen',
            icon = 'file-import', disabled = (d.vorlagenNeu or 0) == 0, onSelect = function() antwort(call('adminVorlagen')) adminMenue() end },
        { title = 'Neuen Standort hier anlegen', description = 'Entwurf – alle Punkte auf deine Position, danach einzeln verschieben und freigeben', icon = 'plus', onSelect = function()
            local typen = {}
            for _, t in ipairs(d.typen) do typen[#typen + 1] = { value = t.value, label = ('%s (%s / %s pro Woche)'):format(t.label, money(t.preis), money(t.pacht)) } end
            local i = lib.inputDialog('Neuer Standort', {
                { type = 'select', label = 'Art', options = typen, required = true },
                { type = 'input', label = 'Name (Ort)', placeholder = 'z. B. Imbiss Vespucci Beach', required = true },
                { type = 'number', label = 'Kaufpreis ($, leer = Standard)', min = 0 },
                { type = 'number', label = 'Wochenpacht ($, leer = Standard)', min = 0 },
            })
            if not i then return end
            local t = Config.Typen[i[1]]
            antwort(call('adminAnlegen', { typ = i[1], name = i[2], preis = i[3] or t.preis, pacht = i[4] or t.pacht }))
        end },
    }
    if (d.vorlagenAlt or 0) > 0 then
        table.insert(options, 3, { title = ('Veraltete Entwürfe entfernen (%d)'):format(d.vorlagenAlt),
            description = 'Entwürfe aus Vorlagen, die es nicht mehr gibt (z. B. MLO nicht gestartet). Freigegebene Flächen bleiben.', icon = 'broom',
            onSelect = function() antwort(call('adminVorlagenAufraeumen')) adminMenue() end })
    end
    for _, s in ipairs(d.standorte) do
        local entwurf = s.status == 'entwurf'
        local maengel = s.pruefung and not s.pruefung.ok
        options[#options + 1] = { title = s.name, description = ('%s · %s'):format(s.typLabel, entwurf and (maengel and 'Entwurf, Punkte fehlen' or 'Entwurf, bereit zur Freigabe')
                or s.firma and ('Firma: ' .. (s.firmaName or '?')) or (maengel and 'frei · Mängel!' or 'frei')),
            icon = entwurf and 'pen-ruler' or maengel and 'triangle-exclamation' or s.firma and 'building' or 'building-circle-exclamation', arrow = true,
            -- Daten frisch vom Server (Punkte, Prüfung, Notiz, Status)
            onSelect = function() adminStandort(s, d) end }
    end
    lib.registerContext({ id = 'ds_firma_admin', title = 'Firmen-Standorte (Team)', options = options })
    lib.showContext('ds_firma_admin')
end

RegisterCommand('firmenadmin', function() adminMenue() end, false)

---------------------------------------------------------------------------
-- Eigene Fläche einrichten (/firmenflaeche): Punkte verschieben, Tore – Recht „Filialen kaufen und zurückgeben“
---------------------------------------------------------------------------

local function flaecheMenue(s)
    local t = Config.Typen[s.typ] or {}
    local hier = GetEntityCoords(cache.ped)
    local options = {
        { title = s.name, description = 'Stell dich an die neue Stelle und wähle den Punkt. Höchstens 30 m vom bisherigen Punkt; jede Änderung wird protokolliert.',
          icon = 'circle-info', readOnly = true },
    }
    for _, p in ipairs(PUNKTE) do
        local da = s.punkte[p.key]
        local passt = (p.key ~= 'station' or t.station) and ((p.key ~= 'garage' and p.key ~= 'garageSpawn') or t.garage or s.punkte.garage)
        if passt then
            options[#options + 1] = { title = ('%s hierher'):format(p.label), icon = 'location-crosshairs',
                description = da and ('jetzt %.0f m entfernt'):format(#(hier - vec3(da.x, da.y, da.z))) or 'noch nicht gesetzt',
                onSelect = function()
                    antwort(call('punktVerschieben', s.id, p.key))
                    SetTimeout(400, function() if standorte[s.id] then flaecheMenue(standorte[s.id]) end end)
                end }
        end
    end
    options[#options + 1] = { title = ('Tore (%d)'):format(#(s.tore or {})), icon = 'warehouse', arrow = true, description = 'Rolltore und Einfahrten',
        onSelect = function() FirmaToreMenue(s.id, 'ds_firma_flaeche') end }
    lib.registerContext({ id = 'ds_firma_flaeche', title = 'Fläche einrichten', options = options })
    lib.showContext('ds_firma_flaeche')
end

---Nächste eigene Fläche (Recht „Filialen kaufen und zurückgeben“) im Umkreis von 60 m
RegisterCommand('firmenflaeche', function()
    local c = GetEntityCoords(cache.ped)
    local best, bestD
    for _, s in pairs(standorte) do
        if s.firma and not s.shop and darf(s.firma, 'standorte.verwalten') then
            for _, p in pairs(s.punkte or {}) do
                if type(p) == 'table' and p.x then
                    local d = #(c - vec3(p.x, p.y, p.z))
                    if d <= 60.0 and (not bestD or d < bestD) then best, bestD = s, d end
                end
            end
        end
    end
    if not best then
        -- übernommene Werkstatt (Betrieb in ds_mechaniker) statt Gewerbefläche
        if GetResourceState('ds_mechaniker') == 'started' then
            local ok, offen = pcall(function() return exports.ds_mechaniker:InhaberMenue() end)
            if ok and offen then return end
        end
        return notify('Keine eigene Fläche oder Werkstatt in der Nähe (oder dir fehlt das Recht „Filialen kaufen und zurückgeben“ bzw. „Betriebe übernehmen“).', 'error')
    end
    flaecheMenue(best)
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(punkte) do punkteEntfernen(id) end
    for _, b in pairs(blips) do RemoveBlip(b) end
    if gw.ped and DoesEntityExist(gw.ped) then DeleteEntity(gw.ped) end
    if gw.shown then lib.hideTextUI() end
end)
