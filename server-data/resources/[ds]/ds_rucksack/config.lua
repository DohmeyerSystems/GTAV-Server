Config = {}

-- Rucksack-Items (in ox_inventory/data/items.lua angelegt). slots = Fächer, gewicht = max. Inhalt in g
Config.Rucksaecke = {
    rucksack_klein = { label = 'Daypack', slots = 10, gewicht = 10000 },
    rucksack_mittel = { label = 'Rucksack', slots = 20, gewicht = 20000 },
    rucksack_gross = { label = 'Trekkingrucksack', slots = 30, gewicht = 35000 },
    notfallrucksack = { label = 'Notfallrucksack', slots = 20, gewicht = 15000 }, -- Rettungsdienst: abstellbar (ds_medical)
}

-- So viele Rucksäcke darf man gleichzeitig bei sich tragen (einer auf dem Rücken)
Config.MaxAmKoerper = 1

-- Beim Öffnen des Inventars (TAB) den getragenen Rucksack automatisch daneben öffnen
Config.MitInventarOeffnen = true

-- Rucksack sichtbar auf dem Rücken (Prop). Position bei Bedarf ingame anpassen.
Config.Prop = {
    aktiv = true,
    model = 'p_michael_backpack_s',
    bone = 24818, -- SKEL_Spine3
    pos = vec3(0.07, -0.11, -0.05),
    rot = vec3(0.0, 90.0, 175.0),
}
