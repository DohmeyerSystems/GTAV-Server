fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_firmen'
description 'Firmen in Spielerhand: Gewerbeamt, Standorte, Firmenkonto, Personal mit Rängen und Lohn, Lager/Regal, Selbstbedienung, Kasse, Großhandel, Herstellung, Pacht'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
    'Renewed-Banking',
}
