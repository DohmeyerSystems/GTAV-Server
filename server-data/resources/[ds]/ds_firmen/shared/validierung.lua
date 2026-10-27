-- Validierung (Server und Tests): Namen, Texte, Beträge. Keine FiveM-Natives – mit lupa testbar.
Validierung = {}

local ERSETZEN = {
    { 'Ä', 'ae' }, { 'ä', 'ae' }, { 'Ö', 'oe' }, { 'ö', 'oe' }, { 'Ü', 'ue' }, { 'ü', 'ue' }, { 'ß', 'ss' },
    { 'é', 'e' }, { 'è', 'e' }, { 'ê', 'e' }, { 'á', 'a' }, { 'à', 'a' }, { 'ó', 'o' }, { 'ñ', 'n' },
}
local LEET = { ['0'] = 'o', ['1'] = 'i', ['3'] = 'e', ['4'] = 'a', ['5'] = 's', ['7'] = 't', ['@'] = 'a', ['$'] = 's', ['!'] = 'i', ['|'] = 'i' }

---Vergleichsform eines Namens: klein, Umlaute ausgeschrieben, nur a–z und 0–9
function Validierung.normName(s)
    s = tostring(s or '')
    for _, r in ipairs(ERSETZEN) do s = s:gsub(r[1], r[2]) end
    return (s:lower():gsub('[^%w]', ''))
end

---Form für die Sperrliste: zusätzlich Leetspeak aufgelöst (b0mb3 → bombe)
function Validierung.normSperre(s)
    s = tostring(s or '')
    for _, r in ipairs(ERSETZEN) do s = s:gsub(r[1], r[2]) end
    s = s:lower():gsub('.', function(c) return LEET[c] or c end)
    return (s:gsub('[^%a]', ''))
end

---Text säubern: Steuerzeichen raus, Ränder trimmen, Länge prüfen
function Validierung.text(v, min, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s%s+', ' ')
    if #v < (min or 0) or #v > (max or 1000) then return nil end
    return v
end

---Ganzzahl in Grenzen (nil, wenn ungültig)
function Validierung.zahl(v, min, max)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    v = math.floor(v)
    if (min and v < min) or (max and v > max) then return nil end
    return v
end

---Firmenname prüfen: Länge, erlaubte Zeichen, Sperrliste, geschützte Namen
---@return string|nil name, string|nil fehler, string|nil norm
function Validierung.firmenname(name, regeln)
    local n = Validierung.text(name, regeln.min, regeln.max * 2)
    if not n then return nil, ('Der Name muss %d–%d Zeichen haben.'):format(regeln.min, regeln.max) end
    -- Länge in Zeichen (UTF-8), nicht in Bytes
    local laenge = select(2, n:gsub('[^\128-\191]', ''))
    if laenge < regeln.min or laenge > regeln.max then return nil, ('Der Name muss %d–%d Zeichen haben.'):format(regeln.min, regeln.max) end
    if n:find('[<>{}%[%]\\^`"]') then return nil, 'Der Name enthält unzulässige Zeichen.' end
    local norm = Validierung.normName(n)
    if #norm < 2 then return nil, 'Der Name braucht mindestens zwei Buchstaben oder Ziffern.' end
    local sperre = Validierung.normSperre(n)
    for _, w in ipairs(regeln.sperrwoerter or {}) do
        if sperre:find(w, 1, true) or norm:find(w, 1, true) then return nil, 'Dieser Name ist nicht erlaubt.' end
    end
    for _, w in ipairs(regeln.geschuetzt or {}) do
        if norm == w or sperre == w then return nil, 'Dieser Name ist Behörden oder Staatsbetrieben vorbehalten.' end
    end
    for _, w in ipairs(regeln.geschuetztTeil or {}) do
        if norm:find(w, 1, true) then return nil, 'Dieser Name ist Behörden oder Staatsbetrieben vorbehalten.' end
    end
    return n, nil, norm
end

return Validierung
