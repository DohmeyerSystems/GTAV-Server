fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_loadscreen'
description 'Ladebildschirm im Glass & Motion-Stil (Fortschritt, Tipps, Mini-Spiel)'
version '1.0.0'

loadscreen 'html/index.html'
loadscreen_cursor 'yes'
loadscreen_manual_shutdown 'yes' -- ds_multichar schließt ihn, sobald die Charakterauswahl bereit ist

server_script 'server.lua'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}
