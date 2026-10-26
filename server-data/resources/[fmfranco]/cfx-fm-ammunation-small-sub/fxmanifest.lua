fx_version 'bodacious'
game 'gta5'
lua54 'yes'

author 'FM'
description 'SMALL AMMUNATIONS - Interior'
version '2.1'

this_is_a_map 'yes'

data_file 'TIMECYCLEMOD_FILE' 'fm_timecycle_list_ammunation_s.xml'

files {
    'fm_timecycle_list_ammunation_s.xml',

}

client_scripts {
       "script/client.lua",
    }

escrow_ignore {
    'script/client.lua'
  }
dependency '/assetpacks'