fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_vehicleshop'
description 'Autohaus: Katalog, Vorschau, Probefahrt, Kauf beim NPC oder über Autohändler (Job)'
version '1.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
    '@ds_orte/patch.lua', -- verschobene Orte (/orte) auf die Config anwenden
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'ds_orte',
    'ox_lib',
    'ox_target',
    'oxmysql',
    'qbx_core',
    'ds_vehiclekeys',
    'Renewed-Banking',
}
