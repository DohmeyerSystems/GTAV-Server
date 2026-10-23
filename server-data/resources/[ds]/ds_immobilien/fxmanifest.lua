fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_immobilien'
description 'Immobilien: Häuser, Wohnungen, Penthäuser, Garagen – Kauf/Miete, Makler, Schlüssel, Nebenkosten, Einbruch, Möbel & Bilder'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/moebel.lua',
    'client/ausstattung.lua',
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
    'html/bild.html',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
}
