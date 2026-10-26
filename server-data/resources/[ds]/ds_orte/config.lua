Config = {}

-- Team-Recht für /orte
Config.Recht = 'group.admin'

-- Resources, die nach einer Änderung neu gestartet werden müssen (Orte gelten erst danach).
-- ox_inventory: Neustart wirft offene Inventare zu – lieber zu einer ruhigen Zeit.
Config.Resources = {
    ds_medical = 'Krankenhaus / Rettungsdienst',
    ds_vehicleshop = 'Autohaus',
    ds_interaktion = 'Bankschalter',
    ox_inventory = 'Laden-Verkäufer (Inventar!)',
}

-- Verschiebbare Punkte. key = Resource:Pfad in deren Config, standard = Wert aus der Config (nur zur Anzeige/zum Hingehen).
-- art: vec3 = Position, vec4 = Position + Blickrichtung, shop = Verkäufer (ox_inventory: Ped + Laden-Punkt).
-- boden = true: Hier wird eine Figur (Ped) hingestellt → gespeichert wird die Fußhöhe (Spielerposition liegt ~1 m höher, auf Hüfthöhe).
-- auch = weitere Pfade, die denselben Ort bekommen (z. B. Materialschrank = ox_inventory-Shop „Medicine“).
Config.Orte = {
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.1.respawn', label = 'Pillbox Hill: Aufwachen nach Bewusstlosigkeit', art = 'vec4', standard = { 298.6, -584.6, 43.26, 72.0 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.1.duty', label = 'Pillbox Hill: Dienst an/aus', art = 'vec3', standard = { 307.2, -595.3, 43.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.2.respawn', label = 'Sandy Shores: Aufwachen nach Bewusstlosigkeit', art = 'vec4', standard = { 1839.4, 3672.9, 34.28, 210.0 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.2.duty', label = 'Sandy Shores: Dienst an/aus', art = 'vec3', standard = { 1835.3, 3674.4, 34.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.3.respawn', label = 'Paleto Bay: Aufwachen nach Bewusstlosigkeit', art = 'vec4', standard = { -247.8, 6331.2, 32.43, 225.0 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Hospitals.3.duty', label = 'Paleto Bay: Dienst an/aus', art = 'vec3', standard = { -254.9, 6331.5, 32.43 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.umkleide', label = 'Pillbox Hill: Umkleide', art = 'vec3', standard = { 298.66, -598.33, 43.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.lager', label = 'Pillbox Hill: Lager', art = 'vec3', standard = { 309.78, -596.6, 43.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.material', label = 'Pillbox Hill: Materialschrank', art = 'vec3', standard = { 306.37, -601.51, 43.28 }, auch = { 'ox_inventory:shops.Medicine.locations.1' } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.fuhrpark.menu', label = 'Pillbox Hill: Fuhrpark (Menü)', art = 'vec3', standard = { 299.43, -575.95, 43.26 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.fuhrpark.spawn', label = 'Pillbox Hill: Fuhrpark (Ausparkplatz)', art = 'vec4', standard = { 294.58, -574.76, 43.18, 35.8 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.heli.menu', label = 'Pillbox Hill: Hubschrauber (Menü)', art = 'vec3', standard = { 339.91, -583.81, 74.16 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.1.heli.spawn', label = 'Pillbox Hill: Hubschrauber (Ausparkplatz)', art = 'vec4', standard = { 351.58, -587.45, 74.16, 160.5 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.2.umkleide', label = 'Sandy Shores: Umkleide', art = 'vec3', standard = { 1830.13, 3677.6, 34.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.2.lager', label = 'Sandy Shores: Lager', art = 'vec3', standard = { 1832.39, 3679.62, 34.28 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.2.material', label = 'Sandy Shores: Materialschrank', art = 'vec3', standard = { 1833.82, 3677.39, 34.28 }, auch = { 'ox_inventory:shops.Medicine.locations.2' } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.2.fuhrpark.menu', label = 'Sandy Shores: Fuhrpark (Menü)', art = 'vec3', standard = { 1839.2, 3666.8, 33.68 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.2.fuhrpark.spawn', label = 'Sandy Shores: Fuhrpark (Ausparkplatz)', art = 'vec4', standard = { 1836.3, 3661.4, 33.7, 210.0 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.3.umkleide', label = 'Paleto Bay: Umkleide', art = 'vec3', standard = { -251.05, 6315.81, 32.43 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.3.lager', label = 'Paleto Bay: Lager', art = 'vec3', standard = { -253.35, 6318.47, 32.43 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.3.material', label = 'Paleto Bay: Materialschrank', art = 'vec3', standard = { -255.32, 6320.69, 32.43 }, auch = { 'ox_inventory:shops.Medicine.locations.3' } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.3.fuhrpark.menu', label = 'Paleto Bay: Fuhrpark (Menü)', art = 'vec3', standard = { -240.9, 6329.3, 32.4 } },
    { gruppe = 'Krankenhaus', key = 'ds_medical:Config.Wachen.3.fuhrpark.spawn', label = 'Paleto Bay: Fuhrpark (Ausparkplatz)', art = 'vec4', standard = { -234.28, 6329.16, 32.15, 222.5 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.blip.coords', label = 'Blip (Karte)', art = 'vec3', standard = { -56.7, -1096.6, 26.4 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.salesman.coords', label = 'Verkäufer', art = 'vec4', boden = true, standard = { -56.32, -1098.81, 25.42, 25.0 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.preview', label = 'Vorschau-Fahrzeug', art = 'vec4', standard = { -45.65, -1093.66, 25.44, 69.5 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.previewCam', label = 'Vorschau-Kamera', art = 'vec3', standard = { -50.6, -1090.3, 27.2 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.delivery', label = 'Auslieferung', art = 'vec4', standard = { -56.79, -1109.85, 26.43, 71.5 } },
    { gruppe = 'Autohaus (PDM)', key = 'ds_vehicleshop:Config.Shop.testDrive', label = 'Start Probefahrt', art = 'vec4', standard = { -7.84, -1081.35, 26.67, 121.83 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.1.coords', label = 'Bankschalter 1', art = 'vec3', standard = { 241.44, 227.19, 106.29 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.2.coords', label = 'Bankschalter 2', art = 'vec3', standard = { 313.84, -280.58, 54.16 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.3.coords', label = 'Bankschalter 3', art = 'vec3', standard = { 149.46, -1042.09, 29.37 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.4.coords', label = 'Bankschalter 4', art = 'vec3', standard = { -351.23, -51.28, 49.04 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.5.coords', label = 'Bankschalter 5', art = 'vec3', standard = { -1211.9, -331.9, 37.78 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.6.coords', label = 'Bankschalter 6', art = 'vec3', standard = { -2961.14, 483.09, 15.7 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.7.coords', label = 'Bankschalter 7', art = 'vec3', standard = { 1174.8, 2708.2, 38.09 } },
    { gruppe = 'Bankschalter', key = 'ds_interaktion:Config.Banks.8.coords', label = 'Bankschalter 8', art = 'vec3', standard = { -112.22, 6471.01, 31.63 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.1', label = '24/7 Strawberry', art = 'shop', standard = { 24.47, -1346.62, 29.5, 271.66 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.2', label = '24/7 Chumash', art = 'shop', standard = { -3039.54, 584.38, 7.91, 17.27 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.3', label = '24/7 Banham Canyon', art = 'shop', standard = { -3242.97, 1000.01, 12.83, 357.57 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.4', label = '24/7 Paleto Bay', art = 'shop', standard = { 1728.07, 6415.63, 35.04, 242.95 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.5', label = '24/7 Grapeseed', art = 'shop', standard = { 1697.6, 4922.9, 42.06, 322.0 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.6', label = '24/7 Sandy Shores', art = 'shop', standard = { 1959.82, 3740.48, 32.34, 301.57 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.7', label = '24/7 Route 68', art = 'shop', standard = { 549.13, 2670.85, 42.16, 99.39 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.8', label = '24/7 Senora Freeway', art = 'shop', standard = { 2677.47, 3279.76, 55.24, 335.08 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.9', label = '24/7 Palomino Freeway', art = 'shop', standard = { 2556.66, 380.84, 108.62, 356.67 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.General.10', label = '24/7 Vinewood', art = 'shop', standard = { 372.66, 326.98, 103.57, 253.73 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.1', label = 'Getränkemarkt Murrieta Heights', art = 'shop', standard = { 1134.2, -983.26, 46.41, 277.24 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.2', label = 'Getränkemarkt Vespucci', art = 'shop', standard = { -1221.58, -908.15, 12.33, 35.49 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.3', label = 'Getränkemarkt Morningwood', art = 'shop', standard = { -1486.59, -377.68, 40.16, 139.51 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.4', label = 'Getränkemarkt Chumash', art = 'shop', standard = { -2966.39, 391.42, 15.04, 87.48 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.5', label = 'Getränkemarkt Route 68', art = 'shop', standard = { 1165.32, 2710.79, 38.15, 176.18 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Liquor.6', label = 'Getränkemarkt Sandy Shores', art = 'shop', standard = { 1392.6, 3606.4, 34.98, 200.0 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.YouTool.1', label = 'YouTool Senora', art = 'shop', standard = { 2747.71, 3472.85, 55.67, 255.08 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.1', label = 'Ammu-Nation 1', art = 'shop', standard = { -661.96, -933.53, 21.83, 177.05 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.2', label = 'Ammu-Nation 2', art = 'shop', standard = { 809.68, -2159.13, 29.62, 1.43 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.3', label = 'Ammu-Nation 3', art = 'shop', standard = { 1692.67, 3761.38, 34.71, 227.65 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.4', label = 'Ammu-Nation 4', art = 'shop', standard = { -331.23, 6085.37, 31.45, 228.02 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.5', label = 'Ammu-Nation 5', art = 'shop', standard = { 253.63, -51.02, 69.94, 72.91 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.6', label = 'Ammu-Nation 6', art = 'shop', standard = { 23.0, -1105.67, 29.8, 162.91 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.7', label = 'Ammu-Nation 7', art = 'shop', standard = { 2567.48, 292.59, 108.73, 349.68 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.8', label = 'Ammu-Nation 8', art = 'shop', standard = { -1118.59, 2700.05, 18.55, 221.89 } },
    { gruppe = 'Läden (Verkäufer)', key = 'ox_inventory:shops.Ammunation.9', label = 'Ammu-Nation 9', art = 'shop', standard = { 841.92, -1035.32, 28.19, 1.56 } },
}
