-- Graffiti (Client): Tags als Textur (DUI) an der Wand zeichnen, sprühen mit Vorschau, übersprühen, entfernen

local GR = Config.Graffiti
local TXD = CreateRuntimeTxd('ds_gang_tags')
local texturen = {} -- [gang] = { dui, name, zuletzt }
local nah = {}      -- Tags in Sichtweite
local zielZonen = {}

---Textur einer Gang (DUI wird bei Bedarf erzeugt)
local function textur(gang)
    local t = texturen[gang]
    if t then t.zuletzt = GetGameTimer() return t.name end
    local info = (GlobalState.ds_gangs_info or {})[gang]
    if not info then return end
    local url = ('nui://%s/html/tag.html?text=%s&farbe=%s&seed=%d'):format(GetCurrentResourceName(), info.kuerzel, info.hex:gsub('#', '%%23'), #gang * 7919 % 97 + 1)
    local dui = CreateDui(url, 1024, 512)
    local name = 'tag_' .. gang
    CreateRuntimeTextureFromDuiHandle(TXD, name, GetDuiHandle(dui))
    texturen[gang] = { dui = dui, name = name, zuletzt = GetGameTimer() }
    return name
end

local function zeichnen(x, y, z, h, gang, alpha)
    local tex = textur(gang)
    if not tex then return end
    DrawMarker(9, x, y, z, 0.0, 0.0, 0.0, 90.0, 0.0, h + GR.drehung, GR.breite, GR.hoehe, 1.0, 255, 255, 255, alpha or 235,
        false, false, 2, false, 'ds_gang_tags', tex, false)
end

---Blickrichtung des Tags aus der Wand-Normalen
local function heading(n) return GetHeadingFromVector_2d(n.x, n.y) end

-- nahe Tags bestimmen, unbenutzte Texturen freigeben
CreateThread(function()
    while true do
        local hier = GetEntityCoords(cache.ped)
        local l = {}
        for _, t in ipairs(GlobalState.ds_gangs_tags or {}) do
            if #(hier - vec3(t.x, t.y, t.z)) < GR.sicht then l[#l + 1] = t end
        end
        nah = l
        for gang, t in pairs(texturen) do
            if GetGameTimer() - t.zuletzt > 60000 then DestroyDui(t.dui) texturen[gang] = nil end
        end
        Wait(1000)
    end
end)

CreateThread(function()
    while true do
        if #nah > 0 then
            for _, t in ipairs(nah) do zeichnen(t.x, t.y, t.z, t.h, t.gang) end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

---------------------------------------------------------------------------
-- Sprühen
---------------------------------------------------------------------------

local aktiv = false

local function spruehAnim(dauer, hex)
    local fx
    CreateThread(function()
        if pcall(lib.requestNamedPtfxAsset, 'scr_playerlamgraff', 3000) then
            UseParticleFxAsset('scr_playerlamgraff')
            fx = StartParticleFxLoopedOnEntityBone('scr_lamgraff_paint_spray', cache.ped, 0.12, 0.0, 0.0, 0.0, 0.0, 0.0, GetPedBoneIndex(cache.ped, 57005), 0.6, false, false, false)
            if hex then
                local n = tonumber(hex:sub(2), 16) or 0xffffff
                SetParticleFxLoopedColour(fx, (n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255, false)
            end
        end
    end)
    local fertig = lib.progressBar({ duration = dauer, label = 'Sprühen …', canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = { dict = 'switch@franklin@lamar_tagging_wall', clip = 'lamar_tagging_wall_loop_lamar', flag = 1 },
        prop = { model = `prop_cs_spray_can`, bone = 57005, pos = vec3(0.13, 0.02, -0.03), rot = vec3(-80.0, 0.0, 0.0) } })
    if fx then StopParticleFxLooped(fx, false) end
    ClearPedTasks(cache.ped)
    return fertig
end

local function spruehen(ziel)
    local ok, dauer = lib.callback.await('ds_gangs:server:spruehenStart', false, ziel)
    if not ok then return Gang.notify(dauer or 'Nicht möglich.', 'error') end
    local info = (GlobalState.ds_gangs_info or {})[Gang.meine() or ''] or {}
    local fertig = spruehAnim(dauer, info.hex)
    local ok2, msg = lib.callback.await('ds_gangs:server:spruehenFertig', false, not fertig)
    if not ok2 then Gang.notify(msg or 'Abgebrochen.', 'error') end
end

---Wand anvisieren (Vorschau), E sprühen, Rücktaste abbrechen
local function platzieren()
    local gang = Gang.meine()
    if not gang then return Gang.notify('Nur Gangmitglieder hinterlassen hier ein Tag.', 'error') end
    if aktiv or cache.vehicle then return end
    aktiv = true
    lib.showTextUI('[E] Sprühen · [Rücktaste] Abbrechen', { icon = 'spray-can' })
    local ziel
    while true do
        Wait(0)
        DisableControlAction(0, 24, true) DisableControlAction(0, 25, true) DisableControlAction(0, 140, true)
        local hit, _, c, n = lib.raycast.cam(1 + 16, 4, GR.reichweite + 1.5)
        ziel = nil
        if hit and n and math.abs(n.z) < 0.35 and #(GetEntityCoords(cache.ped) - c) <= GR.reichweite then
            local p = c + n * 0.03
            ziel = { x = p.x, y = p.y, z = p.z + 0.15, h = heading(n) }
            zeichnen(ziel.x, ziel.y, ziel.z, ziel.h, gang, 130)
        end
        if IsControlJustPressed(0, 38) and ziel then break end
        if IsControlJustPressed(0, 177) or IsControlJustPressed(0, 194) then ziel = nil break end
    end
    lib.hideTextUI()
    aktiv = false
    if ziel then spruehen(ziel) end
end

exports('spruehen', function() platzieren() end)

---------------------------------------------------------------------------
-- Übersprühen und Entfernen (Target am Tag)
---------------------------------------------------------------------------

local function hatItem(item) return (exports.ox_inventory:Search('count', item) or 0) > 0 end
local function polizei()
    local pd = exports.qbx_core:GetPlayerData()
    local j = pd and pd.job
    return j and GR.entfernerJobs[j.name] and j.onduty
end

local function entfernen(id)
    local ok, dauer = lib.callback.await('ds_gangs:server:entfernenStart', false, id)
    if not ok then return Gang.notify(dauer or 'Nicht möglich.', 'error') end
    local fertig = lib.progressBar({ duration = dauer, label = 'Graffiti entfernen …', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { scenario = 'WORLD_HUMAN_MAID_CLEAN' } })
    ClearPedTasks(cache.ped)
    local ok2, msg = lib.callback.await('ds_gangs:server:entfernenFertig', false, not fertig)
    Gang.notify(ok2 and 'Entfernt.' or msg or 'Abgebrochen.', ok2 and 'success' or 'error')
end

local function zielBauen()
    for _, z in ipairs(zielZonen) do exports.ox_target:removeZone(z) end
    zielZonen = {}
    for _, t in ipairs(GlobalState.ds_gangs_tags or {}) do
        zielZonen[#zielZonen + 1] = exports.ox_target:addSphereZone({ coords = vec3(t.x, t.y, t.z), radius = 1.0, options = {
            { name = 'ds_gangs_tag_weg', icon = 'fa-solid fa-spray-can-sparkles', label = 'Graffiti entfernen', distance = 3.0,
                canInteract = function() return polizei() or hatItem(GR.entferner) end,
                onSelect = function() entfernen(t.id) end },
            { name = 'ds_gangs_tag_ueber', icon = 'fa-solid fa-spray-can', label = 'Übersprühen', distance = 3.0,
                canInteract = function() local m = Gang.meine() return m and m ~= t.gang and hatItem(GR.item) end,
                onSelect = function() spruehen({ x = t.x, y = t.y, z = t.z, h = t.h, alt = t.id }) end },
        } })
    end
end

CreateThread(function()
    while not LocalPlayer.state.isLoggedIn do Wait(1000) end
    zielBauen()
end)
AddStateBagChangeHandler('ds_gangs_tags', 'global', function() SetTimeout(200, zielBauen) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, t in pairs(texturen) do DestroyDui(t.dui) end
    for _, z in ipairs(zielZonen) do exports.ox_target:removeZone(z) end
    if aktiv then lib.hideTextUI() end
end)
