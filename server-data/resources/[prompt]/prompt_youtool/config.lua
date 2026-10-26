-- Showroom zones for servers that run the map WITHOUT the YouTool script.
--
-- The store's 54 display zones are interior entity sets, and the game shows none of
-- them until a script switches them on. While prompt_youtool_store_system runs it owns
-- the zones (staff switch them in the Store Console) and this map leaves them alone.
-- Without it, client.lua switches on every zone set to true below.
Config = {}

Config.enabled        = true                           -- false = this map never touches the zones
Config.scriptResource = 'prompt_youtool_store_system'  -- while this resource runs, it owns the zones

-- A point inside each store (the MLO position in its _milo_ ymap).
Config.stores = {
    { name = 'Sandy Shores', coords = vector3(2722.26538, 3483.44873, 57.6610527) },
    { name = 'Davis',        coords = vector3(69.41113, -1768.76257, 31.4098167) },
}

-- Both stores use these. false = that display is hidden.
Config.zones = {
    -- main hall
    youtool_zone_main_1  = true,
    youtool_zone_main_2  = true,
    youtool_zone_main_3  = true,
    youtool_zone_main_4  = true,
    youtool_zone_main_5  = true,
    youtool_zone_main_6  = true,
    youtool_zone_main_7  = true,
    youtool_zone_main_8  = true,
    youtool_zone_main_9  = true,
    youtool_zone_main_10 = true,
    youtool_zone_main_11 = true,
    youtool_zone_main_12 = true,
    youtool_zone_main_13 = true,
    youtool_zone_main_14 = true,
    youtool_zone_main_15 = true,
    youtool_zone_main_16 = true,
    youtool_zone_main_17 = true,
    youtool_zone_main_18 = true,
    youtool_zone_main_19 = true,
    -- furniture
    youtool_zone_furniture_1 = true,
    youtool_zone_furniture_2 = true,
    youtool_zone_furniture_3 = true,
    youtool_zone_furniture_4 = true,
    youtool_zone_furniture_5 = true,
    youtool_zone_furniture_6 = true,
    -- bedroom
    youtool_zone_beds_1 = true,
    youtool_zone_beds_2 = true,
    youtool_zone_beds_3 = true,
    youtool_zone_beds_4 = true,
    youtool_zone_beds_5 = true,
    youtool_zone_beds_6 = true,
    -- home
    youtool_zone_home_1  = true,
    youtool_zone_home_2  = true,
    youtool_zone_home_3  = true,
    youtool_zone_home_4  = true,
    youtool_zone_home_5  = true,
    youtool_zone_home_6  = true,
    youtool_zone_home_7  = true,
    youtool_zone_home_8  = true,
    youtool_zone_home_9  = true,
    youtool_zone_home_10 = true,
    -- garden
    youtool_zone_garden_1 = true,
    youtool_zone_garden_2 = true,
    youtool_zone_garden_3 = true,
    youtool_zone_garden_4 = true,
    youtool_zone_garden_5 = true,
    youtool_zone_garden_6 = true,
    -- garage
    youtool_zone_garage_1 = true,
    youtool_zone_garage_2 = true,
    youtool_zone_garage_3 = true,
    youtool_zone_garage_4 = true,
    youtool_zone_garage_5 = true,
    -- staff storage
    youtool_zone_staff_storage_1 = true,
    youtool_zone_staff_storage_2 = true,
}
