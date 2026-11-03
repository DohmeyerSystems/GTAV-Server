-- Einbruch und Polizei: Möbel abbauen und mitnehmen (Diebesgut für den Hehler in ds_krimi), Wandtresor aufbohren,
-- Rammbock mit Durchsuchungsbefehl (ds_mdt-Fahndung) oder Gefahr im Verzug, Beschlagnahme, Tür reparieren.
-- Dazu: Hausschlüssel als Item (Schlossversion), Zugriff für Job/Gang.

local I = ImmoIntern
local D, P, S = Config.Diebstahl, Config.Polizei, Config.Schluessel
local money = I.money
local inv = exports.ox_inventory

local function ob(id) return I.objekte[tonumber(id) or 0] end
local function up(o) o.upgrades = o.upgrades or {} return o.upgrades end

local function polizist(src)
    local p = I.getPlayer(src)
    local j = p and p.PlayerData.job
    return j and j.type == P.jobTyp and j.onduty and p or nil
end

---------------------------------------------------------------------------
-- Hausschlüssel (Item) und Gruppen-Zugriff
---------------------------------------------------------------------------

local function schlossVersion(o) return tonumber((o.upgrades or {}).schloss) or 1 end

function SchlossTauschen(o)
    up(o).schloss = schlossVersion(o) + 1
end

---Zusätzlicher Zugriff (von hatSchluessel in server/main.lua gefragt)
function SchluesselExtra(src, o)
    local u = o.upgrades
    -- Job/Gang
    if u and u.zugriff and #u.zugriff > 0 then
        local p = I.getPlayer(src)
        if p then
            local j, g = p.PlayerData.job, p.PlayerData.gang
            for _, z in ipairs(u.zugriff) do
                if z.art == 'job' and j and j.name == z.name and (j.grade and j.grade.level or 0) >= (z.grad or 0) then return true end
                if z.art == 'gang' and g and g.name == z.name and (g.grade and g.grade.level or 0) >= (z.grad or 0) then return true end
            end
        end
    end
    -- Hausschlüssel im Inventar (passende Schlossversion)
    local ok, slots = pcall(function() return inv:Search(src, 'slots', S.item) end)
    if ok and type(slots) == 'table' then
        local v = schlossVersion(o)
        for _, it in pairs(slots) do
            local m = it.metadata
            if m and tonumber(m.immo) == o.id and tonumber(m.version) == v then return true end
        end
    end
    return false
end

lib.callback.register('ds_immo:server:schluesselNachmachen', function(src, id)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Schlüssel macht nur, wer dort wohnt.' end
    if not inv:CanCarryItem(src, S.item, 1) then return false, 'Du kannst nichts mehr tragen.' end
    if not I.bankAbbuchen(src, S.nachmachen, ('Schlüsseldienst %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(S.nachmachen)) end
    I.firmenkontoBuchen(S.nachmachen, ('Schlüsseldienst %s'):format(o.name), I.charName(src))
    inv:AddItem(src, S.item, 1, { immo = o.id, version = schlossVersion(o), label = ('Hausschlüssel %s'):format(o.name),
        description = ('%s%s'):format(o.name, I.adresseVon(o) and (' · ' .. I.adresseVon(o)) or '') })
    I.log(('%s macht einen Hausschlüssel für %s (#%d)'):format(I.charName(src), o.name, o.id), { source = src })
    return true, ('Hausschlüssel nachgemacht (%s). Wer ihn hat, kommt hinein.'):format(money(S.nachmachen))
end)

lib.callback.register('ds_immo:server:schlossTauschen', function(src, id)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Das Schloss tauscht, wer dort wohnt.' end
    if not I.bankAbbuchen(src, S.schlossTauschen, ('Schlosstausch %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(S.schlossTauschen)) end
    I.firmenkontoBuchen(S.schlossTauschen, ('Schlosstausch %s'):format(o.name), I.charName(src))
    SchlossTauschen(o)
    I.speichern(o)
    I.log(('%s tauscht das Schloss von %s (#%d)'):format(I.charName(src), o.name, o.id), { source = src })
    return true, 'Schloss getauscht – alle bisherigen Hausschlüssel passen nicht mehr. (Vergebene digitale Schlüssel unter „Schlüssel verwalten“.)'
end)

lib.callback.register('ds_immo:server:zugriff', function(src, id, aktion, d)
    local o = ob(id)
    if not o or not I.istBewohner(src, o) then return false, 'Nur wer dort wohnt.' end
    local u = up(o)
    u.zugriff = u.zugriff or {}
    if aktion == 'neu' and type(d) == 'table' then
        if #u.zugriff >= S.maxGruppen then return false, ('Höchstens %d Gruppen.'):format(S.maxGruppen) end
        local art = d.art == 'gang' and 'gang' or 'job'
        local liste = art == 'gang' and exports.qbx_core:GetGangs() or exports.qbx_core:GetJobs()
        local g = liste and liste[d.name]
        if not g then return false, 'Unbekannt.' end
        for _, z in ipairs(u.zugriff) do if z.art == art and z.name == d.name then return false, 'Schon eingetragen.' end end
        u.zugriff[#u.zugriff + 1] = { art = art, name = d.name, label = g.label or d.name, grad = math.max(0, math.floor(tonumber(d.grad) or 0)) }
    elseif aktion == 'weg' then
        table.remove(u.zugriff, tonumber(d) or 0)
    elseif aktion ~= 'liste' then
        return false
    end
    if aktion ~= 'liste' then I.speichern(o) end
    local jobs, gangs = {}, {}
    for k, j in pairs(exports.qbx_core:GetJobs() or {}) do jobs[#jobs + 1] = { value = k, label = j.label or k } end
    for k, g in pairs(exports.qbx_core:GetGangs() or {}) do if k ~= 'none' then gangs[#gangs + 1] = { value = k, label = g.label or k } end end
    table.sort(jobs, function(a, b) return a.label < b.label end)
    table.sort(gangs, function(a, b) return a.label < b.label end)
    return true, { liste = u.zugriff, jobs = jobs, gangs = gangs }
end)

---------------------------------------------------------------------------
-- Möbel stehlen (nur mit Einbruchs-Zugang, ohne Schlüssel)
---------------------------------------------------------------------------

local abbau = {} -- [src] = { mid, zeit }

local function einbrecherIn(src, o)
    return I.drinnen[src] == o.id and I.tempZugang(src, o.id) and not I.hatSchluessel(src, o)
end

lib.callback.register('ds_immo:server:stehlenStart', function(src, mid)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local m = o and I.moebel[o.id] and I.moebel[o.id][tonumber(mid) or 0]
    if not m or m.bereich ~= 'innen' or not einbrecherIn(src, o) then return false, 'Nicht möglich.' end
    local k = I.KATALOG[m.key]
    if not k or D.nichtMitnehmbar[k.kat] then return false, 'Das lässt sich nicht mitnehmen.' end
    if k.lager and not I.lagerLeer(m.id) then return false, 'Erst ausräumen.' end
    abbau[src] = { mid = m.id, zeit = os.time() }
    return true, D.dauerSek
end)

lib.callback.register('ds_immo:server:stehlen', function(src)
    local a = abbau[src]
    abbau[src] = nil
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local m = a and o and I.moebel[o.id] and I.moebel[o.id][a.mid]
    if not m or os.time() - a.zeit < D.dauerSek - 1 or not einbrecherIn(src, o) then return false, 'Abgebrochen.' end
    local k = I.KATALOG[m.key]
    local item
    for _, g in ipairs(D.groesse) do if (k.preis or 0) <= g.bis then item = g.item break end end
    if not inv:CanCarryItem(src, item, 1) then return false, 'Das kannst du nicht mehr tragen.' end
    I.moebel[o.id][m.id] = nil
    MySQL.query.await('DELETE FROM ds_immo_moebel WHERE id = ?', { m.id })
    inv:AddItem(src, item, 1)
    I.moebelGeaendert(o, 'innen')
    o.upgrades = o.upgrades or {}
    o.upgrades.gestohlen = o.upgrades.gestohlen or {}
    table.insert(o.upgrades.gestohlen, 1, { label = k.label, zeit = os.time() })
    while #o.upgrades.gestohlen > 20 do table.remove(o.upgrades.gestohlen) end
    I.speichern(o)
    I.log(('%s stiehlt %s aus %s (#%d)'):format(I.charName(src), k.label, o.name, o.id), { source = src })
    local b = I.bewohnerCid(o)
    if b then I.mail(b, 'Hausverwaltung Los Santos', ('Einbruch %s'):format(o.name), ('In %s fehlt nach einem Einbruch: %s. Melde den Diebstahl bei der Polizei.'):format(o.name, k.label)) end
    return true, ('%s abgebaut.'):format(k.label)
end)

AddEventHandler('playerDropped', function() abbau[source] = nil end)

---------------------------------------------------------------------------
-- Wandtresor aufbohren
---------------------------------------------------------------------------

local bohren = {}

lib.callback.register('ds_immo:server:bohrenStart', function(src)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local t = o and o.upgrades and o.upgrades.wandtresor
    if not t or I.hatSchluessel(src, o) then return false end
    if #(I.pedPos(src) - vec3(t.x, t.y, t.z)) > 3.0 then return false, 'Zu weit entfernt.' end
    if (inv:Search(src, 'count', D.bohrer) or 0) < 1 then return false, 'Dafür brauchst du einen Bohrer.' end
    bohren[src] = { id = o.id, zeit = os.time() }
    if AlarmAusloesenExtern then AlarmAusloesenExtern(o, src, true) end
    return true, { dauer = D.bohrDauerSek, check = D.bohrCheck }
end)

lib.callback.register('ds_immo:server:bohren', function(src, erfolg)
    local b = bohren[src]
    bohren[src] = nil
    local o = b and I.objekte[b.id]
    if not o or I.drinnen[src] ~= o.id or os.time() - b.zeit < D.bohrDauerSek - 2 then return false, 'Abgebrochen.' end
    if not erfolg then return false, 'Der Bohrer ist abgerutscht.' end
    local cfg = Config.Upgrades.wandtresor
    local id = ('immo_t%d'):format(o.id)
    exports.ox_inventory:RegisterStash(id, ('Wandtresor – %s'):format(o.name), cfg.slots, cfg.gewicht, false, { ['__ds_immo'] = 99 })
    exports.ox_inventory:forceOpenInventory(src, 'stash', id)
    I.log(('%s bohrt den Wandtresor von %s (#%d) auf'):format(I.charName(src), o.name, o.id), { source = src })
    return true
end)

---------------------------------------------------------------------------
-- Polizei: Rammbock, Beschlagnahme
---------------------------------------------------------------------------

---Aktive Fahndung/Durchsuchungsbefehl (ds_mdt) gegen Bewohner oder Eigentümer bzw. das Objekt selbst
local function befehl(o)
    local ziele = { tostring(o.id) }
    if o.besitzer then ziele[#ziele + 1] = o.besitzer end
    if o.vermietung then ziele[#ziele + 1] = o.vermietung.cid end
    local ok, r = pcall(MySQL.single.await, ('SELECT id, grund, ziel_label FROM ds_mdt_fahndungen WHERE aktiv = 1 AND ziel IN (%s) LIMIT 1'):format(('?,'):rep(#ziele):sub(1, -2)), ziele)
    return ok and r or nil
end

lib.callback.register('ds_immo:server:polizeiInfo', function(src, id)
    local o = ob(id)
    if not o or not polizist(src) then return nil end
    local b = befehl(o)
    return { befehl = b and { id = b.id, grund = b.grund, ziel = b.ziel_label } or nil, rammbock = (inv:Search(src, 'count', P.rammbock) or 0) > 0 }
end)

lib.callback.register('ds_immo:server:rammen', function(src, id, gefahr)
    local o = ob(id)
    if not o or not o.besitzer then return false, 'Nicht möglich.' end
    if not polizist(src) then return false, 'Nur Polizei im Dienst.' end
    if (inv:Search(src, 'count', P.rammbock) or 0) < 1 then return false, 'Du brauchst einen Rammbock.' end
    if #(I.pedPos(src) - vec3(o.tuer.x, o.tuer.y, o.tuer.z)) > 3.0 then return false, 'Zu weit von der Tür entfernt.' end
    local b = befehl(o)
    if not b and not gefahr then return false, 'Kein Durchsuchungsbefehl.' end
    local u = up(o)
    u.tuerKaputt = true
    o.abgeschlossen = false
    I.speichern(o)
    I.senden(o)
    local grund = b and ('Durchsuchungsbefehl #%d (%s)'):format(b.id, b.grund) or ('Gefahr im Verzug: %s'):format(tostring(gefahr):sub(1, 200))
    I.log(('%s rammt die Tür von %s (#%d) auf – %s'):format(I.charName(src), o.name, o.id, grund), { source = src })
    local an = I.bewohnerCid(o)
    if an then
        I.mail(an, 'Los Santos Police Department', ('Durchsuchung %s'):format(o.name),
            ('Ihre Wohnung %s wurde von der Polizei geöffnet und durchsucht.\n\nGrund: %s\nBeamter: %s\n\nDie Tür muss repariert werden (Verwaltung → Tür reparieren, %s).'):format(o.name, grund, I.charName(src), money(P.reparatur)))
    end
    for s in pairs(I.insassen[o.id] or {}) do I.notify(s, 'Polizei! Die Tür wurde aufgebrochen.', 'error', 'Polizei') end
    return true, 'Tür aufgebrochen.'
end)

lib.callback.register('ds_immo:server:beschlagnahmen', function(src, mid)
    local o = I.drinnen[src] and I.objekte[I.drinnen[src]]
    local m = o and I.moebel[o.id] and I.moebel[o.id][tonumber(mid) or 0]
    if not m or not polizist(src) then return false, 'Nicht möglich.' end
    local k = I.KATALOG[m.key] or {}
    if k.kat ~= 'hinterzimmer' then return false, 'Das ist nichts Verbotenes.' end
    if k.lager and not I.lagerLeer(m.id) then return false, 'Erst den Inhalt sichern (öffnen und ausräumen).' end
    I.moebel[o.id][m.id] = nil
    MySQL.query.await('DELETE FROM ds_immo_moebel WHERE id = ?', { m.id })
    I.moebelGeaendert(o, m.bereich)
    I.log(('%s beschlagnahmt %s in %s (#%d)'):format(I.charName(src), k.label or m.key, o.name, o.id), { source = src })
    local an = I.bewohnerCid(o)
    if an then I.mail(an, 'Los Santos Police Department', ('Beschlagnahme %s'):format(o.name), ('In %s wurde beschlagnahmt: %s.\nBeamter: %s'):format(o.name, k.label or m.key, I.charName(src))) end
    return true, ('%s beschlagnahmt.'):format(k.label or m.key)
end)

lib.callback.register('ds_immo:server:tuerReparieren', function(src, id)
    local o = ob(id)
    if not o or not (o.upgrades and o.upgrades.tuerKaputt) then return false, 'Die Tür ist in Ordnung.' end
    if not (I.istBewohner(src, o) or I.istBesitzer(src, o)) then return false, 'Das veranlasst der Bewohner oder Eigentümer.' end
    if not I.bankAbbuchen(src, P.reparatur, ('Türreparatur %s'):format(o.name)) then return false, ('Dein Konto reicht nicht (%s).'):format(money(P.reparatur)) end
    I.firmenkontoBuchen(P.reparatur, ('Türreparatur %s'):format(o.name), I.charName(src))
    o.upgrades.tuerKaputt = nil
    SchlossTauschen(o) -- neue Tür = neues Schloss
    o.abgeschlossen = true
    I.speichern(o)
    I.senden(o)
    return true, ('Tür repariert und abgeschlossen (%s). Neues Schloss – alte Hausschlüssel passen nicht mehr.'):format(money(P.reparatur))
end)
