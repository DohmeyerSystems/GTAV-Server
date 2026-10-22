fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_admin'
description 'Admin-Tablet: Spieler, Fahrzeuge, Welt, Wirtschaft, Sanktionen, Logs, Einstellungen'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'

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
    'oxmysql',
    'qbx_core',
    'ox_inventory',
}
