fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_bank'
description 'Fleeca Bank: Kontonummern, Bankkarten mit PIN, Online-Banking am Schalter, Geldautomat, Einfrieren (MDT/Organisation); Geld bleibt bei Qbox/Renewed-Banking'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}
client_script 'client.lua'
server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua',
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
    'Renewed-Banking',
}
