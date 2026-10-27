-- Phase 7 (Client): Ziele laufender Kundenaufträge (Blip, Markierung, [E]), Depot (/anteile), Kreditanträge fürs Team (/kredite).

local ziele = {}  -- [auftragId] = { daten, blip, punkt }
local function notify(msg, kind) lib.notify({ title = 'Kundenauftrag', description = msg, type = kind or 'inform', duration = 8000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local ANIM = {
    arbeit = { dict = 'amb@world_human_clipboard@male@idle_a', clip = 'idle_c' },
    werkzeug = { dict = 'mini@repair', clip = 'fixing_a_player' },
}

local function ausfuehren(a)
    if a.typ == 'arbeit' then
        local ok, dauer = lib.callback.await('ds_firmen:server:npcArbeit', false, a.id)
        if not ok then return notify(dauer or 'Nicht möglich.', 'error') end
        local anim = a.text:find('braucht') and ANIM.werkzeug or ANIM.arbeit
        local fertig = lib.progressBar({ duration = (tonumber(dauer) or 30) * 1000, label = a.titel .. ' …', canCancel = true,
            disable = { move = true, car = true, combat = true }, anim = { dict = anim.dict, clip = anim.clip, flag = 1 } })
        if not fertig then return notify('Abgebrochen – noch einmal ansetzen.', 'inform') end
    end
    local ok, msg = lib.callback.await('ds_firmen:server:npcSchritt', false, a.id)
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
end

local function entfernen(id)
    local z = ziele[id]
    if not z then return end
    if z.blip then RemoveBlip(z.blip) end
    if z.punkt then z.punkt:remove() end
    if z.shown then lib.hideTextUI() end
    ziele[id] = nil
end

local TEXT = { abholen = 'Ware abholen', liefern = 'Übergeben', arbeit = 'Arbeit beginnen' }

local function setzen(liste)
    local neu = {}
    for _, a in ipairs(liste or {}) do neu[a.id] = a end
    for id, z in pairs(ziele) do
        local a = neu[id]
        if not a or a.schritt ~= z.daten.schritt then entfernen(id) end
    end
    local erster = true
    for _, a in ipairs(liste or {}) do
        if not ziele[a.id] then
            local c = vec3(a.ort.x, a.ort.y, a.ort.z)
            local blip = AddBlipForCoord(c.x, c.y, c.z)
            SetBlipSprite(blip, a.typ == 'abholen' and 478 or (a.typ == 'arbeit' and 566 or 501))
            SetBlipColour(blip, 47)
            SetBlipScale(blip, 0.85)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(('Kundenauftrag #%d'):format(a.id))
            EndTextCommandSetBlipName(blip)
            if erster then SetBlipRoute(blip, true) SetBlipRouteColour(blip, 47) end
            local z = { daten = a, blip = blip, shown = false }
            z.punkt = lib.points.new({
                coords = c, distance = 25.0,
                nearby = function(self)
                    DrawMarker(1, c.x, c.y, c.z - 1.0, 0, 0, 0, 0, 0, 0, 2.0, 2.0, 0.6, 255, 122, 69, 120, false, false, 2, false, nil, nil, false)
                    local nah = self.currentDistance < 2.5 and not cache.vehicle
                    if nah and not z.shown then lib.showTextUI(('[E] %s – #%d'):format(TEXT[a.typ] or 'Erledigen', a.id), { icon = 'clipboard-check' }) z.shown = true end
                    if not nah and z.shown then lib.hideTextUI() z.shown = false end
                    if nah and IsControlJustReleased(0, 38) then CreateThread(function() ausfuehren(a) end) end
                end,
                onExit = function() if z.shown then lib.hideTextUI() z.shown = false end end,
            })
            ziele[a.id] = z
        end
        erster = false
    end
end

RegisterNetEvent('ds_firmen:client:npc', function(liste)
    if GetInvokingResource() then return end
    setzen(liste)
end)

local function laden() setzen(lib.callback.await('ds_firmen:server:npcMeine', false) or {}) end
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(3000, laden) end)
CreateThread(function() Wait(3000) if LocalPlayer.state.isLoggedIn then laden() end end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(ziele) do entfernen(id) end
end)

---------------------------------------------------------------------------
-- Depot: Anteile an Firmen (auch ohne Mitgliedschaft) – ansehen und an Personen in der Nähe verkaufen
---------------------------------------------------------------------------

local function verkaufen(d)
    local leute = {}
    for _, p in ipairs(lib.getNearbyPlayers(GetEntityCoords(cache.ped), 4.0, false)) do
        leute[#leute + 1] = { value = GetPlayerServerId(p.id), label = ('Person %d (%.1f m)'):format(GetPlayerServerId(p.id), #(p.coords - GetEntityCoords(cache.ped))) }
    end
    if #leute == 0 then return lib.notify({ title = 'Depot', description = 'Niemand neben dir.', type = 'error' }) end
    local input = lib.inputDialog(('Anteile an „%s“ verkaufen'):format(d.name), {
        { type = 'select', label = 'Käufer', options = leute, required = true, default = leute[1].value },
        { type = 'number', label = ('Anzahl (du hast %d)'):format(d.anteile), min = 1, max = d.anteile, required = true, default = 1 },
        { type = 'number', label = 'Preis gesamt ($)', min = 0, max = 10000000, required = true },
    })
    if not input then return end
    local ok, msg = lib.callback.await('ds_firmen:server:anteilVerkaufen', false, d.firma, input[1], input[2], input[3])
    lib.notify({ title = 'Depot', description = msg or 'Nicht möglich.', type = ok and 'success' or 'error' })
end

RegisterCommand('anteile', function()
    local depot = lib.callback.await('ds_firmen:server:depot', false) or {}
    local options = {}
    for _, d in ipairs(depot) do
        options[#options + 1] = { title = d.name, icon = 'chart-pie', description = ('%d Anteile (%d %%)%s · %d Anteilseigner'):format(d.anteile, d.anteile, d.inhaber and ' · Inhaber/in' or '', d.halter),
            onSelect = function() verkaufen(d) end }
    end
    if #options == 0 then options[1] = { title = 'Keine Anteile', description = 'Anteile gibt es an Anteilsgesellschaften (Firmen-Oberfläche → Anteile).', disabled = true } end
    lib.registerContext({ id = 'ds_firmen_depot', title = 'Mein Depot', options = options })
    lib.showContext('ds_firmen_depot')
end, false)
TriggerEvent('chat:addSuggestion', '/anteile', 'Depot: Anteile an Firmen ansehen und verkaufen')

---------------------------------------------------------------------------
-- Team: Kreditanträge über dem Freigabebetrag
---------------------------------------------------------------------------

RegisterCommand('kredite', function()
    local l = lib.callback.await('ds_firmen:server:kreditAntraege', false)
    if not l then return lib.notify({ title = 'Kredite', description = 'Nur für das Team.', type = 'error' }) end
    local options = {}
    for _, k in ipairs(l) do
        options[#options + 1] = { title = ('#%d %s – %s'):format(k.id, k.name, money(k.betrag)), icon = k.schuldner_typ == 'firma' and 'building' or 'user',
            description = ('%d Wochen, Rate %s · %s'):format(k.wochen, money(k.rate), k.zweck ~= '' and k.zweck or 'ohne Zweck'),
            onSelect = function()
                local wahl = lib.alertDialog({ header = ('Kreditantrag #%d'):format(k.id), content = ('%s beantragt %s über %d Wochen.\n\nBewilligen?'):format(k.name, money(k.betrag), k.wochen),
                    centered = true, cancel = true, labels = { confirm = 'Bewilligen', cancel = 'Ablehnen' } })
                local grund
                if wahl ~= 'confirm' then
                    local input = lib.inputDialog('Ablehnen', { { type = 'input', label = 'Begründung (Mail an den Antragsteller)', required = false } })
                    if not input then return end
                    grund = input[1]
                end
                local ok, msg = lib.callback.await('ds_firmen:server:kreditEntscheiden', false, k.id, wahl == 'confirm', grund)
                lib.notify({ title = 'Kredite', description = msg or '', type = ok and 'success' or 'error' })
            end }
    end
    if #options == 0 then options[1] = { title = 'Keine offenen Anträge', disabled = true } end
    lib.registerContext({ id = 'ds_firmen_kredite', title = 'Kreditanträge (Team)', options = options })
    lib.showContext('ds_firmen_kredite')
end, false)

---------------------------------------------------------------------------
-- Bewertungen (Phase 8): nach Einkauf, Restaurantbesuch oder bezahlter Rechnung
---------------------------------------------------------------------------

RegisterCommand('bewerten', function()
    local offen = lib.callback.await('ds_firmen:server:bewertenOffen', false) or {}
    if #offen == 0 then return lib.notify({ title = 'Bewerten', description = 'Gerade gibt es nichts zu bewerten – das geht nach einem Einkauf, Besuch oder einer bezahlten Rechnung.', type = 'inform' }) end
    local optionen = {}
    for _, o in ipairs(offen) do optionen[#optionen + 1] = { value = o.firma, label = ('%s (%s)'):format(o.name, o.anlass) } end
    local input = lib.inputDialog('Firma bewerten', {
        { type = 'select', label = 'Firma', options = optionen, required = true, default = optionen[1].value },
        { type = 'select', label = 'Sterne', required = true, default = 5, options = {
            { value = 5, label = '5 – ausgezeichnet' }, { value = 4, label = '4 – gut' }, { value = 3, label = '3 – in Ordnung' },
            { value = 2, label = '2 – mäßig' }, { value = 1, label = '1 – schlecht' } } },
        { type = 'textarea', label = 'Kommentar (optional, öffentlich mit deinem Namen)', max = 300, autosize = true },
    })
    if not input then return end
    local ok, msg = lib.callback.await('ds_firmen:server:bewerten', false, input[1], input[2], input[3])
    lib.notify({ title = 'Bewerten', description = msg or 'Nicht möglich.', type = ok and 'success' or 'error' })
end, false)
TriggerEvent('chat:addSuggestion', '/bewerten', 'Eine Firma nach Einkauf, Besuch oder Rechnung bewerten')
