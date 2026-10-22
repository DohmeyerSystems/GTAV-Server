fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_nahverkehr'
description 'NPC-Taxi und Bus mit Fahrer – Fahrt kann übersprungen werden'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_target',
}
