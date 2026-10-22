-- Kleidung als Items. Maßgeblich ist das gespeicherte Aussehen (illenium-appearance, Tabelle playerskins),
-- nicht was der Client meldet – so lassen sich keine Kleidungsstücke erfinden.

local SLOTS = {}
for _, s in ipairs(Config.Kleidung) do SLOTS[s.key] = s end

local function getPlayer(src) return exports.qbx_core:GetPlayer(src) end

local function geschlecht(model)
    return model == 'mp_f_freemode_01' and 'f' or 'm'
end

local function getSkin(citizenid)
    local row = MySQL.single.await('SELECT model, skin FROM playerskins WHERE citizenid = ? AND active = 1 LIMIT 1', { citizenid })
    if not row then return end
    local skin = json.decode(row.skin)
    if type(skin) ~= 'table' then return end
    skin.model = skin.model or row.model
    return skin, row.model
end

local function saveSkin(citizenid, model, skin)
    MySQL.update.await('UPDATE playerskins SET skin = ? WHERE citizenid = ? AND model = ? AND active = 1', { json.encode(skin), citizenid, model })
end

local function findEntry(list, key, id)
    for _, e in ipairs(list or {}) do
        if e[key] == id then return e end
    end
end

---Aktuell getragenes Teil eines Slots (nil = nichts an)
local function getragen(skin, slot, g)
    if slot.prop then
        local p = findEntry(skin.props, 'prop_id', slot.prop)
        if p and p.drawable and p.drawable >= 0 then return { drawable = p.drawable, texture = p.texture or 0 } end
        return nil
    end
    local c = findEntry(skin.components, 'component_id', slot.comp)
    if c and c.drawable ~= slot.nackt[g] then
        local item = { drawable = c.drawable, texture = c.texture or 0 }
        if slot.arme then
            local a = findEntry(skin.components, 'component_id', 3)
            item.arme = a and { drawable = a.drawable, texture = a.texture or 0 } or nil
        end
        return item
    end
end

local function setSlot(skin, slot, wert, g)
    local changes = {}
    if slot.prop then
        local p = findEntry(skin.props, 'prop_id', slot.prop)
        if not p then
            p = { prop_id = slot.prop }
            skin.props = skin.props or {}
            skin.props[#skin.props + 1] = p
        end
        p.drawable, p.texture = wert and wert.drawable or -1, wert and wert.texture or -1
        changes[#changes + 1] = { prop = slot.prop, drawable = p.drawable, texture = p.texture }
        return changes
    end
    local c = findEntry(skin.components, 'component_id', slot.comp)
    if not c then
        c = { component_id = slot.comp }
        skin.components = skin.components or {}
        skin.components[#skin.components + 1] = c
    end
    c.drawable, c.texture = wert and wert.drawable or slot.nackt[g], wert and wert.texture or 0
    changes[#changes + 1] = { comp = slot.comp, drawable = c.drawable, texture = c.texture }
    if slot.arme then
        local a = findEntry(skin.components, 'component_id', 3)
        if not a then
            a = { component_id = 3 }
            skin.components[#skin.components + 1] = a
        end
        local arme = wert and wert.arme or { drawable = Config.ArmeNackt[g], texture = 0 }
        a.drawable, a.texture = arme.drawable, arme.texture
        changes[#changes + 1] = { comp = 3, drawable = a.drawable, texture = a.texture }
    end
    return changes
end

local function itemFuer(slot, wert, model)
    return {
        slot = slot.key, model = model, drawable = wert.drawable, texture = wert.texture, arme = wert.arme,
        label = slot.label,
        description = ('%s · Modell %d, Variante %d'):format(geschlecht(model) == 'f' and 'Damen' or 'Herren', wert.drawable, wert.texture),
    }
end

lib.callback.register('ds_koerper:server:ausziehen', function(src, key)
    local p = getPlayer(src)
    local slot = SLOTS[key]
    if not p or not slot then return false end
    local skin, model = getSkin(p.PlayerData.citizenid)
    if not skin then return false, 'Aussehen nicht gefunden.' end
    local g = geschlecht(model)
    local wert = getragen(skin, slot, g)
    if not wert then return false, 'Du trägst da nichts.' end
    local meta = itemFuer(slot, wert, model)
    if not exports.ox_inventory:CanCarryItem(src, Config.KleidungItem, 1, meta) then return false, 'Dein Inventar ist voll.' end
    local changes = setSlot(skin, slot, nil, g)
    saveSkin(p.PlayerData.citizenid, model, skin)
    exports.ox_inventory:AddItem(src, Config.KleidungItem, 1, meta)
    TriggerClientEvent('ds_koerper:client:kleidung', src, changes)
    return true, ('%s ausgezogen – liegt im Inventar.'):format(slot.label)
end)

---Kleidungsstück anziehen; was dort getragen wird, kommt ins Inventar
---@return boolean ok, string? fehler
local function anziehen(src, meta)
    meta = meta or {}
    local slot = SLOTS[meta.slot or '']
    local p = getPlayer(src)
    if not p or not slot or type(meta.drawable) ~= 'number' then return false, 'Das ist kein Kleidungsstück.' end
    local skin, model = getSkin(p.PlayerData.citizenid)
    if not skin then return false, 'Aussehen nicht gefunden.' end
    if meta.model ~= model then return false, 'Das passt dir nicht (anderer Schnitt).' end
    local g = geschlecht(model)
    local alt = getragen(skin, slot, g)
    if alt then
        local altMeta = itemFuer(slot, alt, model)
        if not exports.ox_inventory:CanCarryItem(src, Config.KleidungItem, 1, altMeta) then return false, 'Kein Platz für das, was du gerade trägst.' end
        exports.ox_inventory:AddItem(src, Config.KleidungItem, 1, altMeta)
    end
    local changes = setSlot(skin, slot, { drawable = meta.drawable, texture = meta.texture or 0, arme = meta.arme }, g)
    saveSkin(p.PlayerData.citizenid, model, skin)
    TriggerClientEvent('ds_koerper:client:kleidung', src, changes)
    return true
end

-- Item benutzen (ox_inventory verbraucht es bei Erfolg)
exports('kleidung', function(event, item, inventory)
    if event ~= 'usingItem' then return end
    local ok, err = anziehen(inventory.id, item.metadata)
    if not ok then
        lib.notify(inventory.id, { title = 'Kleidung', description = err, type = 'error' })
        return false
    end
end)

-- Im Inventar auf den Körper gezogen
lib.callback.register('ds_koerper:server:anziehenSlot', function(src, slotIndex)
    local item = exports.ox_inventory:GetSlot(src, tonumber(slotIndex) or 0)
    if not item or item.name ~= Config.KleidungItem then return false, 'Das ist kein Kleidungsstück.' end
    local ok, err = anziehen(src, item.metadata)
    if ok then exports.ox_inventory:RemoveItem(src, Config.KleidungItem, 1, nil, item.slot) end
    return ok, err
end)

---Kleidungsladen: ersetzte Teile kommen als Items ins Inventar (statt zu verschwinden)
exports('AlteKleidung', function(src, alt, neu)
    if type(alt) ~= 'table' or type(neu) ~= 'table' then return end
    local model = neu.model or alt.model
    local g = geschlecht(model)
    for _, slot in ipairs(Config.Kleidung) do
        local a, n = getragen(alt, slot, g), getragen(neu, slot, g)
        if a and not (n and n.drawable == a.drawable and n.texture == a.texture) then
            local meta = itemFuer(slot, a, model)
            if exports.ox_inventory:CanCarryItem(src, Config.KleidungItem, 1, meta) then
                exports.ox_inventory:AddItem(src, Config.KleidungItem, 1, meta)
            end
        end
    end
end)
