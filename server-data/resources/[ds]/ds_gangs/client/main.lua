-- Gangs (Client): eigene Gang, Versteck (Lager, Kasse), Gebiete auf der Karte, Team-Menü /gangs

Gang = { name = nil }

local function notify(msg, kind) lib.notify({ title = 'Crew', description = msg, type = kind or 'inform', duration = 7000 }) end
Gang.notify = notify
local function geld(v) return ('$%s'):format(lib.math.groupdigits(math.floor(v or 0), '.')) end

---Name der eigenen Gang (nur Gangs aus ds_gangs), sonst nil
function Gang.meine()
    local pd = exports.qbx_core:GetPlayerData()
    local n = pd and pd.gang and pd.gang.name
    return n and (GlobalState.ds_gangs_info or {})[n] and n or nil
end

---------------------------------------------------------------------------
-- Versteck: Lager und Kasse
---------------------------------------------------------------------------

local zonen = {}

local function kasse()
    local ok, k = lib.callback.await('ds_gangs:server:kasse', false)
    if not ok then return end
    local function buchen(art, waehrung)
        local max = art == 'ein' and (waehrung == 'bar' and k.meinBar or k.meinSchwarz) or (waehrung == 'bar' and k.bar or k.schwarz)
        local i = lib.inputDialog(art == 'ein' and 'Einzahlen' or 'Auszahlen', { { type = 'number', label = ('Betrag (höchstens %s)'):format(geld(max)), min = 1, max = math.max(1, max), required = true } })
        if not i then return end
        local ok2, msg = lib.callback.await('ds_gangs:server:kasseBuchen', false, art, waehrung, i[1])
        notify(ok2 and 'Gebucht.' or msg or 'Nicht möglich.', ok2 and 'success' or 'error')
    end
    lib.registerContext({ id = 'ds_gangs_kasse', title = 'Kasse', options = {
        { title = ('Bargeld: %s'):format(geld(k.bar)), icon = 'money-bill', disabled = true },
        { title = ('Schwarzgeld: %s'):format(geld(k.schwarz)), icon = 'sack-dollar', disabled = true },
        { title = 'Bargeld einzahlen', icon = 'arrow-down', onSelect = function() buchen('ein', 'bar') end },
        { title = 'Schwarzgeld einzahlen', icon = 'arrow-down', onSelect = function() buchen('ein', 'schwarz') end },
        { title = 'Bargeld auszahlen', icon = 'arrow-up', disabled = not k.auszahlen, onSelect = function() buchen('aus', 'bar') end },
        { title = 'Schwarzgeld auszahlen', icon = 'arrow-up', disabled = not k.auszahlen, onSelect = function() buchen('aus', 'schwarz') end },
    } })
    lib.showContext('ds_gangs_kasse')
end

local function versteckeBauen()
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
    zonen = {}
    for name, v in pairs(GlobalState.ds_gangs_verstecke or {}) do
        zonen[#zonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(v.x, v.y, v.z), radius = 1.2, options = {
            { name = 'ds_gangs_lager', icon = 'fa-solid fa-box-archive', label = 'Lager', distance = 2.5,
                canInteract = function() return Gang.meine() == name end,
                onSelect = function() exports.ox_inventory:openInventory('stash', 'ds_gang_' .. name) end },
            { name = 'ds_gangs_kasse', icon = 'fa-solid fa-sack-dollar', label = 'Kasse', distance = 2.5,
                canInteract = function() return Gang.meine() == name end,
                onSelect = kasse },
        } })
    end
end

---------------------------------------------------------------------------
-- Gebiete auf der Karte
---------------------------------------------------------------------------

local blips = {}

local function blipsBauen()
    for _, b in ipairs(blips) do RemoveBlip(b) end
    blips = {}
    local meine = Gang.meine()
    if not Config.KarteFuerAlle and not meine then return end
    local info = GlobalState.ds_gangs_info or {}
    for _, z in pairs(GlobalState.ds_gangs_gebiete or {}) do
        local g = z.besitzer and info[z.besitzer]
        if g then
            local b = AddBlipForRadius(z.x + 0.0, z.y + 0.0, 0.0, math.min(z.r or 300.0, 900.0) + 0.0)
            SetBlipColour(b, g.blip or 0)
            SetBlipAlpha(b, z.besitzer == meine and 110 or 80)
            SetBlipAsShortRange(b, true)
            blips[#blips + 1] = b
            -- Name als normaler Blip (Radius-Blips haben keinen Namen)
            local m = AddBlipForCoord(z.x + 0.0, z.y + 0.0, 0.0)
            SetBlipSprite(m, 84)
            SetBlipColour(m, g.blip or 0)
            SetBlipScale(m, 0.6)
            SetBlipAsShortRange(m, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(('%s · %s'):format(z.teil, g.label))
            EndTextCommandSetBlipName(m)
            blips[#blips + 1] = m
        end
    end
end

local function allesBauen()
    versteckeBauen()
    blipsBauen()
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    allesBauen()
end)
AddStateBagChangeHandler('ds_gangs_verstecke', 'global', function() SetTimeout(200, versteckeBauen) end)
AddStateBagChangeHandler('ds_gangs_gebiete', 'global', function() SetTimeout(200, blipsBauen) end)
AddStateBagChangeHandler('ds_gangs_info', 'global', function() SetTimeout(200, blipsBauen) end)
RegisterNetEvent('QBCore:Client:OnGangUpdate', function() SetTimeout(500, blipsBauen) end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(1000, allesBauen) end)

---------------------------------------------------------------------------
-- Team: /gangs
---------------------------------------------------------------------------

local function admin(aktion, name)
    local ok, msg = lib.callback.await('ds_gangs:server:admin', false, aktion, name)
    notify(msg or (ok and 'Erledigt.' or 'Nicht möglich.'), ok and 'success' or 'error')
end

RegisterNetEvent('ds_gangs:client:admin', function(liste)
    local opts = {}
    for _, g in ipairs(liste or {}) do
        opts[#opts + 1] = { title = g.label, description = ('%d Gebiete · %s'):format(g.gebiete, g.versteck and 'Versteck gesetzt' or 'kein Versteck'), arrow = true, onSelect = function()
            lib.registerContext({ id = 'ds_gangs_admin_gang', title = g.label, menu = 'ds_gangs_admin', options = {
                { title = 'Versteck hier setzen', description = 'Lager und Kasse an deiner Position', icon = 'house-flag', onSelect = function() admin('versteck', g.name) end },
                { title = 'Versteck entfernen', icon = 'trash', disabled = not g.versteck, onSelect = function() admin('versteckWeg', g.name) end },
                { title = 'Einfluss zurücksetzen', description = 'Alle Gebiete dieser Gang werden frei', icon = 'rotate-left', onSelect = function()
                    if lib.alertDialog({ header = 'Einfluss zurücksetzen?', content = ('„%s“ verliert den Einfluss in allen Gebieten.'):format(g.label), cancel = true, centered = true }) == 'confirm' then admin('einfluss', g.name) end
                end },
            } })
            lib.showContext('ds_gangs_admin_gang')
        end }
    end
    if #opts == 0 then opts[1] = { title = 'Noch keine Gangs', description = 'Anträge genehmigst du im Admin-Tablet (F10) unter „Gangs“.', disabled = true } end
    opts[#opts + 1] = { title = 'Alle Gebiete freigeben', icon = 'triangle-exclamation', onSelect = function()
        if lib.alertDialog({ header = 'Alle Gebiete freigeben?', content = 'Der Einfluss aller Gangs wird gelöscht.', cancel = true, centered = true }) == 'confirm' then admin('einflussAlle') end
    end }
    lib.registerContext({ id = 'ds_gangs_admin', title = 'Gangs', options = opts })
    lib.showContext('ds_gangs_admin')
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    for _, z in ipairs(zonen) do exports.ox_target:removeZone(z) end
end)
