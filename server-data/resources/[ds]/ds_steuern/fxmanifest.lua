fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_steuern'
description 'Kfz-Steuer (wöchentlich, Anteil am Fahrzeugwert) in die Staatskasse'
version '1.0.0'

shared_script '@ox_lib/init.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    '@qbx_core/modules/lib.lua',
    'config.lua',
    'server.lua',
}

server_only 'yes'

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'Renewed-Banking',
}
