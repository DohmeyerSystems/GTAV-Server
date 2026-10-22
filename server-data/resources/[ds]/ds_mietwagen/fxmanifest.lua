fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_mietwagen'
description 'Mietwagen: Flughafen + Stadtstationen, Mietdauer + Kaution, Schaden wird mit der Kaution verrechnet'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    '@qbx_core/modules/lib.lua',
    'server.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_target',
}
