-- Rucksäcke: Inhalt liegt in einem eigenen Stash je Rucksack (rucksack_<id>). So lässt er sich überall öffnen,
-- wo er gerade liegt (eigenes Inventar, Kofferraum, Handschuhfach, Boden, Lager), und der Inhalt reist mit.
-- Das Gewicht des Inhalts steht im Item (metadata.weight) und zählt beim Tragen mit.

local ox = exports.ox_inventory
local PREFIX = 'rucksack_'
local GRUPPE = { __ds_rucksack = 0 } -- niemand hat diese Gruppe: sichtbar nur als drittes Fenster (ox_inventory SetZweit)

local registriert = {} -- [stashId] = true
local offen = {}       -- [stashId] = { inv = Inventar mit dem Rucksack, slot, name }

local function notify(src, msg, typ)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Rucksack', description = msg, type = typ or 'error' })
end

local function kg(g) return (('%.1f'):format((g or 0) / 1000)):gsub('%.', ',') end

local function istRucksack(name) return Config.Rucksaecke[name] ~= nil end

local function stashId(id) return PREFIX .. id end

local function istRucksackStash(invId) return type(invId) == 'string' and invId:sub(1, #PREFIX) == PREFIX end

local function neueId() return ('%x%04x'):format(os.time(), math.random(0, 0xffff)) end

local function beschreibung(name, gewicht)
    local r = Config.Rucksaecke[name]
    return ('%d Fächer, bis %s kg · Inhalt: %s kg'):format(r.slots, kg(r.gewicht), kg(gewicht))
end

local function stashRegistrieren(name, id)
    local sid = stashId(id)
    if not registriert[sid] then
        local r = Config.Rucksaecke[name]
        ox:RegisterStash(sid, r.label, r.slots, r.gewicht, nil, GRUPPE)
        registriert[sid] = true
    end
    return sid
end

local function stashOffen(sid)
    local inv = ox:GetInventory(sid)
    return inv and inv.openedBy and next(inv.openedBy) ~= nil
end

---Gewicht des Inhalts ins Rucksack-Item schreiben (zählt dann beim Träger/Kofferraum mit)
local function gewichtSync(sid)
    local o = offen[sid]
    if not o then return end
    local stash = ox:GetInventory(sid)
    local item = ox:GetSlot(o.inv, o.slot)
    if not stash or not item or not item.metadata or stashId(item.metadata.rucksack or '') ~= sid then return end
    local meta = table.clone(item.metadata)
    meta.weight = stash.weight or 0
    meta.description = beschreibung(item.name, meta.weight)
    ox:SetMetadata(o.inv, o.slot, meta)
end

---Darf der Spieler auf dieses Inventar zugreifen? (eigenes oder gerade geöffnetes, z. B. Kofferraum)
local function hatZugriff(src, invId)
    if invId == nil or invId == src then return true end
    local spieler = ox:GetInventory(src)
    return spieler and spieler.open ~= nil and tostring(spieler.open) == tostring(invId)
end

---Hat außer `src` noch jemand diesen Rucksack offen?
local function fremdOffen(sid, src)
    local inv = registriert[sid] and ox:GetInventory(sid)
    for id in pairs(inv and inv.openedBy or {}) do
        if tonumber(id) ~= src then return true end
    end
    return false
end

---Rucksack, der in `invId` (Standard: eigenes Inventar) in `slot` liegt, als drittes Fenster zeigen.
---Das Inventar des Spielers muss offen sein.
local function zeigen(src, slot, invId)
    invId = tonumber(invId) or invId or src
    slot = tonumber(slot)
    if not slot or not hatZugriff(src, invId) then return false end
    local item = ox:GetSlot(invId, slot)
    if not item or not istRucksack(item.name) then return false end
    local meta = item.metadata or {}
    if not meta.rucksack then
        meta = table.clone(meta)
        meta.rucksack = neueId()
        meta.weight = 0
        meta.description = beschreibung(item.name, 0)
        ox:SetMetadata(invId, slot, meta)
    end
    local sid = stashRegistrieren(item.name, meta.rucksack)
    if fremdOffen(sid, src) then
        notify(src, 'Den Rucksack durchsucht gerade jemand anderes.')
        return false
    end
    offen[sid] = { inv = invId, slot = slot, name = item.name }
    return ox:SetZweit(src, sid)
end

---Getragenen Rucksack (eigenes Inventar) zeigen bzw. das dritte Fenster schließen, wenn keiner da ist
local function getragenZeigen(src)
    local spieler = ox:GetInventory(src)
    if not spieler or not spieler.open then return end
    for slot, item in pairs(spieler.items or {}) do
        if item and istRucksack(item.name) then
            if zeigen(src, tonumber(slot) or item.slot) then return end
        end
    end
    ox:SetZweit(src, false)
end

-- Inventar geöffnet (eigenes, Kofferraum, Lager, Durchsuchen …): getragenen Rucksack dazu
AddEventHandler('ox_inventory:openedInventory', function(playerId, invId)
    if not Config.MitInventarOeffnen or istRucksackStash(invId) then return end
    SetTimeout(0, function() getragenZeigen(playerId) end)
end)

-- Rechtsklick auf einen Rucksack im Kofferraum/Handschuhfach/Boden/Lager
lib.callback.register('ds_rucksack:server:oeffnen', function(src, slot, invId)
    return zeigen(src, slot, invId)
end)

-- Item benutzen (Kontextmenü „Benutzen“ oder Hotbar)
exports('benutzen', function(event, _, inventory, slot)
    if event ~= 'usingItem' then return end
    local src = inventory.id
    SetTimeout(0, function()
        local spieler = ox:GetInventory(src)
        if spieler and spieler.open then
            zeigen(src, slot)
        else
            TriggerClientEvent('ox_inventory:openInventory', src) -- Inventar auf, Rucksack kommt automatisch dazu
        end
    end)
    return false -- kein Verbrauch, keine Animation
end)

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------

local namen = {}
for name in pairs(Config.Rucksaecke) do namen[name] = true end

-- jeder neue Rucksack bekommt eine eigene ID
ox:registerHook('createItem', function(payload)
    local meta = payload.metadata or {}
    if meta.rucksack then return end
    meta.rucksack = neueId()
    meta.weight = 0
    meta.description = beschreibung(payload.item.name, 0)
    return meta
end, { itemFilter = namen })

local function anzahlBeiSpieler(inv)
    local n = 0
    local spieler = ox:GetInventory(inv)
    for _, item in pairs(spieler and spieler.items or {}) do
        if item and istRucksack(item.name) then n = n + 1 end
    end
    return n
end

---Hat jemand anderes als `src` den Inhalt dieses Rucksacks gerade offen?
local function rucksackFremdOffen(item, src)
    if not (item and istRucksack(item.name) and item.metadata and item.metadata.rucksack) then return false end
    return fremdOffen(stashId(item.metadata.rucksack), src)
end

ox:registerHook('swapItems', function(p)
    local von, nach = p.fromSlot, type(p.toSlot) == 'table' and p.toSlot or nil
    local src = p.source
    local quer = p.fromInventory ~= p.toInventory

    -- Rucksack in einen Rucksack: nein
    if istRucksackStash(p.toInventory) and von and istRucksack(von.name) then
        notify(src, 'Ein Rucksack passt nicht in einen Rucksack.')
        return false
    end
    if istRucksackStash(p.fromInventory) and nach and istRucksack(nach.name) then return false end

    -- Rucksack, den gerade jemand anderes durchsucht, nicht bewegen
    if rucksackFremdOffen(von, src) or rucksackFremdOffen(nach, src) then
        notify(src, 'Den Rucksack durchsucht gerade jemand anderes.')
        return false
    end

    -- nur ein Rucksack am Körper
    if quer and p.toType == 'player' and von and istRucksack(von.name) and not (nach and istRucksack(nach.name)) then
        if anzahlBeiSpieler(p.toInventory) >= Config.MaxAmKoerper then
            notify(src, ('Du trägst schon %s – mehr passt nicht auf den Rücken.'):format(Config.MaxAmKoerper == 1 and 'einen Rucksack' or 'genug Rucksäcke'))
            return false
        end
    end

    -- in den Rucksack packen: das Gewicht zählt dort, wo der Rucksack liegt (Träger, Kofferraum …)
    if quer and istRucksackStash(p.toInventory) and von then
        local o = offen[p.toInventory]
        if o and tostring(o.inv) ~= tostring(p.fromInventory) then
            local traeger = ox:GetInventory(o.inv)
            local proStueck = (von.weight or 0) / math.max(von.count or 1, 1)
            local zusatz = proStueck * (p.count or von.count or 1)
            if traeger and traeger.maxWeight and traeger.weight + zusatz > traeger.maxWeight then
                notify(src, type(o.inv) == 'number' and 'Zu schwer – so viel kannst du nicht tragen.' or 'Zu schwer – dort ist kein Platz mehr.')
                return false
            end
        end
    end

    -- nach dem Verschieben Gewicht des Inhalts ins Rucksack-Item übernehmen
    for _, inv in ipairs({ p.fromInventory, p.toInventory }) do
        if istRucksackStash(inv) then SetTimeout(0, function() gewichtSync(inv) end) end
    end

    -- Rucksack selbst verschoben (abgelegt, aufgenommen, umsortiert): drittes Fenster neu zuordnen
    if (von and istRucksack(von.name)) or (nach and istRucksack(nach.name)) then
        SetTimeout(0, function() getragenZeigen(src) end)
    end
end, {})

ox:registerHook('buyItem', function(p)
    if not istRucksack(p.itemName) then return end
    if anzahlBeiSpieler(p.toInventory) + (p.count or 1) > Config.MaxAmKoerper then
        notify(p.source, 'Du trägst schon einen Rucksack. Leg ihn erst ab (z. B. in den Kofferraum).')
        return false
    end
end, { itemFilter = namen })

-- Rucksack geschlossen: Gewicht final übernehmen, Merker aufräumen
AddEventHandler('ox_inventory:closedInventory', function(_, invId)
    if not istRucksackStash(invId) then return end
    gewichtSync(invId)
    SetTimeout(500, function()
        if not stashOffen(invId) then offen[invId] = nil end
    end)
end)

---------------------------------------------------------------------------
-- Für andere Resources (z. B. ds_medical: Notfallrucksack am Boden)
---------------------------------------------------------------------------

---Stash eines Rucksacks anlegen (falls nötig) → Stash-ID
exports('Registrieren', function(name, id)
    if not istRucksack(name) or type(id) ~= 'string' then return nil end
    return stashRegistrieren(name, id)
end)

---Inhalt eines Rucksacks öffnen, der nicht im Inventar liegt (z. B. abgestellt)
exports('StashOeffnen', function(src, name, id)
    if not istRucksack(name) or type(id) ~= 'string' then return false end
    local sid = stashRegistrieren(name, id)
    if fremdOffen(sid, src) then notify(src, 'Den Rucksack durchsucht gerade jemand anderes.') return false end
    ox:forceOpenInventory(src, 'stash', sid)
    return true
end)
