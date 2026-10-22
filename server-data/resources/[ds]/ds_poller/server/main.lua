-- Versenkbare Poller: Gruppen mit Pollern und berechtigten Jobs (KVP), Zustand über GlobalState.ds_poller

local daten = { gruppen = {}, naechste = 1 } -- gruppen[tostring(id)] = { name, jobs = { job = rang }, poller = { {x,y,z,w,model,ersetzt} } }
local unten = {} -- [id] = true, wenn die Poller versenkt sind (nach Neustart: alle oben)

local function log(msg, opts) if GetResourceState('ds_logs') == 'started' then exports.ds_logs:Log('support', '[Poller] ' .. msg, opts) end end
local function istTeam(src) return IsPlayerAceAllowed(src, 'command.poller') end

local function veroeffentlichen()
    local out = {}
    for id, g in pairs(daten.gruppen) do
        out[id] = { name = g.name, jobs = g.jobs, poller = g.poller, unten = unten[id] == true }
    end
    GlobalState.ds_poller = out
end

local function speichern()
    SetResourceKvp('poller', json.encode(daten))
    veroeffentlichen()
end

do
    local ok, t = pcall(json.decode, GetResourceKvpString('poller') or '')
    if ok and type(t) == 'table' and t.gruppen then daten = t end
    veroeffentlichen()
end

---"police, bcso:2" → { police = 0, bcso = 2 }
local function jobsAus(text)
    local jobs = {}
    for teil in tostring(text or ''):gmatch('[^,%s]+') do
        local job, rang = teil:match('^([%w_]+):?(%d*)$')
        if job then jobs[job:lower()] = tonumber(rang) or 0 end
    end
    return jobs
end

lib.addCommand('poller', { help = 'Versenkbare Poller einrichten (Gruppen, Poller setzen/übernehmen)', restricted = Config.Recht }, function(src)
    if src == 0 then return end
    TriggerClientEvent('ds_poller:client:menue', src)
end)

lib.callback.register('ds_poller:server:gruppeAnlegen', function(src, name, jobs)
    if not istTeam(src) then return false end
    name = tostring(name or ''):sub(1, 60)
    if #name < 2 then return false, 'Name fehlt.' end
    local id = tostring(daten.naechste)
    daten.naechste = daten.naechste + 1
    daten.gruppen[id] = { name = name, jobs = jobsAus(jobs), poller = {} }
    speichern()
    log(('Gruppe „%s“ angelegt'):format(name), { source = src })
    return true, id
end)

lib.callback.register('ds_poller:server:gruppeAendern', function(src, id, name, jobs)
    local g = istTeam(src) and daten.gruppen[tostring(id)]
    if not g then return false end
    if name and #tostring(name) >= 2 then g.name = tostring(name):sub(1, 60) end
    if jobs then g.jobs = jobsAus(jobs) end
    speichern()
    return true
end)

lib.callback.register('ds_poller:server:gruppeLoeschen', function(src, id)
    if not istTeam(src) or not daten.gruppen[tostring(id)] then return false end
    log(('Gruppe „%s“ gelöscht'):format(daten.gruppen[tostring(id)].name), { source = src })
    daten.gruppen[tostring(id)] = nil
    unten[tostring(id)] = nil
    speichern()
    return true
end)

lib.callback.register('ds_poller:server:pollerHinzufuegen', function(src, id, p)
    local g = istTeam(src) and daten.gruppen[tostring(id)]
    if not g or type(p) ~= 'table' or not tonumber(p.x) then return false end
    g.poller[#g.poller + 1] = {
        x = tonumber(p.x) + 0.0, y = tonumber(p.y) + 0.0, z = tonumber(p.z) + 0.0, w = tonumber(p.w) or 0.0,
        model = tostring(p.model or Config.Modell):sub(1, 60), hash = tonumber(p.hash), ersetzt = p.ersetzt == true,
    }
    speichern()
    return true, #g.poller
end)

lib.callback.register('ds_poller:server:pollerEntfernen', function(src, id, index)
    local g = istTeam(src) and daten.gruppen[tostring(id)]
    if not g or not g.poller[tonumber(index) or 0] then return false end
    table.remove(g.poller, tonumber(index))
    speichern()
    return true
end)

---Darf der Spieler diese Gruppe schalten? (Team immer; sonst Job, Mindestrang, im Dienst)
---@return boolean, string?
local function darf(src, g)
    if istTeam(src) then return true end
    local p = exports.qbx_core:GetPlayer(src)
    local job = p and p.PlayerData.job
    if not job then return false, 'Dafür bist du nicht berechtigt.' end
    local mind = g.jobs[job.name]
    if mind == nil then return false, ('Dein Job (%s) darf diese Poller nicht bedienen.'):format(job.label or job.name) end
    if (job.grade and job.grade.level or 0) < mind then return false, 'Dein Rang reicht dafür nicht.' end
    if Config.NurImDienst and not job.onduty then return false, 'Nur im Dienst – erst einstempeln.' end
    return true
end

---Steht ein Fahrzeug auf einem der Poller? (dann nicht hochfahren)
local function fahrzeugDrauf(g)
    for _, veh in ipairs(GetAllVehicles()) do
        local c = GetEntityCoords(veh)
        for _, p in ipairs(g.poller) do
            if #(vec2(c.x, c.y) - vec2(p.x, p.y)) < 1.8 and math.abs(c.z - p.z) < 3.0 then return true end
        end
    end
    return false
end

local sperre = {}

lib.callback.register('ds_poller:server:schalten', function(src, id)
    id = tostring(id)
    local g = daten.gruppen[id]
    if not g or #g.poller == 0 then return false end
    local erlaubt, grund = darf(src, g)
    if not erlaubt then return false, grund end
    local c = GetEntityCoords(GetPlayerPed(src))
    local nah = false
    for _, p in ipairs(g.poller) do
        if #(c - vec3(p.x, p.y, p.z)) <= Config.Reichweite + 5.0 then nah = true break end
    end
    if not nah then return false, 'Zu weit entfernt.' end
    if sperre[id] and GetGameTimer() < sperre[id] then return false, 'Die Poller fahren gerade.' end
    if unten[id] and fahrzeugDrauf(g) then return false, 'Ein Fahrzeug steht auf den Pollern – Hochfahren blockiert.' end
    unten[id] = not unten[id] or nil
    sperre[id] = GetGameTimer() + Config.Dauer
    veroeffentlichen()
    local p = exports.qbx_core:GetPlayer(src)
    log(('%s fährt „%s“ %s'):format(p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src),
        g.name, unten[id] and 'runter' or 'hoch'), { source = src })
    return true, unten[id] and 'runter' or 'hoch'
end)
