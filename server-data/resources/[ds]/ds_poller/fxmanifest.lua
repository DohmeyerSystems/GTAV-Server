fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_poller'
description 'Versenkbare Poller (z. B. vor dem Revier): per Taste/Radialmenü auch aus dem Fahrzeug steuern, nur für Berechtigte, ingame einrichten (/poller)'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'
server_script 'server/main.lua'

dependencies {
    'ox_lib',
    'ox_target',
    'qbx_core',
}
