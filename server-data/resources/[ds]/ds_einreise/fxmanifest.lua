fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_einreise'
description 'Einreise neuer Charaktere: Aussehen, Regelwerk-Befragung, optionale Freigabe durch das Team'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    'config/server.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_inventory',
    'illenium-appearance',
}
