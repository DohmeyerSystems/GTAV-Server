-- Bankraub (Server): Hack am Panel, Zeitschloss, Schließfächer, Sperrzeiten. Banken + Schließfächer per /krimi.

local inv = exports.ox_inventory
local B = Config.Bank

local zustand = {} -- [i] = { status = 'zu'|'hack'|'zeitschloss'|'offen', gesperrtBis, geleert = {}, hacker }
local laufend = {} -- [src] = { bank, fach, ab }

local function bank(i) return Krimi.orte().banken[tonumber(i) or 0] end
local function z(i)
    zustand[i] = zustand[i] or { status = 'zu', gesperrtBis = 0, geleert = {} }
    return zustand[i]
end

local function senden()
    local l = {}
    for i in pairs(Krimi.orte().banken) do
        local s = z(i)
        l[i] = { status = s.status, geleert = s.geleert }
    end
    GlobalState.ds_krimi_banken = l
end
CreateThread(function() Wait(1000) senden() end)

local function schliessen(i)
    local s = z(i)
    s.status, s.geleert, s.hacker = 'zu', {}, nil
    senden()
end

lib.callback.register('ds_krimi:server:bankHackStart', function(src, i)
    i = tonumber(i)
    local b = bank(i)
    if not b or #(Krimi.pos(src) - vec3(b.x, b.y, b.z)) > 2.5 then return false, 'Zu weit weg.' end
    local s = z(i)
    if s.status ~= 'zu' then return false, 'Hier läuft schon etwas.' end
    if os.time() < s.gesperrtBis then return false, 'Das Sicherheitssystem ist gerade im Wartungsmodus. Der Tresor ist leer.' end
    local ok, msg = Krimi.genugPolizei('bank')
    if not ok then return false, msg end
    if (inv:Search(src, 'count', 'hackgeraet') or 0) < 1 then return false, 'Ohne passenden Laptop kommst du da nicht rein.' end
    s.status, s.hacker = 'hack', src
    senden()
    Krimi.alarm(('Banküberfall: %s'):format(b.name or 'Fleeca'), 'Alarmanlage der Bank ausgelöst – Manipulation am Tresor-Sicherheitssystem.', b)
    Krimi.log(('%s beginnt einen Bankraub (%s)'):format(Krimi.name(src), b.name or i), { source = src })
    return true
end)

lib.callback.register('ds_krimi:server:bankHackEnde', function(src, i, erfolg)
    i = tonumber(i)
    local b, s = bank(i), z(i or 0)
    if not b or s.status ~= 'hack' or s.hacker ~= src then return false end
    if not erfolg then
        s.status, s.hacker = 'zu', nil
        s.gesperrtBis = os.time() + B.fehlversuchSperreSek
        senden()
        if math.random() < B.laptopKaputtChance then
            inv:RemoveItem(src, 'hackgeraet', 1)
            return false, 'Das System hat dich ausgesperrt – der Laptop ist hinüber.'
        end
        return false, ('Zugriff verweigert. Neuer Versuch in %d Minuten.'):format(math.ceil(B.fehlversuchSperreSek / 60))
    end
    s.status = 'zeitschloss'
    s.gesperrtBis = os.time() + B.sperreMin * 60
    senden()
    SetTimeout(B.tuerSek * 1000, function()
        if s.status ~= 'zeitschloss' then return end
        s.status = 'offen'
        senden()
        SetTimeout(B.offenMin * 60 * 1000, function() if s.status == 'offen' then schliessen(i) end end)
    end)
    return true, B.tuerSek
end)

lib.callback.register('ds_krimi:server:bankFachStart', function(src, i, f)
    i, f = tonumber(i), tonumber(f)
    local b, s = bank(i), z(i or 0)
    local fach = b and b.beute[f or 0]
    if not fach or s.status ~= 'offen' or s.geleert[f] or laufend[src] then return false, 'Leer.' end
    if #(Krimi.pos(src) - vec3(fach.x, fach.y, fach.z)) > 2.5 then return false, 'Zu weit weg.' end
    if (inv:Search(src, 'count', 'bohrer') or 0) < 1 then return false, 'Du brauchst eine Bohrmaschine.' end
    s.geleert[f] = true -- reserviert (zwei Leute können nicht dasselbe Fach bohren)
    senden()
    laufend[src] = { bank = i, fach = f, ab = GetGameTimer() }
    return true, B.beuteDauer
end)

lib.callback.register('ds_krimi:server:bankFachEnde', function(src, abbruch)
    local l = laufend[src]
    laufend[src] = nil
    if not l then return false end
    local b, s = bank(l.bank), z(l.bank)
    local fach = b and b.beute[l.fach]
    if abbruch or not fach or GetGameTimer() - l.ab < B.beuteDauer - 1500 or #(Krimi.pos(src) - vec3(fach.x, fach.y, fach.z)) > 3.0 then
        s.geleert[l.fach] = nil -- wieder frei
        senden()
        return false, 'Abgebrochen.'
    end
    local beute = math.random(B.beute[1], B.beute[2])
    Krimi.schwarzgeld(src, beute)
    Krimi.log(('%s leert ein Schließfach (%s): $%d'):format(Krimi.name(src), b.name or l.bank, beute), { source = src })
    return true, beute
end)

AddEventHandler('playerDropped', function()
    local src = source
    local l = laufend[src]
    laufend[src] = nil
    if l and zustand[l.bank] then zustand[l.bank].geleert[l.fach] = nil senden() end
    for i, s in pairs(zustand) do
        if s.status == 'hack' and s.hacker == src then s.status, s.hacker = 'zu', nil senden() end
    end
end)

-- Neue/entfernte Banken (/krimi) → Zustand neu senden
AddStateBagChangeHandler('ds_krimi_orte', 'global', function() SetTimeout(200, senden) end)
