-- Conditionally initialize ox_lib if available
-- This must run before any other script that uses lib.*
if GetResourceState('ox_lib') == 'started' then
    local chunk = LoadResourceFile('ox_lib', 'init.lua')
    if chunk then
        load(chunk, '@@ox_lib/init.lua')()
    end
end
