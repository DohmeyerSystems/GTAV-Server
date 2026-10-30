-- Ausrüstung (Server): Notfallrucksack auf den Boden stellen (Inhalt = Rucksack-Stash aus ds_rucksack, Material
-- für die Versorgung kommt auch von dort), Rollstuhl aufstellen/einpacken und besetzen.
local N = Config.Notfall
local RUCK, ROLL = N.rucksack, N.rollstuhl
local ox = exports.ox_inventory

local function notify(src, msg, art) lib.notify(src, { title = 'Ausrüstung', description = msg, type = art or 'inform' }) end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function rund(v) return math.floor(v * 100 + 0.5) / 100 end

---------------------------------------------------------------------------
-- Notfallrucksack am Boden (bleibt über Neustarts erhalten)
---------------------------------------------------------------------------

local abgestellt = {} -- [id] = { id, x, y, z, w, meta }

local function veroeffentlichen()
    local l = {}
    for id, r in pairs(abgestellt) do l[#l + 1] = { id = id, x = r.x, y = r.y, z = r.z, w = r.w } end
    GlobalState.ds_notfallrucksaecke = l
    SetResourceKvp('notfallrucksaecke', json.encode(abgestellt))
end

CreateThread(function()
    local ok, d = pcall(json.decode, GetResourceKvpString('notfallrucksaecke') or '')
    abgestellt = ok and type(d) == 'table' and d or {}
    veroeffentlichen()
end)

local function stash(id)
    local ok, sid = pcall(function() return exports.ds_rucksack:Registrieren(RUCK.item, id) end)
    return ok and sid or nil
end

---Rucksäcke in Reichweite des Spielers (nächster zuerst)
local function inReichweite(src)
    local c, l = pos(src), {}
    for id, r in pairs(abgestellt) do
        local d = #(c - vec3(r.x, r.y, r.z))
        if d <= RUCK.reichweite then l[#l + 1] = { id = id, d = d } end
    end
    table.sort(l, function(a, b) return a.d < b.d end)
    return l
end

exports('RucksackMenge', function(src, item)
    local n = 0
    for _, r in ipairs(inReichweite(src)) do
        local sid = stash(r.id)
        if sid then n = n + (ox:Search(sid, 'count', item) or 0) end
    end
    return n
end)

exports('RucksackNehmen', function(src, item)
    for _, r in ipairs(inReichweite(src)) do
        local sid = stash(r.id)
        if sid and (ox:Search(sid, 'count', item) or 0) > 0 then return ox:RemoveItem(sid, item, 1) == true end
    end
    return false
end)

lib.callback.register('ds_medical:server:rucksackAbstellen', function(src, slot, p)
    slot = tonumber(slot)
    local item = slot and ox:GetSlot(src, slot)
    if not item or item.name ~= RUCK.item or type(p) ~= 'table' then return false, 'Kein Notfallrucksack.' end
    local x, y, z, w = tonumber(p.x), tonumber(p.y), tonumber(p.z), tonumber(p.w) or 0.0
    if not x or not y or not z or #(pos(src) - vec3(x, y, z)) > 5.0 then return false, 'Zu weit weg.' end
    local meta = item.metadata or {}
    if not meta.rucksack then return false, 'Rucksack erst einmal öffnen (wird dabei eingerichtet).' end
    if abgestellt[meta.rucksack] then return false end
    if not ox:RemoveItem(src, RUCK.item, 1, nil, slot) then return false end
    abgestellt[meta.rucksack] = { id = meta.rucksack, x = rund(x), y = rund(y), z = rund(z), w = rund(w), meta = meta }
    veroeffentlichen()
    return true
end)

lib.callback.register('ds_medical:server:rucksackOeffnen', function(src, id)
    local r = abgestellt[id]
    if not r or #(pos(src) - vec3(r.x, r.y, r.z)) > 3.0 then return false end
    local ok = pcall(function() exports.ds_rucksack:StashOeffnen(src, RUCK.item, id) end)
    return ok
end)

lib.callback.register('ds_medical:server:rucksackAufheben', function(src, id)
    local r = abgestellt[id]
    if not r or #(pos(src) - vec3(r.x, r.y, r.z)) > 3.0 then return false end
    local sid = stash(id)
    local inv = sid and ox:GetInventory(sid)
    if inv then r.meta.weight = inv.weight or 0 end -- Gewicht des Inhalts zählt wieder beim Träger
    if not ox:CanCarryItem(src, RUCK.item, 1, r.meta) then return false, 'Kein Platz im Inventar (nur ein Rucksack am Körper).' end
    if not ox:AddItem(src, RUCK.item, 1, r.meta) then return false, 'Aufheben nicht möglich.' end
    abgestellt[id] = nil
    veroeffentlichen()
    return true
end)

---------------------------------------------------------------------------
-- Rollstuhl: Item ↔ Objekt; Besetzung im Entity-State ds_rollstuhl = { sitzt, schiebt }
---------------------------------------------------------------------------

local function rollstuhl(net)
    local e = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if not e or e == 0 or not DoesEntityExist(e) or not Entity(e).state.ds_rollstuhl then return nil end
    return e
end

lib.callback.register('ds_medical:server:rollstuhlAufstellen', function(src, net)
    local e = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if not e or e == 0 or not DoesEntityExist(e) or GetEntityModel(e) ~= joaat(ROLL.model) then return false end
    if #(pos(src) - GetEntityCoords(e)) > 4.0 or not ox:RemoveItem(src, ROLL.item, 1) then
        DeleteEntity(e)
        return false, 'Kein Rollstuhl dabei.'
    end
    Entity(e).state:set('ds_rollstuhl', { frei = true }, true)
    return true
end)

lib.callback.register('ds_medical:server:rollstuhlEinpacken', function(src, net)
    local e = rollstuhl(net)
    if not e or #(pos(src) - GetEntityCoords(e)) > 3.0 then return false end
    local st = Entity(e).state.ds_rollstuhl
    if st.sitzt or st.schiebt then return false, 'Der Rollstuhl ist besetzt.' end
    if not ox:CanCarryItem(src, ROLL.item, 1) then return false, 'Kein Platz im Inventar.' end
    DeleteEntity(e)
    ox:AddItem(src, ROLL.item, 1)
    return true
end)

---Hinsetzen (selbst) oder jemanden hineinsetzen (wach: muss zustimmen)
lib.callback.register('ds_medical:server:rollstuhlSitzen', function(src, net, ziel)
    local e = rollstuhl(net)
    if not e then return false end
    local st = Entity(e).state.ds_rollstuhl
    if st.sitzt then return false, 'Da sitzt schon jemand.' end
    ziel = tonumber(ziel) or src
    if #(pos(ziel) - GetEntityCoords(e)) > 3.5 or #(pos(src) - GetEntityCoords(e)) > 3.5 then return false, 'Zu weit weg.' end
    if Player(ziel).state.dead then return false, 'Bewusstlose gehören auf die Trage.' end
    if ziel ~= src then
        local ok = lib.callback.await('ds_medical:client:zustimmung', ziel, 'Möchtest du dich in den Rollstuhl setzen lassen?', 15)
        if not ok then return false, 'Abgelehnt.' end
    end
    Entity(e).state:set('ds_rollstuhl', { sitzt = ziel, schiebt = st.schiebt }, true)
    Player(ziel).state:set('ds_imRollstuhl', net, true)
    return true
end)

lib.callback.register('ds_medical:server:rollstuhlAufstehen', function(src, net)
    local e = rollstuhl(net)
    if not e then Player(src).state:set('ds_imRollstuhl', nil, true) return true end
    local st = Entity(e).state.ds_rollstuhl
    if st.sitzt ~= src and #(pos(src) - GetEntityCoords(e)) > 3.0 then return false end
    if st.sitzt then Player(st.sitzt).state:set('ds_imRollstuhl', nil, true) end
    Entity(e).state:set('ds_rollstuhl', { schiebt = st.schiebt }, true)
    return true
end)

lib.callback.register('ds_medical:server:rollstuhlSchieben', function(src, net, an)
    local e = rollstuhl(net)
    if not e then return false end
    local st = Entity(e).state.ds_rollstuhl
    if an then
        if st.schiebt or st.sitzt == src or #(pos(src) - GetEntityCoords(e)) > 3.0 then return false end
        Entity(e).state:set('ds_rollstuhl', { sitzt = st.sitzt, schiebt = src }, true)
        Player(src).state:set('ds_schiebtRollstuhl', net, true)
    elseif st.schiebt == src then
        Entity(e).state:set('ds_rollstuhl', { sitzt = st.sitzt }, true)
        Player(src).state:set('ds_schiebtRollstuhl', nil, true)
    end
    return true
end)

AddEventHandler('playerDropped', function()
    local src = source
    for _, k in ipairs({ 'ds_imRollstuhl', 'ds_schiebtRollstuhl' }) do
        local net = Player(src).state[k]
        local e = net and rollstuhl(net)
        if e then
            local st = Entity(e).state.ds_rollstuhl
            Entity(e).state:set('ds_rollstuhl', { sitzt = st.sitzt ~= src and st.sitzt or nil, schiebt = st.schiebt ~= src and st.schiebt or nil }, true)
        end
    end
end)
