fx_version 'bodacious'
game 'gta5'
lua54 'yes'

author 'FM'
description 'PONSONBYS - Interior'
version '2.1'

this_is_a_map 'yes'


data_file 'TIMECYCLEMOD_FILE' 'fm_timecycle_list_ponsonbys.xml'

files {
    'fm_timecycle_list_ponsonbys.xml',
}

client_scripts {
       "script/client.lua",
    }

escrow_ignore {
    'stream/[editable]/fm_ponsonbys_logo_01.ydr',
    'script/client.lua',
  }
dependency '/assetpacks'