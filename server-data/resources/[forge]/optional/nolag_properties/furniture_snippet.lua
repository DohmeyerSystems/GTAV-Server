--[[
    Forge Studios - Wedding Candles - NoLag / TeamsGG Properties integration
    Forge Studios / Pleb Masters  -  https://forgestudios.de/
    Support: https://discord.plebmasters.de/

    Paste at the END of nolag_properties/furniture.lua. Colour variants use the
    documented group_items field so each family shows as a single tile.
    Set FurnitureConfig.DisplayType = 'images' or 'both' to show the thumbnails.

    Prices are placeholders - tune them to your own economy before going live.
    Requires the streaming resource 'fs_props_wedding_candles' to be started.
]]


FurnitureConfig.Furniture["fs_props_wedding_candles"] = {
    label = 'Forge Studios - Wedding Candles',
    icon = 'mdi:candle',
    items = {
        {
            object = 'fs_nora_big_lantern_black',
            price = 10,
            label = 'Big Lantern',
            group_items = {
                { object = 'fs_nora_big_lantern_black', price = 10, label = 'Big Lantern Black' },
                { object = 'fs_nora_big_lantern_blue', price = 10, label = 'Big Lantern Blue' },
                { object = 'fs_nora_big_lantern_green', price = 10, label = 'Big Lantern Green' },
                { object = 'fs_nora_big_lantern_lilac', price = 10, label = 'Big Lantern Lilac' },
                { object = 'fs_nora_big_lantern_pink', price = 10, label = 'Big Lantern Pink' },
                { object = 'fs_nora_big_lantern_red', price = 10, label = 'Big Lantern Red' },
                { object = 'fs_nora_big_lantern_rose', price = 10, label = 'Big Lantern Rose' },
                { object = 'fs_nora_big_lantern_yellow', price = 10, label = 'Big Lantern Yellow' },
            }
        },
        {
            object = 'fs_nora_candle_glass_black',
            price = 10,
            label = 'Candle Glass',
            group_items = {
                { object = 'fs_nora_candle_glass_black', price = 10, label = 'Candle Glass Black' },
                { object = 'fs_nora_candle_glass_blue', price = 10, label = 'Candle Glass Blue' },
                { object = 'fs_nora_candle_glass_creme', price = 10, label = 'Candle Glass Creme' },
                { object = 'fs_nora_candle_glass_green', price = 10, label = 'Candle Glass Green' },
                { object = 'fs_nora_candle_glass_lightblue', price = 10, label = 'Candle Glass Lightblue' },
                { object = 'fs_nora_candle_glass_lilac', price = 10, label = 'Candle Glass Lilac' },
                { object = 'fs_nora_candle_glass_pink', price = 10, label = 'Candle Glass Pink' },
                { object = 'fs_nora_candle_glass_red', price = 10, label = 'Candle Glass Red' },
                { object = 'fs_nora_candle_glass_rose', price = 10, label = 'Candle Glass Rose' },
                { object = 'fs_nora_candle_glass_yellow', price = 10, label = 'Candle Glass Yellow' },
            }
        },
        { object = 'fs_nora_candle_glass', price = 10, label = 'Candle Glass Holder' },
        {
            object = 'fs_nora_candles_black',
            price = 10,
            label = 'Candles',
            group_items = {
                { object = 'fs_nora_candles_black', price = 10, label = 'Candles Black' },
                { object = 'fs_nora_candles_blue', price = 10, label = 'Candles Blue' },
                { object = 'fs_nora_candles_green', price = 10, label = 'Candles Green' },
                { object = 'fs_nora_candles_lilac', price = 10, label = 'Candles Lilac' },
                { object = 'fs_nora_candles_pink', price = 10, label = 'Candles Pink' },
                { object = 'fs_nora_candles_red', price = 10, label = 'Candles Red' },
                { object = 'fs_nora_candles_rose', price = 10, label = 'Candles Rose' },
                { object = 'fs_nora_candles_yellow', price = 10, label = 'Candles Yellow' },
            }
        },
        {
            object = 'fs_nora_middle_lantern_black',
            price = 10,
            label = 'Middle Lantern',
            group_items = {
                { object = 'fs_nora_middle_lantern_black', price = 10, label = 'Middle Lantern Black' },
                { object = 'fs_nora_middle_lantern_blue', price = 10, label = 'Middle Lantern Blue' },
                { object = 'fs_nora_middle_lantern_creme', price = 10, label = 'Middle Lantern Creme' },
                { object = 'fs_nora_middle_lantern_green', price = 10, label = 'Middle Lantern Green' },
                { object = 'fs_nora_middle_lantern_lightblue', price = 10, label = 'Middle Lantern Lightblue' },
                { object = 'fs_nora_middle_lantern_lilac', price = 10, label = 'Middle Lantern Lilac' },
                { object = 'fs_nora_middle_lantern_pink', price = 10, label = 'Middle Lantern Pink' },
                { object = 'fs_nora_middle_lantern_red', price = 10, label = 'Middle Lantern Red' },
                { object = 'fs_nora_middle_lantern_rose', price = 10, label = 'Middle Lantern Rose' },
                { object = 'fs_nora_middle_lantern_yellow', price = 10, label = 'Middle Lantern Yellow' },
            }
        },
        {
            object = 'fs_nora_small_lantern_black',
            price = 10,
            label = 'Small Lantern',
            group_items = {
                { object = 'fs_nora_small_lantern_black', price = 10, label = 'Small Lantern Black' },
                { object = 'fs_nora_small_lantern_blue', price = 10, label = 'Small Lantern Blue' },
                { object = 'fs_nora_small_lantern_creme', price = 10, label = 'Small Lantern Creme' },
                { object = 'fs_nora_small_lantern_green', price = 10, label = 'Small Lantern Green' },
                { object = 'fs_nora_small_lantern_lightblue', price = 10, label = 'Small Lantern Lightblue' },
                { object = 'fs_nora_small_lantern_lilac', price = 10, label = 'Small Lantern Lilac' },
                { object = 'fs_nora_small_lantern_pink', price = 10, label = 'Small Lantern Pink' },
                { object = 'fs_nora_small_lantern_red', price = 10, label = 'Small Lantern Red' },
                { object = 'fs_nora_small_lantern_rose', price = 10, label = 'Small Lantern Rose' },
                { object = 'fs_nora_small_lantern_yellow', price = 10, label = 'Small Lantern Yellow' },
            }
        },
    }
}
