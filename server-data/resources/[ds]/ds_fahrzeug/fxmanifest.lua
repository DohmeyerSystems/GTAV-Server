fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_fahrzeug'
description 'Fahrzeug-Interaktion: Motor, Gurt, Blinker, Fenster, Türen, Motorhaube, Kofferraum, Sitzplatz, Innenlicht'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

dependencies {
    'ox_lib',
    'ox_target',
}
