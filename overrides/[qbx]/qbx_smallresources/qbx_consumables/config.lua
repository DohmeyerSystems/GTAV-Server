-- [ds] Lebensmittel und Getränke: min/max = Sättigung bzw. Durst in Prozentpunkten,
-- stressRelief negativ = erhöht Stress (z. B. Koffein). Items stehen in ox_inventory/data/items.lua,
-- verkauft werden sie in ox_inventory/data/shops.lua (24/7, Getränkemarkt, Imbiss, Automaten).
local function prop(model, pos, rot)
    return { model = model, bone = 18905, pos = pos or { x = 0.13, y = 0.05, z = 0.02 }, rot = rot or { x = -50.0, y = 16.0, z = 60.0 } }
end
-- [ds_alltag] Teller in der linken Hand (Gerichte)
local TELLER = { model = 'prop_cs_plate_01', bone = 60309, pos = { x = 0.05, y = 0.03, z = -0.02 }, rot = { x = -70.0, y = 0.0, z = 0.0 } }
local DRINK_CAN = { model = 'prop_ecola_can', bone = 28422, pos = { x = 0.0, y = 0.0, z = 0.0 }, rot = { x = 0.0, y = 0.0, z = 0.0 } }
local CUP_ANIM = { clip = 'idle_c', dict = 'amb@world_human_drinking@coffee@male@idle_a', flag = 49 }
local CUP = { model = 'p_amb_coffeecup_01', bone = 28422, pos = { x = 0.0, y = 0.0, z = 0.0 }, rot = { x = 0.0, y = 0.0, z = 0.0 } }

return {
    defaultStressRelief = {
        min = 0,
        max = 4
    },

    consumables = {
        food = {
            sandwich = { min = 30, max = 40, prop = prop('prop_sandwich_01'), stressRelief = { min = 1, max = 3 } },
            brezel = { min = 12, max = 18, prop = prop('prop_sandwich_01'), stressRelief = { min = 0, max = 2 } },
            kaesetoast = { min = 25, max = 32, prop = prop('prop_sandwich_01'), stressRelief = { min = 1, max = 3 } },
            hotdog = { min = 28, max = 36, prop = prop('prop_cs_hotdog_01'), stressRelief = { min = 1, max = 4 } },
            doener = { min = 50, max = 65, prop = prop('prop_taco_01'), stressRelief = { min = 2, max = 5 } },
            pommes = { min = 18, max = 25, prop = prop('prop_food_bs_chips'), stressRelief = { min = 1, max = 3 } },
            donut = { min = 10, max = 15, prop = prop('prop_amb_donut'), stressRelief = { min = 2, max = 5 } },
            schokoriegel = { min = 6, max = 10, prop = prop('prop_choc_ego'), stressRelief = { min = 2, max = 5 } },
            -- [ds_alltag] selbst gekocht (Qualität über Metadaten, siehe server.lua)
            burger = { min = 40, max = 50, prop = prop('prop_cs_burger_01'), stressRelief = { min = 2, max = 4 } },
            ruehrei = { min = 28, max = 35, prop = TELLER, stressRelief = { min = 1, max = 3 } },
            pfannkuchen = { min = 30, max = 38, prop = TELLER, stressRelief = { min = 2, max = 4 } },
            spaghetti_bolognese = { min = 55, max = 68, prop = TELLER, stressRelief = { min = 2, max = 5 } },
            bratkartoffeln = { min = 45, max = 55, prop = TELLER, stressRelief = { min = 2, max = 4 } },
            haehnchen_reis = { min = 55, max = 65, prop = TELLER, stressRelief = { min = 2, max = 4 } },
            steak_gegrillt = { min = 60, max = 72, prop = TELLER, stressRelief = { min = 3, max = 6 } },
            verkohltes_essen = { min = 4, max = 8, prop = TELLER, stressRelief = { min = -6, max = -2 } },
        },

        drink = {
            coffee = { min = 10, max = 15, anim = CUP_ANIM, prop = CUP, stressRelief = { min = -6, max = -1 } },
            ecola = { min = 30, max = 38, prop = DRINK_CAN, stressRelief = { min = 1, max = 3 } },
            orangensaft = { min = 35, max = 45, stressRelief = { min = 0, max = 2 } },
            energydrink = { min = 25, max = 30, prop = { model = 'prop_energy_drink', bone = 28422, pos = { x = 0.0, y = 0.0, z = 0.0 }, rot = { x = 0.0, y = 0.0, z = 0.0 } }, stressRelief = { min = -10, max = -4 } },
            grapejuice = { min = 35, max = 45, stressRelief = { min = 0, max = 2 } },
        },

        alcohol = {
            beer = { min = 25, max = 35, stressRelief = { min = 2, max = 5 }, alcoholLevel = 0.25 },
            wine = { min = 15, max = 20, stressRelief = { min = 3, max = 6 }, alcoholLevel = 0.35 },
            whiskey = { min = 5, max = 10, stressRelief = { min = 4, max = 8 }, alcoholLevel = 0.6 },
            vodka = { min = 5, max = 10, stressRelief = { min = 4, max = 8 }, alcoholLevel = 0.6 },
        },
    },
}
