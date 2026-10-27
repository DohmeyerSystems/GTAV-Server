fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_web'
description 'Website aurelia-life.de: schreibt alle 30 s die Dienstzahlen (Polizei, Rettung …) live in die Tabelle web_dienst, damit die Website sie über v_web_dienst lesen kann'
version '1.0.0'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'oxmysql',
    'qbx_core',
}
