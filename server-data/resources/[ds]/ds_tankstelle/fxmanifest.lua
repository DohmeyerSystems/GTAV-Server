fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_tankstelle'
description 'Tanken wie im echten Leben: Kraftstoffsorten, Literpreis, Zapfsäulen-Anzeige, Bar/Karte, Fehlbetankung'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'ox_fuel',
    'qbx_core',
    'ox_target',
}
