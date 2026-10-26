fx_version 'bodacious'
game 'gta5'
this_is_a_map 'yes'
author 'Prompt Studio'
description 'City Hall in Paleto'
version '1.0.0'

dependency '/assetpacks'

server_scripts {
    'sv_loader.lua'
}

escrow_ignore {
    '**/*.ytyp',
    '**/*.ytd',
    '**/*.ybn',
    '**/*.ymap',
    '**/vanilla/**',
    '**/lod/**',
    '**/lodlight/**',
    '**/unlocked/**',
}


-- data_file 'AUDIO_GAMEDATA' 'audio/i45ptyoutool_game.dat'

-- files {
--     'audio/i45ptyoutool_game.dat151.rel',
-- }

dependency '/assetpacks'