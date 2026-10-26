fx_version 'bodacious'
game 'gta5'
lua54      'yes'

author 'FM'
description 'FLEECA BANKS V2 - Interior'
version '2.1'

this_is_a_map 'yes'


data_file 'TIMECYCLEMOD_FILE' 'fm_timecycle_list_02.xml' 

files {
    'fm_timecycle_list_02.xml',
}

client_scripts {
       "script/client.lua",
    }

escrow_ignore {
    'stream/fm_fleeca_logos.ydr',
    'script/client.lua',
  }



dependency '/assetpacks'