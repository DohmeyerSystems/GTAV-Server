fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_haushalt'
description 'Stadthaushalt: Startkapital der Staatskasse und einzelner Firmen, Wochenbudget für Behörden aus der Staatskasse'
version '1.0.0'

shared_script '@ox_lib/init.lua'
server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config.lua',
    'server.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'Renewed-Banking',
}
