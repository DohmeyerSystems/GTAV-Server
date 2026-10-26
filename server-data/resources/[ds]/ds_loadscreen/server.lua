-- Gibt dem Ladebildschirm Spielernamen und Servernamen mit (window.nuiHandoverData)
AddEventHandler('playerConnecting', function(name, _, deferrals)
    deferrals.handover({
        name = name,
        server = GetConvar('ds:servername', 'Aurelia-Life'),
    })
end)
