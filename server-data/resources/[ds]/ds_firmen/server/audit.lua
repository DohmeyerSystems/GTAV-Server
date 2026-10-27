-- Audit-Log in der Datenbank (ds_firmen_audit): jede schreibende Aktion mit Akteur, Zeit und Details.
Audit = {}

---@param firma integer|nil
---@param src integer|nil Spieler (nil = System)
---@param aktion string z. B. 'personal.einstellen'
---@param details table|nil
function Audit.log(firma, src, aktion, details)
    local cid = src and FW.cid(src) or 'system'
    local name = src and FW.name(src) or 'System'
    MySQL.insert('INSERT INTO ds_firmen_audit (firma, akteur, akteur_name, aktion, details) VALUES (?, ?, ?, ?, ?)',
        { firma, cid or 'unbekannt', name, aktion:sub(1, 60), details and json.encode(details) or nil })
end

---Letzte Einträge einer Firma (für Büro-PC / Team)
function Audit.liste(firma, anzahl)
    return MySQL.query.await('SELECT akteur_name, aktion, details, UNIX_TIMESTAMP(zeit) AS zeit FROM ds_firmen_audit WHERE firma = ? ORDER BY id DESC LIMIT ?',
        { firma, math.min(tonumber(anzahl) or 30, 100) }) or {}
end
