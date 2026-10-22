fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_tablet'
description 'Spieler-Tablet (OOC): Charakter, Rechnungen, Server & Support, Einstellungen'
version '1.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/support.lua',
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
