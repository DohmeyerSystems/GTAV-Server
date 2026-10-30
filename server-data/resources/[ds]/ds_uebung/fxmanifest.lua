fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_uebung'
description 'Übungen für Polizei und Rettungsdienst (Team): NPC-Testpersonen mit Ausweis, Durchsuchung und MDT-Akte, Testnotrufe mit Einsatzort'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies { 'ox_lib', 'ox_target', 'ox_inventory', 'qbx_core' }
