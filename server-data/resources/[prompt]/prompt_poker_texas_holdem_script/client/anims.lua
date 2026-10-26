-- ============================================================
-- client/anims.lua — Sitting animation layer (emotes + idles)
-- ------------------------------------------------------------
-- Upper-body anims played on top of the seated scenario so the
-- player can smoke / drink / use phone / react while seated.
-- Flag 49 = 32 (secondary) + 16 (upper body) + 1 (loop where used)
-- keeps the sit pose intact.
-- ============================================================

PokerAnims = PokerAnims or {}

-------------------------------------------------
-- Module state
-------------------------------------------------
local preloaded = {}            -- [dict] = true once RequestAnimDict completes
local preloadedPtfx = {}        -- [asset] = true once RequestNamedPtfxAsset completes
local currentIdle = nil         -- { id, dict, clip, prop (entity|nil), ptfxHandle (number|nil) }

-------------------------------------------------
-- Internal helpers
-------------------------------------------------

--- Blocking-ish request: spins a short timeout loop until the dict loads.
--- Safe to call repeatedly — short-circuits if already loaded.
---@param dict string
---@return boolean ok
local function loadDict(dict)
    if not dict or dict == '' then return false end
    if preloaded[dict] and HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)
    local waited = 0
    while not HasAnimDictLoaded(dict) and waited < 3000 do
        Wait(10)
        waited = waited + 10
    end

    if HasAnimDictLoaded(dict) then
        preloaded[dict] = true
        return true
    end

    if Config.Debug then
        print(('[poker:anims] FAILED to load anim dict: %s'):format(dict))
    end
    return false
end

--- Request a named particle FX asset (e.g. "core") and wait for it.
--- Cached in preloadedPtfx so repeated calls are cheap.
---@param asset string
---@return boolean ok
local function loadPtfxAsset(asset)
    if not asset or asset == '' then return false end
    if preloadedPtfx[asset] and HasNamedPtfxAssetLoaded(asset) then return true end

    RequestNamedPtfxAsset(asset)
    local waited = 0
    while not HasNamedPtfxAssetLoaded(asset) and waited < 3000 do
        Wait(10)
        waited = waited + 10
    end

    if HasNamedPtfxAssetLoaded(asset) then
        preloadedPtfx[asset] = true
        return true
    end

    if Config.Debug then
        print(('[poker:anims] FAILED to load ptfx asset: %s'):format(asset))
    end
    return false
end

--- Start a looped particle effect attached to either the ped or an attached prop.
--- Returns the ptfx handle (number), or nil on failure.
---@param def table   ptfx config: { asset, name, attach ('ped'|'prop'), offset {x,y,z}, scale }
---@param propEnt number|nil   required if def.attach == 'prop'
---@return number|nil ptfxHandle
local function startLoopedPtfx(def, propEnt)
    if not def or not def.asset or not def.name then return nil end
    if not loadPtfxAsset(def.asset) then return nil end

    UseParticleFxAsset(def.asset)
    local ox = (def.offset and def.offset.x) or 0.0
    local oy = (def.offset and def.offset.y) or 0.0
    local oz = (def.offset and def.offset.z) or 0.0
    local scale = def.scale or 1.0

    local handle
    if def.attach == 'prop' and propEnt and DoesEntityExist(propEnt) then
        -- Emit from the cig entity — particle tracks wherever the cig goes.
        handle = StartParticleFxLoopedOnEntity(def.name, propEnt, ox, oy, oz, 0.0, 0.0, 0.0, scale, false, false, false)
    else
        -- Attach to the ped itself (non-prop idles or when prop is missing).
        local ped = PlayerPedId()
        handle = StartParticleFxLoopedOnEntity(def.name, ped, ox, oy, oz, 0.0, 0.0, 0.0, scale, false, false, false)
    end

    if not handle or handle == 0 then
        if Config.Debug then
            print(('[poker:anims] StartParticleFxLoopedOnEntity returned invalid handle for %s'):format(def.name))
        end
        return nil
    end
    return handle
end

--- Stop a looped ptfx handle safely (no-op if nil/invalid).
local function stopLoopedPtfx(handle)
    if not handle or handle == 0 then return end
    StopParticleFxLooped(handle, false)
end

--- Load a model and wait for it (bounded).
---@param modelHash number|nil
---@return boolean ok
local function loadModel(modelHash)
    if not modelHash then return false end
    if not IsModelValid(modelHash) then return false end
    RequestModel(modelHash)
    local waited = 0
    while not HasModelLoaded(modelHash) and waited < 3000 do
        Wait(10)
        waited = waited + 10
    end
    return HasModelLoaded(modelHash)
end

--- Attach a prop to the player ped at a specified bone + local offset/rotation.
---@param propDef table  { model, bone, x, y, z, rx, ry, rz }
---@return number|nil entity
local function attachProp(propDef)
    if not propDef or not propDef.model then return nil end
    if not loadModel(propDef.model) then return nil end

    local ped = PlayerPedId()
    local px, py, pz = table.unpack(GetEntityCoords(ped))
    local ent = CreateObject(propDef.model, px, py, pz + 0.2, true, true, false)
    if not ent or ent == 0 then
        SetModelAsNoLongerNeeded(propDef.model)
        return nil
    end

    local boneIndex = GetPedBoneIndex(ped, propDef.bone or 0)
    AttachEntityToEntity(
        ent, ped, boneIndex,
        propDef.x or 0.0, propDef.y or 0.0, propDef.z or 0.0,
        propDef.rx or 0.0, propDef.ry or 0.0, propDef.rz or 0.0,
        true, true, false, true, 1, true
    )
    SetModelAsNoLongerNeeded(propDef.model)
    return ent
end

--- Detach + delete a prop entity safely.
local function removeProp(ent)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return end
    DetachEntity(ent, true, true)
    SetEntityAsMissionEntity(ent, true, true)
    DeleteEntity(ent)
end

-------------------------------------------------
-- Public API
-------------------------------------------------

--- Play a one-shot upper-body emote (fist pump, face palm, etc.).
---@param id string   key from Config.SittingAnims.emotes
function PokerAnims.playEmote(id)
    if not (Config.SittingAnims and Config.SittingAnims.enabled) then return end
    if not isSeated then return end

    local def = Config.SittingAnims.emotes and Config.SittingAnims.emotes[id]
    if not def then
        if Config.Debug then print(('[poker:anims] unknown emote id: %s'):format(tostring(id))) end
        return
    end

    if not loadDict(def.dict) then return end

    local ped = PlayerPedId()
    -- flag 49 = upper-body secondary; plays once, returns control to sit scenario
    TaskPlayAnim(ped, def.dict, def.clip, 8.0, 8.0, def.duration or -1, def.flag or 49, 0,
        false, false, false)
end

--- Start a looping idle (smoke / drink / phone) with optional attached prop.
---@param id string   key from Config.SittingAnims.idles
function PokerAnims.startIdle(id)
    if not (Config.SittingAnims and Config.SittingAnims.enabled) then return end
    if not isSeated then return end

    local def = Config.SittingAnims.idles and Config.SittingAnims.idles[id]
    if not def then
        if Config.Debug then print(('[poker:anims] unknown idle id: %s'):format(tostring(id))) end
        return
    end

    -- Stop any previous idle first (prop cleanup included)
    PokerAnims.stopIdle()

    if not loadDict(def.dict) then return end

    local ped = PlayerPedId()
    -- flag 49 | 1 = upper-body + loop. Config may already set loop flag; union is safe.
    local flag = def.flag or 49
    if def.loop then flag = flag | 1 end
    TaskPlayAnim(ped, def.dict, def.clip, 4.0, -4.0, -1, flag, 0,
        false, false, false)

    local propEnt = def.prop and attachProp(def.prop) or nil

    -- Optional looped particle FX (e.g. smoke trail from the cig tip).
    local ptfxHandle = def.ptfx and startLoopedPtfx(def.ptfx, propEnt) or nil

    currentIdle = { id = id, dict = def.dict, clip = def.clip, prop = propEnt, ptfxHandle = ptfxHandle }

    -- One-shot idles: schedule auto-stop after the clip finishes so the
    -- player doesn't sip whiskey forever. Guard with id check so a newer
    -- idle started before the timer fires isn't killed.
    if not def.loop then
        local durS = GetAnimDuration(def.dict, def.clip)
        if not durS or durS <= 0 then durS = 3.0 end
        local durMs = math.floor(durS * 1000) + 200
        SetTimeout(durMs, function()
            if currentIdle and currentIdle.id == id then
                PokerAnims.stopIdle()
            end
        end)
    end
end

--- Stop the current looping idle and clean up its prop + ptfx.
function PokerAnims.stopIdle()
    if not currentIdle then return end

    local ped = PlayerPedId()
    if currentIdle.dict and currentIdle.clip then
        -- StopAnimTask needs dict + clip + blendOutSpeed
        StopAnimTask(ped, currentIdle.dict, currentIdle.clip, 2.0)
    end

    -- Stop the particle BEFORE removing its prop — otherwise the engine
    -- may leave a lingering emitter when the target entity disappears.
    if currentIdle.ptfxHandle then
        stopLoopedPtfx(currentIdle.ptfxHandle)
    end

    if currentIdle.prop then
        removeProp(currentIdle.prop)
    end

    currentIdle = nil
end

-------------------------------------------------
-- Preload on resource start
-- Dicts are small — preloading avoids the first-press hitch.
-------------------------------------------------
CreateThread(function()
    if not (Config.SittingAnims and Config.SittingAnims.enabled) then return end
    Wait(500) -- let other systems boot first

    if Config.SittingAnims.emotes then
        for _, def in pairs(Config.SittingAnims.emotes) do
            loadDict(def.dict)
        end
    end
    if Config.SittingAnims.idles then
        for _, def in pairs(Config.SittingAnims.idles) do
            loadDict(def.dict)
            if def.ptfx and def.ptfx.asset then
                loadPtfxAsset(def.ptfx.asset)
            end
        end
    end

    if Config.Debug then
        print('[poker:anims] sitting anim dicts + ptfx assets preloaded')
    end
end)

-------------------------------------------------
-- Cleanup on stand-up (seatCleared) + resource stop
-------------------------------------------------
AddEventHandler('prompt_poker:client:seatCleared', function()
    PokerAnims.stopIdle()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= Config.ResourceName then return end
    PokerAnims.stopIdle()
end)
