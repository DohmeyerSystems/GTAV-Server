==================================================
Pleb Masters: Forge Studios - Housing Script Configurations
==================================================

    Pack:     Forge Studios - Wedding Candles
    Resource: fs_props_wedding_candles
    Models:   47

    Support:  https://discord.plebmasters.de/
    Website:  https://forgestudios.de/

--------------------------------------------------
📖 How To Read This Folder
--------------------------------------------------

    Each sub-folder targets one housing script. Nothing in here is required -
    the pack works as a plain streaming resource on its own. Use only the folder
    for the script you actually run, and delete the rest.

    Every configuration covers every prop in this pack, colour variants included,
    and is written in the format that script expects, so nothing is left to wire up.

    Two things you will almost certainly want to change:

      - Prices. Every item is set to 10 as a placeholder. Tune them to your economy.
      - Categories. Each pack is added as its own category so nothing existing is
        touched. Move items into your own categories if you prefer.

    Start fs_props_wedding_candles BEFORE your housing script so the models are streamed
    by the time the furniture catalogue is read.

--------------------------------------------------
🖼️ Thumbnails
--------------------------------------------------

    The pack ships a 1080x1080 transparent PNG for every model in ../assets/ -
    those are the shop tiles. ../../images/ holds the lit showcase renders for store
    pages and are not used by any housing script.

    Each housing script wants the tiles in its own place:

      Quasar Housing  copy them into optional/qs-housing/fs_props_wedding_candles_qs/images/
                      (the generated client.lua already points there)
      RTX Housing     convert to .webp and copy into rtx_housing/html/img/furnitures/
                      or run /furnscreenall in-game
      BCS Housing     copy into bcs_housing/html/images/furnitures/
                      or run startfurniturescreenshot in-game
      SN Properties   run /scfurniture <model name> in-game, images land in sn_lib
      VMS Housing     captured automatically while adding the props in-game
      NoLag / TeamsGG set FurnitureConfig.DisplayType = 'images' or 'both'

    qb-houses, ps-housing, Loaf Housing and esx_property render their shop lists
    from text and do not need image files.

--------------------------------------------------
📁 What Is In Each Folder
--------------------------------------------------

    qs-housing/fs_props_wedding_candles_qs/
        A complete, startable resource. Drop it in your resources folder and add
        `ensure fs_props_wedding_candles_qs` to server.cfg, after qs-housing.
        It registers every prop through Quasar's documented AddFurniture export,
        colour variants included, so there is no config file to edit.

    rtx_housing/furniture.lua
        Two blocks to paste into rtx_housing/configs/furniture.lua: one category for
        Config.Furnitures, and the matching Config.FurnitureData price entries.
        Check that the category id does not collide with one you already have.

    nolag_properties/furniture_snippet.lua
        Paste at the end of nolag_properties/furniture.lua. Colour variants use the
        documented group_items field, so each family shows up as one tile.
        Also applies to TeamsGG Properties, which is the same script rebranded.

    sn_properties/furniture_snippet.lua
        Item tables to paste inside a category's objects = { } list in
        sn_properties/shared/furniture.lua. Colour variants use the options field.

    bcs_housing/fs_props_wedding_candles.lua
        A complete category file. Drop it into the BCS Housing furnitures folder -
        BCS uses one file per category, so nothing existing is touched.

    qb-houses/config_snippet.lua
        Paste at the end of qb-houses/config.lua. Adds one new category.

    ps-housing/config_snippet.lua
        Paste at the end of ps-housing/shared/config.lua. Appends one category to
        Config.Furnitures.

    loaf_housing/furniture_snippet.lua
        Paste at the end of loaf_housing/config/furniture.lua (older builds keep
        that file under shared/). Appends one category block.

    esx_property/config_snippet.lua
        Paste at the end of esx_property/config.lua. Remember to also list the new
        category in a store's Catagories array, or it will not be reachable in-game.

    vms_housing/insert_furniture.sql
        VMS keeps its catalogue in the database. Either import these rows, or add the
        props in-game through /housing -> All Furniture -> + by pasting the model
        names from ../fs_props_wedding_candles_models.txt.

--------------------------------------------------
🔌 Another Script?
--------------------------------------------------

    ../fs_props_wedding_candles_models.txt lists every model name in this pack,
    one per line. That is what every housing script ultimately consumes, so it
    drops into whatever format yours uses - including Origen Housing and RX
    Housing, whose catalogue formats are not public.

    Tell us which script you run and we will add a ready-made configuration for it.

--------------------------------------------------
🤝 Script Developers
--------------------------------------------------

    If you maintain a housing or decoration script, get in touch on our Discord.
    We will ship a configuration for your script - in your format, reviewed by you -
    with this pack and the ones that follow.

    https://discord.plebmasters.de/
