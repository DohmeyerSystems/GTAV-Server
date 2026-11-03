--[[
    Model hold: streaming churn fix for the b3889 defrag crash.

    Root cause context: the builder used to release every model immediately
    after each create/swap (SetModelAsNoLongerNeeded). Combined with rapid
    delete+create cycles this caused constant drawable evict/reload traffic,
    which keeps the engine's streaming defragmenter busy. On build 3889 that
    defrag pass can crash the client (access violation in the resource
    pointer-patch interpreter on a streaming worker thread).

    Fix: while the builder is active, model releases are DEFERRED. The wall,
    floor, roof and doorway models are reused constantly inside the builder
    anyway, so keeping them referenced is strictly better. All held models are
    released in one batch when the builder session ends.

    Outside the builder (normal gameplay, shell spawner) the native behaves
    exactly as before.
]]

ModelHold = {
    held = {},
    count = 0,
}

local origSetModelAsNoLongerNeeded = SetModelAsNoLongerNeeded

---@param model number|string
function SetModelAsNoLongerNeeded(model)
    -- IsBuildingMode is the builder session flag owned by building/main.lua.
    -- Globals resolve at call time, so this sees the live value.
    if IsBuildingMode then
        if not ModelHold.held[model] then
            ModelHold.held[model] = true
            ModelHold.count = ModelHold.count + 1
        end
        return
    end

    origSetModelAsNoLongerNeeded(model)
end

function ModelHold.releaseAll()
    if ModelHold.count == 0 then return end

    local released = 0
    for model in pairs(ModelHold.held) do
        origSetModelAsNoLongerNeeded(model)
        released = released + 1
    end

    ModelHold.held = {}
    ModelHold.count = 0
    if Debug then Debug('ModelHold: released', released, 'deferred models') end
end

-- Builder session ended: flush every deferred release in one batch.
AddEventHandler('shellcreator:client:builderExited', function()
    ModelHold.releaseAll()
end)

-- Safety net: if the builder flag dropped without the exit event firing
-- (crash recovery, forced cleanup), flush on a slow watcher.
CreateThread(function()
    while true do
        Wait(5000)
        if not IsBuildingMode and ModelHold.count > 0 then
            ModelHold.releaseAll()
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then
        ModelHold.releaseAll()
    end
end)
