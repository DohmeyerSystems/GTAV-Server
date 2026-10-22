fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_medical'
description 'Bewusstlosigkeit, Rettungsdienst (Wiederbeleben, Notruf, Dienst), Krankenhaus-Respawn'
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
    'ox_target',
    'ox_inventory',
    'qbx_core',
}
