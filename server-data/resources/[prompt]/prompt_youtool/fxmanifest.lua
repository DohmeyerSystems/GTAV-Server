fx_version 'bodacious'
game 'gta5'
this_is_a_map 'yes'

author 'Prompt'
description 'YouTool Furniture Store - MLO interior, props and price tag models'
version '1.0.3'


dependency '/assetpacks'

-- Escrow: base models are protected; everything below stays open for the buyer.
escrow_ignore {
    'stream/**/*.ybn',
    'stream/**/*.ymap',
    'stream/**/*.ytd',
    'stream/**/*.ytyp',
    'stream/base (do not delete)/unlocked/**',
    'stream/base (do not delete)/pricetags/**',
    'stream/grove/**',
    'stream/sandy/**',
    'stream/occlusion/**',
    'compatibility_folder/**',   -- merged files buyers copy into other maps' resources
    'config.lua',
}

-- Switches the 54 showroom zones (entity sets) on when prompt_youtool_store_system
-- isn't running, so the map alone shows a full store. Steps aside while the script runs.
client_scripts {
    'config.lua',
    'client.lua',
}

-- Custom furniture sold by the YouTool script (112 i45pt_youtool_* models) is defined
-- in this ytyp. Load it for everyone, so bought furniture spawns in houses far from
-- the store, not only while a store interior is loaded.
data_file 'DLC_ITYP_REQUEST' 'stream/base (do not delete)/i45pt_youtool_int_vanillaprops.ytyp'

-- Price tag archetypes (416 large + 416 small) are NOT registered here on purpose.
-- _manifest.ymf lists prompt_youtool_pricetags as an ityp dependency of
-- i45pt_youtool_int, so they load only while a store interior is loaded instead of
-- holding 832 archetype slots for every player all the time. Tags only ever spawn
-- inside a store, so they don't need to be loaded anywhere else.
--data_file 'DLC_ITYP_REQUEST' 'stream/base (do not delete)/pricetags/prompt_youtool_pricetags.ytyp'


-- Door audio (dat151).
data_file 'AUDIO_GAMEDATA' 'audio/i45ptyoutool_game.dat'

files {
    'audio/i45ptyoutool_game.dat151.rel',
}

dependency '/assetpacks'