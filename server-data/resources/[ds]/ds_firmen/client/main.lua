-- Firmen in Spielerhand: Punkte am Standort, Büro (Verwaltung), Kasse, Herstellung, Gewerbeamt, Team-Menü

local standorte = {} -- [id] = öffentliche Daten
local meine = nil    -- { firma, name, typ, standort, inhaber, rang, rechte, dienst }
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

local function meinStandort(s) return meine ~= nil and meine.standort == s.id end
local function darf(key) return meine ~= nil and (meine.inhaber or (meine.rechte and meine.rechte[key])) end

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

local function einkaufen(firmaId)
    exports.ox_inventory:openInventory('shop', { type = ('firma_%d'):format(firmaId), id = 1 })
end

RegisterNetEvent('ds_firmen:client:laden', function(firmaId)
    if GetInvokingResource() then return end
    einkaufen(firmaId)
end)

local function kassieren()
    local leute = naheSpieler(4.0)
    if #leute == 0 then return notify('Kein Kunde vor dir.', 'error') end
    local input = lib.inputDialog('Kassieren', {
        { type = 'select', label = 'Kunde', options = leute, required = true, default = leute[1].value },
        { type = 'number', label = 'Betrag ($)', min = 1, max = 100000, required = true },
        { type = 'input', label = 'Wofür', placeholder = 'z. B. 2x Burger, 1x eCola', required = true },
    })
    if not input then return end
    antwort(call('kassieren', meine.firma, input[1], input[2], input[3]))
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
                local ok, dauer, schritte = call('herstellenStart', meine.firma, i, input[1])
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
-- Büro: Verwaltung
---------------------------------------------------------------------------

local verwaltung -- forward

local function rangDialog(v, index)
    local r = index and v.raenge[index] or { name = '', lohn = 0, rechte = {} }
    local felder = {
        { type = 'input', label = 'Bezeichnung', default = r.name, required = true },
        { type = 'number', label = ('Lohn je %d Min. im Dienst ($, vom Firmenkonto)'):format(Config.Lohn.intervallMin), default = r.lohn, min = 0, max = 1000 },
    }
    for _, re in ipairs(v.rechteDef) do felder[#felder + 1] = { type = 'checkbox', label = re.label, checked = r.rechte and r.rechte[re.key] == true } end
    local input = lib.inputDialog(index and 'Rang bearbeiten' or 'Neuer Rang', felder)
    if not input then return end
    local rechte = {}
    for i, re in ipairs(v.rechteDef) do rechte[re.key] = input[i + 2] == true end
    antwort(call('rang', v.id, index, { name = input[1], lohn = input[2], rechte = rechte }))
end

local function raengeMenue(v)
    local options = {}
    for i, r in ipairs(v.raenge) do
        local rechte = {}
        for _, re in ipairs(v.rechteDef) do if r.rechte and r.rechte[re.key] then rechte[#rechte + 1] = re.label end end
        options[#options + 1] = { title = ('%d. %s'):format(i, r.name), description = ('%s je %d Min. · %s'):format(money(r.lohn), Config.Lohn.intervallMin, #rechte > 0 and table.concat(rechte, ', ') or 'keine Rechte'),
            icon = 'id-badge', arrow = true, onSelect = function()
                lib.registerContext({ id = 'ds_firma_rang', title = r.name, menu = 'ds_firma_raenge', options = {
                    { title = 'Bearbeiten', icon = 'pen', onSelect = function() rangDialog(v, i) end },
                    { title = 'Löschen', icon = 'trash', onSelect = function() antwort(call('rang', v.id, i, { loeschen = true })) end },
                } })
                lib.showContext('ds_firma_rang')
            end }
    end
    options[#options + 1] = { title = 'Neuer Rang', icon = 'plus', onSelect = function() rangDialog(v) end }
    lib.registerContext({ id = 'ds_firma_raenge', title = 'Ränge & Löhne', menu = 'ds_firma_verwaltung', options = options })
    lib.showContext('ds_firma_raenge')
end

local function personalMenue(v)
    local options = {}
    if v.rechte.personal then
        options[#options + 1] = { title = 'Mitarbeiter einstellen', description = 'Person muss neben dir stehen', icon = 'user-plus', onSelect = function()
            local leute = naheSpieler(5.0)
            if #leute == 0 then return notify('Niemand in der Nähe.', 'error') end
            local input = lib.inputDialog('Einstellen', { { type = 'select', label = 'Person', options = leute, required = true, default = leute[1].value } })
            if input then antwort(call('einstellen', v.id, input[1])) end
        end }
    end
    for _, m in ipairs(v.mitglieder) do
        options[#options + 1] = {
            title = m.name, description = ('%s%s'):format(m.rangName, m.online and (m.dienst and ' · im Dienst' or ' · online') or ''),
            icon = m.dienst and 'user-check' or 'user', disabled = not v.rechte.personal, arrow = v.rechte.personal,
            onSelect = function()
                local raenge = {}
                for i, r in ipairs(v.raenge) do raenge[#raenge + 1] = { value = i, label = r.name } end
                lib.registerContext({ id = 'ds_firma_mitglied', title = m.name, menu = 'ds_firma_personal', options = {
                    { title = 'Rang ändern', icon = 'arrow-up-wide-short', onSelect = function()
                        local input = lib.inputDialog('Rang', { { type = 'select', label = 'Neuer Rang', options = raenge, default = m.rang, required = true } })
                        if input then antwort(call('rangSetzen', v.id, m.cid, input[1])) end
                    end },
                    { title = 'Entlassen', icon = 'user-minus', onSelect = function()
                        if lib.alertDialog({ header = 'Entlassen', content = ('%s wirklich entlassen?'):format(m.name), cancel = true, centered = true }) == 'confirm' then
                            antwort(call('entlassen', v.id, m.cid))
                        end
                    end },
                } })
                lib.showContext('ds_firma_mitglied')
            end,
        }
    end
    if #options == 0 then options[1] = { title = 'Noch kein Personal', disabled = true } end
    lib.registerContext({ id = 'ds_firma_personal', title = 'Personal', menu = 'ds_firma_verwaltung', options = options })
    lib.showContext('ds_firma_personal')
end

local function preiseMenue(v)
    local options = {}
    for _, r in ipairs(v.regal) do
        options[#options + 1] = { title = r.label, description = ('%d im Regal · %s'):format(r.anzahl, r.preis and money(r.preis) or 'kein Preis – wird nicht verkauft'),
            icon = 'tag', onSelect = function()
                local input = lib.inputDialog(('Preis: %s'):format(r.label), { { type = 'number', label = 'Preis je Stück ($, 0 = nicht verkaufen)', default = r.preis or 0, min = 0 } })
                if input then antwort(call('preis', v.id, r.item, input[1])) end
            end }
    end
    if #options == 0 then options[1] = { title = 'Das Regal ist leer', description = 'Ware aus dem Lager ins Regal am Tresen legen', disabled = true } end
    lib.registerContext({ id = 'ds_firma_preise', title = 'Preise (Regal)', menu = 'ds_firma_verwaltung', options = options })
    lib.showContext('ds_firma_preise')
end

local function bestellMenue(v)
    local k = lib.callback.await('ds_firmen:server:katalog', false, v.id)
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
                    antwort(call('bestellen', v.id, e.index, input[1]))
                end
            end }
    end
    lib.registerContext({ id = 'ds_firma_bestellen', title = 'Großhandel (Lieferung ins Lager)', menu = 'ds_firma_verwaltung', options = options })
    lib.showContext('ds_firma_bestellen')
end

local function verkaufMenue(v)
    lib.registerContext({ id = 'ds_firma_verkauf', title = 'Firma verkaufen', menu = 'ds_firma_verwaltung', options = {
        { title = 'An eine Person verkaufen', description = 'Mit Konto, Lager und Personal – Käufer steht neben dir', icon = 'handshake', onSelect = function()
            local leute = naheSpieler(5.0)
            if #leute == 0 then return notify('Niemand in der Nähe.', 'error') end
            local input = lib.inputDialog('Verkaufen', { { type = 'select', label = 'Käufer', options = leute, required = true, default = leute[1].value },
                { type = 'number', label = 'Preis ($)', min = 1, required = true } })
            if input then antwort(call('verkaufenAn', v.id, input[1], input[2])) end
        end },
        { title = 'An die Stadt zurückgeben', description = ('%s Rückkauf + Restguthaben des Firmenkontos; Lager und Regal werden geräumt, Personal entlassen'):format(money(v.rueckkauf)),
            icon = 'building-columns', onSelect = function()
                if lib.alertDialog({ header = 'Wirklich aufgeben?', content = ('„%s“ an die Stadt zurückgeben? Das lässt sich nicht rückgängig machen.'):format(v.name), cancel = true, centered = true }) == 'confirm' then
                    antwort(call('verkaufenStadt', v.id))
                end
            end },
    } })
    lib.showContext('ds_firma_verkauf')
end

verwaltung = function()
    if not meine then return end
    local v = lib.callback.await('ds_firmen:server:verwaltung', false, meine.firma)
    if not v then return end
    local naechste = v.faelligText
    local options = {
        { title = v.name, description = ('%s · %s\nInhaber: %s · Du: %s'):format(v.typLabel, v.standort or '?', v.inhaber, v.rang), icon = 'building', disabled = true },
        { title = ('Firmenkonto: %s'):format(money(v.konto)), description = ('Pacht %s/Woche, nächste am %s%s\nEinzahlen/Abheben in der Bank (Konto „%s“)'):format(money(v.pacht), naechste,
            v.rueckstand > 0 and (' · %d Wochen offen!'):format(v.rueckstand) or '', v.name), icon = 'wallet', disabled = true },
        { title = v.dienst and 'Dienst beenden' or 'Dienst beginnen', icon = v.dienst and 'user-xmark' or 'user-clock', onSelect = function() antwort(call('dienst', v.id)) end },
    }
    if v.regalTyp and v.rechte.preise then
        options[#options + 1] = { title = v.offen and 'Laden schließen' or 'Laden öffnen', description = v.offen and 'Kunden können gerade am Tresen einkaufen' or 'Geschlossen – niemand kann einkaufen',
            icon = v.offen and 'door-closed' or 'door-open', onSelect = function() antwort(call('oeffnen', v.id, not v.offen)) end }
        options[#options + 1] = { title = 'Preise festlegen', icon = 'tags', arrow = true, onSelect = function() preiseMenue(v) end }
    end
    if v.rechte.einkauf then options[#options + 1] = { title = 'Ware bestellen (Großhandel)', icon = 'truck', arrow = true, onSelect = function() bestellMenue(v) end } end
    options[#options + 1] = { title = ('Personal (%d)'):format(#v.mitglieder), icon = 'users', arrow = true, onSelect = function() personalMenue(v) end }
    if v.ichInhaber then
        options[#options + 1] = { title = 'Ränge & Löhne', icon = 'id-badge', arrow = true, onSelect = function() raengeMenue(v) end }
        options[#options + 1] = { title = 'Firma verkaufen / aufgeben', icon = 'handshake', arrow = true, onSelect = function() verkaufMenue(v) end }
    else
        options[#options + 1] = { title = 'Kündigen', icon = 'right-from-bracket', onSelect = function()
            if lib.alertDialog({ header = 'Kündigen', content = ('Bei „%s“ kündigen?'):format(v.name), cancel = true, centered = true }) == 'confirm' then
                antwort(call('entlassen', v.id, exports.qbx_core:GetPlayerData().citizenid))
            end
        end }
    end
    lib.registerContext({ id = 'ds_firma_verwaltung', title = 'Büro', options = options })
    lib.showContext('ds_firma_verwaltung')
end

RegisterCommand('firma', function()
    if not meine then return notify('Du gehörst zu keiner Firma. Firmen gibt es im Gewerbeamt (Rathaus).', 'inform') end
    local s = standorte[meine.standort]
    if s and s.punkte.buero and #(GetEntityCoords(cache.ped) - v3(s.punkte.buero)) > 30.0 then
        return notify('Die Verwaltung ist im Büro deiner Firma.', 'inform')
    end
    verwaltung()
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
        punktErstellen(liste, v3(p.theke), ('Einkaufen: %s'):format(s.firmaName or s.name), 'basket-shopping', function() einkaufen(s.firma) end,
            function() return not meinStandort(s) end)
    end
    if p.theke then
        punktErstellen(liste, v3(p.theke), 'Tresen (Personal)', 'cash-register', function()
            local options = {}
            if darf('kasse') then options[#options + 1] = { title = 'Kassieren', description = meine.dienst and nil or 'Nur im Dienst', disabled = not meine.dienst, icon = 'cash-register', onSelect = kassieren } end
            if t.regal and darf('lager') then options[#options + 1] = { title = 'Regal einräumen', icon = 'boxes-stacked', onSelect = function() antwort(call('lagerOeffnen', s.firma, 'regal')) end } end
            if t.regal then options[#options + 1] = { title = 'Selbst einkaufen', icon = 'basket-shopping', onSelect = function() einkaufen(s.firma) end } end
            if #options == 0 then options[1] = { title = 'Keine Rechte am Tresen', disabled = true } end
            lib.registerContext({ id = 'ds_firma_tresen', title = s.firmaName or s.name, options = options })
            lib.showContext('ds_firma_tresen')
        end, mitglied, s.shop ~= nil)
    end
    if p.lager then
        punktErstellen(liste, v3(p.lager), 'Lager', 'warehouse', function() antwort(call('lagerOeffnen', s.firma, 'lager')) end,
            function() return meinStandort(s) and darf('lager') end, s.shop ~= nil)
    end
    if p.buero then
        punktErstellen(liste, v3(p.buero), 'Büro', 'briefcase', verwaltung, mitglied, s.shop ~= nil)
    end
    if p.station and t.station then
        punktErstellen(liste, v3(p.station), t.station, 'utensils', function()
            if not meine.dienst then return notify('Erst den Dienst beginnen (Büro).', 'error') end
            herstellen(s)
        end, function() return meinStandort(s) and darf('produktion') end)
    end
    punkte[s.id] = liste
end

local function alleSetzen() for _, s in pairs(standorte) do punkteSetzen(s) end end

RegisterNetEvent('ds_firmen:client:standort', function(s)
    if GetInvokingResource() then return end
    standorte[s.id] = s
    punkteSetzen(s)
end)

RegisterNetEvent('ds_firmen:client:standortWeg', function(id)
    if GetInvokingResource() then return end
    punkteEntfernen(id)
    if blips[id] then RemoveBlip(blips[id]) blips[id] = nil end
    standorte[id] = nil
end)

RegisterNetEvent('ds_firmen:client:meine', function(d)
    if GetInvokingResource() then return end
    meine = d
end)

local function laden()
    local d = lib.callback.await('ds_firmen:server:daten', false)
    if not d then return end
    for id in pairs(standorte) do punkteEntfernen(id) end
    standorte = {}
    for _, s in ipairs(d.standorte) do standorte[s.id] = s end
    meine = d.meine
    alleSetzen()
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() CreateThread(laden) end)
AddEventHandler('onClientResourceStart', function(res)
    if res == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then CreateThread(laden) end
end)

---------------------------------------------------------------------------
-- Gewerbeamt (NPC im Rathaus)
---------------------------------------------------------------------------

local function gewerbeamt()
    local d = lib.callback.await('ds_firmen:server:gewerbeamt', false)
    if not d then return end
    local options = {}
    if d.meine then
        options[#options + 1] = { title = ('Deine Firma: %s'):format(d.meine.name), description = d.meine.inhaber and 'Verkauf/Aufgabe im Büro deiner Firma' or ('Du arbeitest dort als %s'):format(d.meine.rang or '?'), icon = 'building', disabled = true }
    end
    for _, s in ipairs(d.frei) do
        options[#options + 1] = {
            title = s.name, description = ('%s · Kaufpreis %s · Pacht %s/Woche'):format(s.typLabel, money(s.preis), money(s.pacht)), icon = 'store', arrow = true,
            onSelect = function()
                lib.registerContext({ id = 'ds_firma_standort', title = s.name, menu = 'ds_firma_gewerbeamt', options = {
                    { title = 'Auf der Karte markieren', icon = 'location-dot', onSelect = function()
                        if s.coords then SetNewWaypoint(s.coords.x, s.coords.y) notify('Wegpunkt gesetzt.', 'success') end
                    end },
                    { title = 'Gewerbe anmelden und kaufen', description = ('%s + %s Gewerbeanmeldung (Bank, sonst bar)'):format(money(s.preis), money(Config.Gewerbeanmeldung)),
                        icon = 'file-signature', disabled = d.meine ~= nil, onSelect = function()
                            local input = lib.inputDialog('Gewerbeanmeldung', { { type = 'input', label = 'Firmenname', placeholder = 'z. B. Müllers Imbiss', required = true, min = 3, max = 60 } })
                            if not input then return end
                            antwort(call('kaufen', s.id, input[1]))
                        end },
                } })
                lib.showContext('ds_firma_standort')
            end,
        }
    end
    if #d.frei == 0 then options[#options + 1] = { title = 'Zurzeit sind alle Standorte vergeben', disabled = true } end
    lib.registerContext({ id = 'ds_firma_gewerbeamt', title = 'Gewerbeamt – freie Standorte', options = options })
    lib.showContext('ds_firma_gewerbeamt')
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
            exports.ox_target:addLocalEntity(gw.ped, { { name = 'ds_firma_gewerbeamt', icon = 'fa-solid fa-file-signature', label = 'Gewerbeamt', distance = 3.0, onSelect = function() CreateThread(gewerbeamt) end } })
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
            if show and not gw.shown then lib.showTextUI('[E] Gewerbeamt', { icon = 'file-signature' }) gw.shown = true end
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

local function adminStandort(s, d)
    local options = {}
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
    local ziel = s.punkte.theke or s.punkte.buero
    if ziel then options[#options + 1] = { title = 'Hinfahren (Wegpunkt)', icon = 'location-dot', onSelect = function() SetNewWaypoint(ziel.x, ziel.y) end } end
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
        { title = 'Neuen Standort hier anlegen', description = 'Alle Punkte werden auf deine Position gesetzt – danach einzeln verschieben', icon = 'plus', onSelect = function()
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
    for _, s in ipairs(d.standorte) do
        options[#options + 1] = { title = s.name, description = ('%s · %s'):format(s.typLabel, s.firma and ('Firma: ' .. (s.firmaName or '?')) or 'frei'),
            icon = s.firma and 'building' or 'building-circle-exclamation', arrow = true, onSelect = function() adminStandort(standorte[s.id] or s, d) end }
    end
    lib.registerContext({ id = 'ds_firma_admin', title = 'Firmen-Standorte (Team)', options = options })
    lib.showContext('ds_firma_admin')
end

RegisterCommand('firmenadmin', function() adminMenue() end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(punkte) do punkteEntfernen(id) end
    for _, b in pairs(blips) do RemoveBlip(b) end
    if gw.ped and DoesEntityExist(gw.ped) then DeleteEntity(gw.ped) end
    if gw.shown then lib.hideTextUI() end
end)
