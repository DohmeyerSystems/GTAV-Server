fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_police'
description 'Polizei: Festnahme, Kontrolle, Haft, Beschlagnahme, Dienst, Fuhrpark, Umkleide, Notruf, Notfallknopf'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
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
    'ox_inventory',
    'oxmysql',
    'qbx_core',
    'qbx_vehicles',
    'ds_vehiclekeys',
}
