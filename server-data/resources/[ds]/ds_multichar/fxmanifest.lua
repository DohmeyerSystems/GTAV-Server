fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_multichar'
description 'Charakterauswahl und -erstellung (ersetzt die Auswahl in qbx_core)'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/server.lua',
    'server/validation.lua',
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
