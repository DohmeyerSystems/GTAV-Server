fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_diensttablet'
description 'Dienst-Tablet (App im Tablet, F6) für Rettungsdienst, Krankenhaus, Taxi, Autohaus und Immobilien: Einsätze, Patientenakten, Taxameter, Verkauf, Objekte, Rechnungen, Team'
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

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
}
