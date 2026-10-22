fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_vehiclekeys'
description 'Fahrzeugschlüssel als Item, Auf-/Abschließen, Motor nur mit Schlüssel, Aufbrechen, Kurzschließen, NPC-Fahrzeuge'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'
server_script 'server/main.lua'

dependencies {
    'ox_lib',
    'ox_inventory',
    'ox_target',
    'qbx_core',
}
