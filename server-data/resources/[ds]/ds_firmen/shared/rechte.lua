-- Rechte-Hilfen (Server und Tests): Katalog als Menge, alte Rechte umrechnen, Rechte-Listen bereinigen.
RechteLib = {}

---Menge aller bekannten Rechte aus dem Katalog
function RechteLib.bekannt(katalog)
    local set = {}
    for _, g in ipairs(katalog) do for _, r in ipairs(g.rechte) do set[r.key] = true end end
    return set
end

---Nur bekannte Rechte, als sortierte Liste ohne Doppelte
function RechteLib.bereinigen(liste, bekannt)
    local set, out = {}, {}
    for _, k in ipairs(type(liste) == 'table' and liste or {}) do
        if type(k) == 'string' and bekannt[k] and not set[k] then set[k] = true out[#out + 1] = k end
    end
    table.sort(out)
    return out
end

---Alte Rang-Rechte { kasse = true, … } → neue Rechte-Liste
function RechteLib.ausAlt(alt, abbildung)
    local out, set = {}, {}
    for key, an in pairs(type(alt) == 'table' and alt or {}) do
        if an == true then
            for _, neu in ipairs(abbildung[key] or {}) do
                if not set[neu] then set[neu] = true out[#out + 1] = neu end
            end
        end
    end
    table.sort(out)
    return out
end

---Darf eine Rolle (rechte-Liste, alles-Flag) dieses Recht?
function RechteLib.hat(rolle, recht)
    if not rolle then return false end
    if rolle.alles then return true end
    for _, k in ipairs(rolle.rechte or {}) do if k == recht then return true end end
    return false
end

---Ist set A Teilmenge der Rechte von Rolle B? (niemand vergibt Rechte, die er selbst nicht hat)
function RechteLib.teilmenge(liste, rolle)
    if rolle.alles then return true end
    for _, k in ipairs(liste) do if not RechteLib.hat(rolle, k) then return false end end
    return true
end

---Rechte nach Regeln ergänzen (Migration 4): wer „links“ hat, bekommt „rechts“ dazu. Ergebnis bereinigt.
function RechteLib.ergaenzen(liste, regeln, bekannt)
    local l = {}
    for _, k in ipairs(type(liste) == 'table' and liste or {}) do l[#l + 1] = k end
    local vorher = {}
    for _, k in ipairs(l) do vorher[k] = true end
    for quelle, dazu in pairs(regeln) do
        if vorher[quelle] then for _, k in ipairs(dazu) do l[#l + 1] = k end end
    end
    return RechteLib.bereinigen(l, bekannt)
end

return RechteLib
