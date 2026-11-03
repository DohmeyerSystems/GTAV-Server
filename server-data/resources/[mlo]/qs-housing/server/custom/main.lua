lib.callback.register('housing:routePlayer', function(source, house)
    local src = source
    if PlayerDefaultRoutings[src] == nil then
        PlayerDefaultRoutings[src] = GetPlayerRoutingBucket(src)
    end
    if HouseRoutings[house] then
        local id = HouseRoutings[house].id
        for _, player in ipairs(HouseRoutings[house].players) do
            if player == src then
                SetPlayerRoutingBucket(src, id)
                return
            end
        end
        table.insert(HouseRoutings[house].players, src)
        SetPlayerRoutingBucket(src, id)
        return
    end
    local houseData = Config.Houses[house]
    local id = math.random(1, 100000)
    if houseData?.id then
        id = houseData.id
    else
        Error('housing:routePlayer', 'House id not found', house)
    end
    HouseRoutings[house] = {
        id = id,
        house = house,
        players = { src }
    }
    Debug('housing:routePlayer', 'Setting player routing bucket', src, id)
    SetPlayerRoutingBucket(src, id)
end)

function RouteDefault(source, house)
    local src = source
    Debug('RouteDefault', 'Routing player to default', src, house)
    if not HouseRoutings[house] then
        SetPlayerRoutingBucket(src, PlayerDefaultRoutings[src] or 0)
        PlayerDefaultRoutings[src] = nil
        return
    end
    local players = HouseRoutings[house].players
    SetPlayerRoutingBucket(src, PlayerDefaultRoutings[src] or 0)
    for k, v in pairs(players) do
        if v == src then
            table.remove(players, k)
            break
        end
    end
    if #players == 0 then
        HouseRoutings[house] = nil
    end
    PlayerDefaultRoutings[src] = nil
end

local securedFileTypes = {
    'image',
    'audio',
    'video'
}

---@param source number
---@param fileType string
---@return string
lib.callback.register('housing:getPresignedUrl', function(source, fileType)
    if not table.includes(securedFileTypes, fileType) then
        Error('Invalid file type', fileType, 'source', source)
        return ''
    end
    if Config.FiveManageToken == '' then
        Error('housing:getPresignedUrl', 'FiveManage token is not set. Please set it in config/fivemanage.lua.')
        return ''
    end
    -- v3 presigned URLs take the upload in the 'file' form field (what screenshot-basic sends) and answer
    -- with { data = { id, url } }. The v2 upload expected a type-specific field ('image'), so it failed.
    local url = 'https://api.fivemanage.com/api/v3/file/presigned-url'
    local promise = promise.new()
    PerformHttpRequest(url, function(status, text, headers)
        local data = type(text) == 'string' and json.decode(text) or nil
        if not data or data.status ~= 'ok' or not data.data?.presignedUrl then
            Error('Failed to get presigned url', 'status', status, 'response', text)
            return promise:resolve('')
        end
        promise:resolve(data.data.presignedUrl)
    end, 'GET', nil, {
        Authorization = Config.FiveManageToken
    })
    return Citizen.Await(promise)
end)

lib.callback.register('housing:getFiveManageToken', function(source)
    if Config.FiveManageToken == '' then
        Error('housing:getFiveManageToken', 'FiveManage token is not set. Please set it in config/fivemanage.lua.')
        return nil
    end
    if not HasPermission(source) then
        Error('housing:getFiveManageToken', 'Player does not have permission to get five manage token')
        return nil
    end
    return Config.FiveManageToken
end)

lib.callback.register('housing:isOwnerOnline', function(source, house)
    if not Config.RequireOwnerOnline then return true end
    if not house then return false end
    local ownerIdentifier = HouseOwnerIdentifierList[house]
    if not ownerIdentifier then return true end
    local ownerSource = GetPlayerSourceFromIdentifier(ownerIdentifier)
    return ownerSource ~= false and ownerSource ~= nil
end)

-- FiveGuard bypasses moved to server/custom/anticheat.lua
