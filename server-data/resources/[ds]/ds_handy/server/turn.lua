-- TURN-Zugang für Videoanrufe (coturn mit use-auth-secret): zeitlich begrenzte Zugangsdaten.
-- Benutzer = Ablaufzeit:Kennung, Passwort = Base64(HMAC-SHA1(Geheimnis, Benutzer)). Das Geheimnis bleibt auf dem Server
-- (Convar ds_handy:turn_secret in secrets.cfg), Spieler bekommen nur Zugangsdaten, die nach Config.Telefon.turnGueltig ablaufen.
Turn = {}

local M32 = 0xffffffff
local function rol(x, n) return ((x << n) | (x >> (32 - n))) & M32 end

local function sha1(msg)
    local h0, h1, h2, h3, h4 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
    local len = #msg
    msg = msg .. '\128' .. string.rep('\0', (55 - len) % 64) .. string.pack('>I8', len * 8)
    for block = 1, #msg, 64 do
        local w = {}
        for i = 0, 15 do w[i] = string.unpack('>I4', msg, block + i * 4) end
        for i = 16, 79 do w[i] = rol(w[i - 3] ~ w[i - 8] ~ w[i - 14] ~ w[i - 16], 1) end
        local a, b, c, d, e = h0, h1, h2, h3, h4
        for i = 0, 79 do
            local f, k
            if i < 20 then f, k = (b & c) | ((~b) & d), 0x5A827999
            elseif i < 40 then f, k = b ~ c ~ d, 0x6ED9EBA1
            elseif i < 60 then f, k = (b & c) | (b & d) | (c & d), 0x8F1BBCDC
            else f, k = b ~ c ~ d, 0xCA62C1D6 end
            local t = (rol(a, 5) + (f & M32) + e + k + w[i]) & M32
            e, d, c, b, a = d, c, rol(b, 30), a, t
        end
        h0, h1, h2, h3, h4 = (h0 + a) & M32, (h1 + b) & M32, (h2 + c) & M32, (h3 + d) & M32, (h4 + e) & M32
    end
    return string.pack('>I4I4I4I4I4', h0, h1, h2, h3, h4)
end

local function hmacSha1(key, msg)
    if #key > 64 then key = sha1(key) end
    key = key .. string.rep('\0', 64 - #key)
    local ipad = key:gsub('.', function(c) return string.char(c:byte() ~ 0x36) end)
    local opad = key:gsub('.', function(c) return string.char(c:byte() ~ 0x5c) end)
    return sha1(opad .. sha1(ipad .. msg))
end

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local function base64(s)
    return ((s:gsub('.', function(x)
        local r, b = '', x:byte()
        for i = 8, 1, -1 do r = r .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and '1' or '0') end
        return r
    end) .. '0000'):gsub('%d%d%d?%d?%d?%d?', function(x)
        if #x < 6 then return '' end
        local c = 0
        for i = 1, 6 do c = c + (x:sub(i, i) == '1' and 2 ^ (6 - i) or 0) end
        return B64:sub(c + 1, c + 1)
    end) .. ({ '', '==', '=' })[#s % 3 + 1])
end

Turn.sha1, Turn.hmacSha1, Turn.base64 = sha1, hmacSha1, base64

---ICE-Server für einen Spieler: öffentliche STUN-Server, dazu TURN, wenn eingerichtet
function Turn.iceServer(kennung, jetzt)
    local l = {}
    for _, u in ipairs((Config.Telefon or {}).stun or { 'stun:stun.l.google.com:19302' }) do l[#l + 1] = { urls = u } end
    local url, geheim = GetConvar('ds_handy:turn_url', ''), GetConvar('ds_handy:turn_secret', '')
    if url ~= '' and geheim ~= '' then
        local benutzer = ('%d:%s'):format((jetzt or os.time()) + ((Config.Telefon or {}).turnGueltig or 3600), tostring(kennung):gsub('[^%w]', ''))
        local urls = {}
        for u in url:gmatch('[^,%s]+') do urls[#urls + 1] = u end
        l[#l + 1] = { urls = urls, username = benutzer, credential = base64(hmacSha1(geheim, benutzer)) }
    end
    return l
end
