--[[
    Locale loading:
      1. locales/<Config.Locale>.json — active language
      2. locales/en.json — fallback for missing keys when Config.Locale is not en

    The language is a setting, so this is reloadable: LoadLocale(code) refills the SAME
    table in place, because the bootstrap payload hands `_T` itself to the NUI and other
    modules already hold the reference.
]]

local RESOURCE = GetCurrentResourceName()
local DEFAULT  = 'en'

_T = _T or {}
LocaleCode = nil

local function read(code)
    if type(code) ~= 'string' or code == '' then return nil end
    local raw = LoadResourceFile(RESOURCE, ('locales/%s.json'):format(code))
    if not raw then return nil end
    local ok, data = pcall(json.decode, raw)
    if ok and type(data) == 'table' then return data end
    print(('^1[qs-mlocreator]^7 locales/%s.json is not valid JSON.'):format(code))
    return nil
end

-- Recursive fill: anything an incomplete translation is missing comes from English, so a
-- blank never appears on screen.
local function mergeMissing(target, source, path, counter)
    for k, v in pairs(source) do
        if target[k] == nil then
            target[k] = v
            counter.n = counter.n + 1
            if Config.Debug then
                print(('^3[qs-mlocreator]^7 Locale is missing key `%s`, falling back to en.'):format(path .. k))
            end
        elseif type(v) == 'table' and type(target[k]) == 'table' then
            mergeMissing(target[k], v, path .. k .. '.', counter)
        end
    end
end

---@param code string
---@return string the language that was actually loaded
function LoadLocale(code)
    if type(code) ~= 'string' or code == '' then code = DEFAULT end

    local data = read(code)
    if not data and code ~= DEFAULT then
        print(('^3[qs-mlocreator]^1 WARNING: ^7Locale %s does not exist, falling back to default (en).'):format(code))
        code = DEFAULT
        data = read(DEFAULT)
    end

    -- Never raise: this is a shared_script, so an error here takes the whole resource down
    -- rather than a few texts. Say so loudly and carry on; keys show as `missing_<key>`.
    if not data then
        print(('^1[qs-mlocreator] ERROR: ^7could not load locales/%s.json — every text will show as its key.'):format(DEFAULT))
        data = {}
    end

    local counter = { n = 0 }
    if code ~= DEFAULT then
        local en = read(DEFAULT)
        if en then mergeMissing(data, en, '', counter) end
    end

    for k in pairs(_T) do _T[k] = nil end
    for k, v in pairs(data) do _T[k] = v end

    LocaleCode = code

    if counter.n > 0 and IsDuplicityVersion() then
        -- en.json is the source of truth; other languages may lag behind after updates
        print(('^3[qs-mlocreator]^7 Locale %s: %d key(s) not translated yet, showing English for those.'):format(code, counter.n))
    end

    return code
end

---@param key string
---@param params? table
---@return string
function _L(key, params)
    -- One of a thing: the key's _one form when the locale has one, as i18next does in the NUI.
    if params and tonumber(params.count) == 1 then
        local one = _T
        for k in (key .. '_one'):gmatch('[^.]+') do
            one = type(one) == 'table' and one[k] or nil
            if one == nil then break end
        end
        if type(one) == 'string' then key = key .. '_one' end
    end
    local value = _T
    for k in key:gmatch('[^.]+') do
        value = type(value) == 'table' and value[k] or nil
        if value == nil then
            print('Missing locale for: ' .. key)
            return 'missing_' .. key
        end
    end
    if type(value) ~= 'string' then return 'missing_' .. key end
    if params then
        for k, v in pairs(params) do
            if type(v) == 'string' or type(v) == 'number' then
                value = value:gsub('{{' .. k .. '}}', tostring(v))
            end
        end
    end
    return value
end

_G['i18n'] = { t = _L }

LoadLocale(Config.Locale)
