fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_karriere'
description 'Jobs & Karriere: Bewerbung (Tablet + vor Ort), Ausbildung, Theorie-/Praxisprüfungen, Beförderungen nach Dienstzeit und Leistung'
version '1.0.0'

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
}
