-- Gibt dem Ladebildschirm Spielernamen und Servernamen mit (window.nuiHandoverData)
AddEventHandler('playerConnecting', function(name, _, deferrals)
    deferrals.handover({
        name = name,
        server = GetConvar('sv_projectName', GetConvar('sv_hostname', 'Los Santos')),
    })
end)
