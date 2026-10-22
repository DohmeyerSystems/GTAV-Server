-- Mobilfunkladen (NPC): Geräte, Zubehör, SIM-Karten, Aufladen, Ersatzkarte, Kündigung, Gerät zurücksetzen

local L = Config.Laden
local npc

local function notify(msg, kind) lib.notify({ title = L.label, description = msg, type = kind or 'inform', duration = 8000 }) end
local function money(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

local function ergebnis(ok, msg)
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
    return ok
end

local menue -- forward

local function geraeteMenue(info)
    local opts = {}
    for _, farbe in ipairs(info.farben) do
        opts[#opts + 1] = {
            title = ('%s %s'):format(Config.Modell, farbe), description = money(info.preise.phone), icon = 'mobile-screen',
            onSelect = function()
                if lib.alertDialog({ header = Config.Modell, content = ('%s in **%s** für **%s** kaufen?'):format(Config.Modell, farbe, money(info.preise.phone)), centered = true, cancel = true }) ~= 'confirm' then return end
                ergebnis(lib.callback.await('ds_handy:server:kaufen', false, 'phone', farbe))
            end,
        }
    end
    lib.registerContext({ id = 'ds_handy_geraete', title = 'Geräte', menu = 'ds_handy_laden', options = opts })
    lib.showContext('ds_handy_geraete')
end

local function zubehoerMenue(info)
    local items = { { 'ladekabel', 'Ladekabel (USB-C, Kfz + Netzteil)', 'plug' }, { 'powerbank', 'Powerbank 10.000 mAh', 'battery-full' } }
    local opts = {}
    for _, z in ipairs(items) do
        opts[#opts + 1] = { title = z[2], description = money(info.preise[z[1]]), icon = z[3], onSelect = function()
            ergebnis(lib.callback.await('ds_handy:server:kaufen', false, z[1]))
        end }
    end
    lib.registerContext({ id = 'ds_handy_zubehoer', title = 'Zubehör', menu = 'ds_handy_laden', options = opts })
    lib.showContext('ds_handy_zubehoer')
end

local function simMenue(info)
    local opts = {}
    if not info.ausweis then
        opts[1] = { title = 'Personalausweis nötig', description = 'SIM-Karten gibt es nur gegen Vorlage des Ausweises (Registrierungspflicht).', icon = 'id-card', disabled = true }
    end
    for _, t in ipairs(info.tarife) do
        local preis = t.art == 'vertrag' and ('%s + %s/30 Tage vom Bankkonto'):format(money(t.simPreis), money(t.abo))
            or ('%s (inkl. %s Startguthaben)'):format(money(t.simPreis + (t.startguthaben or 0)), money(t.startguthaben or 0))
        opts[#opts + 1] = {
            title = t.label, description = ('%s\n%s'):format(t.beschreibung, preis), icon = t.art == 'vertrag' and 'file-signature' or 'sim-card',
            disabled = not info.ausweis,
            onSelect = function()
                local input = lib.inputDialog(t.label, {
                    { type = 'checkbox', label = ('Wunschnummer (+%s)'):format(money(info.wunschPreis)) },
                    { type = 'input', label = 'Wunschnummer', description = ('Vorwahl (%s) + 7 Ziffern'):format(table.concat(Config.Vorwahlen, ', ')), placeholder = '0151 1234567' },
                })
                if not input then return end
                local wunsch = input[1] and input[2] or nil
                ergebnis(lib.callback.await('ds_handy:server:simKaufen', false, t.key, wunsch))
            end,
        }
    end
    lib.registerContext({ id = 'ds_handy_sim', title = 'SIM-Karte & Tarif', menu = 'ds_handy_laden', options = opts })
    lib.showContext('ds_handy_sim')
end

local function nummerMenue(info, s)
    local opts = {
        { title = s.tarif, description = ('Status: %s%s'):format(s.status, s.art == 'prepaid' and (' · Guthaben ' .. s.guthabenText) or ''), icon = 'circle-info', disabled = true },
    }
    if s.art == 'prepaid' and s.status == 'aktiv' then
        for _, b in ipairs(info.aufladen) do
            opts[#opts + 1] = { title = ('%s aufladen'):format(money(b)), icon = 'coins', onSelect = function()
                ergebnis(lib.callback.await('ds_handy:server:ladenAufladen', false, s.iccid, b))
            end }
        end
    end
    opts[#opts + 1] = { title = 'Ersatz-SIM ($10)', description = 'Bei Verlust/Diebstahl: alte Karte wird gesperrt, die Nummer bleibt.', icon = 'rotate', onSelect = function()
        if lib.alertDialog({ header = 'Ersatz-SIM', content = ('Neue Karte für **%s**? Die alte Karte funktioniert danach nicht mehr.'):format(s.nummer), centered = true, cancel = true }) ~= 'confirm' then return end
        ergebnis(lib.callback.await('ds_handy:server:simErsetzen', false, s.iccid))
    end }
    opts[#opts + 1] = { title = 'Nummer kündigen', description = 'Die Nummer wird abgeschaltet.', icon = 'ban', onSelect = function()
        if lib.alertDialog({ header = 'Kündigen', content = ('Nummer **%s** wirklich kündigen? Das kann nicht rückgängig gemacht werden.'):format(s.nummer), centered = true, cancel = true }) ~= 'confirm' then return end
        ergebnis(lib.callback.await('ds_handy:server:kuendigen', false, s.iccid))
    end }
    lib.registerContext({ id = 'ds_handy_nummer', title = s.nummer, menu = 'ds_handy_nummern', options = opts })
    lib.showContext('ds_handy_nummer')
end

local function nummernMenue(info)
    local opts = {}
    for _, s in ipairs(info.sims) do
        opts[#opts + 1] = { title = s.nummer, description = ('%s · %s'):format(s.tarif, s.status), icon = 'sim-card', arrow = true, onSelect = function() nummerMenue(info, s) end }
    end
    if #opts == 0 then opts[1] = { title = 'Keine Nummern auf deinen Namen', icon = 'circle-info', disabled = true } end
    lib.registerContext({ id = 'ds_handy_nummern', title = 'Meine Nummern', menu = 'ds_handy_laden', options = opts })
    lib.showContext('ds_handy_nummern')
end

local function serviceMenue(info)
    local opts = {}
    for _, h in ipairs(info.handys) do
        opts[#opts + 1] = {
            title = ('%s %s'):format(Config.Modell, h.farbe or ''), description = ('IMEI %s · %s'):format(h.imei, h.eingerichtet and (h.eigenes and 'auf dich registriert' or 'fremd registriert (Aktivierungssperre)') or 'nicht eingerichtet'),
            icon = 'screwdriver-wrench', disabled = not h.eingerichtet,
            onSelect = function()
                if lib.alertDialog({ header = 'Zurücksetzen', content = 'Gerät auf Werkseinstellungen zurücksetzen (Code und Einstellungen werden gelöscht)?', centered = true, cancel = true }) ~= 'confirm' then return end
                ergebnis(lib.callback.await('ds_handy:server:zuruecksetzen', false, h.slot))
            end,
        }
    end
    if #opts == 0 then opts[1] = { title = 'Kein Handy dabei', icon = 'circle-info', disabled = true } end
    lib.registerContext({ id = 'ds_handy_service', title = 'Service', menu = 'ds_handy_laden', options = opts })
    lib.showContext('ds_handy_service')
end

menue = function()
    local info = lib.callback.await('ds_handy:server:laden', false)
    if not info then return end
    lib.registerContext({
        id = 'ds_handy_laden', title = L.label,
        options = {
            { title = ('%s kaufen'):format(Config.Modell), description = ('ab %s · %d Farben'):format(money(info.preise.phone), #info.farben), icon = 'mobile-screen', arrow = true, onSelect = function() geraeteMenue(info) end },
            { title = 'Zubehör', description = 'Ladekabel, Powerbank', icon = 'plug', arrow = true, onSelect = function() zubehoerMenue(info) end },
            { title = 'SIM-Karte & Tarif', description = 'Neue Nummer – nur mit Personalausweis', icon = 'sim-card', arrow = true, onSelect = function() simMenue(info) end },
            { title = 'Meine Nummern', description = 'Aufladen, Ersatz-SIM, Kündigung', icon = 'address-card', arrow = true, onSelect = function() nummernMenue(info) end },
            { title = 'Service', description = 'Gerät zurücksetzen', icon = 'screwdriver-wrench', arrow = true, onSelect = function() serviceMenue(info) end },
        },
    })
    lib.showContext('ds_handy_laden')
end

---------------------------------------------------------------------------
-- Verkaufsstand: Verkäufer + Tresen + Blip (Ort vom Server, per /handyladen änderbar)
---------------------------------------------------------------------------

local blip, punkt
local objekte = {}

local function abbauen()
    if npc and DoesEntityExist(npc) then
        exports.ox_target:removeLocalEntity(npc, 'ds_handy_laden')
        DeleteEntity(npc)
    end
    npc = nil
    for _, o in ipairs(objekte) do if DoesEntityExist(o) then DeleteEntity(o) end end
    objekte = {}
end

local function objekt(model, x, y, z, w, boden)
    if not model or not IsModelInCdimage(joaat(model)) then return end
    local m = lib.requestModel(joaat(model))
    local o = CreateObject(m, x, y, z, false, false, false)
    SetEntityHeading(o, w)
    if boden then PlaceObjectOnGroundProperly(o) end
    FreezeEntityPosition(o, true)
    SetModelAsNoLongerNeeded(m)
    objekte[#objekte + 1] = o
    return o
end

local function aufbauen(c)
    abbauen()
    if blip then RemoveBlip(blip) end
    if punkt then punkt:remove() end
    blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, L.blip.sprite)
    SetBlipColour(blip, L.blip.color)
    SetBlipScale(blip, 0.75)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L.label)
    EndTextCommandSetBlipName(blip)

    punkt = lib.points.new({ coords = c.xyz, distance = 40.0 })
    function punkt:onEnter()
        local model = lib.requestModel(L.npc.model)
        npc = CreatePed(4, model, c.x, c.y, c.z - 1.0, c.w, false, true)
        SetModelAsNoLongerNeeded(model)
        FreezeEntityPosition(npc, true)
        SetEntityInvincible(npc, true)
        SetBlockingOfNonTemporaryEvents(npc, true)
        TaskStartScenarioInPlace(npc, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
        exports.ox_target:addLocalEntity(npc, { {
            name = 'ds_handy_laden', icon = 'fa-solid fa-mobile-screen', label = L.label, distance = 3.0, onSelect = menue,
        } })
        -- Tresen vor dem Verkäufer, darauf ein Ausstellungsgerät
        local st = L.stand
        if st then
            local r = math.rad(c.w)
            local tx, ty = c.x - math.sin(r) * st.abstand, c.y + math.cos(r) * st.abstand
            local tresen = objekt(st.tresen, tx, ty, c.z - 1.0, c.w, true)
            if tresen and st.deko then
                local t = GetEntityCoords(tresen)
                local _, oben = GetModelDimensions(GetEntityModel(tresen))
                objekt(st.deko, t.x, t.y, t.z + oben.z, c.w + 180.0)
            end
        end
    end
    function punkt:onExit() abbauen() end
end

RegisterNetEvent('ds_handy:client:ladenOrt', function(c)
    if GetInvokingResource() then return end
    aufbauen(c)
end)

CreateThread(function()
    local c = lib.callback.await('ds_handy:server:ladenOrt', false)
    aufbauen(c or L.npc.coords)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then abbauen() end
end)
