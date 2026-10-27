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
function GetResourceKvpString() return nil end
function SetResourceKvp() end
function IsPlayerAceAllowed() return false end
function GetPlayerName(src) return 'Spieler' .. src end
function GetPlayers() local l = {} for id in pairs(SPIELER) do l[#l + 1] = tostring(id) end return l end
function GetPlayerPed(src) return src end
function GetEntityCoords(ped) return POS[ped] or (ENTITY[ped] and ENTITY[ped].pos) or vec3(0, 0, 0) end
function GetEntityHeading() return 0.0 end
function TriggerClientEvent(name, src, data) EVENTS[#EVENTS + 1] = { name = name, src = src } end
EVENT_HANDLERS = {}
function AddEventHandler(name, fn) EVENT_HANDLERS[name] = fn return name end
ENTITY = {}
function Entity(e) ENTITY[e] = ENTITY[e] or { state = {} } return ENTITY[e] end
function DoesEntityExist(e) return ENTITY[e] ~= nil end
function RegisterNetEvent() end
function print() end
GlobalState = {}
EVENTS = {}
CALLBACKS = {}
ZUSTIMMUNG = true
lib = {
    callback = { register = function(n, fn) CALLBACKS[n] = fn end, await = function(name) if name == 'ds_firmen:client:zustimmung' then return ZUSTIMMUNG end end },
    addCommand = function() end, notify = function() end,
    math = { groupdigits = function(v) return tostring(v) end },
}

-- Spieler (Qbox)
SPIELER, POS = {}, {}
function spieler(src, cid, geld)
    local p = { PlayerData = { source = src, citizenid = cid, charinfo = { firstname = 'Vorname' .. src, lastname = 'Nach' }, money = { bank = geld or 0, cash = 0 } } }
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
local qbx = {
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
INV = {}
local function inv(id) INV[id] = INV[id] or {} return INV[id] end
local ox = setmetatable({
    GetInventoryItems = function(_, id) local l = {} for name, n in pairs(INV[id] or {}) do if n > 0 then l[#l + 1] = { name = name, count = n, metadata = {} } end end return l end,
    Items = function(_, n) if n == 'gibtsnicht' then return nil end return { label = n } end,
    Search = function(_, id, _, item) return (INV[id] or {})[item] or 0 end,
    AddItem = function(_, id, item, n) if KEIN_PLATZ == id then return false end inv(id)[item] = (inv(id)[item] or 0) + n return true end,
    RemoveItem = function(_, id, item, n) local i = inv(id) if (i[item] or 0) < n then return false end i[item] = i[item] - n return true end,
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
exports = setmetatable({ ['Renewed-Banking'] = bank, qbx_core = qbx, ox_inventory = ox, ds_immobilien = immo, ds_billing = billing, qbx_vehicles = qbxv, ds_vehiclekeys = vkeys,
    ds_logs = { Log = function() end }, ds_handy = { Mail = function() end } }, { __index = function() return setmetatable({}, { __index = function() return function() end end }) end })

-- MySQL: genug für Gründung/Personal (Eindeutigkeit von name_norm und standort wie in der echten Tabelle),
-- Journal (eindeutiger Schlüssel), Kontakte und Aufträge
DB_FIRMEN, DB_NEXT = {}, 100
BUCHUNGEN, KONTAKTE, AUFTRAEGE = {}, {}, {}
ARTIKEL, LAGERJOURNAL, BESTELLUNGEN, FZ = {}, {}, {}, {}
local function rows(t, fn) local l = {} for _, r in pairs(t) do if fn(r) then l[#l + 1] = r end end return l end
function limitKat(k) for _, x in ipairs(Config.LimitKategorien) do if x == k then return true end end return false end
function journalSaldo(fid)
    local s = 0
    for _, b in pairs(BUCHUNGEN) do if b.firma == fid and b.status == 'ok' then s = s + (b.richtung == 'ein' and (b.betrag - b.steuer) or -b.betrag) end end
    return s
end
MySQL = {
    insert = { await = function(sql, p)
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
        if sql:find('INSERT INTO ds_firmen_artikel') then ARTIKEL[p[1] .. ':' .. p[2]] = { firma = p[1], item = p[2], vk = p[3], b2b = p[4], ek = p[5], mindest = p[6] } return 1 end
        if sql:find('INSERT INTO ds_firmen_lagerjournal') then
            DB_NEXT = DB_NEXT + 1
            if #p == 7 then LAGERJOURNAL[#LAGERJOURNAL + 1] = { firma = p[1], standort = p[2], item = p[3], menge = 0, art = p[4] }
            else LAGERJOURNAL[#LAGERJOURNAL + 1] = { firma = p[1], standort = p[2], item = p[3], menge = p[4], art = p[5], ref = p[6], akteur = p[7] } end
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_bestellungen') then
            DB_NEXT = DB_NEXT + 1
            BESTELLUNGEN[DB_NEXT] = { id = DB_NEXT, kaeufer = p[1], kaeufer_standort = p[2], lieferant = p[3], positionen = p[4], summe = p[5], status = 'offen' }
            return DB_NEXT
        end
        if sql:find('INSERT INTO ds_firmen_fahrzeuge') then FZ[p[1]] = { fahrzeug = p[1], firma = p[2] } return 1 end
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
            DB_FIRMEN[DB_NEXT] = { name_norm = p[8], standort = p[1], status = 'gruendung' }
        end
        return DB_NEXT
    end },
    query = { await = function(sql, p)
        if sql:find('DELETE FROM ds_firmen WHERE id') then DB_FIRMEN[p[1]] = nil end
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
        if sql:find('FROM ds_firmen_auftraege a') then return rows(AUFTRAEGE, function(r) return r.firma == p[1] and (not p[2] or r.zugewiesen == p[2]) end) end
        return {}
    end },
    update = { await = function(sql, p)
        if sql:find('UPDATE ds_firmen_buchungen SET status') then BUCHUNGEN[p[2]].status = p[1] return 1 end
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
        return 1
    end },
    scalar = { await = function(sql, p)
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
        if sql:find('FROM ds_firmen_bestellungen WHERE kaeufer') then local n = 0 for _, b in pairs(BESTELLUNGEN) do if b.kaeufer == p[1] and (b.status == 'offen' or b.status == 'angenommen') then n = n + 1 end end return n end
        if sql:find('FROM ds_firmen_auftraege WHERE firma') then return #rows(AUFTRAEGE, function(a) return a.firma == p[1] and a.status ~= 'bezahlt' and a.status ~= 'storniert' end) end
        return 0
    end },
    single = { await = function(sql, p)
        if sql:find('FROM ds_firmen_kontakte WHERE id') then local k = KONTAKTE[p[1]] return k and k.firma == p[2] and k.status == 'aktiv' and k or nil end
        if sql:find('FROM ds_firmen_kontakte WHERE firma') then for _, k in pairs(KONTAKTE) do if k.firma == p[1] and k.typ == p[2] and k.ref == p[3] then return k end end return nil end
        if sql:find('FROM ds_firmen_bestellungen WHERE id') then local b = BESTELLUNGEN[p[1]] if not b then return nil end local c = {} for k, v in pairs(b) do c[k] = v end return c end
        if sql:find('FROM ds_firmen_auftraege WHERE id') then local a = AUFTRAEGE[p[1]] return a and a.firma == p[2] and a or nil end
        return nil
    end },
}
setmetatable(MySQL.insert, { __call = function(_, ...) return MySQL.insert.await(...) end })
