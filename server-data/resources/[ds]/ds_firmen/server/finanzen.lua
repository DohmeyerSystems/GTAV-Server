-- Finanzen: Firmenkonto (Renewed-Banking), Staatskasse, Bezahlen durch Spieler.
-- Phase 4 ersetzt abbuchen/gutschreiben durch Finanzen.buchen mit Journal; die Aufrufer bleiben gleich.
Finanzen = {}
local F = Firmen
local bank = exports['Renewed-Banking']

local function bankDa() return FW.started('Renewed-Banking') end

function Finanzen.kontostand(f) return bankDa() and (tonumber(bank:getAccountMoney(F.konto(f))) or 0) or 0 end

function Finanzen.kontoAnlegen(f)
    if not bankDa() then return false end
    if bank:getAccountMoney(F.konto(f)) ~= false then return true end
    local ok, err = pcall(function() bank:CreateJobAccount({ name = F.konto(f), label = f.name }, 0) end)
    if not ok then FW.log(('Firmenkonto für „%s“ konnte nicht angelegt werden: %s'):format(f.name, tostring(err))) end
    return ok
end

---Vom Firmenkonto abbuchen (false, wenn das Guthaben nicht reicht)
function Finanzen.abbuchen(f, betrag, titel, text, empfaenger)
    if betrag <= 0 then return true end
    if not bankDa() or Finanzen.kontostand(f) < betrag or not bank:removeAccountMoney(F.konto(f), betrag) then return false end
    bank:handleTransaction(F.konto(f), titel, betrag, text, f.name, empfaenger or titel, 'withdraw')
    return true
end

---Aufs Firmenkonto gutschreiben (false, wenn das Konto fehlt – wird dann angelegt und erneut versucht)
function Finanzen.gutschreiben(f, betrag, titel, text, von)
    if betrag <= 0 then return true end
    if not bankDa() then return false end
    if not bank:addAccountMoney(F.konto(f), betrag) then
        Finanzen.kontoAnlegen(f)
        if not bank:addAccountMoney(F.konto(f), betrag) then
            FW.log(('Gutschrift %s an „%s“ fehlgeschlagen (%s)'):format(F.money(betrag), f.name, text))
            return false
        end
    end
    bank:handleTransaction(F.konto(f), titel, betrag, text, von or titel, f.name, 'deposit')
    return true
end

function Finanzen.anStaat(betrag, titel, text, von)
    if betrag <= 0 or not bankDa() then return end
    if bank:getAccountMoney(Config.Staatskonto) == false then pcall(function() bank:CreateJobAccount({ name = Config.Staatskonto, label = 'Staatskasse' }, 0) end) end
    bank:addAccountMoney(Config.Staatskonto, betrag)
    bank:handleTransaction(Config.Staatskonto, titel, betrag, text, von or titel, 'Staatskasse', 'deposit')
end

---Einnahme aus einem Verkauf: Umsatzsteuer an die Staatskasse, Rest aufs Firmenkonto
function Finanzen.einnahme(f, brutto, text, von)
    local steuer = math.floor(brutto * Config.Umsatzsteuer + 0.5)
    Finanzen.gutschreiben(f, brutto - steuer, 'Umsatz', text, von)
    Finanzen.anStaat(steuer, 'Umsatzsteuer', ('%s: %s'):format(f.name, text), f.name)
end

---Spieler bezahlt: erst Bank, dann Bargeld
function Finanzen.spielerZahlt(src, betrag, grund)
    if betrag <= 0 then return true end
    if FW.geld(src, 'bank') >= betrag then return FW.abziehen(src, 'bank', betrag, grund) end
    if FW.geld(src, 'cash') >= betrag then return FW.abziehen(src, 'cash', betrag, grund) end
    return false
end

---Bezahlen an der Kasse: erst Bargeld, dann Karte
function Finanzen.kasseZahlt(src, betrag, grund)
    if FW.geld(src, 'cash') >= betrag then return FW.abziehen(src, 'cash', betrag, grund), 'bar' end
    if FW.geld(src, 'bank') >= betrag then return FW.abziehen(src, 'bank', betrag, grund), 'Karte' end
    return false
end

---------------------------------------------------------------------------
-- Zugriff auf das Firmenkonto in der Bank: Inhaber + Rollen mit „finanzen.konto“
---------------------------------------------------------------------------

function Finanzen.kontoZugriff(f)
    if not bankDa() then return end
    f.daten.bank = f.daten.bank or {}
    local berechtigt = { [f.inhaber] = true }
    for cid, m in pairs(F.mitglieder[f.id] or {}) do
        if RechteLib.hat(F.rollen[f.id] and F.rollen[f.id][m.rolle], 'finanzen.konto') then berechtigt[cid] = true end
    end
    local geaendert = false
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = FW.cid(src)
        if cid then
            if berechtigt[cid] and not f.daten.bank[cid] then
                bank:addAccountMember(F.konto(f), src)
                f.daten.bank[cid] = true
                geaendert = true
            elseif not berechtigt[cid] and f.daten.bank[cid] then
                bank:removeAccountMember(F.konto(f), src)
                f.daten.bank[cid] = nil
                geaendert = true
            end
        end
    end
    if geaendert then F.speichern(f) end
end

function Finanzen.kontoZugriffEntziehen(f)
    if not bankDa() then return end
    f.daten.bank = f.daten.bank or {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local cid = FW.cid(src)
        if cid and f.daten.bank[cid] then bank:removeAccountMember(F.konto(f), src) end
    end
end
