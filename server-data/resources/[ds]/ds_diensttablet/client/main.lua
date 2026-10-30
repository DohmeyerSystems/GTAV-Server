-- Dienst-Tablet: die Oberfläche läuft als Job-App im Tablet (ds_tablet, html/apps/dienst.js; Brücke in ds_tablet/client/dienst.lua).
-- Hier bleiben nur die Einstiege für andere Resources und /diensttablet.

local function oeffnen()
    if GetResourceState('ds_tablet') ~= 'started' then return end
    exports.ds_tablet:OeffneDienst()
end

exports('Oeffnen', oeffnen)
RegisterCommand('diensttablet', oeffnen, false)
