fx_version 'bodacious'
game 'gta5'
lua54      'yes'

author 'FM'
description 'Supermarkets - Interior'
version '2.0'

this_is_a_map 'yes'


data_file 'TIMECYCLEMOD_FILE' 'fm_timecycle_list_247shop.xml'
data_file 'AUDIO_GAMEDATA' 'audio/247_shop_intv2_game.dat'

files {
    'fm_timecycle_list_247shop.xml',
    'audio/247_shop_intv2_game.dat151.rel'
}

client_scripts {
       "client.lua",
    }
dependency '/assetpacks'