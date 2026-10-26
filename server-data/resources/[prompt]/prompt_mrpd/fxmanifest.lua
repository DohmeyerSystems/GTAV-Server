fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_mrpd'
author 'PROMPT STUDIO'
description 'Mission Row Police Department'
version '2.0.2'

this_is_a_map 'yes'

-- Scaleform .gfx — collected in interior/additions/
data_file 'SCALEFORM_DLC_FILE' 'stream/interior/additions/int3791650620.gfx'
data_file 'SCALEFORM_DLC_FILE' 'stream/interior/additions/int2628553334.gfx' 
data_file 'SCALEFORM_DLC_FILE' 'stream/interior/additions/int2126316224.gfx'   
data_file 'SCALEFORM_DLC_FILE' 'stream/interior/additions/int1686714875.gfx'   

-- Timecycle (from prompt_mrpd_new)
data_file 'TIMECYCLEMOD_FILE' 'prompt_mrpd_timecycle.xml'

-- Parents every area TXD to the shared prompt_mrpd_changeables.ytd (stream/) — see gtxd.meta
data_file 'GTXD_PARENTING_DATA' 'gtxd.meta'

files {
    'prompt_mrpd_timecycle.xml',
    'gtxd.meta',
    'standalone/ui/index.html',
}

-- Base-tier elevator floor menu (standalone/elevator.lua)
ui_page 'standalone/ui/index.html'

-- Disables the stock hei_heist_police_dlc interior so the custom MLO replaces it.
-- (carried over verbatim from prompt_ext_mrpd/client.lua)
client_script 'client.lua'

shared_script 'config.lua'

client_scripts {
    'standalone/shared.lua',
    'standalone/client.lua',
    'standalone/elevator.lua',
}
server_scripts {
    'standalone/shared.lua',
    'standalone/server.lua',
}

escrow_ignore {
    'prompt_mrpd_timecycle.xml',
    'config.lua',
    'standalone/ui/**',
    'standalone/elevator.lua',
    'stream/**/*.ymap',
    'stream/**/*.ytyp',
    'stream/**/*.ytd',
    'stream/**/*.ybn',
    'stream/**/unlocked/**',
    'stream/vanilla/**',
    'stream/3d_signs/**',
    '2d_signs/**',
}

dependency '/assetpacks'