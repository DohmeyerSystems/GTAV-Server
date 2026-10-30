fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_diensttablet'
description 'Dienst-Apps im Tablet (ds_tablet, F6), Server und Daten für Rettungsdienst, Krankenhaus, Taxi, Autohaus und Immobilien: Einsätze, Patientenakten, Taxameter, Verkauf, Objekte, Rechnungen, Team'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
}
