-- Kriminalität (Server): Hilfen für alle Module, Orte (/krimi), Polizei-Mindestanzahl, Alarm, Schwarzgeld und Geldwäsche

local inv = exports.ox_inventory
local function started(res) return GetResourceState(res) == 'started' end
local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

Krimi = {}

function Krimi.notify(src, msg, kind) lib.notify(src, { title = 'Unterwelt', description = msg, type = kind or 'inform', duration = 7000 }) end
function Krimi.cid(src) local p = getPlayer(src) return p and p.PlayerData.citizenid end
function Krimi.name(src)
    local p = getPlayer(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end
function Krimi.log(msg, opts) if started('ds_logs') then exports.ds_logs:Log('krimi', msg, opts) else print('[krimi] ' .. msg) end end
function Krimi.pos(src) return GetEntityCoords(GetPlayerPed(src)) end

---Polizisten im Dienst
function Krimi.polizei()
    if not started('ds_police') then return 0 end
    local ok, n = pcall(function() return exports.ds_police:CopsOnDuty() end)
    return ok and n or 0
end

---Genug Polizei für diese Straftat? (sonst false + Text)
function Krimi.genugPolizei(art)
    local min = Config.Polizei[art] or 0
    if Krimi.polizei() >= min then return true end
    return false, 'Zu ruhig hier gerade … (zu wenig Polizei in der Stadt)'
end

---Adresse einer Position (ds_karte), sonst nil
function Krimi.adresse(c)
    if not started('ds_karte') then return nil end
    local ok, a = pcall(function() return exports.ds_karte:Adresse(vec3(c.x, c.y, c.z)) end)
    return ok and a and a.text or nil
end

---Alarm an die Polizei (Leitstelle / MDT / Handy-App Dienste)
function Krimi.alarm(titel, text, c)
    if not started('ds_police') then return end
    exports.ds_police:AddDispatch({ type = 'krimi', title = titel, text = text, street = Krimi.adresse(c) or 'Unbekannte Adresse', coords = vec3(c.x, c.y, c.z) })
end

function Krimi.schwarzgeld(src, betrag)
    betrag = math.floor(betrag)
    if betrag <= 0 then return true end
    return inv:AddItem(src, Config.Schwarzgeld, betrag)
end

---------------------------------------------------------------------------
-- Orte: Geldwäscher, Hehler-Abgabe, tote Briefkästen, Banken (ingame gesetzt, KVP)
---------------------------------------------------------------------------

local ORTE
do
    local ok, t = pcall(json.decode, GetResourceKvpString('orte') or '')
    ORTE = ok and type(t) == 'table' and t or {}
    for _, k in ipairs({ 'waescher', 'hehler', 'briefkasten', 'banken' }) do ORTE[k] = ORTE[k] or {} end
    GlobalState.ds_krimi_orte = ORTE
end
Krimi.orte = function() return ORTE end
function Krimi.orteSpeichern()
    SetResourceKvp('orte', json.encode(ORTE))
    GlobalState.ds_krimi_orte = ORTE
end

lib.addCommand('krimi', { help = 'Kriminalität: Orte setzen/entfernen (Geldwäscher, Hehler, tote Briefkästen, Banken)', restricted = Config.Recht }, function(src)
    TriggerClientEvent('ds_krimi:client:admin', src)
end)

lib.callback.register('ds_krimi:server:ort', function(src, aktion, art, wert)
    if not IsPlayerAceAllowed(src, 'command.krimi') then return false, 'Keine Berechtigung.' end
    local liste = ORTE[art]
    if not liste then return false end
    local ped = GetPlayerPed(src)
    local c = GetEntityCoords(ped)
    if aktion == 'setzen' then
        local o = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
        if art == 'banken' then
            o.name = type(wert) == 'string' and wert:sub(1, 40) or ('Bank %d'):format(#liste + 1)
            o.beute = {}
        end
        liste[#liste + 1] = o
        Krimi.orteSpeichern()
        return true, 'Gesetzt.'
    elseif aktion == 'beute' then
        local b = liste[tonumber(wert) or 0]
        if not b then return false end
        b.beute[#b.beute + 1] = { x = c.x, y = c.y, z = c.z, w = GetEntityHeading(ped) }
        Krimi.orteSpeichern()
        return true, ('Schließfach %d gesetzt.'):format(#b.beute)
    elseif aktion == 'entfernen' then
        if not liste[tonumber(wert) or 0] then return false end
        table.remove(liste, tonumber(wert))
        Krimi.orteSpeichern()
        return true, 'Entfernt.'
    end
    return false
end)

---------------------------------------------------------------------------
-- Geldwäsche
---------------------------------------------------------------------------

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `ds_krimi_waesche` (
            `citizenid` varchar(50) NOT NULL,
            `tag` varchar(10) NOT NULL,
            `summe` int(11) NOT NULL DEFAULT 0,
            PRIMARY KEY (`citizenid`, `tag`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])
end)

local waschen = {} -- [src] = { betrag, ab, dauer }

local function heuteGewaschen(cid)
    return MySQL.scalar.await('SELECT summe FROM ds_krimi_waesche WHERE citizenid = ? AND tag = ?', { cid, os.date('%Y-%m-%d') }) or 0
end

lib.callback.register('ds_krimi:server:waescheInfo', function(src)
    local cid = Krimi.cid(src)
    if not cid then return end
    return { schwarz = inv:Search(src, 'count', Config.Schwarzgeld) or 0, heute = heuteGewaschen(cid), limit = Config.Waesche.tageslimit, gebuehr = Config.Waesche.gebuehr }
end)

local function nahWaescher(src)
    local c = Krimi.pos(src)
    for _, w in ipairs(ORTE.waescher) do
        if #(c - vec3(w.x, w.y, w.z)) < 4.0 then return true end
    end
end

lib.callback.register('ds_krimi:server:waescheStart', function(src, betrag)
    local cid = Krimi.cid(src)
    betrag = math.floor(tonumber(betrag) or 0)
    if not cid or not nahWaescher(src) or waschen[src] then return false end
    if betrag < Config.Waesche.mindestens then return false, ('Unter $%d lohnt sich das nicht.'):format(Config.Waesche.mindestens) end
    local rest = Config.Waesche.tageslimit - heuteGewaschen(cid)
    if rest <= 0 then return false, 'Für heute nehme ich nichts mehr an. Komm morgen wieder.' end
    if betrag > rest then return false, ('Heute nur noch $%d.'):format(rest) end
    if (inv:Search(src, 'count', Config.Schwarzgeld) or 0) < betrag then return false, 'So viel hast du nicht dabei.' end
    if not inv:RemoveItem(src, Config.Schwarzgeld, betrag) then return false end
    local dauer = math.floor(betrag / 1000 * Config.Waesche.sekundenJe1000 * 1000) + 3000
    waschen[src] = { betrag = betrag, ab = GetGameTimer(), dauer = dauer }
    return true, dauer
end)

lib.callback.register('ds_krimi:server:waescheFertig', function(src, abbruch)
    local w = waschen[src]
    waschen[src] = nil
    if not w then return false end
    if abbruch or GetGameTimer() - w.ab < w.dauer - 1500 or not nahWaescher(src) then
        inv:AddItem(src, Config.Schwarzgeld, w.betrag) -- zurück
        return false, 'Abgebrochen – du bekommst dein Geld zurück.'
    end
    local sauber = math.floor(w.betrag * (1 - Config.Waesche.gebuehr))
    exports.qbx_core:AddMoney(src, 'cash', sauber, 'Geldwäsche')
    MySQL.insert.await('INSERT INTO ds_krimi_waesche (citizenid, tag, summe) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE summe = summe + VALUES(summe)',
        { Krimi.cid(src), os.date('%Y-%m-%d'), w.betrag })
    Krimi.log(('%s wäscht $%d Schwarzgeld → $%d'):format(Krimi.name(src), w.betrag, sauber), { source = src })
    return true, sauber
end)

lib.callback.register('ds_krimi:server:stick', function(src)
    if not nahWaescher(src) then return false end
    if (inv:Search(src, 'count', 'darknet_stick') or 0) > 0 then return false, 'Du hast doch schon einen.' end
    if not exports.qbx_core:RemoveMoney(src, 'cash', Config.Waesche.stickPreis, 'Kontakt') then return false, ('Kostet $%d – bar.'):format(Config.Waesche.stickPreis) end
    inv:AddItem(src, 'darknet_stick', 1)
    Krimi.log(('%s kauft einen Darknet-Stick'):format(Krimi.name(src)), { source = src })
    return true
end)

AddEventHandler('playerDropped', function()
    local w = waschen[source]
    waschen[source] = nil
    if w then Krimi.log(('Geldwäsche abgebrochen durch Verbindungsabbruch ($%d verloren)'):format(w.betrag)) end
end)
