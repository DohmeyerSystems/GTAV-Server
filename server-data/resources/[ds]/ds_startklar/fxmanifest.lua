fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_startklar'
description 'Inbetriebnahme (/startklar): Prüfliste, automatische Prüfungen, Rundgang zu allen Config-Punkten mit Problem-Meldung, Bericht (/startbericht) für die Fehlerbehebung'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/punkte.lua',
    'server/pruefungen.lua',
    'server/main.lua',
}

dependencies { 'ox_lib', 'oxmysql', 'qbx_core' }
