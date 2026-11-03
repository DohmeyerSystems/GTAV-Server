local success, result = pcall(lib.load, ('custom.%s.server'):format(Config.Framework))

if not success then
    error(result, 0)
end

_G.sfr = result --[[@as ServerFramework]]
print('^2[INFO]^7 Successfully loaded the framework.', Config.Framework)

_G.sv_inventory = {}

---@param src number
---@param msg string
---@param type 'info' | 'error' | 'success'
function Notification(src, msg, type)
    TriggerClientEvent('shellcreator:notification', src, msg, type)
end

local securedFileTypes = {
    'image',
    'audio',
    'video'
}

---@param source number
---@param fileType string
---@return string
lib.callback.register('shellcreator:getPresignedUrl', function(source, fileType)
    if not table.includes(securedFileTypes, fileType) then
        Error('Invalid file type', fileType, 'source', source)
        return ''
    end
    local url = ('https://fmapi.net/api/v2/presigned-url?fileType=%s'):format(fileType)
    local promise = promise.new()
    PerformHttpRequest(url, function(err, text, headers)
        local data = json.decode(text)
        if not data then
            return promise:resolve('')
        end
        if data.status ~= 'ok' then
            Error('Failed to get presigned url', data)
            return promise:resolve('')
        end
        promise:resolve(data.data.presignedUrl)
    end, 'GET', nil, {
        Authorization = fivemanage.token
    })
    return Citizen.Await(promise)
end)
