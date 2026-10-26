fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_streife'
description 'Arbeiten aus dem Streifenwagen: Kennzeichen-Scanner (ALPR, vorn/hinten) mit Abgleich gegen Fahndungen, Diebstahl und Fahrzeugpapiere, Verkehrskontrolle per Knopf (Leitstelle, Status, Protokoll im MDT)'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'
server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ds_police',
    'ds_mdt',
}
