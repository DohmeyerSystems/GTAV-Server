-- Prüft alle Eingaben aus dem Erstellungsformular serverseitig.
-- Der Client prüft nur für schnelles Feedback; maßgeblich ist dieser Code.

local SEPARATORS = { [32] = true, [39] = true, [45] = true } -- Leerzeichen, ', -

---@param cp integer
local function isLetter(cp)
    return (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122)
        or (cp >= 0xC0 and cp <= 0xFF and cp ~= 0xD7 and cp ~= 0xF7) -- Latin-1: ÄÖÜäöüß, é, ñ, ...
end

---@param value unknown
---@param label string
---@return string? name, string? err
local function validateName(value, label)
    if type(value) ~= 'string' then return nil, ('%s fehlt'):format(label) end
    value = value:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')

    local length = utf8.len(value)
    if not length then return nil, ('%s enthält ungültige Zeichen'):format(label) end
    if length < Config.NameMinLength or length > Config.NameMaxLength then
        return nil, ('%s muss %d–%d Zeichen lang sein'):format(label, Config.NameMinLength, Config.NameMaxLength)
    end

    local previousWasSeparator = true -- erstes Zeichen muss ein Buchstabe sein
    for _, cp in utf8.codes(value) do
        if SEPARATORS[cp] then
            if previousWasSeparator then
                return nil, ('%s: Sonderzeichen nur zwischen Buchstaben erlaubt'):format(label)
            end
            previousWasSeparator = true
        elseif isLetter(cp) then
            previousWasSeparator = false
        else
            return nil, ('%s darf nur Buchstaben, Bindestrich, Apostroph und Leerzeichen enthalten'):format(label)
        end
    end
    if previousWasSeparator then
        return nil, ('%s darf nicht mit einem Sonderzeichen enden'):format(label)
    end

    -- Ersten Buchstaben jedes Namensteils groß schreiben (nur ASCII, Umlaute bleiben wie eingegeben)
    -- (kein %f[%a]: das würde nach Umlaut-Bytes fälschlich "MüLler" erzeugen)
    value = value:gsub('^%l', string.upper):gsub("([ '%-])(%l)", function(sep, c) return sep .. c:upper() end)

    local lower = value:lower()
    for _, part in ipairs(ServerConfig.BlockedNameParts) do
        if lower:find(part, 1, true) then
            return nil, ('%s ist nicht erlaubt'):format(label)
        end
    end

    return value
end

---@param value unknown
---@return string? date, string? err
local function validateBirthdate(value)
    if type(value) ~= 'string' then return nil, 'Geburtsdatum fehlt' end
    local y, m, d = value:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not y then return nil, 'Geburtsdatum hat ein ungültiges Format' end

    -- Echtes Kalenderdatum? (31.02. wird von os.time verschoben -> abweichend)
    local normalized = os.date('*t', os.time({ year = y, month = m, day = d, hour = 12 }))
    if normalized.year ~= y or normalized.month ~= m or normalized.day ~= d then
        return nil, 'Geburtsdatum existiert nicht'
    end

    local now = os.date('*t')
    local age = now.year - y
    if now.month < m or (now.month == m and now.day < d) then age = age - 1 end
    if age < Config.MinAge or age > Config.MaxAge then
        return nil, ('Charakter muss zwischen %d und %d Jahre alt sein'):format(Config.MinAge, Config.MaxAge)
    end

    return ('%04d-%02d-%02d'):format(y, m, d)
end

local nationalitySet = {}
for _, n in ipairs(Config.Nationalities) do nationalitySet[n] = true end

---@param data unknown
---@return table? charinfo, string? err
function ValidateCharacter(data)
    if type(data) ~= 'table' then return nil, 'Ungültige Daten' end

    local firstname, err = validateName(data.firstname, 'Vorname')
    if not firstname then return nil, err end

    local lastname
    lastname, err = validateName(data.lastname, 'Nachname')
    if not lastname then return nil, err end

    if ServerConfig.BlockedFullNames[('%s %s'):format(firstname, lastname):lower()] then
        return nil, 'Dieser Name ist nicht erlaubt'
    end

    local birthdate
    birthdate, err = validateBirthdate(data.birthdate)
    if not birthdate then return nil, err end

    if not nationalitySet[data.nationality] then return nil, 'Ungültige Nationalität' end

    local gender = tonumber(data.gender)
    if gender ~= 0 and gender ~= 1 then return nil, 'Ungültiges Geschlecht' end

    local backstory = nil
    if Config.BackstoryMaxLength > 0 and type(data.backstory) == 'string' then
        backstory = data.backstory:gsub('^%s+', ''):gsub('%s+$', '')
        if (utf8.len(backstory) or math.huge) > Config.BackstoryMaxLength then
            return nil, ('Hintergrundgeschichte darf max. %d Zeichen haben'):format(Config.BackstoryMaxLength)
        end
        if backstory == '' then backstory = nil end
    end

    return {
        firstname = firstname,
        lastname = lastname,
        birthdate = birthdate,
        nationality = data.nationality,
        gender = gender,
        backstory = backstory or '',
    }
end
