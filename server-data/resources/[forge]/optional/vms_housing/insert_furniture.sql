-- Forge Studios - Wedding Candles - VMS Housing furniture rows
-- Forge Studios / Pleb Masters  -  https://forgestudios.de/
--
-- VMS keeps its furniture catalog in the database, not in a Lua file. Either add the
-- props in-game (/housing -> All Furniture -> +, paste the model names from
-- ../fs_props_wedding_candles_models.txt and let VMS capture the images), or import
-- the rows below and generate the images afterwards.
-- Adjust price / tag / deliverySize to taste before importing.

INSERT INTO `houses_furniture_list`
    (`model`, `label`, `price`, `deliverySize`, `tag`, `isOutdoor`, `isIndoor`)
VALUES
    ('fs_nora_big_lantern_black', 'Big Lantern (Black)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_blue', 'Big Lantern (Blue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_green', 'Big Lantern (Green)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_lilac', 'Big Lantern (Lilac)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_pink', 'Big Lantern (Pink)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_red', 'Big Lantern (Red)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_rose', 'Big Lantern (Rose)', 10, 1, 'lights', 1, 1),
    ('fs_nora_big_lantern_yellow', 'Big Lantern (Yellow)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_black', 'Candle Glass (Black)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_blue', 'Candle Glass (Blue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_creme', 'Candle Glass (Creme)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_green', 'Candle Glass (Green)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_lightblue', 'Candle Glass (Lightblue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_lilac', 'Candle Glass (Lilac)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_pink', 'Candle Glass (Pink)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_red', 'Candle Glass (Red)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_rose', 'Candle Glass (Rose)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass_yellow', 'Candle Glass (Yellow)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candle_glass', 'Candle Glass Holder', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_black', 'Candles (Black)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_blue', 'Candles (Blue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_green', 'Candles (Green)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_lilac', 'Candles (Lilac)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_pink', 'Candles (Pink)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_red', 'Candles (Red)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_rose', 'Candles (Rose)', 10, 1, 'lights', 1, 1),
    ('fs_nora_candles_yellow', 'Candles (Yellow)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_black', 'Middle Lantern (Black)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_blue', 'Middle Lantern (Blue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_creme', 'Middle Lantern (Creme)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_green', 'Middle Lantern (Green)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_lightblue', 'Middle Lantern (Lightblue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_lilac', 'Middle Lantern (Lilac)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_pink', 'Middle Lantern (Pink)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_red', 'Middle Lantern (Red)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_rose', 'Middle Lantern (Rose)', 10, 1, 'lights', 1, 1),
    ('fs_nora_middle_lantern_yellow', 'Middle Lantern (Yellow)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_black', 'Small Lantern (Black)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_blue', 'Small Lantern (Blue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_creme', 'Small Lantern (Creme)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_green', 'Small Lantern (Green)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_lightblue', 'Small Lantern (Lightblue)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_lilac', 'Small Lantern (Lilac)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_pink', 'Small Lantern (Pink)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_red', 'Small Lantern (Red)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_rose', 'Small Lantern (Rose)', 10, 1, 'lights', 1, 1),
    ('fs_nora_small_lantern_yellow', 'Small Lantern (Yellow)', 10, 1, 'lights', 1, 1);
