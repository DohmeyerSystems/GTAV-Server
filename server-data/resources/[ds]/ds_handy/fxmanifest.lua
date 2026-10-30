fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_handy'
description 'Handy „iFruit 18“ im iPhone-Stil: Gerät + SIM-Karte, Tarife, Datenvolumen, Netz, Akku, Anrufe (pma-voice), Nachrichten, Notruf 110/112/911, Mobilfunkladen, App Store mit Apps'
version '1.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    'funkmasten.lua', -- vor config.lua (Config.Funkmasten = Funkmasten)
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/laden.lua',
    'client/apps.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/turn.lua',
    'server/main.lua',
    'server/apps.lua',
    'server/stadt.lua',
    'server/crew.lua',
    'server/firmen.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/home.js',
    'html/home.css',
    'html/apps/*.js',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
    'pma-voice',
}
