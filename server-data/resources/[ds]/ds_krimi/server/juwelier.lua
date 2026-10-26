-- Juwelierraub (Server): Vitrinen einschlagen (Waffe in der Hand), Alarm beim ersten Glasbruch, Sperrzeit,
-- Schmuck-Ankauf beim Hehler. Juweliere + Vitrinen per /krimi.

local inv = exports.ox_inventory
local J = Config.Juwelier

local zustand = {} -- [i] = { aktivBis = Alarm-Ende, gesperrtBis, geleert = { [v] = true } }
local laufend = {} -- [src] = { laden, vitrine, ab }

local function laden(i) return Krimi.orte().juweliere[tonumber(i) or 0] end
local function z(i)
    zustand[i] = zustand[i] or { aktivBis = 0, gesperrtBis = 0, geleert = {} }
    local s = zustand[i]
    -- nach der Sperrzeit sind die Vitrinen ersetzt
    if s.gesperrtBis > 0 and os.time() >= s.gesperrtBis then s.gesperrtBis, s.geleert, s.aktivBis = 0, {}, 0 end
    return s
end

local function senden()
    local l = {}
    for i in pairs(Krimi.orte().juweliere) do
        local s = z(i)
        l[i] = { geleert = s.geleert, alarmBis = s.aktivBis }
    end
    GlobalState.ds_krimi_juweliere = l
end
CreateThread(function()
    Wait(1000)
    senden()
    while true do
        Wait(60000)
        senden() -- abgelaufene Sperren zurücksetzen (Vitrinen wieder voll)
    end
end)
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(200, senden) end)

lib.callback.register('ds_krimi:server:vitrineStart', function(src, i, v)
    i, v = tonumber(i), tonumber(v)
    local l = laden(i)
    local vit = l and l.beute[v or 0]
    if not vit or laufend[src] then return false end
    if #(Krimi.pos(src) - vec3(vit.x, vit.y, vit.z)) > 2.2 then return false, 'Zu weit weg.' end
    local s = z(i)
    if s.geleert[v] then return false, 'Die Vitrine ist schon leer.' end
    if s.gesperrtBis > os.time() and not s.geleert[v] and s.aktivBis < os.time() then return false, 'Hier gibt es nichts mehr zu holen.' end
    local ped = GetPlayerPed(src)
    if GetSelectedPedWeapon(ped) == `WEAPON_UNARMED` then return false, 'Mit bloßen Händen bekommst du das Panzerglas nicht kaputt.' end
    if s.aktivBis < os.time() then
        -- erster Glasbruch: Alarm, Laden für die Sperrzeit „verbraucht“
        local ok, msg = Krimi.genugPolizei('juwelier')
        if not ok then return false, msg end
        s.aktivBis = os.time() + J.alarmDauer
        s.gesperrtBis = os.time() + J.sperreMin * 60
        local c = vec3(l.x, l.y, l.z)
        SetTimeout(math.random(J.alarmVerzoegerung[1], J.alarmVerzoegerung[2]) * 1000, function()
            Krimi.alarm(('Juwelier: %s'):format(l.name or 'Vangelico'), 'Glasbruchmelder ausgelöst – Überfall auf ein Juweliergeschäft.', c)
        end)
        Krimi.log(('%s beginnt einen Juwelierraub (%s)'):format(Krimi.name(src), l.name or i), { source = src })
    end
    s.geleert[v] = true -- reserviert
    senden()
    laufend[src] = { laden = i, vitrine = v, ab = GetGameTimer() }
    return true, J.dauer
end)

lib.callback.register('ds_krimi:server:vitrineEnde', function(src, abbruch)
    local lf = laufend[src]
    laufend[src] = nil
    if not lf then return false end
    local l, s = laden(lf.laden), z(lf.laden)
    local vit = l and l.beute[lf.vitrine]
    if abbruch or not vit or GetGameTimer() - lf.ab < J.dauer - 1500 or #(Krimi.pos(src) - vec3(vit.x, vit.y, vit.z)) > 3.0 then
        -- Glas ist kaputt, aber nichts herausgeholt: Vitrine bleibt offen für andere
        s.geleert[lf.vitrine] = nil
        senden()
        return false, 'Abgebrochen.'
    end
    local erhalten = {}
    for _, b in ipairs(J.beute) do
        if math.random() < b.chance then
            local n = math.random(b.menge[1], b.menge[2])
            if inv:CanCarryItem(src, b.item, n) and inv:AddItem(src, b.item, n) then
                erhalten[#erhalten + 1] = ('%dx %s'):format(n, (inv:Items(b.item) or {}).label or b.item)
            end
        end
    end
    Krimi.log(('%s leert eine Vitrine (%s): %s'):format(Krimi.name(src), l.name or lf.laden, #erhalten > 0 and table.concat(erhalten, ', ') or 'nichts'), { source = src })
    return true, erhalten
end)

AddEventHandler('playerDropped', function()
    local lf = laufend[source]
    laufend[source] = nil
    if lf and zustand[lf.laden] then zustand[lf.laden].geleert[lf.vitrine] = nil senden() end
end)

---------------------------------------------------------------------------
-- Ankauf beim Hehler (Schwarzgeld)
---------------------------------------------------------------------------

local verkauft = {} -- [cid] = { tag, summe }

lib.callback.register('ds_krimi:server:schmuckAngebot', function(src)
    local l = {}
    for item, preis in pairs(J.ankauf) do
        local n = inv:Search(src, 'count', item) or 0
        if n > 0 then l[#l + 1] = { item = item, label = (inv:Items(item) or {}).label or item, n = n, von = preis[1], bis = preis[2] } end
    end
    table.sort(l, function(a, b) return a.bis > b.bis end)
    return l
end)

lib.callback.register('ds_krimi:server:schmuckVerkaufen', function(src)
    local cid = Krimi.cid(src)
    if not cid then return false end
    -- nur in der Nähe eines Hehlers
    local nah = false
    for _, o in ipairs(Krimi.orte().hehler) do
        if #(Krimi.pos(src) - vec3(o.x, o.y, o.z)) < 4.0 then nah = true break end
    end
    if not nah then return false, 'Hier kauft dir niemand etwas ab.' end
    local tag = os.date('%Y-%m-%d')
    local v = verkauft[cid]
    if not v or v.tag ~= tag then v = { tag = tag, summe = 0 } verkauft[cid] = v end
    local rest = J.ankaufTagesMax - v.summe
    if rest <= 0 then return false, '„Für heute reicht’s. Zu viel heiße Ware auf einmal.“' end
    local summe, stueck = 0, 0
    for item, preis in pairs(J.ankauf) do
        local n = inv:Search(src, 'count', item) or 0
        while n > 0 do
            local p = math.random(preis[1], preis[2])
            if summe + p > rest then break end
            if not inv:RemoveItem(src, item, 1) then break end
            summe, stueck, n = summe + p, stueck + 1, n - 1
        end
    end
    if stueck == 0 then return false, '„Zeig mir erst mal was.“' end
    v.summe = v.summe + summe
    Krimi.schwarzgeld(src, summe)
    Krimi.log(('%s verkauft %d Schmuckstücke beim Hehler für $%d'):format(Krimi.name(src), stueck, summe), { source = src })
    return true, summe, stueck
end)
