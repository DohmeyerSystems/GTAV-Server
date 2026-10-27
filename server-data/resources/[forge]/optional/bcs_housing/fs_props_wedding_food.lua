--[[
    Forge Studios - Wedding Food - BCS Housing integration
    Forge Studios / Pleb Masters  -  https://forgestudios.de/
    Support: https://discord.plebmasters.de/

    Drop this file into the BCS Housing 'furnitures' folder (config/furnitures/ on
    current builds) - one file per category is BCS's own layout, so no existing
    file is edited. Thumbnails go in bcs_housing/html/images/furnitures/, or set
    Config.debug = true and run startfurniturescreenshot in-game.

    Prices are placeholders - tune them to your own economy before going live.
    Requires the streaming resource 'fs_props_wedding_food' to be started.
]]


return {
    label = 'Forge Studios - Wedding Food',
    hidden = false,
    list = {
        { label = "Buffet (Cafe)", model = "fs_nora_buffet_cafe", price = 10 },
        { label = "Buffet (Chicken)", model = "fs_nora_buffet_chicken", price = 10 },
        { label = "Buffet (Gratin)", model = "fs_nora_buffet_gratin", price = 10 },
        { label = "Buffet (Lasagna)", model = "fs_nora_buffet_lasagna", price = 10 },
        { label = "Buffet (Salmon)", model = "fs_nora_buffet_salmon", price = 10 },
        { label = "Buffet (Steak)", model = "fs_nora_buffet_steak", price = 10 },
        { label = "Buffet Table", model = "fs_nora_buffet", price = 10 },
        { label = "Heartcake (Rose)", model = "fs_nora_heartcake_rose", price = 10 },
        { label = "Heartcake (Roseblue)", model = "fs_nora_heartcake_roseblue", price = 10 },
        { label = "Heartcake (Rosecreme)", model = "fs_nora_heartcake_rosecreme", price = 10 },
        { label = "Heartcake (Roselightblue)", model = "fs_nora_heartcake_roselightblue", price = 10 },
        { label = "Heartcake (Rosepink)", model = "fs_nora_heartcake_rosepink", price = 10 },
        { label = "Heartcake (Rosered)", model = "fs_nora_heartcake_rosered", price = 10 },
        { label = "Silver Tablesetting (Black)", model = "fs_nora_silver_tablesetting_black", price = 10 },
        { label = "Silver Tablesetting (Blue)", model = "fs_nora_silver_tablesetting_blue", price = 10 },
        { label = "Silver Tablesetting (Creme)", model = "fs_nora_silver_tablesetting_creme", price = 10 },
        { label = "Silver Tablesetting (Green)", model = "fs_nora_silver_tablesetting_green", price = 10 },
        { label = "Silver Tablesetting (Lightblue)", model = "fs_nora_silver_tablesetting_lightblue", price = 10 },
        { label = "Silver Tablesetting (Lilac)", model = "fs_nora_silver_tablesetting_lilac", price = 10 },
        { label = "Silver Tablesetting (Pink)", model = "fs_nora_silver_tablesetting_pink", price = 10 },
        { label = "Silver Tablesetting (Red)", model = "fs_nora_silver_tablesetting_red", price = 10 },
        { label = "Silver Tablesetting (Yellow)", model = "fs_nora_silver_tablesetting_yellow", price = 10 },
        { label = "Tablesetting (Black)", model = "fs_nora_tablesetting_black", price = 10 },
        { label = "Tablesetting (Blackcreme)", model = "fs_nora_tablesetting_blackcreme", price = 10 },
        { label = "Tablesetting (Blackred)", model = "fs_nora_tablesetting_blackred", price = 10 },
        { label = "Tablesetting (Blue)", model = "fs_nora_tablesetting_blue", price = 10 },
        { label = "Tablesetting (Bluecreme)", model = "fs_nora_tablesetting_bluecreme", price = 10 },
        { label = "Tablesetting (Creme)", model = "fs_nora_tablesetting_creme", price = 10 },
        { label = "Tablesetting (Cremeblack)", model = "fs_nora_tablesetting_cremeblack", price = 10 },
        { label = "Tablesetting (Cremeblue)", model = "fs_nora_tablesetting_cremeblue", price = 10 },
        { label = "Tablesetting (Cremelightblue)", model = "fs_nora_tablesetting_cremelightblue", price = 10 },
        { label = "Tablesetting (Cremelilac)", model = "fs_nora_tablesetting_cremelilac", price = 10 },
        { label = "Tablesetting (Cremepink)", model = "fs_nora_tablesetting_cremepink", price = 10 },
        { label = "Tablesetting (Cremered)", model = "fs_nora_tablesetting_cremered", price = 10 },
        { label = "Tablesetting (Cremerose)", model = "fs_nora_tablesetting_cremerose", price = 10 },
        { label = "Tablesetting (Cremeyellow)", model = "fs_nora_tablesetting_cremeyellow", price = 10 },
        { label = "Tablesetting (Green)", model = "fs_nora_tablesetting_green", price = 10 },
        { label = "Tablesetting (Greencreme)", model = "fs_nora_tablesetting_greencreme", price = 10 },
        { label = "Tablesetting (Lightblue)", model = "fs_nora_tablesetting_lightblue", price = 10 },
        { label = "Tablesetting (Lightbluecreme)", model = "fs_nora_tablesetting_lightbluecreme", price = 10 },
        { label = "Tablesetting (Lilac)", model = "fs_nora_tablesetting_lilac", price = 10 },
        { label = "Tablesetting (Lilaccreme)", model = "fs_nora_tablesetting_lilaccreme", price = 10 },
        { label = "Tablesetting (Pink)", model = "fs_nora_tablesetting_pink", price = 10 },
        { label = "Tablesetting (Pinkcreme)", model = "fs_nora_tablesetting_pinkcreme", price = 10 },
        { label = "Tablesetting (Red)", model = "fs_nora_tablesetting_red", price = 10 },
        { label = "Tablesetting (Redblack)", model = "fs_nora_tablesetting_redblack", price = 10 },
        { label = "Tablesetting (Redcreme)", model = "fs_nora_tablesetting_redcreme", price = 10 },
        { label = "Tablesetting (Rose)", model = "fs_nora_tablesetting_rose", price = 10 },
        { label = "Tablesetting (Rosecreme)", model = "fs_nora_tablesetting_rosecreme", price = 10 },
        { label = "Tablesetting (Yellow)", model = "fs_nora_tablesetting_yellow", price = 10 },
        { label = "Tablesetting (Yellowcreme)", model = "fs_nora_tablesetting_yellowcreme", price = 10 },
        { label = "Weddingcake (Blue)", model = "fs_nora_weddingcake_blue", price = 10 },
        { label = "Weddingcake (Creme)", model = "fs_nora_weddingcake_creme", price = 10 },
        { label = "Weddingcake (Lightblue)", model = "fs_nora_weddingcake_lightblue", price = 10 },
        { label = "Weddingcake (Pink)", model = "fs_nora_weddingcake_pink", price = 10 },
        { label = "Weddingcake (Red)", model = "fs_nora_weddingcake_red", price = 10 },
        { label = "Weddingcake (Rose)", model = "fs_nora_weddingcake_rose", price = 10 },
    }
}
