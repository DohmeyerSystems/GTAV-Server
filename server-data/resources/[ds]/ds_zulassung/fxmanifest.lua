fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_zulassung'
description 'Zulassungsstelle: Wunschkennzeichen, Halterwechsel, Nachschlüssel, Halterabfrage'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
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
    'qbx_vehicles',
    'ds_vehiclekeys',
}
