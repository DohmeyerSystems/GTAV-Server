fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_funk'
description 'Funkgerät auf pma-voice: geschützte Behördenkanäle (digital über die Funkmasten, Sprecher-Anzeige), offene Kanäle (analog, direkte Reichweite mit Rauschen), Akku, Status und Notruftaste. Ersetzt qbx_radio.'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@ds_handy/funkmasten.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/empfang.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/sounds/*.wav',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_inventory',
    'pma-voice',
}
