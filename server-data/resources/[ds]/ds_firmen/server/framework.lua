-- QBox-Kapsel: alle Framework-Aufrufe von ds_firmen laufen hier durch (keine QBCore-Kompatibilität nötig).
FW = {}

function FW.started(res) return GetResourceState(res) == 'started' end
function FW.spieler(src) return exports.qbx_core:GetPlayer(src) end
function FW.vonCid(cid) return cid and exports.qbx_core:GetPlayerByCitizenId(cid) or nil end
function FW.srcVonCid(cid) local p = FW.vonCid(cid) return p and p.PlayerData.source or nil end

function FW.cid(src)
    local p = FW.spieler(src)
    return p and p.PlayerData.citizenid
end

function FW.name(src)
    local p = FW.spieler(src)
    return p and ('%s %s'):format(p.PlayerData.charinfo.firstname, p.PlayerData.charinfo.lastname) or GetPlayerName(src)
end

function FW.pos(src) return GetEntityCoords(GetPlayerPed(src)) end

function FW.geld(src, art)
    local p = FW.spieler(src)
    return p and p.Functions.GetMoney(art) or 0
end

function FW.abziehen(src, art, betrag, grund)
    local p = FW.spieler(src)
    return p ~= nil and p.Functions.RemoveMoney(art, betrag, grund) == true
end

---Geld eines Charakters (citizenid, auch offline)
function FW.geldCid(cid, art) return tonumber(exports.qbx_core:GetMoney(cid, art)) or 0 end
function FW.abziehenCid(cid, art, betrag, grund) return exports.qbx_core:RemoveMoney(cid, art, betrag, grund) == true end

---Gutschrift an Spieler (src) oder Charakter (citizenid, auch offline)
function FW.gutschreiben(wer, art, betrag, grund) return exports.qbx_core:AddMoney(wer, art, betrag, grund) end

function FW.notify(src, msg, kind)
    lib.notify(src, { title = 'Firma', description = msg, type = kind or 'inform', duration = 8000 })
end

---Mail ins Handy-Postfach (ds_handy), kommt auch offline an
function FW.mail(cid, von, betreff, text)
    if cid and FW.started('ds_handy') then pcall(function() exports.ds_handy:Mail(cid, von, betreff, text) end) end
end

function FW.log(message, opts)
    if FW.started('ds_logs') then exports.ds_logs:Log('wirtschaft', message, opts) else print('[ds_firmen] ' .. message) end
end

---Handynummer (ds_handy: aktive SIM im Handy, das die Person dabeihat)
function FW.telefon(src)
    if not FW.started('ds_handy') then return nil end
    local ok, nr = pcall(function() return exports.ds_handy:NummerVon(src) end)
    return ok and type(nr) == 'string' and nr or nil
end

function FW.istAdmin(src) return IsPlayerAceAllowed(src, Config.AdminAce) end
