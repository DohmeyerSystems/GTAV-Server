fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_billing'
description 'Rechnungen und Bußgelder: ausstellen, bezahlen, stornieren; Zahlung aufs Firmenkonto'
version '1.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@ds_mdt/config/strafkatalog.lua', -- Strafzettel der Polizei = Infractions aus dem Strafkatalog
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'ox_target',
    'oxmysql',
    'qbx_core',
    'Renewed-Banking',
}
