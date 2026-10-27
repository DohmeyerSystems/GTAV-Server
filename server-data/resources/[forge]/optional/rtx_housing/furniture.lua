--[[
    Forge Studios - Wedding Candles - RTX Housing integration
    Forge Studios / Pleb Masters  -  https://forgestudios.de/
    Support: https://discord.plebmasters.de/

    Open rtx_housing/configs/furniture.lua and paste block 1 inside the
    Config.Furnitures table, then paste block 2 inside Config.FurnitureData.
    Thumbnails: convert the pack's 'assets' PNGs to .webp and drop them into
    rtx_housing/html/img/furnitures/, or run /furnscreenall in-game.

    NOTE: id = 902 must be unique across all categories - change it if it
    already exists on your server. Restart rtx_housing afterwards.

    Prices are placeholders - tune them to your own economy before going live.
    Requires the streaming resource 'fs_props_wedding_candles' to be started.
]]


-- ============ BLOCK 1: paste inside Config.Furnitures ============
["fs_props_wedding_candles"] = {
    label = "Forge Studios - Wedding Candles",
    icon = "fa-fire",
    id = 902,
    subcategory = {
        ["lamp"] = {
            label = "Lights",
            objects = {
                {object = "fs_nora_big_lantern_black"}, -- Big Lantern (Black)
                {object = "fs_nora_big_lantern_blue"}, -- Big Lantern (Blue)
                {object = "fs_nora_big_lantern_green"}, -- Big Lantern (Green)
                {object = "fs_nora_big_lantern_lilac"}, -- Big Lantern (Lilac)
                {object = "fs_nora_big_lantern_pink"}, -- Big Lantern (Pink)
                {object = "fs_nora_big_lantern_red"}, -- Big Lantern (Red)
                {object = "fs_nora_big_lantern_rose"}, -- Big Lantern (Rose)
                {object = "fs_nora_big_lantern_yellow"}, -- Big Lantern (Yellow)
                {object = "fs_nora_candle_glass_black"}, -- Candle Glass (Black)
                {object = "fs_nora_candle_glass_blue"}, -- Candle Glass (Blue)
                {object = "fs_nora_candle_glass_creme"}, -- Candle Glass (Creme)
                {object = "fs_nora_candle_glass_green"}, -- Candle Glass (Green)
                {object = "fs_nora_candle_glass_lightblue"}, -- Candle Glass (Lightblue)
                {object = "fs_nora_candle_glass_lilac"}, -- Candle Glass (Lilac)
                {object = "fs_nora_candle_glass_pink"}, -- Candle Glass (Pink)
                {object = "fs_nora_candle_glass_red"}, -- Candle Glass (Red)
                {object = "fs_nora_candle_glass_rose"}, -- Candle Glass (Rose)
                {object = "fs_nora_candle_glass_yellow"}, -- Candle Glass (Yellow)
                {object = "fs_nora_candle_glass"}, -- Candle Glass Holder
                {object = "fs_nora_candles_black"}, -- Candles (Black)
                {object = "fs_nora_candles_blue"}, -- Candles (Blue)
                {object = "fs_nora_candles_green"}, -- Candles (Green)
                {object = "fs_nora_candles_lilac"}, -- Candles (Lilac)
                {object = "fs_nora_candles_pink"}, -- Candles (Pink)
                {object = "fs_nora_candles_red"}, -- Candles (Red)
                {object = "fs_nora_candles_rose"}, -- Candles (Rose)
                {object = "fs_nora_candles_yellow"}, -- Candles (Yellow)
                {object = "fs_nora_middle_lantern_black"}, -- Middle Lantern (Black)
                {object = "fs_nora_middle_lantern_blue"}, -- Middle Lantern (Blue)
                {object = "fs_nora_middle_lantern_creme"}, -- Middle Lantern (Creme)
                {object = "fs_nora_middle_lantern_green"}, -- Middle Lantern (Green)
                {object = "fs_nora_middle_lantern_lightblue"}, -- Middle Lantern (Lightblue)
                {object = "fs_nora_middle_lantern_lilac"}, -- Middle Lantern (Lilac)
                {object = "fs_nora_middle_lantern_pink"}, -- Middle Lantern (Pink)
                {object = "fs_nora_middle_lantern_red"}, -- Middle Lantern (Red)
                {object = "fs_nora_middle_lantern_rose"}, -- Middle Lantern (Rose)
                {object = "fs_nora_middle_lantern_yellow"}, -- Middle Lantern (Yellow)
                {object = "fs_nora_small_lantern_black"}, -- Small Lantern (Black)
                {object = "fs_nora_small_lantern_blue"}, -- Small Lantern (Blue)
                {object = "fs_nora_small_lantern_creme"}, -- Small Lantern (Creme)
                {object = "fs_nora_small_lantern_green"}, -- Small Lantern (Green)
                {object = "fs_nora_small_lantern_lightblue"}, -- Small Lantern (Lightblue)
                {object = "fs_nora_small_lantern_lilac"}, -- Small Lantern (Lilac)
                {object = "fs_nora_small_lantern_pink"}, -- Small Lantern (Pink)
                {object = "fs_nora_small_lantern_red"}, -- Small Lantern (Red)
                {object = "fs_nora_small_lantern_rose"}, -- Small Lantern (Rose)
                {object = "fs_nora_small_lantern_yellow"}, -- Small Lantern (Yellow)
            },
        },
    },
},

-- ============ BLOCK 2: paste inside Config.FurnitureData ============
["fs_nora_big_lantern_black"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_blue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_green"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_lilac"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_pink"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_red"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_rose"] = {
    price = 10,
    interactable = false,
},
["fs_nora_big_lantern_yellow"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_black"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_blue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_creme"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_green"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_lightblue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_lilac"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_pink"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_red"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_rose"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass_yellow"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candle_glass"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_black"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_blue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_green"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_lilac"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_pink"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_red"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_rose"] = {
    price = 10,
    interactable = false,
},
["fs_nora_candles_yellow"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_black"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_blue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_creme"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_green"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_lightblue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_lilac"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_pink"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_red"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_rose"] = {
    price = 10,
    interactable = false,
},
["fs_nora_middle_lantern_yellow"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_black"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_blue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_creme"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_green"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_lightblue"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_lilac"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_pink"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_red"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_rose"] = {
    price = 10,
    interactable = false,
},
["fs_nora_small_lantern_yellow"] = {
    price = 10,
    interactable = false,
},
