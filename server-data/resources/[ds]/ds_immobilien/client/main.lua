-- Immobilien (Client): Türen, Blips, Betreten/Verlassen, Tür-Menü, Klingel, Angebote, Schlüssel, Einbruch, Makler

Objekte = {}           -- id -> öffentliche Daten
local meine = {}       -- id -> Rolle (Eigentümer/Mieter/Schlüssel)
local punkte = {}      -- id -> lib.point
local blips = {}       -- id -> blip
local ausgaenge = {}   -- Vorlage -> vec4
Drin = nil             -- Infos des Objekts, in dem man gerade ist

local function notify(msg, kind) lib.notify({ title = 'Immobilien', description = msg, type = kind or 'inform', duration = 7000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end
local function typLabel(t) return (Config.Typen[t] or {}).label or t end

local function job()
    local d = exports.qbx_core:GetPlayerData()
    return d and d.job
end
local function istMakler()
    local j = job()
    return j and j.name == Config.MaklerJob and j.onduty
end

---------------------------------------------------------------------------
-- Blips
---------------------------------------------------------------------------

local function blipSetzen(o)
    if blips[o.id] then RemoveBlip(blips[o.id]) blips[o.id] = nil end
    local rolle = meine[o.id]
    if not rolle and not o.frei then return end
    local b = AddBlipForCoord(o.tuer.x, o.tuer.y, o.tuer.z)
    SetBlipSprite(b, rolle and ((Config.Typen[o.typ] or {}).blip or 40) or 374)
    SetBlipColour(b, rolle and 2 or 0)
    SetBlipScale(b, rolle and 0.8 or 0.55)
    SetBlipAsShortRange(b, not rolle)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(rolle and ('%s (%s)'):format(o.name, rolle) or ('Zu haben: %s'):format(o.name))
    EndTextCommandSetBlipName(b)
    blips[o.id] = b
end

---------------------------------------------------------------------------
-- Tür-Punkte
---------------------------------------------------------------------------

local tuerMenue -- forward

---Alle Objekte, deren Tür hier ist (Hochhaus: mehrere Wohnungen teilen sich einen Eingang)
local function tuerenHier(pos)
    local list = {}
    for id, o in pairs(Objekte) do
        if #(pos - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) < 1.6 then list[#list + 1] = o end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function klingelschild(list)
    local options = {}
    for _, o in ipairs(list) do
        local rolle = ImmoRolle(o.id)
        options[#options + 1] = { title = o.name, description = (rolle and ('Deine Immobilie (%s)'):format(rolle) or (o.frei and 'Zu haben' or 'Bewohnt')) .. (o.adresse and ('\n' .. o.adresse) or ''),
            icon = rolle and 'house-user' or (o.frei and 'tag' or 'bell'), arrow = true, onSelect = function() CreateThread(function() tuerMenue(o.id) end) end }
    end
    lib.registerContext({ id = 'ds_immo_klingelschild', title = list[1] and list[1].adresse and ('Klingelschild · %s'):format(list[1].adresse) or 'Klingelschild', options = options })
    lib.showContext('ds_immo_klingelschild')
end

local function punktSetzen(o)
    if punkte[o.id] then punkte[o.id]:remove() punkte[o.id] = nil end
    local shown = false
    punkte[o.id] = lib.points.new({
        coords = vec3(o.tuer.x, o.tuer.y, o.tuer.z), distance = 15.0,
        nearby = function(self)
            if Drin then return end
            local hier = self.currentDistance < 1.6 and not cache.vehicle and tuerenHier(GetEntityCoords(cache.ped)) or {}
            -- bei gemeinsamem Eingang zeichnet/bedient nur das erste Objekt den Punkt
            local fuehrend = true
            for id in pairs(Objekte) do
                local t = Objekte[id].tuer
                if id < o.id and #(vec3(t.x, t.y, t.z) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) < 1.0 then fuehrend = false break end
            end
            if not fuehrend then return end
            DrawMarker(20, o.tuer.x, o.tuer.y, o.tuer.z + 0.1, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.25, 255, 122, 69, 170, true, true, 2, false, nil, nil, false)
            local show = #hier > 0
            if show and not shown then
                local text = #hier > 1 and ('[E] Klingelschild (%d)'):format(#hier) or (o.typ == 'garage' and ('Garage: ' .. o.name) or o.name)
                if #hier == 1 then text = '[E] ' .. text end
                lib.showTextUI(text, { icon = #hier > 1 and 'building' or (o.typ == 'garage' and 'warehouse' or 'house') })
                shown = true
            elseif not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then
                if #hier > 1 then klingelschild(hier) else CreateThread(function() tuerMenue(hier[1].id) end) end
            end
        end,
        onExit = function() if shown then lib.hideTextUI() shown = false end end,
    })
end

local function objektAktualisieren(o)
    Objekte[o.id] = o
    punktSetzen(o)
    blipSetzen(o)
    if GartenAktualisieren then GartenAktualisieren(o) end
    if GrundstueckAktualisieren then GrundstueckAktualisieren(o) end
end

---Rolle des Spielers für ein Objekt (Eigentümer/Mieter/Schlüssel) oder nil
function ImmoRolle(id) return meine[id] end

local function meineLaden()
    meine = {}
    for _, m in ipairs(lib.callback.await('ds_immo:server:meine', false) or {}) do meine[m.id] = m.rolle end
    for _, o in pairs(Objekte) do blipSetzen(o) end
    if next(meine) then
        lib.addRadialItem({ id = 'ds_immo_meine', label = 'Zuhause', icon = 'house-user', onSelect = function() CreateThread(MeineImmobilien) end })
    else
        lib.removeRadialItem('ds_immo_meine')
    end
end

local function allesLaden()
    for _, o in ipairs(lib.callback.await('ds_immo:server:liste', false) or {}) do Objekte[o.id] = o end
    ausgaenge = lib.callback.await('ds_immo:server:ausgaenge', false) or {}
    meineLaden()
    for _, o in pairs(Objekte) do objektAktualisieren(o) end
end

RegisterNetEvent('ds_immo:client:objekt', function(o) objektAktualisieren(o) end)
RegisterNetEvent('ds_immo:client:entfernt', function(id)
    if punkte[id] then punkte[id]:remove() punkte[id] = nil end
    if blips[id] then RemoveBlip(blips[id]) blips[id] = nil end
    if GrundstueckEntfernt then GrundstueckEntfernt(id) end
    Objekte[id] = nil
end)
RegisterNetEvent('ds_immo:client:meineNeu', meineLaden)
RegisterNetEvent('ds_immo:client:ausgang', function(vorlage, a) ausgaenge[vorlage] = a end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(2000, allesLaden) end)
CreateThread(function()
    Wait(1500)
    if LocalPlayer.state.isLoggedIn ~= false then allesLaden() end
end)

---------------------------------------------------------------------------
-- Betreten / Verlassen
---------------------------------------------------------------------------

local function teleport(c)
    DoScreenFadeOut(400)
    while not IsScreenFadedOut() do Wait(10) end
    RequestCollisionAtCoord(c.x, c.y, c.z)
    SetEntityCoords(cache.ped, c.x, c.y, c.z, false, false, false, false)
    SetEntityHeading(cache.ped, (c.w or 0.0) + 0.0)
    local t = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < t do Wait(10) end
    Wait(300)
    DoScreenFadeIn(500)
end

local innenMenue -- forward

local function innenSchleife()
    CreateThread(function()
        local shown = false
        while Drin do
            local a = Drin.eingang
            local dist = #(GetEntityCoords(cache.ped) - vec3(a.x, a.y, a.z))
            if dist < 8.0 then
                DrawMarker(20, a.x, a.y, a.z + 0.1, 0, 0, 0, 0, 0, 0, 0.3, 0.3, 0.25, 238, 241, 246, 150, true, true, 2, false, nil, nil, false)
            end
            local show = dist < 1.4
            if show and not shown then lib.showTextUI('[E] Tür', { icon = 'door-open' }) shown = true
            elseif not show and shown then lib.hideTextUI() shown = false end
            if show and IsControlJustReleased(0, 38) then CreateThread(innenMenue) end
            -- Sicherheitsnetz: aus dem Innenraum gefallen → zurück zum Eingang
            if #(GetEntityCoords(cache.ped) - Drin.mitte) > Drin.radius + 40.0 then teleport(Drin.eingang) end
            Wait(0)
        end
        if shown then lib.hideTextUI() end
    end)
end

---Penthaus-Stil (bob74_ipl) anwenden
local function stilAnwenden(info)
    if not info or not info.stile or GetResourceState('bob74_ipl') ~= 'started' then return end
    local ok, obj = pcall(function() return exports.bob74_ipl[info.stile]() end)
    if not ok or not obj or not obj.Style then return end
    local t = obj.Style.Theme[info.stil or 'modern'] or obj.Style.Theme.modern
    if t then obj.Style.Set(t, true) end
end

---Leerer Innenraum (Shell): Modell lokal erzeugen (jede Instanz sieht ihre eigene)
local shellObjekt
local function shellWeg()
    if shellObjekt and DoesEntityExist(shellObjekt) then DeleteEntity(shellObjekt) end
    shellObjekt = nil
end
local function shellLaden(info)
    shellWeg()
    if not info.shell then return true end
    local hash = joaat(info.shell)
    if not IsModelInCdimage(hash) then return false end
    lib.requestModel(hash, 15000)
    shellObjekt = CreateObjectNoOffset(hash, info.mitte.x, info.mitte.y, info.mitte.z, false, false, false)
    FreezeEntityPosition(shellObjekt, true)
    SetModelAsNoLongerNeeded(hash)
    return true
end

---Ohne gesetzten Eingang: Boden der Shell suchen (Strahl von der Decke nach unten, an mehreren Stellen)
local function shellBoden(info)
    if not shellObjekt then return end
    local min, max = GetModelDimensions(GetEntityModel(shellObjekt))
    local c = GetEntityCoords(shellObjekt)
    local t = GetGameTimer() + 3000
    RequestCollisionAtCoord(c.x, c.y, c.z)
    while not HasCollisionForModelLoaded(GetEntityModel(shellObjekt)) and GetGameTimer() < t do Wait(10) end
    local mx, my = (min.x + max.x) / 2, (min.y + max.y) / 2
    for _, o in ipairs({ { 0, 0 }, { 0.25, 0 }, { -0.25, 0 }, { 0, 0.25 }, { 0, -0.25 }, { 0.25, 0.25 }, { -0.25, -0.25 } }) do
        local x = c.x + mx + o[1] * (max.x - min.x)
        local y = c.y + my + o[2] * (max.y - min.y)
        for _, startZ in ipairs({ c.z + max.z - 0.4, c.z + (min.z + max.z) / 2 }) do
            local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, startZ, x, y, c.z + min.z - 1.0, 1 + 16, cache.ped, 7)
            local _, hit, pos = GetShapeTestResult(ray)
            if hit == 1 and pos.z < startZ - 1.8 then -- genug Kopffreiheit über dem Boden
                return vec4(pos.x, pos.y, pos.z + 1.0, info.eingang.w or 0.0)
            end
        end
    end
end

function Betreten(id)
    local ok, info = lib.callback.await('ds_immo:server:betreten', false, id)
    if not ok then return notify(info or 'Nicht möglich.', 'error') end
    local a = ausgaenge[info.vorlage]
    if a then info.eingang = vec4(a.x, a.y, a.z, a.w or 0.0) end
    if not shellLaden(info) then
        lib.callback.await('ds_immo:server:verlassen', false)
        return notify(('Der Innenraum (%s) ist auf dem Server nicht installiert.'):format(info.shell), 'error')
    end
    stilAnwenden(info)
    if info.shell and not ausgaenge[info.vorlage] then
        info.eingang = shellBoden(info) or info.eingang
        notify('Für diesen Innenraum ist noch kein Eingang gesetzt – Team: an der Innentür /immo_ausgang.', 'inform')
    end
    Drin = info
    teleport(info.eingang)
    innenSchleife()
    if MoebelLaden then MoebelLaden(id, 'innen') end
    notify(('Willkommen in %s.'):format(info.name))
end

function Verlassen()
    if not Drin then return end
    if EinrichtenBeenden then EinrichtenBeenden() end
    local ok, tuer = lib.callback.await('ds_immo:server:verlassen', false)
    if MoebelEntladen then MoebelEntladen('innen') end
    Drin = nil
    if ok and tuer then teleport(tuer) end
    shellWeg()
end

RegisterNetEvent('ds_immo:client:vorDieTuer', function(tuer)
    if MoebelEntladen then MoebelEntladen('innen') end
    Drin = nil
    if EinrichtenBeenden then EinrichtenBeenden() end
    teleport(tuer)
    shellWeg()
end)

RegisterNetEvent('ds_immo:client:stil', function(id, stil)
    if not Drin or Drin.id ~= id then return end
    Drin.stil = stil
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(10) end
    stilAnwenden(Drin)
    Wait(800)
    DoScreenFadeIn(500)
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then shellWeg() end end)

---------------------------------------------------------------------------
-- Menüs
---------------------------------------------------------------------------

local function naheSpieler(radius)
    local list = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), radius or 5.0, false)) do
        local sid = GetPlayerServerId(p.id)
        list[#list + 1] = { value = tostring(sid), label = ('Person %d'):format(sid) }
    end
    return list
end

local function schluesselMenue(id)
    local list = lib.callback.await('ds_immo:server:schluessel', false, id) or {}
    local options = {
        { title = 'Schlüssel an Person geben', description = 'Person muss neben dir stehen', icon = 'key', onSelect = function()
            local leute = naheSpieler(4.0)
            if #leute == 0 then return notify('Niemand in der Nähe.', 'error') end
            local input = lib.inputDialog('Schlüssel geben', { { type = 'select', label = 'Person', options = leute, required = true } })
            if not input then return end
            local ok, msg = lib.callback.await('ds_immo:server:schluesselGeben', false, id, tonumber(input[1]))
            notify(msg, ok and 'success' or 'error')
        end },
    }
    for _, k in ipairs(list) do
        options[#options + 1] = { title = k.name, description = 'Hat einen Schlüssel – klicken zum Entziehen', icon = 'user', onSelect = function()
            if lib.alertDialog({ header = 'Schlüssel entziehen?', content = ('%s kann dann nicht mehr rein.'):format(k.name), cancel = true, centered = true }) ~= 'confirm' then return end
            local ok, msg = lib.callback.await('ds_immo:server:schluesselNehmen', false, id, k.cid)
            notify(msg or 'Fehler', ok and 'success' or 'error')
        end }
    end
    lib.registerContext({ id = 'ds_immo_schluessel', title = 'Schlüssel', options = options })
    lib.showContext('ds_immo_schluessel')
end

local function expose(info)
    local o, k = info.objekt, info.kosten
    local v = o.vorlage and Config.Vorlagen[o.vorlage]
    lib.alertDialog({
        header = ('Exposé: %s'):format(o.name), centered = true,
        content = (o.adresse and ('Anschrift: %s\n\n'):format(o.adresse) or '') .. ('**%s**%s\n\n%s%s\n\nNebenkosten: ca. %s/Woche · Grundsteuer: %s/Woche\n%s%s\n\nDu besitzt %d von max. %d Immobilien.'):format(
            typLabel(o.typ), v and (' · ' .. v.label) or '',
            o.preis > 0 and ('Kaufpreis: **%s** (+ %s Grunderwerbsteuer)'):format(money(o.preis), money(k.grunderwerb)) or 'Nicht zu kaufen',
            o.miete > 0 and ('\nMiete: **%s/Woche** (+ %s Kaution)'):format(money(o.miete), money(k.kaution)) or '',
            money(k.nebenkosten), money(k.grundsteuer),
            o.garage and ('Garage: %d %s\n'):format(o.stellplaetze or 1, (o.stellplaetze or 1) == 1 and 'Stellplatz' or 'Stellplätze') or '', o.garten and ('Grundstück %d m² – Gartenmöbel, abschließbare Tore'):format(math.floor(o.garten.flaeche or Grenze.flaeche(o.garten.punkte))) or '',
            info.meineAnzahl, info.max),
        labels = { confirm = 'Schließen' },
    })
end

---Exposé eines Objekts von überall (Verkaufsschild, Portal)
function ImmoExpose(id)
    local info = lib.callback.await('ds_immo:server:tuer', false, id)
    if info then expose(info) end
end

local function einbruch(id, items)
    local item = items[1]
    for _, i in ipairs(items) do if i == 'advancedlockpick' then item = i end end
    local ok, check = lib.callback.await('ds_immo:server:einbruchStart', false, id, item)
    if not ok then return notify('Nicht möglich.', 'error') end
    lib.requestAnimDict('mp_arresting')
    TaskPlayAnim(cache.ped, 'mp_arresting', 'a_uncuff', 3.0, 3.0, -1, 49, 0, false, false, false)
    Wait(4200)
    local erfolg = lib.skillCheck(check, { 'w', 'a', 's', 'd' })
    ClearPedTasks(cache.ped)
    local res, msg = lib.callback.await('ds_immo:server:einbruch', false, erfolg)
    notify(msg or (res and 'Offen.' or 'Fehlgeschlagen.'), res and 'success' or 'error')
end

local function verkaufenMenue(id, info)
    local o = info.objekt
    local options = {}
    if o.art == 'kauf' then
        options[#options + 1] = { title = 'An Person verkaufen', description = 'Käufer muss neben dir stehen', icon = 'handshake', onSelect = function()
            local leute = naheSpieler(5.0)
            if #leute == 0 then return notify('Niemand in der Nähe.', 'error') end
            local input = lib.inputDialog('Verkaufen', {
                { type = 'select', label = 'Käufer', options = leute, required = true },
                { type = 'number', label = 'Preis ($)', default = o.preis, min = 1, required = true },
                { type = 'checkbox', label = 'Mit allen Möbeln verkaufen' },
            })
            if not input then return end
            local ok, msg = lib.callback.await('ds_immo:server:verkaufenAn', false, id, tonumber(input[1]), input[2], input[3])
            notify(msg, ok and 'success' or 'error')
        end }
    end
    options[#options + 1] = {
        title = o.art == 'miete' and 'Mietvertrag kündigen' or ('An die Immobilienfirma verkaufen (%s)'):format(money(o.preis * Config.Kosten.stadtRueckkauf)),
        description = 'Möbel kommen in dein Möbellager. Vorher Schränke ausräumen – deren Inhalt geht sonst verloren!',
        icon = 'file-signature', onSelect = function()
            if lib.alertDialog({ header = o.art == 'miete' and 'Kündigen?' or 'An die Immobilienfirma verkaufen?', content = 'Das kann nicht rückgängig gemacht werden.', cancel = true, centered = true }) ~= 'confirm' then return end
            local ok, msg = lib.callback.await('ds_immo:server:kuendigen', false, id)
            notify(msg, ok and 'success' or 'error')
        end,
    }
    lib.registerContext({ id = 'ds_immo_verkauf', title = 'Verkaufen / Kündigen', menu = 'ds_immo_tuer', options = options })
    lib.showContext('ds_immo_verkauf')
end

local maklerBearbeiten -- forward

tuerMenue = function(id)
    local info = lib.callback.await('ds_immo:server:tuer', false, id)
    if not info then return end
    local o = info.objekt
    local hatInnen = o.vorlage ~= nil
    local options = {}
    local status = o.frei and ((o.preis > 0 and ('Kauf %s'):format(money(o.preis)) or '') .. (o.miete > 0 and ((o.preis > 0 and ' · ' or '') .. ('Miete %s/Woche'):format(money(o.miete))) or ''))
        or (info.besitzerName and ('Bewohnt von %s'):format(info.besitzerName) or 'Bewohnt')
    if o.frei then
        options[#options + 1] = { title = 'Exposé ansehen', description = status, icon = 'file-lines', onSelect = function() expose(info) end }
        if hatInnen then options[#options + 1] = { title = 'Besichtigen', icon = 'eye', onSelect = function() Betreten(id) end } end
        if o.preis > 0 then
            options[#options + 1] = { title = ('Kaufen – %s'):format(money(o.preis)), description = ('+ %s Grunderwerbsteuer, vom Konto'):format(money(info.kosten.grunderwerb)), icon = 'house-circle-check',
                disabled = info.meineAnzahl >= info.max, onSelect = function()
                    if lib.alertDialog({ header = 'Kaufvertrag', content = ('**%s** für **%s** + %s Grunderwerbsteuer kaufen?\n\nWöchentlich: Grundsteuer %s + Nebenkosten %s.'):format(o.name, money(o.preis),
                        money(info.kosten.grunderwerb), money(info.kosten.grundsteuer), money(info.kosten.nebenkosten)), cancel = true, centered = true, labels = { confirm = 'Unterschreiben' } }) ~= 'confirm' then return end
                    local ok, msg = lib.callback.await('ds_immo:server:kaufen', false, id, 'kauf')
                    notify(msg, ok and 'success' or 'error')
                end }
        end
        local fin = info.verwaltung and info.verwaltung.finanzierung
        if o.preis > 0 and fin then
            options[#options + 1] = { title = 'Kaufen mit Finanzierung', description = fin.moeglich and ('Hypothek der Staatsbank · ab %s Eigenkapital'):format(money(fin.minEigen)) or fin.grund,
                icon = 'building-columns', disabled = not fin.moeglich or info.meineAnzahl >= info.max, onSelect = function() ImmoFinanzieren(id, o, fin) end }
        end
        if o.miete > 0 then
            options[#options + 1] = { title = ('Mieten – %s/Woche'):format(money(o.miete)), description = ('+ %s Kaution'):format(money(info.kosten.kaution)), icon = 'file-contract',
                disabled = info.meineAnzahl >= info.max, onSelect = function()
                    if lib.alertDialog({ header = 'Mietvertrag', content = ('**%s** für **%s/Woche** + Nebenkosten %s mieten?\n\nKaution: %s (zurück bei Kündigung ohne Rückstand).'):format(o.name, money(o.miete),
                        money(info.kosten.nebenkosten), money(info.kosten.kaution)), cancel = true, centered = true, labels = { confirm = 'Unterschreiben' } }) ~= 'confirm' then return end
                    local ok, msg = lib.callback.await('ds_immo:server:kaufen', false, id, 'miete')
                    notify(msg, ok and 'success' or 'error')
                end }
        end
    else
        if hatInnen then
            options[#options + 1] = { title = 'Betreten', description = info.zugang and nil or 'Abgeschlossen', icon = 'door-open', disabled = not info.zugang, onSelect = function() Betreten(id) end }
        end
        if info.schluessel then
            options[#options + 1] = { title = o.abgeschlossen and 'Aufschließen' or 'Abschließen', icon = o.abgeschlossen and 'lock-open' or 'lock', onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:abschliessen', false, id)
                notify(msg, ok and 'success' or 'error')
            end }
        elseif hatInnen then
            options[#options + 1] = { title = 'Klingeln', icon = 'bell', onSelect = function()
                local ok, msg = lib.callback.await('ds_immo:server:klingeln', false, id)
                notify(msg or 'Niemand da.', ok and 'inform' or 'error')
            end }
            if o.abgeschlossen and #info.dietrich > 0 then
                options[#options + 1] = { title = 'Schloss knacken', description = 'Dietrich benutzen – Nachbarn oder eine Alarmanlage können die Polizei rufen', icon = 'user-secret',
                    onSelect = function() einbruch(id, info.dietrich) end }
            end
        end
        if info.besitzer or info.bewohner then
            options[#options + 1] = { title = 'Verwaltung', description = 'Kosten, Zähler, Internet, Licht, Vermietung, Hypothek', icon = 'file-invoice-dollar', arrow = true,
                onSelect = function() VerwaltungMenue(id, 'ds_immo_tuer') end }
        end
        if info.bewohner then
            options[#options + 1] = { title = 'Schlüssel verwalten', icon = 'key', onSelect = function() schluesselMenue(id) end }
        end
        if info.besitzer then
            if o.garten then options[#options + 1] = { title = 'Grundstück', description = 'Grenze, Tore, Objekte entfernen', icon = 'draw-polygon', arrow = true, onSelect = function() GrundstueckMenue(id, false) end } end
            options[#options + 1] = { title = o.art == 'miete' and 'Kündigen' or 'Verkaufen', icon = 'handshake', arrow = true, onSelect = function() verkaufenMenue(id, info) end }
        end
    end
    if ImmoTuerExtras then ImmoTuerExtras(id, info, options) end
    if info.makler then
        options[#options + 1] = { title = 'Makler: Objekt verwalten', description = ('#%d · %s'):format(o.id, typLabel(o.typ)), icon = 'briefcase', arrow = true, onSelect = function() maklerBearbeiten(id, info) end }
    end
    if o.adresse then table.insert(options, 1, { title = o.adresse, description = 'Postanschrift', icon = 'location-dot', disabled = true }) end
    lib.registerContext({ id = 'ds_immo_tuer', title = ('%s · %s'):format(o.name, typLabel(o.typ)), options = options })
    lib.showContext('ds_immo_tuer')
end

innenMenue = function()
    if not Drin then return end
    local o = Objekte[Drin.id]
    local options = {
        { title = 'Verlassen', icon = 'door-open', onSelect = function() Verlassen() end },
    }
    if o then
        options[#options + 1] = { title = o.licht == false and 'Licht einschalten' or 'Licht ausschalten', icon = 'lightbulb', disabled = o.stromAus,
            description = o.stromAus and 'Kein Strom – Stadtwerke haben gesperrt' or nil, onSelect = function() ImmoLicht(Drin.id) end }
    end
    if ImmoInnenExtras then ImmoInnenExtras(options, o) end
    if ImmoRolle(Drin.id) then
        options[#options + 1] = { title = 'Verwaltung', description = 'Kosten, Zähler, Internet, Vermietung', icon = 'file-invoice-dollar', arrow = true,
            onSelect = function() VerwaltungMenue(Drin.id, 'ds_immo_innen') end }
    end
    if Drin.einrichten then
        options[#options + 1] = { title = o and o.abgeschlossen and 'Aufschließen' or 'Abschließen', icon = 'lock', onSelect = function()
            local ok, msg = lib.callback.await('ds_immo:server:abschliessen', false, Drin.id)
            notify(msg, ok and 'success' or 'error')
        end }
        options[#options + 1] = { title = Drin.leer and 'Einrichten' or 'Deko & Kleinkram', description = Drin.leer and 'Möbel kaufen, aufstellen, verschieben – auch mit /einrichten'
                or 'Möblierte Wohnung: Bilder, Pflanzen, Lampen, Technik, Tresor', icon = 'couch',
            onSelect = function() if OeffneEinrichten then OeffneEinrichten('innen') end end }
    end
    if Drin.stile and Drin.besitzer then
        options[#options + 1] = { title = 'Innenarchitekt', description = Drin.stil and ('Umgestalten für %s'):format(money(Config.Innenarchitekt.preis)) or 'Stil wählen (erste Gestaltung kostenlos)',
            icon = 'palette', arrow = true, onSelect = function()
                local opts = {}
                for _, st in ipairs(Config.Stile) do
                    local aktiv = (Drin.stil or 'modern') == st.key
                    opts[#opts + 1] = { title = st.label, description = aktiv and 'Aktueller Stil' or nil, icon = aktiv and 'check' or 'paintbrush', disabled = aktiv and Drin.stil ~= nil,
                        onSelect = function()
                            local ok, msg = lib.callback.await('ds_immo:server:stilAendern', false, st.key)
                            notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
                        end }
                end
                lib.registerContext({ id = 'ds_immo_stil', title = 'Innenarchitekt', menu = 'ds_immo_innen', options = opts })
                lib.showContext('ds_immo_stil')
            end }
    end
    lib.registerContext({ id = 'ds_immo_innen', title = Drin.name, options = options })
    lib.showContext('ds_immo_innen')
end

---------------------------------------------------------------------------
-- Klingel & Angebote
---------------------------------------------------------------------------

RegisterNetEvent('ds_immo:client:klingel', function(id, besucher, name, ton)
    ImmoKlingelton(ton)
    CreateThread(function()
        if lib.alertDialog({ header = 'Es klingelt', content = ('**%s** steht vor der Tür.'):format(name), cancel = true, centered = true,
            labels = { confirm = 'Tür öffnen', cancel = 'Ignorieren' } }) == 'confirm' then
            lib.callback.await('ds_immo:server:einlassen', false, id, besucher)
        end
    end)
end)

RegisterNetEvent('ds_immo:client:angebot', function(a)
    CreateThread(function()
        local antwort = lib.alertDialog({ header = 'Immobilien-Angebot', content = a.text .. '\n\nBezahlt wird vom Bankkonto.', cancel = true, centered = true,
            labels = { confirm = 'Annehmen', cancel = 'Ablehnen' } }) == 'confirm'
        local ok, msg = lib.callback.await('ds_immo:server:angebotAntwort', false, a.id, antwort)
        if msg then notify(msg, ok and 'success' or 'error') end
    end)
end)

---------------------------------------------------------------------------
-- Makler (Job Immobilien im Dienst) und Admin
---------------------------------------------------------------------------

local function vorlagenOptionen(typ)
    local list = {}
    for key, v in pairs(Config.Vorlagen) do
        local da = (not v.dlc or IsDlcPresent(joaat(v.dlc))) and (not v.shell or IsModelInCdimage(joaat(v.shell)))
        if (not typ or v.typ == typ) and da then list[#list + 1] = { value = key, label = ('%s (%s)'):format(v.label, (v.shell and not v.moebliert) and 'leer' or 'möbliert') } end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

local function typOptionen()
    local list = {}
    for key, t in pairs(Config.Typen) do list[#list + 1] = { value = key, label = t.label } end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

local function anlegen()
    local t = lib.inputDialog('Neues Objekt (Tür = deine Position)', {
        { type = 'select', label = 'Typ', options = typOptionen(), required = true },
    })
    if not t then return end
    local typ = t[1]
    local felder = {
        { type = 'input', label = 'Name / Adresse', placeholder = 'z. B. Eclipse Towers, Apt 12', required = true },
        { type = 'number', label = 'Kaufpreis ($, 0 = nicht zu kaufen)', default = 0, min = 0 },
        { type = 'number', label = 'Miete pro Woche ($, 0 = nicht zu mieten)', default = 0, min = 0 },
    }
    if typ ~= 'garage' then
        table.insert(felder, 2, { type = 'select', label = 'Innenraum', options = vorlagenOptionen(typ ~= 'villa' and typ ~= 'haus' and typ or nil), required = true, searchable = true })
    end
    local d = lib.inputDialog(('Neues Objekt: %s'):format(typLabel(typ)), felder)
    if not d then return end
    local data = typ == 'garage' and { typ = typ, name = d[1], preis = d[2], miete = d[3] } or { typ = typ, name = d[1], vorlage = d[2], preis = d[3], miete = d[4] }
    local ok, msg = lib.callback.await('ds_immo:server:anlegen', false, data)
    notify(msg, ok and 'success' or 'error')
end

local function bearbeiten(id, feld, wert)
    local ok, msg = lib.callback.await('ds_immo:server:bearbeiten', false, id, feld, wert)
    notify(msg, ok and 'success' or 'error')
end

---Platzierungsmodus: frei hinlaufen/-fahren, [E] setzt den Punkt an der eigenen Position, [Rücktaste] bricht ab
local platzieren = false
local function punktSetzen(id, feld, text, wert)
    if platzieren then return end
    platzieren = true
    lib.showTextUI(('%s  \n[E] Hier setzen · [Rücktaste] Abbrechen'):format(text), { icon = 'location-crosshairs' })
    CreateThread(function()
        local ende = GetGameTimer() + 300000
        while platzieren and GetGameTimer() < ende do
            local c = GetEntityCoords(cache.vehicle or cache.ped)
            DrawMarker(1, c.x, c.y, c.z - (cache.vehicle and 0.6 or 1.0), 0, 0, 0, 0, 0, 0, 1.6, 1.6, 0.4, 10, 132, 255, 140, false, false, 2, false, nil, nil, false)
            DisableControlAction(0, 177, true)
            if IsControlJustPressed(0, 38) then
                platzieren = false
                lib.hideTextUI()
                bearbeiten(id, feld, wert)
                return
            elseif IsDisabledControlJustPressed(0, 177) then
                break
            end
            Wait(0)
        end
        platzieren = false
        lib.hideTextUI()
        notify('Abgebrochen.', 'inform')
    end)
end

maklerBearbeiten = function(id, info)
    local o = info.objekt
    local options = {}
    if o.frei then
        options[#options + 1] = { title = 'Angebot an Kunden', description = 'Kauf oder Miete, ±20 % vom Listenpreis; Courtage 3 % ans Firmenkonto', icon = 'handshake', onSelect = function()
            local leute = naheSpieler(8.0)
            if #leute == 0 then return notify('Kein Kunde in der Nähe.', 'error') end
            local arten = {}
            if o.preis > 0 then arten[#arten + 1] = { value = 'kauf', label = ('Kauf (Liste %s)'):format(money(o.preis)) } end
            if o.miete > 0 then arten[#arten + 1] = { value = 'miete', label = ('Miete (Liste %s/Woche)'):format(money(o.miete)) } end
            if #arten == 0 then return notify('Erst Kaufpreis oder Miete festlegen.', 'error') end
            local input = lib.inputDialog('Angebot', {
                { type = 'select', label = 'Kunde', options = leute, required = true },
                { type = 'select', label = 'Art', options = arten, required = true, default = arten[1].value },
                { type = 'number', label = 'Preis ($)', required = true, default = o.preis > 0 and o.preis or o.miete },
            })
            if not input then return end
            local ok, msg = lib.callback.await('ds_immo:server:maklerAngebot', false, id, tonumber(input[1]), input[2], input[3])
            notify(msg, ok and 'success' or 'error')
        end }
    end
    local function zahl(titel, feld, aktuell)
        return { title = titel, description = money(aktuell), icon = 'dollar-sign', onSelect = function()
            local input = lib.inputDialog(titel, { { type = 'number', label = 'Betrag ($)', default = aktuell, min = 0, required = true } })
            if input then bearbeiten(id, feld, input[1]) end
        end }
    end
    options[#options + 1] = zahl('Kaufpreis ändern', 'preis', o.preis)
    options[#options + 1] = zahl('Wochenmiete ändern', 'miete', o.miete)
    options[#options + 1] = { title = 'Name ändern', description = o.name, icon = 'pen', onSelect = function()
        local input = lib.inputDialog('Name / Adresse', { { type = 'input', label = 'Name', default = o.name, required = true } })
        if input then bearbeiten(id, 'name', input[1]) end
    end }
    options[#options + 1] = { title = 'Tür verlegen', description = 'Hingehen und mit [E] setzen', icon = 'door-closed', onSelect = function()
        punktSetzen(id, 'tuer', 'Neue Tür: zur Eingangstür gehen')
    end }
    options[#options + 1] = { title = o.garage and 'Garagen-Zugang verlegen' or 'Garage hinzufügen', description = 'Zum Garagentor gehen oder fahren und mit [E] setzen', icon = 'warehouse', onSelect = function()
        punktSetzen(id, 'garage', 'Garagen-Zugang: zum Garagentor gehen oder fahren')
    end }
    options[#options + 1] = { title = 'Stellplätze', description = o.garage and ('%d Fahrzeuge'):format(o.stellplaetze or 1) or 'Erst Garage setzen', icon = 'square-parking', disabled = not o.garage, onSelect = function()
        local input = lib.inputDialog('Stellplätze', { { type = 'number', label = 'Anzahl Fahrzeuge', default = o.stellplaetze or 1, min = 1, max = 20, required = true } })
        if input then bearbeiten(id, 'stellplaetze', input[1]) end
    end }
    options[#options + 1] = { title = 'Ausparkplatz setzen', description = 'Mit einem Fahrzeug hinfahren (Position + Richtung) und [E]', icon = 'car', disabled = not o.garage, onSelect = function()
        punktSetzen(id, 'garagenSpawn', 'Ausparkplatz: mit dem Fahrzeug in Fahrtrichtung hinstellen')
    end }
    options[#options + 1] = { title = o.schild and 'Verkaufsschild versetzen' or 'Verkaufsschild aufstellen', description = 'Steht, solange das Objekt frei ist – hingehen, in Blickrichtung Straße stellen und [E]',
        icon = 'sign-hanging', onSelect = function() punktSetzen(id, 'schild', 'Verkaufsschild: an die Straße stellen, Blick zur Straße') end }
    if o.schild then options[#options + 1] = { title = 'Verkaufsschild entfernen', icon = 'trash', onSelect = function() bearbeiten(id, 'schildEntfernen') end } end
    if o.typ ~= 'garage' then
        options[#options + 1] = { title = 'Grundstück', description = o.garten and 'Grenze, Tore, Objekte' or 'Grundstücksgrenze ziehen (Ecke für Ecke)', icon = 'draw-polygon', arrow = true,
            onSelect = function() GrundstueckMenue(id, true) end }
        if o.garage then options[#options + 1] = { title = 'Garage entfernen', icon = 'trash', onSelect = function() bearbeiten(id, 'garageEntfernen') end } end
    end
    if ImmoMaklerExtras then ImmoMaklerExtras(id, o, options) end
    if o.frei then
        options[#options + 1] = { title = 'Objekt löschen', icon = 'trash', onSelect = function()
            if lib.alertDialog({ header = 'Objekt löschen?', content = o.name, cancel = true, centered = true }) ~= 'confirm' then return end
            local ok, msg = lib.callback.await('ds_immo:server:loeschen', false, id)
            notify(msg, ok and 'success' or 'error')
        end }
    end
    lib.registerContext({ id = 'ds_immo_makler_obj', title = ('Verwalten: %s'):format(o.name), menu = 'ds_immo_tuer', options = options })
    lib.showContext('ds_immo_makler_obj')
end

local function maklerMenue()
    local list = lib.callback.await('ds_immo:server:maklerListe', false)
    if not list then return notify('Nur Makler im Dienst.', 'error') end
    local options = {
        { title = 'Neues Objekt hier anlegen', description = 'Deine Position wird die Haustür', icon = 'plus', onSelect = anlegen },
        { title = 'Agentur-Übersicht', description = 'Abschlüsse, Provision, Verkaufsaufträge (auch /agentur)', icon = 'building', onSelect = function() CreateThread(AgenturMenue) end },
    }
    for _, o in ipairs(list) do
        options[#options + 1] = {
            title = ('#%d %s'):format(o.id, o.name),
            description = ('%s · %s%s%s%s'):format(typLabel(o.typ), o.frei and 'frei' or (('%s: %s'):format(o.art == 'miete' and 'vermietet' or 'verkauft', o.besitzer or '?')),
                o.preis > 0 and (' · ' .. money(o.preis)) or '', o.miete > 0 and (' · ' .. money(o.miete) .. '/Wo.') or '', o.adresse and ('\n' .. o.adresse) or ''),
            icon = o.frei and 'house' or 'house-user',
            onSelect = function()
                SetNewWaypoint(o.tuer.x, o.tuer.y)
                notify('Route zur Tür gesetzt. Vor Ort über die Tür verwalten.')
            end,
        }
    end
    lib.registerContext({ id = 'ds_immo_makler', title = 'Makler: Objekte', options = options })
    lib.showContext('ds_immo_makler')
end

local function radialAktualisieren()
    if istMakler() then
        lib.addRadialItem({ id = 'ds_immo_makler', label = 'Immobilien', icon = 'building', onSelect = function() CreateThread(maklerMenue) end })
    else
        lib.removeRadialItem('ds_immo_makler')
    end
end
RegisterNetEvent('QBCore:Client:OnJobUpdate', function() SetTimeout(500, radialAktualisieren) end)
RegisterNetEvent('QBCore:Client:SetDuty', function() SetTimeout(500, radialAktualisieren) end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(1500, radialAktualisieren) end)
CreateThread(function() Wait(2500) radialAktualisieren() end)

RegisterCommand('immo', function() CreateThread(maklerMenue) end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    lib.removeRadialItem('ds_immo_makler')
    lib.removeRadialItem('ds_immo_meine')
    lib.hideTextUI()
    for _, b in pairs(blips) do RemoveBlip(b) end
end)
