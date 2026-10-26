-- halloween_knock [playerId] - plays the 3:11 knocks for a player right away (admins / console)
RegisterCommand('halloween_knock', function(source, args)
    local target = tonumber(args[1]) or source
    if target == 0 then
        print('usage: halloween_knock <playerId>')
        return
    end
    if not GetPlayerName(target) then
        print(('halloween_knock: player %s not found'):format(target))
        return
    end
    TriggerClientEvent('prompt_halloween:knock', target)
end, true)
