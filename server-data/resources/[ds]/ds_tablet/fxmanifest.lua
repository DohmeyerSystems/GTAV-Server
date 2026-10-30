fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_tablet'
description 'Tablet (iPad): Sperrbildschirm, Home mit Apps/Ordnern/Widgets, Spieler-Apps (Profil, Rechnungen, Support, Server, Karte, Einstellungen) und Job-Apps je nach Job, Firma, Gang und Teamrecht'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config/shared.lua',
}

client_scripts {
    'client/main.lua',
    'client/dienst.lua',
}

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
    'html/apps/*.js',
    'html/einbettung.js', -- wird von eingebetteten Oberflächen (ds_firmen, ds_mdt, ds_admin) geladen
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ds_handy', -- home.js/home.css (Home-Bildschirm) kommen aus ds_handy
}
