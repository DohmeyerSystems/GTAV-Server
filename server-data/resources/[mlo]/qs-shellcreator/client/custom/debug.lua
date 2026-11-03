if not Config.Debug then return end

RegisterCommand('change_offset', function(source, args, rawCommand)
    local offset = vec3(tonumber(args[1]), tonumber(args[2]), tonumber(args[3]))
    Config.Objects.furniture[22].offset = offset
    Debug('Offset changed to:', offset)
end)

-- To manipulate the fall when teleported to a shell
RegisterCommand('testshell', function(source, args)
    local shellId = tonumber(args[1])
    if not shellId then return end

    local shell = ShellManager.shells[shellId]
    if not shell then
        return
    end

    local modelHash = joaat(shell.archetypeName)
    RequestModel(modelHash)
    while not HasModelLoaded(modelHash) do Wait(10) end
    local obj = CreateObject(modelHash, shell.coords.x, shell.coords.y, shell.coords.z, false, false, false)
    local spawnPoint = shell:getSpawnPoint()
    SetEntityCoords(cache.ped, spawnPoint.x, spawnPoint.y, spawnPoint.z, false, false, false, false)
    SetEntityHeading(cache.ped, spawnPoint.w)
end, false)
