fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_aufzug'
description 'Aufzüge für jedes Gebäude: echte Kabine (rufen, warten, gemeinsam fahren), Bedienfeld, Zugang je Etage nach Job/Rang/Dienst, Schlüsselkarte, Firma oder Immobilie (Inhaber verwalten selbst). Team legt Etagen ingame an (/aufzug). Gespeichert in data/aufzuege.json.'
version '2.0.0'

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
    'qbx_core',
    'ox_inventory',
}
