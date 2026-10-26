fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_aufzug'
description 'Aufzüge für jedes Gebäude: Team legt Etagen ingame an (/aufzug), Spieler fahren mit [E]. Zugang je Etage nach Job/Rang/Dienst. Gespeichert in data/aufzuege.json.'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

dependencies {
    'ox_lib',
    'qbx_core',
}
