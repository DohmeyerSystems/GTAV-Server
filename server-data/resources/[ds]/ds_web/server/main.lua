-- Dienstzahlen für die Website: alle 30 s je Job die Anzahl der Charaktere IM DIENST in web_dienst schreiben.
-- Quelle ist der Live-Zustand (PlayerData.job.onduty), nicht die gespeicherte players-Tabelle – die hinkt hinterher.

local INTERVALL = 30000 -- ms
local JOBS = { 'police', 'ambulance' } -- diese Jobs immer schreiben (auch mit 0), weitere kommen automatisch dazu

local function zaehlen()
    local anzahl = {}
    for _, job in ipairs(JOBS) do anzahl[job] = 0 end
    for _, p in pairs(exports.qbx_core:GetQBPlayers()) do
        local job = p and p.PlayerData and p.PlayerData.job
        if job and job.onduty and job.name then
            anzahl[job.name] = (anzahl[job.name] or 0) + 1
        end
    end
    return anzahl
end

local function schreiben()
    local anzahl = zaehlen()
    local werte, params = {}, {}
    for job, n in pairs(anzahl) do
        werte[#werte + 1] = '(?, ?, NOW())'
        params[#params + 1] = job
        params[#params + 1] = n
    end
    if #werte == 0 then return end
    MySQL.query('INSERT INTO web_dienst (job, anzahl, zeit) VALUES ' .. table.concat(werte, ', ')
        .. ' ON DUPLICATE KEY UPDATE anzahl = VALUES(anzahl), zeit = VALUES(zeit)', params, function(_, err)
        if err then print(('[ds_web] web_dienst konnte nicht geschrieben werden: %s'):format(err)) end
    end)
end

CreateThread(function()
    -- Tabelle anlegen, falls sie fehlt
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS web_dienst (
            job VARCHAR(40) NOT NULL PRIMARY KEY,
            anzahl INT UNSIGNED NOT NULL DEFAULT 0,
            zeit DATETIME NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    Wait(5000)
    while true do
        schreiben()
        Wait(INTERVALL)
    end
end)

-- Sofort aktualisieren, wenn jemand den Dienststatus wechselt oder geht
AddEventHandler('QBCore:Server:OnJobUpdate', function() SetTimeout(500, schreiben) end)
AddEventHandler('QBCore:Server:SetDuty', function() SetTimeout(500, schreiben) end)
AddEventHandler('qbx_core:server:onSetDuty', function() SetTimeout(500, schreiben) end)
AddEventHandler('QBCore:Server:OnPlayerUnload', function() SetTimeout(500, schreiben) end)
AddEventHandler('playerDropped', function() SetTimeout(500, schreiben) end)
