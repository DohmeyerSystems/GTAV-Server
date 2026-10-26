-- Loch Ness (server): picks the moment and the clip so everyone hears the same roar together.
-- Clients only play it at night (their synced game clock) and only if they have the marina IPL.

HalloweenLochness = HalloweenLochness or {}

function HalloweenLochness.NextDelayMs()
    return math.random(Config.Lochness.MinMinutes * 60000, Config.Lochness.MaxMinutes * 60000)
end

-- 3 roars from lockness.mp4 + 3 RiverMonster near roars
function HalloweenLochness.PickClip()
    return math.random(1, 6)
end

local function roar(clip, force)
    TriggerClientEvent('prompt_halloween:lochness', -1, clip, force)
end

CreateThread(function()
    if not Config.Lochness.Enabled then return end
    while true do
        Wait(HalloweenLochness.NextDelayMs())
        roar(HalloweenLochness.PickClip(), false)
    end
end)

-- halloween_lochness [1-6] - everyone hears it now, ignores the night window (admins / console)
RegisterCommand('halloween_lochness', function(_, args)
    local clip = tonumber(args[1])
    if not clip or clip < 1 or clip > 6 or clip % 1 ~= 0 then clip = HalloweenLochness.PickClip() end
    roar(clip, true)
end, true)
