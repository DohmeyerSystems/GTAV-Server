fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_krimi'
description 'Kriminalität: Schwarzgeld und Geldwäsche, Drogen (Anbau, Abpacken, Straßenverkauf), Ladenraub, Fahrzeug-Hehler, Bankraub (Fleeca)'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/drogen.lua',
    'client/raub.lua',
    'client/bank.lua',
    'client/juwelier.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/drogen.lua',
    'server/raub.lua',
    'server/bank.lua',
    'server/juwelier.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
}
