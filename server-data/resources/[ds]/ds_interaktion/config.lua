Config = {}

Config.ScanInterval = 400   -- ms zwischen zwei Suchen nach Objekten in der Nähe
Config.Distance = 1.8       -- so nah muss man an einem Objekt stehen

-- Geldautomaten (öffnen Renewed-Banking)
Config.Atms = { 'prop_atm_01', 'prop_atm_02', 'prop_atm_03', 'prop_fleeca_atm' }

-- Automaten und Imbissbuden in der Welt → ox_inventory-Shop (Sortiment/Preise in ox_inventory/data/shops.lua)
Config.Vending = {
    { shop = 'VendingMachineDrinks', label = 'Getränkeautomat', models = { 'prop_vend_soda_02', 'prop_vend_fridge01', 'prop_vend_water_01', 'prop_vend_soda_01' } },
    { shop = 'VendingMachineSnacks', label = 'Snackautomat', models = { 'prop_vend_snak_01', 'prop_vend_snak_01_tu' } },
    { shop = 'VendingMachineCoffee', label = 'Kaffeeautomat', models = { 'prop_vend_coffe_01' } },
    { shop = 'Imbiss', label = 'Imbiss: Essen kaufen', models = { 'prop_hotdogstand_01', 'prop_burgerstand_01' } },
}

-- Bankschalter (gleiche Orte wie in Renewed-Banking/config.lua; manage = Konten verwalten möglich)
Config.Banks = {
    { coords = vec3(241.44, 227.19, 106.29), manage = true },
    { coords = vec3(313.84, -280.58, 54.16) },
    { coords = vec3(149.46, -1042.09, 29.37) },
    { coords = vec3(-351.23, -51.28, 49.04) },
    { coords = vec3(-1211.9, -331.9, 37.78) },
    { coords = vec3(-2961.14, 483.09, 15.7) },
    { coords = vec3(1174.8, 2708.2, 38.09) },
    { coords = vec3(-112.22, 6471.01, 31.63), manage = true },
}

-- Sitzgelegenheiten: Modell -> Sitzhöhe (z), Abstand nach vorn (y), Blickrichtung (Grad relativ zum Objekt).
-- bench = mehrere Plätze nebeneinander (man setzt sich dort hin, wo man steht).
Config.Seats = {
    -- Parkbänke / Bushaltestellen
    prop_bench_01a = { z = 0.5, bench = true }, prop_bench_01b = { z = 0.5, bench = true }, prop_bench_01c = { z = 0.5, bench = true },
    prop_bench_02 = { z = 0.5, bench = true }, prop_bench_03 = { z = 0.5, bench = true }, prop_bench_04 = { z = 0.5, bench = true },
    prop_bench_05 = { z = 0.5, bench = true }, prop_bench_06 = { z = 0.5, bench = true }, prop_bench_07 = { z = 0.5, bench = true },
    prop_bench_08 = { z = 0.5, bench = true }, prop_bench_09 = { z = 0.5, bench = true }, prop_bench_10 = { z = 0.5, bench = true },
    prop_bench_11 = { z = 0.5, bench = true }, prop_fib_3b_bench = { z = 0.5, bench = true }, prop_ld_bench01 = { z = 0.5, bench = true },
    prop_wait_bench_01 = { z = 0.5, bench = true },
    -- Bushaltestellen: [E] gehört dort dem Fahrplan (ds_nahverkehr), Hinsetzen per Linker Alt-Taste
    prop_busstop_02 = { z = 0.5, y = -0.3, bench = true, noPrompt = true },
    prop_busstop_04 = { z = 0.5, y = -0.3, bench = true, noPrompt = true },
    prop_busstop_05 = { z = 0.5, y = -0.3, bench = true, noPrompt = true },
    prop_table_01_chr_a = { z = 0.5 }, prop_table_02_chr = { z = 0.5 }, prop_table_03_chr = { z = 0.5 },
    prop_table_04_chr = { z = 0.5 }, prop_table_05_chr = { z = 0.5 }, prop_table_06_chr = { z = 0.5 },
    -- Stühle
    prop_chair_01a = { z = 0.5 }, prop_chair_01b = { z = 0.5 }, prop_chair_02 = { z = 0.5 }, prop_chair_03 = { z = 0.5 },
    prop_chair_04a = { z = 0.5 }, prop_chair_04b = { z = 0.5 }, prop_chair_05 = { z = 0.5 }, prop_chair_06 = { z = 0.5 },
    prop_chair_07 = { z = 0.5 }, prop_chair_08 = { z = 0.5 }, prop_chair_09 = { z = 0.5 }, prop_chair_10 = { z = 0.5 },
    prop_chateau_chair_01 = { z = 0.5 }, prop_cs_office_chair = { z = 0.5 }, prop_direct_chair_01 = { z = 0.5 },
    prop_direct_chair_02 = { z = 0.5 }, prop_gc_chair02 = { z = 0.5 }, prop_off_chair_01 = { z = 0.5 }, prop_off_chair_03 = { z = 0.5 },
    prop_off_chair_04 = { z = 0.5 }, prop_off_chair_04b = { z = 0.5 }, prop_off_chair_05 = { z = 0.5 }, prop_old_deck_chair = { z = 0.4 },
    prop_old_wood_chair = { z = 0.5 }, prop_rock_chair_01 = { z = 0.5 }, prop_skid_chair_01 = { z = 0.5 }, prop_skid_chair_02 = { z = 0.5 },
    prop_skid_chair_03 = { z = 0.5 }, prop_sol_chair = { z = 0.5 }, prop_wheelchair_01 = { z = 0.5 }, prop_yacht_seat_01 = { z = 0.5 },
    prop_yacht_seat_02 = { z = 0.5 }, prop_yacht_seat_03 = { z = 0.5 }, hei_prop_hei_skid_chair = { z = 0.5 },
    v_club_officechair = { z = 0.5 }, v_corp_bk_chair3 = { z = 0.5 }, v_corp_cd_chair = { z = 0.5 }, v_corp_offchair = { z = 0.5 },
    v_ilev_chair02_ped = { z = 0.5 }, v_ilev_leath_chr = { z = 0.5 }, v_ret_gc_chair01 = { z = 0.5 }, v_ret_gc_chair02 = { z = 0.5 },
    v_ret_gc_chair03 = { z = 0.5 }, v_med_emptybed = { z = 0.5 },
}

Config.SitScenario = 'PROP_HUMAN_SEAT_BENCH'
Config.ChairScenario = 'PROP_HUMAN_SEAT_CHAIR_UPRIGHT'
