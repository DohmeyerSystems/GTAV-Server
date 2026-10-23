fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_alltag'
description 'Alltag: Hygiene und Blase (HUD), Toilette, Waschbecken, Dusche, Badewanne – in Wohnungen und öffentlich'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_target',
}
