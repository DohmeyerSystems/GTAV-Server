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
function GetEntityCoords(ped) return POS[ped] or vec3(0, 0, 0) end
function GetEntityHeading() return 0.0 end
function TriggerClientEvent(name, src, data) EVENTS[#EVENTS + 1] = { name = name, src = src } end
function AddEventHandler() end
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
local ox = setmetatable({ GetInventoryItems = function() return {} end, Items = function(_, n) return { label = n } end, Search = function() return 0 end }, { __index = function() return function() return true end end })
IMMO = {}
local immo = { GetObjekte = function(_, cid) local l = {} for _, o in pairs(IMMO) do if o.besitzer == cid then l[#l + 1] = o end end return l end,
    Objekt = function(_, id) return IMMO[tonumber(id)] end, Drinnen = function(_, src) return DRINNEN and DRINNEN[src] end }
exports = setmetatable({ ['Renewed-Banking'] = bank, qbx_core = qbx, ox_inventory = ox, ds_immobilien = immo,
    ds_logs = { Log = function() end }, ds_handy = { Mail = function() end } }, { __index = function() return setmetatable({}, { __index = function() return function() end end }) end })

-- MySQL: genug für Gründung/Personal (Eindeutigkeit von name_norm und standort wie in der echten Tabelle)
DB_FIRMEN, DB_NEXT = {}, 100
MySQL = {
    insert = { await = function(sql, p)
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
        return {}
    end },
    update = { await = function(sql, p)
        if sql:find("status = 'fehlgeschlagen'") or sql:find("status = 'aufgeloest'") then DB_FIRMEN[p[1]].name_norm = nil DB_FIRMEN[p[1]].standort = nil end
        return 1
    end },
    scalar = { await = function(sql, p)
        if sql:find('name_norm = %?') then for _, r in pairs(DB_FIRMEN) do if r.name_norm == p[1] then return 1 end end return 0 end
        return 0
    end },
    single = { await = function() return nil end },
}
setmetatable(MySQL.insert, { __call = function(_, ...) return MySQL.insert.await(...) end })
