-- Test-Umgebung für die Server-Module (ohne FiveM): MySQL, Qbox, Renewed-Banking, ox_inventory, ds_immobilien als Attrappen.
local V = {}
V.__index = V
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = (a.z or 0) - (b.z or 0) }, V) end
V.__len = function(a) return math.sqrt(a.x * a.x + a.y * a.y + (a.z or 0) ^ 2) end
function vec3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vec4(x, y, z, w) local v = setmetatable({ x = x, y = y, z = z, w = w }, V) v.xyz = vec3(x, y, z) return v end

-- JSON (nur was die Module brauchen)
local function enc(v)
    local t = type(v)
    if t == 'nil' then return 'null' elseif t == 'boolean' or t == 'number' then return tostring(v)
    elseif t == 'string' then return '"' .. v:gsub('"', '\\"') .. '"' end
    local n, arr = 0, true
    for k in pairs(v) do n = n + 1 if type(k) ~= 'number' then arr = false end end
    local out = {}
    if arr and n > 0 then for _, x in ipairs(v) do out[#out + 1] = enc(x) end return '[' .. table.concat(out, ',') .. ']' end
    for k, x in pairs(v) do out[#out + 1] = enc(tostring(k)) .. ':' .. enc(x) end
    return '{' .. table.concat(out, ',') .. '}'
end
GESPEICHERT = {}
json = { encode = function(v) local s = enc(v) GESPEICHERT[s] = v return s end, decode = function(s) return GESPEICHERT[s] end }

-- Zeit, Threads, Natives
function CreateThread() end
function Wait() end
function SetTimeout(_, fn) fn() end
function GetGameTimer() return ZEIT_MS or 100000 end
function GetResourceState() return 'started' end
KONVARS, DATEIEN = {}, {}
function GetConvar(n, d) return KONVARS[n] or d end
function SaveResourceFile(_, name, text) DATEIEN[name] = text return true end
function GetCurrentResourceName() return 'ds_firmen' end
function GetResourceKvpString() return nil end
function SetResourceKvp() end
function IsPlayerAceAllowed(src) return ADMINS ~= nil and ADMINS[tonumber(src)] == true end
function GetPlayerName(src) return 'Spieler' .. src end
function GetPlayers() local l = {} for id in pairs(SPIELER) do l[#l + 1] = tostring(id) end return l end
function GetPlayerPed(src) return src end
function GetEntityCoords(ped) return POS[ped] or (ENTITY[ped] and ENTITY[ped].pos) or vec3(0, 0, 0) end
function GetEntityHeading() return 0.0 end
function TriggerEvent() end
function TriggerClientEvent(name, src, data) EVENTS[#EVENTS + 1] = { name = name, src = src } end
EVENT_HANDLERS = {}
function AddEventHandler(name, fn)
    local alt = EVENT_HANDLERS[name]
    EVENT_HANDLERS[name] = alt and function(...) alt(...) fn(...) end or fn
    return name
end
ENTITY = {}
function Entity(e) ENTITY[e] = ENTITY[e] or { state = {} } return ENTITY[e] end
function DoesEntityExist(e) return ENTITY[e] ~= nil end
function RegisterNetEvent() end
function print() end
GlobalState = {}
-- Statebags der Spieler (Player(src).state:set)
PSTATE = {}
local stateMeta = { __index = { set = function(st, k, v) rawset(st, k, v) end } }
function Player(src) PSTATE[src] = PSTATE[src] or { state = setmetatable({}, stateMeta) } return PSTATE[src] end
EVENTS = {}
CALLBACKS = {}
BEFEHLE = {}
ZUSTIMMUNG = true
lib = {
    callback = { register = function(n, fn) CALLBACKS[n] = fn end, await = function(name) if name == 'ds_firmen:client:zustimmung' then return ZUSTIMMUNG end end },
    addCommand = function(n, _, fn) BEFEHLE[n] = fn end, notify = function() end,
    math = { groupdigits = function(v) return tostring(v) end },
}

-- Spieler (Qbox)
SPIELER, POS = {}, {}
function spieler(src, cid, geld)
    local p = { PlayerData = { source = src, citizenid = cid, charinfo = { firstname = 'Vorname' .. src, lastname = 'Nach' }, money = { bank = geld or 0, cash = 0 },
        job = { name = 'unemployed', onduty = false, grade = { level = 0 } }, jobs = {} } }
    p.Functions = {
        GetMoney = function(art) return p.PlayerData.money[art] or 0 end,
        RemoveMoney = function(art, b) if (p.PlayerData.money[art] or 0) < b then return false end p.PlayerData.money[art] = p.PlayerData.money[art] - b return true end,
    }
    SPIELER[src] = p
    POS[src] = vec3(0, 0, 0)
    return p
end

-- Renewed-Banking
KONTEN = {}
local bank = {
    getAccountMoney = function(_, k) if KONTEN[k] == nil then return false end return KONTEN[k] end,
    addAccountMoney = function(_, k, b) if KONTEN[k] == nil then return false end KONTEN[k] = KONTEN[k] + b return true end,
    removeAccountMoney = function(_, k, b) if not KONTEN[k] or KONTEN[k] < b then return false end KONTEN[k] = KONTEN[k] - b return true end,
    handleTransaction = function() end,
    CreateJobAccount = function(_, j) if BANK_KAPUTT then error('Bank kaputt') end KONTEN[j.name] = KONTEN[j.name] or 0 return {} end,
    addAccountMember = function() end, removeAccountMember = function() end,
}
-- Qbox-Jobs (mehrere Jobs, Primärjob, Dienst); OFFLINE = ausgeloggte Charaktere
OFFLINE, MAX_JOBS = {}, 2
local function perCid(cid)
    for _, p in pairs(SPIELER) do if p.PlayerData.citizenid == cid then return p end end
    return OFFLINE[cid]
end
local qbx = {
    AddPlayerToJob = function(_, cid, job, grad)
        local p = perCid(cid)
        if not p then return false, { code = 'player_not_found' } end
        local n = 0
        for _ in pairs(p.PlayerData.jobs) do n = n + 1 end
        if n >= MAX_JOBS and not p.PlayerData.jobs[job] then return false, { code = 'max_jobs' } end
        p.PlayerData.jobs[job] = grad
        if p.PlayerData.job.name == job then p.PlayerData.job = { name = job, onduty = false, grade = { level = grad } } end
        return true
    end,
    SetPlayerPrimaryJob = function(_, cid, job)
        local p = perCid(cid)
        if not p or (job ~= 'unemployed' and p.PlayerData.jobs[job] == nil) then return false end
        p.PlayerData.job = { name = job, onduty = false, grade = { level = p.PlayerData.jobs[job] or 0 } }
        return true
    end,
    RemovePlayerFromJob = function(_, cid, job)
        local p = perCid(cid)
        if not p then return false end
        p.PlayerData.jobs[job] = nil
        if p.PlayerData.job.name == job then p.PlayerData.job = { name = 'unemployed', onduty = false, grade = { level = 0 } } end
        return true
    end,
    GetMoney = function(_, wer, art) local p = SPIELER[wer] or perCid(wer) return p and p.PlayerData.money[art] or false end,
    RemoveMoney = function(_, wer, art, b)
        local p = SPIELER[wer] or perCid(wer)
        if not p or (p.PlayerData.money[art] or 0) < b then return false end
        p.PlayerData.money[art] = p.PlayerData.money[art] - b
        return true
    end,
    SetJobDuty = function(_, src, an) if SPIELER[src] then SPIELER[src].PlayerData.job.onduty = an == true end end,
    GetPlayer = function(_, src) return SPIELER[src] end,
    GetPlayerByCitizenId = function(_, cid) for _, p in pairs(SPIELER) do if p.PlayerData.citizenid == cid then return p end end end,
    AddMoney = function(_, wer, art, b)
        local p = SPIELER[wer]
        if not p then for _, x in pairs(SPIELER) do if x.PlayerData.citizenid == wer then p = x end end end
        if p then p.PlayerData.money[art] = (p.PlayerData.money[art] or 0) + b end
        return true
    end,
}
-- ox_inventory: Stashes als Zähler INV[id][item] = n
INV, KISTEN = {}, {}
local function inv(id) INV[id] = INV[id] or {} return INV[id] end
local ox = setmetatable({
    GetInventoryItems = function(_, id) local l = {} for name, n in pairs(INV[id] or {}) do if n > 0 then l[#l + 1] = { name = name, count = n, metadata = {} } end end return l end,
    Items = function(_, n) if n == 'gibtsnicht' then return nil end return { label = n } end,
    Search = function(_, id, art, item)
        if art == 'slots' then local l = {} for _, k in pairs(KISTEN[id] or {}) do if k.name == item then l[#l + 1] = k end end return l end
        return (INV[id] or {})[item] or 0
    end,
    AddItem = function(_, id, item, n, meta)
        if KEIN_PLATZ == id then return false end
        if meta then KISTEN[id] = KISTEN[id] or {} local sl = #KISTEN[id] + 1 KISTEN[id][sl] = { name = item, count = n, metadata = meta, slot = sl } return true end
        inv(id)[item] = (inv(id)[item] or 0) + n return true
    end,
    RemoveItem = function(_, id, item, n, _, slot)
        if slot and KISTEN[id] and KISTEN[id][slot] then KISTEN[id][slot] = nil return true end
        local i = inv(id) if (i[item] or 0) < n then return false end i[item] = i[item] - n return true
    end,
    GetSlot = function(_, id, slot) return KISTEN[id] and KISTEN[id][slot] end,
    CustomDrop = function() return true end,
    CanCarryItem = function(_, id) return KEIN_PLATZ ~= id end,
    ClearInventory = function(_, id) INV[id] = nil end,
    GetInventory = function() return nil end,
}, { __index = function() return function() return true end end })
IMMO = {}
-- qbx_vehicles / ds_vehiclekeys
FAHRZEUGE, TEMPKEYS = {}, {}
local qbxv = {
    GetPlayerVehicle = function(_, id) return FAHRZEUGE[id] end,
    GetPlayerVehicles = function(_, f) local l = {} for _, v in pairs(FAHRZEUGE) do if not f.citizenid or v.citizenid == f.citizenid then l[#l + 1] = v end end return l end,
    SetPlayerVehicleOwner = function(_, id, cid) if not FAHRZEUGE[id] then return false end FAHRZEUGE[id].citizenid = cid return true end,
}
local vkeys = { GiveTempKey = function(_, src, plate) TEMPKEYS[src] = TEMPKEYS[src] or {} TEMPKEYS[src][plate] = true end }
local immo = { GetObjekte = function(_, cid) local l = {} for _, o in pairs(IMMO) do if o.besitzer == cid then l[#l + 1] = o end end return l end,
    Objekt = function(_, id) return IMMO[tonumber(id)] end, Drinnen = function(_, src) return DRINNEN and DRINNEN[src] end }
-- ds_billing (Firmenrechnungen)
RECHNUNGEN, R_NEXT = {}, 500
local billing = {
    CreateBill = function(_, d)
        R_NEXT = R_NEXT + 1
        RECHNUNGEN[R_NEXT] = { id = R_NEXT, empfaenger = d.recipient, empfaenger_name = d.recipientName, aussteller = d.issuer, job = d.job, job_label = d.jobLabel,
            betrag = d.amount, grund = d.reason, status = 'offen', firma = d.firma, auftrag = d.auftrag }
        return R_NEXT
    end,
    FirmaRechnungen = function(_, fid)
        local a, e = {}, {}
        for _, b in pairs(RECHNUNGEN) do
            if b.firma == fid then a[#a + 1] = b end
            if b.empfaenger == 'firma:' .. fid then e[#e + 1] = b end
        end
        return { ausgang = a, eingang = e }
    end,
    Rechnung = function(_, id) return RECHNUNGEN[tonumber(id)] end,
    FirmaErledigen = function(_, id, fid)
        local b = RECHNUNGEN[tonumber(id)]
        if not b or b.empfaenger ~= 'firma:' .. fid or b.status ~= 'offen' then return nil end
        b.status = 'bezahlt'
        return b
    end,
    FirmaZuruecksetzen = function(_, id) local b = RECHNUNGEN[tonumber(id)] if b and b.status == 'bezahlt' then b.status = 'offen' return true end return false end,
    FirmaStornieren = function(_, id, fid)
        local b = RECHNUNGEN[tonumber(id)]
        if not b or b.firma ~= fid or b.status ~= 'offen' then return nil end
        b.status = 'storniert'
        return b
    end,
    FirmaAlleStornieren = function() return 0 end,
}
-- ox_doorlock (Tore an Gewerbeflächen)
TUEREN, TUER_NEXT = {}, 0
local doorlock = {
    createDoor = function(_, d) TUER_NEXT = TUER_NEXT + 1 d.id = TUER_NEXT TUEREN[TUER_NEXT] = d return TUER_NEXT end,
    getDoor = function(_, id) return TUEREN[id] end,
    setDoorState = function(_, id, st) if TUEREN[id] then TUEREN[id].state = st return true end return false end,
    removeDoor = function(_, id) TUEREN[id] = nil end,
    editDoor = function(_, id, d) for k, v in pairs(d) do TUEREN[id][k] = v ~= '' and v or nil end end,
    registerHook = function(_, ev, fn) TUER_HOOK = fn return 1 end,
    removeResourceHook = function() end,
}
exports = setmetatable({ ['Renewed-Banking'] = bank, ox_doorlock = doorlock, qbx_core = qbx, ox_inventory = ox, ds_immobilien = immo, ds_billing = billing, qbx_vehicles = qbxv, ds_vehiclekeys = vkeys,
    ds_logs = { Log = function() end }, ds_handy = { Mail = function() end } }, { __index = function() return setmetatable({}, { __index = function() return function() end end }) end,
    __call = function(_, name, fn) EXPORTIERT[name] = fn end })
EXPORTIERT = {}

-- MySQL: genug für Gründung/Personal (Eindeutigkeit von name_norm und standort wie in der echten Tabelle),
-- Journal (eindeutiger Schlüssel), Kontakte und Aufträge
DB_FIRMEN, DB_NEXT = {}, 100
BUCHUNGEN, KONTAKTE, AUFTRAEGE = {}, {}, {}
ARTIKEL, LAGERJOURNAL, BESTELLUNGEN, FZ = {}, {}, {}, {}
BONS, FRACHT = {}, {}
BETRIEBE_DB, BDIENST_DB = {}, {}
NPC_DB, TOPF, KREDITE_DB, ANTEILE_DB, HANDEL = {}, {}, {}, {}, {}
ZUSCHUSS_DB = {}
VERTRAEGE_DB, BEWERTUNGEN_DB, ANLASS_DB = {}, {}, {}
STELLEN_DB, BEWERB_DB, PROTOKOLL = {}, {}, {}
FIRMA_ALTER = os.time() - 30 * 86400
local function kopie(r) if not r then return nil end local c = {} for k, v in pairs(r) do c[k] = v end return c end
-- generisches UPDATE … SET a = ?, b = ? WHERE id = ? AND status = ? für Tabellen mit Statusmaschine
local function setzeMitStatus(t, sql, p)
    local felder = {}
    for name in sql:match('SET (.-) WHERE'):gmatch('([%w_]+) = %?') do felder[#felder + 1] = name end
    local id, von = p[#felder + 1], p[#felder + 2]
    local r = t[id]
    if not r or (sql:find('AND status = %?') and r.status ~= von) then return 0 end
    for i, name in ipairs(felder) do r[name] = p[i] end
    return 1
end
local function rows(t, fn) local l = {} for _, r in pairs(t) do if fn(r) then l[#l + 1] = r end end return l end
function limitKat(k) for _, x in ipairs(Config.LimitKategorien) do if x == k then return true end end return false end
function journalSaldo(fid)
    local s = 0
    for _, b in pairs(BUCHUNGEN) do if b.firma == fid and b.status == 'ok' then s = s + (b.richtung == 'ein' and (b.betrag - b.steuer) or -b.betrag) end end
    return s
end
MySQL = {
    insert = { await = function(sql, p)
        if sql:find('INSERT INTO ds_firmen_stellen') then
            DB_NEXT = DB_NEXT + 1
            STELLEN_DB[DB_NEXT] = { id = DB_NEXT, firma = p[1], titel = p[2], text = p[3], rolle = p[4] ~= 0 and p[4] or nil, status = 'offen', erstellt = p[5], erstellt_von = p[6] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_bewerbungen') then
            DB_NEXT = DB_NEXT + 1
            BEWERB_DB[DB_NEXT] = { id = DB_NEXT, stelle = p[1], firma = p[2], citizenid = p[3], titel = p[4], name = p[5], nummer = p[6], text = p[7], status = p[8], zeit = p[9] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_buchungen') then
            if p[10] then for _, b in pairs(BUCHUNGEN) do if b.schluessel == p[10] then error('Duplicate entry schluessel') end end end
            DB_NEXT = DB_NEXT + 1
            BUCHUNGEN[DB_NEXT] = { id = DB_NEXT, firma = p[1], richtung = p[2], betrag = p[3], steuer = p[4], kategorie = p[5], gegen_id = p[7], schluessel = p[10], status = p[11], akteur = p[12] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_kontakte') then
            DB_NEXT = DB_NEXT + 1
            KONTAKTE[DB_NEXT] = { id = DB_NEXT, firma = p[1], typ = p[2], ref = p[3], name = p[4], telefon = p[5], status = 'aktiv' }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_vertraege') then
            DB_NEXT = DB_NEXT + 1
            VERTRAEGE_DB[DB_NEXT] = { id = DB_NEXT, kaeufer = p[1], kaeufer_standort = p[2], lieferant = p[3], item = p[4], menge = p[5], preis = p[6], rhythmus = p[7], wochen = p[8],
                strafe = p[9], status = 'angeboten', naechste = 0, bis = 0, frist = 0, lieferungen = 0, ausfaelle = 0, erstellt_von = p[10] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_bewertungen') then
            DB_NEXT = DB_NEXT + 1
            BEWERTUNGEN_DB[DB_NEXT] = { id = DB_NEXT, firma = p[1], citizenid = p[2], name = p[3], sterne = p[4], text = p[5], anlass = p[6], zeit = p[7] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_npc ') then
            DB_NEXT = DB_NEXT + 1
            NPC_DB[DB_NEXT] = { id = DB_NEXT, firma = p[1], art = p[2], titel = p[3], schritte = p[4], preis = p[5], frist = p[6], status = p[7], bis = p[8], bezahlt = 0 }
            return DB_NEXT
        end
        if sql:find("INSERT INTO ds_kredite") and sql:find("'gruendung', %?, %?%)") then
            DB_NEXT = DB_NEXT + 1
            KREDITE_DB[DB_NEXT] = { id = DB_NEXT, schuldner_typ = 'firma', schuldner = p[1], name = p[2], antragsteller = p[3], betrag = p[4], wochen = p[5], zins = p[6],
                rate = p[7], rest = p[8], gezahlt = 0, faellig = p[10], mahnstufe = 0, status = 'aktiv', zweck = p[9], art = 'gruendung', entschieden_von = p[11] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_zuschuss') then
            if ZUSCHUSS_DB[p[1]] then error('Duplicate entry') end
            ZUSCHUSS_DB[p[1]] = { firma = p[2], betrag = p[3] } return 1
        end
        if sql:find('INSERT INTO ds_kredite') then
            DB_NEXT = DB_NEXT + 1
            KREDITE_DB[DB_NEXT] = { id = DB_NEXT, schuldner_typ = p[1], schuldner = p[2], name = p[3], antragsteller = p[4], betrag = p[5], wochen = p[6], zins = p[7],
                rate = p[8], rest = p[9], gezahlt = 0, faellig = 0, mahnstufe = 0, status = 'pruefung', zweck = p[10] }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_anteile ') then ANTEILE_DB[p[1] .. ':' .. p[2]] = { firma = p[1], citizenid = p[2], name = p[3], anteile = p[4] } return 1 end
        if sql:find('INSERT INTO ds_firmen_anteil_handel') then HANDEL[#HANDEL + 1] = { firma = p[1], von = p[2], an = p[3], anteile = p[4], preis = p[5] } return #HANDEL end
        if sql:find('INSERT INTO ds_firmen_betriebe ') then BETRIEBE_DB[p[1]] = { betrieb = p[1], firma = p[2], preis = p[3], seit = os.time() } return 1 end
        if sql:find('INSERT INTO ds_firmen_betriebsdienst') then BDIENST_DB[p[1]] = { citizenid = p[1], betrieb = p[2], firma = p[3], job = p[4], vorher_job = p[5] } return 1 end
        if sql:find('INSERT INTO ds_firmen_artikel') then ARTIKEL[p[1] .. ':' .. p[2]] = { firma = p[1], item = p[2], vk = p[3], b2b = p[4], ek = p[5], mindest = p[6] } return 1 end
        if sql:find('INSERT INTO ds_firmen_lagerjournal') then
            DB_NEXT = DB_NEXT + 1
            if #p == 7 then LAGERJOURNAL[#LAGERJOURNAL + 1] = { firma = p[1], standort = p[2], item = p[3], menge = 0, art = p[4] }
            else LAGERJOURNAL[#LAGERJOURNAL + 1] = { firma = p[1], standort = p[2], item = p[3], menge = p[4], art = p[5], ref = p[6], akteur = p[7] } end
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_bestellungen') then
            DB_NEXT = DB_NEXT + 1
            BESTELLUNGEN[DB_NEXT] = { id = DB_NEXT, kaeufer = p[1], kaeufer_standort = p[2], lieferant = p[3], positionen = p[4], summe = p[5],
                status = sql:find("'angenommen'") and 'angenommen' or 'offen', vertrag = sql:find('vertrag') and p[8] or nil }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_fahrzeuge') then FZ[p[1]] = { fahrzeug = p[1], firma = p[2] } return 1 end
        if sql:find('INSERT INTO ds_firmen_bons') then
            DB_NEXT = DB_NEXT + 1
            BONS[DB_NEXT] = { id = DB_NEXT, firma = p[1], standort = p[2], tisch = p[3], gast = p[4], gast_name = p[5], positionen = p[6], summe = p[7], kellner = p[8], kellner_name = p[9], status = 'offen', erstellt = os.time() }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_fracht') then
            DB_NEXT = DB_NEXT + 1
            FRACHT[DB_NEXT] = { id = DB_NEXT, bestellung = p[1], lieferant = p[2], quelle = p[3], kaeufer = p[4], ziel = p[5], spedition = p[6], preis = p[7], status = 'angefragt' }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_auftraege %(') then
            DB_NEXT = DB_NEXT + 1
            AUFTRAEGE[DB_NEXT] = { id = DB_NEXT, firma = p[1], kontakt = p[2], angebot = p[3], titel = p[4], positionen = p[6], summe = p[7], status = 'offen' }
            return DB_NEXT
        end
        DB_NEXT = DB_NEXT + 1
        if sql:find('INSERT INTO ds_firmen %(') then
            for _, r in pairs(DB_FIRMEN) do
                if r.name_norm and r.name_norm == p[8] then error('Duplicate entry name_norm') end
                if r.standort and p[1] and r.standort == p[1] then error('Duplicate entry standort') end
            end
            DB_FIRMEN[DB_NEXT] = { name_norm = p[8], standort = p[1], status = 'gruendung', inhaber = p[4] }
        end
        return DB_NEXT
    end },
    query = { await = function(sql, p)
        if sql:find('SELECT id FROM ds_firmen WHERE inhaber = %?') then local l = {} for id, r in pairs(DB_FIRMEN) do if r.inhaber == p[1] then l[#l + 1] = { id = id } end end return l end
        if sql:find('FROM ds_firmen_testprotokoll') and sql:find('DELETE') then PROTOKOLL[p[1]] = nil return {} end
        if sql:find('FROM ds_firmen_testprotokoll') then local l = {} for _, r in pairs(PROTOKOLL) do l[#l + 1] = kopie(r) end return l end
        if sql:find("DELETE FROM ds_firmen_bewerbungen WHERE citizenid LIKE") then for id, b in pairs(BEWERB_DB) do if b.citizenid:sub(1, 5) == 'TEST-' then BEWERB_DB[id] = nil end end return {} end
        if sql:find('DELETE FROM ds_firmen_standorte') then return {} end
        if sql:find('FROM ds_firmen_bewertungen GROUP BY firma') then
            local n = {} for _, b in pairs(BEWERTUNGEN_DB) do n[b.firma] = n[b.firma] or { firma = b.firma, n = 0, s = 0 } n[b.firma].n = n[b.firma].n + 1 n[b.firma].s = n[b.firma].s + b.sterne end
            local l = {} for _, x in pairs(n) do l[#l + 1] = { firma = x.firma, n = x.n, schnitt = x.s / x.n } end return l
        end
        if sql:find("FROM ds_firmen_stellen WHERE status = 'offen' GROUP BY firma") then
            local n = {} for _, x in pairs(STELLEN_DB) do if x.status == 'offen' then n[x.firma] = (n[x.firma] or 0) + 1 end end
            local l = {} for f, c in pairs(n) do l[#l + 1] = { firma = f, n = c } end return l
        end
        if sql:find("FROM ds_firmen_stellen WHERE firma = %? AND status = 'offen'") then local l = {} for _, x in pairs(STELLEN_DB) do if x.firma == p[1] and x.status == 'offen' then l[#l + 1] = kopie(x) end end return l end
        if sql:find("FROM ds_firmen_stellen WHERE status = 'offen'") then local l = {} for _, x in pairs(STELLEN_DB) do if x.status == 'offen' then l[#l + 1] = kopie(x) end end return l end
        if sql:find('FROM ds_firmen_stellen WHERE firma') then local l = {} for _, x in pairs(STELLEN_DB) do if x.firma == p[1] then l[#l + 1] = kopie(x) end end return l end
        if sql:find('FROM ds_firmen_bewerbungen WHERE citizenid') then local l = {} for _, x in pairs(BEWERB_DB) do if x.citizenid == p[1] then l[#l + 1] = kopie(x) end end table.sort(l, function(a, b) return a.id > b.id end) return l end
        if sql:find('FROM ds_firmen_bewerbungen WHERE stelle') then local l = {} for _, x in pairs(BEWERB_DB) do if x.stelle == p[1] and (x.status == 'offen' or x.status == 'gespraech') then l[#l + 1] = kopie(x) end end return l end
        if sql:find("FROM ds_firmen_bewerbungen WHERE firma = %? AND status IN") then local l = {} for _, x in pairs(BEWERB_DB) do if x.firma == p[1] and (x.status == 'offen' or x.status == 'gespraech') then l[#l + 1] = kopie(x) end end return l end
        if sql:find('FROM ds_firmen_bewerbungen') then local l = {} for _, x in pairs(BEWERB_DB) do if x.firma == p[1] then l[#l + 1] = kopie(x) end end return l end
        if sql:find('DELETE FROM ds_firmen WHERE id') then DB_FIRMEN[p[1]] = nil end
        if sql:find('DELETE FROM ds_firmen_bewertung_anlass') then ANLASS_DB[p[1] .. ':' .. p[2]] = nil return {} end
        if sql:find('FROM ds_firmen_bewertung_anlass WHERE citizenid') then
            local l = {} for _, r in pairs(ANLASS_DB) do if r.citizenid == p[1] and r.bis >= p[2] then l[#l + 1] = kopie(r) end end return l
        end
        if sql:find('FROM ds_firmen_bewertungen WHERE firma = %? GROUP BY') then
            local n = {} for _, b in pairs(BEWERTUNGEN_DB) do if b.firma == p[1] then n[b.sterne] = (n[b.sterne] or 0) + 1 end end
            local l = {} for st, c in pairs(n) do l[#l + 1] = { sterne = st, n = c } end return l
        end
        if sql:find('FROM ds_firmen_bewertungen WHERE firma') then local l = {} for _, b in pairs(BEWERTUNGEN_DB) do if b.firma == p[1] then l[#l + 1] = kopie(b) end end return l end
        if sql:find('FROM ds_firmen_vertraege WHERE bestellung IS NOT NULL') then
            local l = {} for _, v in pairs(VERTRAEGE_DB) do if v.bestellung and v.frist > 0 and v.frist <= p[1] and v.status ~= 'angeboten' then l[#l + 1] = kopie(v) end end return l
        end
        if sql:find("FROM ds_firmen_vertraege WHERE status = 'aktiv' AND naechste") then
            local l = {} for _, v in pairs(VERTRAEGE_DB) do if v.status == 'aktiv' and v.naechste <= p[1] then l[#l + 1] = kopie(v) end end table.sort(l, function(a, b) return a.id < b.id end) return l
        end
        if sql:find('FROM ds_firmen_vertraege WHERE %(kaeufer') then local l = {} for _, v in pairs(VERTRAEGE_DB) do if v.kaeufer == p[1] or v.lieferant == p[1] then l[#l + 1] = kopie(v) end end return l end
        if sql:find("FROM ds_firmen_npc WHERE fahrer = %?") then local l = {} for _, r in pairs(NPC_DB) do if r.fahrer == p[1] and r.status == 'angenommen' then l[#l + 1] = kopie(r) end end table.sort(l, function(a, b) return a.id < b.id end) return l end
        if sql:find("FROM ds_firmen_npc WHERE status IN %('angeboten', 'angenommen'%) AND firma") then local l = {} for _, r in pairs(NPC_DB) do if (r.status == 'angeboten' or r.status == 'angenommen') and r.firma == p[1] then l[#l + 1] = kopie(r) end end return l end
        if sql:find("FROM ds_firmen_vertraege WHERE status IN") then local l = {} for _, v in pairs(VERTRAEGE_DB) do if (v.status == 'angeboten' or v.status == 'aktiv' or v.status == 'gekuendigt') and (v.kaeufer == p[1] or v.lieferant == p[2]) then l[#l + 1] = kopie(v) end end return l end
        if sql:find("FROM ds_firmen_bestellungen WHERE status IN") then local l = {} for _, b in pairs(BESTELLUNGEN) do if (b.status == 'offen' or b.status == 'angenommen') and (b.kaeufer == p[1] or b.lieferant == p[2]) then l[#l + 1] = kopie(b) end end return l end
        if sql:find("FROM ds_firmen f WHERE f.status = 'aufgeloest'") then
            local l = {}
            for id, r in pairs(DB_FIRMEN) do
                if r.status == 'aufgeloest' then
                    local offen = false
                    for _, n in pairs(NPC_DB) do if n.firma == id and (n.status == 'angeboten' or n.status == 'angenommen') then offen = true end end
                    for _, v in pairs(VERTRAEGE_DB) do if (v.kaeufer == id or v.lieferant == id) and (v.status == 'angeboten' or v.status == 'aktiv' or v.status == 'gekuendigt') then offen = true end end
                    for _, b in pairs(BESTELLUNGEN) do if (b.kaeufer == id or b.lieferant == id) and (b.status == 'offen' or b.status == 'angenommen') then offen = true end end
                    if offen then l[#l + 1] = { id = id } end
                end
            end
            return l
        end
        if sql:find("FROM ds_firmen_npc WHERE status IN") then local l = {} for _, r in pairs(NPC_DB) do if (r.status == 'angeboten' or r.status == 'angenommen') and r.bis < p[1] then l[#l + 1] = kopie(r) end end return l end
        if sql:find('FROM ds_firmen_npc') then local l = {} for _, r in pairs(NPC_DB) do if r.firma == p[1] then l[#l + 1] = kopie(r) end end table.sort(l, function(a, b) return a.id > b.id end) return l end
        if sql:find('FROM ds_kredite WHERE schuldner_typ = %? AND schuldner = %? AND status IN') then
            local l = {} for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == p[1] and r.schuldner == p[2] and (r.status == 'pruefung' or r.status == 'aktiv' or r.status == 'inkasso') then l[#l + 1] = kopie(r) end end return l
        end
        if sql:find('FROM ds_kredite WHERE schuldner_typ') then local l = {} for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == p[1] and r.schuldner == p[2] then l[#l + 1] = kopie(r) end end return l end
        if sql:find("FROM ds_kredite WHERE status IN %('aktiv', 'inkasso'%) AND faellig") then
            local l = {} for _, r in pairs(KREDITE_DB) do if (r.status == 'aktiv' or r.status == 'inkasso') and r.faellig <= p[1] then l[#l + 1] = kopie(r) end end table.sort(l, function(a, b) return a.id < b.id end) return l
        end
        if sql:find('DELETE FROM ds_firmen_anteile WHERE firma = %? AND citizenid') then ANTEILE_DB[p[1] .. ':' .. p[2]] = nil return {} end
        if sql:find('DELETE FROM ds_firmen_anteile WHERE firma') then for k, r in pairs(ANTEILE_DB) do if r.firma == p[1] then ANTEILE_DB[k] = nil end end return {} end
        if sql:find('FROM ds_firmen_anteile') then local l = {} for _, r in pairs(ANTEILE_DB) do l[#l + 1] = kopie(r) end return l end
        if sql:find('DELETE FROM ds_firmen_betriebsdienst') then BDIENST_DB[p[1]] = nil return {} end
        if sql:find('DELETE FROM ds_firmen_betriebe ') then BETRIEBE_DB[p[1]] = nil return {} end
        if sql:find('FROM ds_firmen_betriebe$') or sql:find('FROM ds_firmen_betriebe ') then local l = {} for _, r in pairs(BETRIEBE_DB) do l[#l + 1] = r end return l end
        if sql:find('FROM ds_firmen_betriebsdienst') then local l = {} for _, r in pairs(BDIENST_DB) do l[#l + 1] = r end return l end
        if sql:find('SELECT DISTINCT firma FROM ds_firmen_buchungen') then
            local set, l = {}, {}
            for _, b in pairs(BUCHUNGEN) do if not set[b.firma] then set[b.firma] = true l[#l + 1] = { firma = b.firma } end end
            return l
        end
        if sql:find('DELETE FROM ds_firmen_fahrzeuge') then FZ[p[1]] = nil return {} end
        if sql:find('FROM ds_firmen_lagerjournal WHERE firma = %? AND standort = %? GROUP BY item') then
            local sum = {}
            for _, r in ipairs(LAGERJOURNAL) do if r.firma == p[1] and r.standort == p[2] then sum[r.item] = (sum[r.item] or 0) + r.menge end end
            local l = {} for item, n in pairs(sum) do l[#l + 1] = { item = item, soll = n } end
            return l
        end
        if sql:find('FROM ds_firmen_bestellungen WHERE') then
            local l = {} for _, b in pairs(BESTELLUNGEN) do if (sql:find('kaeufer = %?') and b.kaeufer == p[1]) or (sql:find('lieferant = %?') and b.lieferant == p[1]) then l[#l + 1] = { id = b.id, kaeufer = b.kaeufer, kaeufer_standort = b.kaeufer_standort, lieferant = b.lieferant, positionen = b.positionen, summe = b.summe, status = b.status, rechnung = b.rechnung } end end
            return l
        end
        if sql:find("FROM ds_firmen_bons WHERE firma = %? AND standort = %? AND tisch = %? AND status = 'serviert'") then
            local l = {} for _, b in pairs(BONS) do if b.firma == p[1] and b.standort == p[2] and b.tisch == p[3] and b.status == 'serviert' then l[#l + 1] = { id = b.id, positionen = b.positionen, summe = b.summe } end end
            table.sort(l, function(a, b) return a.id < b.id end)
            return l
        end
        if sql:find('FROM ds_firmen_bons WHERE firma = %? AND %(status') then local l = {} for _, b in pairs(BONS) do if b.firma == p[1] then local c = {} for k, v in pairs(b) do c[k] = v end l[#l + 1] = c end end return l end
        if sql:find('FROM ds_firmen_fracht WHERE spedition') then local l = {} for _, f in pairs(FRACHT) do if f.spedition == p[1] then local c = {} for k, v in pairs(f) do c[k] = v end l[#l + 1] = c end end return l end
        if sql:find('FROM ds_firmen_auftraege a') then return rows(AUFTRAEGE, function(r) return r.firma == p[1] and (not p[2] or r.zugewiesen == p[2]) end) end
        return {}
    end },
    update = { await = function(sql, p)
        if sql:find('DELETE FROM ds_firmen_npc ') then local n = 0 for id, r in pairs(NPC_DB) do if r.status ~= 'angeboten' and r.status ~= 'angenommen' and r.bis < p[1] then NPC_DB[id] = nil n = n + 1 end end return n end
        if sql:find('DELETE FROM ds_firmen_bewertung_anlass WHERE firma') then
            local k = p[1] .. ':' .. p[2] local r = ANLASS_DB[k] if r and r.bis >= p[3] then ANLASS_DB[k] = nil return 1 end return 0
        end
        if sql:find('DELETE FROM ds_firmen_bewertung_anlass WHERE bis') then local n = 0 for k, r in pairs(ANLASS_DB) do if r.bis < p[1] then ANLASS_DB[k] = nil n = n + 1 end end return n end
        if sql:find('DELETE FROM ds_firmen_npc_topf') then local n = 0 for w in pairs(TOPF) do if w < p[1] then TOPF[w] = nil n = n + 1 end end return n end
        if sql:find("UPDATE ds_firmen_bewerbungen SET status = 'zurueckgezogen'") then
            local b = BEWERB_DB[p[2]] if b and b.citizenid == p[3] and (b.status == 'offen' or b.status == 'gespraech') then b.status = 'zurueckgezogen' return 1 end return 0
        end
        if sql:find("UPDATE ds_firmen_bewerbungen SET status = 'abgelehnt'") then local b = BEWERB_DB[p[3]] if b and b.status == p[4] then b.status, b.antwort = 'abgelehnt', p[1] return 1 end return 0 end
        if sql:find('UPDATE ds_firmen_bewerbungen SET status = %?') then local b = BEWERB_DB[p[5]] if b and b.status == p[6] then b.status, b.antwort, b.bearbeitet_von = p[1], p[2], p[4] return 1 end return 0 end
        if sql:find('DELETE FROM ds_firmen_bewerbungen') then local n = 0 for id, b in pairs(BEWERB_DB) do if b.status ~= 'offen' and b.status ~= 'gespraech' and b.zeit < p[1] then BEWERB_DB[id] = nil n = n + 1 end end return n end
        if sql:find("UPDATE ds_firmen_stellen SET status = 'geschlossen' WHERE id") then local x = STELLEN_DB[p[1]] if x and x.firma == p[2] and x.status == 'offen' then x.status = 'geschlossen' return 1 end return 0 end
        if sql:find("UPDATE ds_firmen_stellen SET status = 'geschlossen' WHERE firma") then local n = 0 for _, x in pairs(STELLEN_DB) do if x.firma == p[1] and x.status == 'offen' then x.status = 'geschlossen' n = n + 1 end end return n end
        if sql:find('UPDATE ds_firmen_stellen SET titel') then local x = STELLEN_DB[p[4]] if x and x.firma == p[5] and x.status == 'offen' then x.titel, x.text, x.rolle = p[1], p[2], p[3] ~= 0 and p[3] or nil return 1 end return 0 end
        if sql:find('INSERT INTO ds_firmen_testprotokoll') then PROTOKOLL[p[1]] = { punkt = p[1], status = p[2], notiz = p[3], tester = p[4], zeit = p[5] } return 1 end
        if sql:find('UPDATE ds_kredite SET faellig') then local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner == p[2] and (r.status == 'aktiv' or r.status == 'inkasso') then r.faellig = p[1] n = n + 1 end end return n end
        if sql:find("UPDATE ds_kredite SET status = 'storniert'") then local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner == p[1] and r.status == 'abgeschrieben' then r.status = 'storniert' n = n + 1 end end return n end
        if sql:find('UPDATE ds_firmen_vertraege SET naechste = %? WHERE %(kaeufer') then local n = 0 for _, v in pairs(VERTRAEGE_DB) do if (v.kaeufer == p[2] or v.lieferant == p[3]) and v.status == 'aktiv' then v.naechste = p[1] n = n + 1 end end return n end
        if sql:find('UPDATE ds_firmen_buchungen SET status') then BUCHUNGEN[p[2]].status = p[1] return 1 end
        if sql:find('INSERT INTO ds_firmen_bewertung_anlass') then ANLASS_DB[p[1] .. ':' .. p[2]] = { firma = p[1], citizenid = p[2], anlass = p[3], bis = p[4] } return 1 end
        if sql:find('UPDATE ds_firmen_vertraege SET frist = 0') then local v = VERTRAEGE_DB[p[1]] if v.frist > 0 then v.frist = 0 return 1 end return 0 end
        if sql:find('UPDATE ds_firmen_vertraege SET ausfaelle') then VERTRAEGE_DB[p[1]].ausfaelle = VERTRAEGE_DB[p[1]].ausfaelle + 1 return 1 end
        if sql:find('UPDATE ds_firmen_vertraege SET naechste = %?, bestellung') then
            local v = VERTRAEGE_DB[p[4]] if v and v.status == 'aktiv' then v.naechste, v.bestellung, v.frist, v.lieferungen = p[1], p[2], p[3], v.lieferungen + 1 return 1 end return 0
        end
        if sql:find('UPDATE ds_firmen_vertraege SET') then return setzeMitStatus(VERTRAEGE_DB, sql, p) end
        if sql:find('INSERT INTO ds_firmen_npc_topf') then TOPF[p[1]] = (TOPF[p[1]] or 0) + p[2] return 1 end
        if sql:find("UPDATE ds_firmen_npc SET schritte") then local r = NPC_DB[p[2]] if r and r.status == 'angenommen' then r.schritte = p[1] return 1 end return 0 end
        if sql:find('UPDATE ds_firmen_npc SET') then return setzeMitStatus(NPC_DB, sql, p) end
        if sql:find("UPDATE ds_kredite SET status = 'aktiv'") then local r = KREDITE_DB[p[3]] if r and r.status == 'pruefung' then r.status, r.faellig, r.entschieden_von = 'aktiv', p[1], p[2] return 1 end return 0 end
        if sql:find("UPDATE ds_kredite SET status = 'storniert', rest = 0 WHERE id") then local r = KREDITE_DB[p[1]] if r then r.status, r.rest = 'storniert', 0 return 1 end return 0 end
        if sql:find('DELETE FROM ds_firmen_zuschuss') then ZUSCHUSS_DB[p[1]] = nil return 1 end
        if sql:find("UPDATE ds_kredite SET status = 'abgelehnt'") then local r = KREDITE_DB[p[2]] if r then r.status = 'abgelehnt' return 1 end return 0 end
        if sql:find('UPDATE ds_kredite SET rest = %?, gezahlt = %?, mahnstufe = %?, status = %?, faellig') then
            local r = KREDITE_DB[p[6]] if r and r.faellig == p[7] then r.rest, r.gezahlt, r.mahnstufe, r.status, r.faellig = p[1], p[2], p[3], p[4], p[5] return 1 end return 0
        end
        if sql:find('UPDATE ds_kredite SET rest = %?') then local r = KREDITE_DB[p[5]] r.rest, r.gezahlt, r.mahnstufe, r.status = p[1], p[2], p[3], p[4] return 1 end
        if sql:find('UPDATE ds_kredite SET gezahlt = gezahlt %+ rest') then local r = KREDITE_DB[p[1]] r.gezahlt, r.rest, r.status, r.mahnstufe = r.gezahlt + r.rest, 0, 'getilgt', 0 return 1 end
        do
            local nach, von = sql:match("UPDATE ds_firmen_bestellungen SET status = '(%w+)' WHERE id = %? AND status = '(%w+)'")
            if nach then local b = BESTELLUNGEN[p[1]] if b and b.status == von then b.status = nach return 1 end return 0 end
        end
        if sql:find('UPDATE ds_firmen_bons SET status = %? WHERE id IN') then
            local n = 0
            for i = 2, #p - 1 do local b = BONS[p[i]] if b and b.status == p[#p] then b.status = p[1] n = n + 1 end end
            return n
        end
        if sql:find('UPDATE ds_firmen_bons SET rechnung = %? WHERE id IN') then for i = 2, #p do if BONS[p[i]] then BONS[p[i]].rechnung = p[1] end end return #p - 1 end
        if sql:find('UPDATE ds_firmen_bons SET') then return setzeMitStatus(BONS, sql, p) end
        if sql:find('UPDATE ds_firmen_fracht SET') then return setzeMitStatus(FRACHT, sql, p) end
        if sql:find('UPDATE ds_firmen_bestellungen SET status') then
            local b = BESTELLUNGEN[p[2]]
            if b and b.status == p[3] then b.status = p[1] return 1 end
            return 0
        end
        if sql:find('UPDATE ds_firmen_bestellungen SET rechnung') then BESTELLUNGEN[p[2]].rechnung = p[1] return 1 end
        if sql:find('UPDATE ds_firmen_auftraege SET status = %? WHERE id = %? AND status = %?') then
            local a = AUFTRAEGE[p[2]]
            if a and a.status == p[3] then a.status = p[1] return 1 end
            return 0
        end
        if sql:find('UPDATE ds_firmen_auftraege SET zugewiesen') then AUFTRAEGE[p[3]].zugewiesen = p[1] AUFTRAEGE[p[3]].zugewiesen_name = p[2] return 1 end
        if sql:find('UPDATE ds_firmen_auftraege SET rechnung') then AUFTRAEGE[p[2]].rechnung = p[1] return 1 end
        if sql:find("status = 'fehlgeschlagen'") or sql:find("status = 'aufgeloest'") then DB_FIRMEN[p[1]].name_norm = nil DB_FIRMEN[p[1]].standort = nil end
        if sql:find("SET status = 'aufgeloest'") then DB_FIRMEN[p[1]].status = 'aufgeloest' end
        return 1
    end },
    scalar = { await = function(sql, p)
        if sql:find("SELECT id FROM ds_firmen_stellen WHERE firma = %? AND status = 'offen'") then local best for _, x in pairs(STELLEN_DB) do if x.firma == p[1] and x.status == 'offen' and (not best or x.id > best) then best = x.id end end return best end
        if sql:find('FROM ds_firmen_bewerbungen WHERE stelle = %? AND citizenid') then local n = 0 for _, b in pairs(BEWERB_DB) do if b.stelle == p[1] and b.citizenid == p[2] and (b.status == 'offen' or b.status == 'gespraech') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_bewerbungen WHERE citizenid') then local n = 0 for _, b in pairs(BEWERB_DB) do if b.citizenid == p[1] and (b.status == 'offen' or b.status == 'gespraech') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_bewerbungen WHERE firma') then local n = 0 for _, b in pairs(BEWERB_DB) do if b.firma == p[1] and (b.status == 'offen' or b.status == 'gespraech') then n = n + 1 end end return n end
        if sql:find("FROM ds_firmen_stellen WHERE firma = %? AND status = 'offen'") then local n = 0 for _, x in pairs(STELLEN_DB) do if x.firma == p[1] and x.status == 'offen' then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_vertraege WHERE %(kaeufer') then local n = 0 for _, v in pairs(VERTRAEGE_DB) do if (v.kaeufer == p[1] or v.lieferant == p[2]) and (v.status == 'angeboten' or v.status == 'aktiv') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_bewertungen WHERE citizenid') then local n = 0 for _, b in pairs(BEWERTUNGEN_DB) do if b.citizenid == p[1] and b.firma == p[2] and b.zeit >= p[3] then n = n + 1 end end return n end
        if sql:find('SELECT version FROM ds_firmen_schema') then return DB.zielVersion end
        if sql:find('SELECT summe FROM ds_firmen_npc_topf') then return TOPF[p[1]] end
        if sql:find("FROM ds_firmen_npc WHERE firma = %? AND status = 'angeboten'") then local n = 0 for _, r in pairs(NPC_DB) do if r.firma == p[1] and r.status == 'angeboten' then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_npc WHERE firma = %? AND angenommen >=') then local n = 0 for _, r in pairs(NPC_DB) do if r.firma == p[1] and (r.angenommen or 0) >= p[2] then n = n + 1 end end return n end
        if sql:find('SUM%(bezahlt%)') then local n = 0 for _, r in pairs(NPC_DB) do if r.firma == p[1] and (r.erledigt or 0) >= p[2] then n = n + (r.bezahlt or 0) end end return n end
        if sql:find("art = 'gruendung' AND status IN") then
            local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == 'firma' and r.schuldner == p[1] and r.art == 'gruendung' and (r.status == 'pruefung' or r.status == 'aktiv' or r.status == 'inkasso') then n = n + 1 end end return n
        end
        if sql:find('SELECT firma FROM ds_firmen_zuschuss') then return ZUSCHUSS_DB[p[1]] and ZUSCHUSS_DB[p[1]].firma or nil end
        if sql:find("schuldner_typ = 'person' AND schuldner = %? AND status = 'abgeschrieben'") then
            local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == 'person' and r.schuldner == p[1] and r.status == 'abgeschrieben' then n = n + 1 end end return n
        end
        if sql:find("schuldner_typ = 'firma' AND status = 'abgeschrieben' AND schuldner IN") then
            local ids = {} for _, v in ipairs(p) do ids[v] = true end
            local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == 'firma' and ids[r.schuldner] and r.status == 'abgeschrieben' then n = n + 1 end end return n
        end
        if sql:find("FROM ds_kredite WHERE schuldner_typ = %? AND schuldner = %? AND status = 'abgeschrieben'") then
            local n = 0 for _, r in pairs(KREDITE_DB) do if r.schuldner_typ == p[1] and r.schuldner == p[2] and r.status == 'abgeschrieben' then n = n + 1 end end return n
        end
        if sql:find('UNIX_TIMESTAMP%(erstellt%) FROM ds_firmen WHERE') then return FIRMA_ALTER end
        if sql:find("SUM%(betrag %- steuer%), 0%) FROM ds_firmen_buchungen WHERE firma = %? AND richtung = 'ein'") then
            local guv = {} for i = 2, #p do guv[p[i]] = true end
            local n = 0 for _, b in pairs(BUCHUNGEN) do if b.firma == p[1] and b.richtung == 'ein' and b.status == 'ok' and guv[b.kategorie] then n = n + b.betrag - b.steuer end end return n
        end
        if sql:find('SELECT vorher_job FROM ds_firmen_betriebsdienst') then return BDIENST_DB[p[1]] and BDIENST_DB[p[1]].vorher_job end
        if sql:find('name_norm = %?') then for _, r in pairs(DB_FIRMEN) do if r.name_norm == p[1] then return 1 end end return 0 end
        if sql:find('FROM ds_firmen_buchungen WHERE schluessel') then return #rows(BUCHUNGEN, function(b) return b.schluessel == p[1] end) end
        if sql:find('SUM%(CASE WHEN richtung') then return journalSaldo(p[1]) end
        if sql:find('FROM ds_firmen_buchungen WHERE firma = %? AND akteur = %?') then
            local s = 0
            for _, b in pairs(BUCHUNGEN) do
                if b.firma == p[1] and b.akteur == p[2] and b.richtung == 'aus' and b.status == 'ok' and limitKat(b.kategorie) then s = s + b.betrag end
            end
            return s
        end
        if sql:find("FROM ds_firmen_lagerjournal WHERE firma = %? AND standort = %? AND art IN") then
            local n = 0 for _, r in ipairs(LAGERJOURNAL) do if r.firma == p[1] and r.standort == p[2] and (r.art == 'anfangsbestand' or r.art == 'inventur') then n = n + 1 end end
            return n
        end
        if sql:find('FROM ds_firmen_bons WHERE firma = %? AND status IN') then local n = 0 for _, b in pairs(BONS) do if b.firma == p[1] and (b.status == 'offen' or b.status == 'zubereitung' or b.status == 'fertig') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_bestellungen WHERE kaeufer') then local n = 0 for _, b in pairs(BESTELLUNGEN) do if b.kaeufer == p[1] and (b.status == 'offen' or b.status == 'angenommen') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_auftraege WHERE firma') then return #rows(AUFTRAEGE, function(a) return a.firma == p[1] and a.status ~= 'bezahlt' and a.status ~= 'storniert' end) end
        return 0
    end },
    single = { await = function(sql, p)
        if sql:find('FROM ds_firmen_stellen WHERE id') then return kopie(STELLEN_DB[p[1]]) end
        if sql:find('FROM ds_firmen_bewerbungen WHERE id') then return kopie(BEWERB_DB[p[1]]) end
        if sql:find('FROM ds_firmen_betriebsdienst WHERE citizenid') then return BDIENST_DB[p[1]] end
        if sql:find('FROM ds_firmen_npc WHERE id') then return kopie(NPC_DB[p[1]]) end
        if sql:find('FROM ds_firmen_vertraege WHERE id') then return kopie(VERTRAEGE_DB[p[1]]) end
        if sql:find('FROM ds_firmen_bewertung_anlass WHERE firma') then return kopie(ANLASS_DB[p[1] .. ':' .. p[2]]) end
        if sql:find('AVG%(sterne%)') then
            local n, sum = 0, 0 for _, b in pairs(BEWERTUNGEN_DB) do if b.firma == p[1] then n, sum = n + 1, sum + b.sterne end end
            return { n = n, schnitt = n > 0 and sum / n or 0 }
        end
        if sql:find('FROM ds_kredite WHERE id') then return kopie(KREDITE_DB[p[1]]) end
        if sql:find('FROM ds_firmen_kontakte WHERE id') then local k = KONTAKTE[p[1]] return k and k.firma == p[2] and k.status == 'aktiv' and k or nil end
        if sql:find('FROM ds_firmen_kontakte WHERE firma') then for _, k in pairs(KONTAKTE) do if k.firma == p[1] and k.typ == p[2] and k.ref == p[3] then return k end end return nil end
        local function kopie(r) if not r then return nil end local c = {} for k, v in pairs(r) do c[k] = v end return c end
        if sql:find('FROM ds_firmen_bons WHERE id') then local b = BONS[p[1]] return b and b.firma == p[2] and kopie(b) or nil end
        if sql:find('FROM ds_firmen_fracht WHERE id') then return kopie(FRACHT[p[1]]) end
        if sql:find('FROM ds_firmen_fracht WHERE bestellung') then
            local best for _, f in pairs(FRACHT) do if f.bestellung == p[1] and (not sql:find('status IN') or f.status == 'angefragt' or f.status == 'angenommen') and (not best or f.id > best.id) then best = f end end
            return kopie(best)
        end
        if sql:find('FROM ds_firmen_bestellungen WHERE id') then local b = BESTELLUNGEN[p[1]] if not b then return nil end local c = {} for k, v in pairs(b) do c[k] = v end return c end
        if sql:find('FROM ds_firmen_auftraege WHERE id') then local a = AUFTRAEGE[p[1]] return a and a.firma == p[2] and a or nil end
        return nil
    end },
}
setmetatable(MySQL.insert, { __call = function(_, ...) return MySQL.insert.await(...) end })
