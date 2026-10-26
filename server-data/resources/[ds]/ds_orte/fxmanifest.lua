fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_orte'
description 'Orte-Werkzeug (/orte): feste Punkte anderer Resources ingame verschieben (Krankenhaus, Autohaus, Bankschalter, Laden-Verkäufer). Gespeichert in data/orte.json.'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

-- patch.lua binden andere Resources als shared_script nach ihrer Config ein
files {
    'patch.lua',
    'data/orte.json',
}

dependency 'ox_lib'
