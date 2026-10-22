fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_mechaniker'
description 'Mechaniker: Bauteile mit Verschleiß, Diagnosegerät, Ersatzteile aus dem Großhandel, Abschleppen, Pannenhilfe, NPC-Notdienst'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/werkstatt.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    '@qbx_core/modules/lib.lua',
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
    'qbx_core',
    'ox_target',
    'ox_inventory',
    'oxmysql',
    'Renewed-Banking',
}
