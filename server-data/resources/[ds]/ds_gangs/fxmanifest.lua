fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_gangs'
description 'Gangs und Gebiete: Gründungsantrag mit Team-Freigabe, Mitglieder und Ränge (Qbox-Gangs), Stadtteile mit Einfluss (Präsenz, Drogenverkauf, Graffiti, Ausschalten), Versteck mit Lager und Kasse, App „Crew“ im Tablet (ds_tablet) zur Verwaltung, Boni im eigenen Gebiet'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/graffiti.lua',
    'client/tablet.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/gebiete.lua',
    'server/graffiti.lua',
    'server/tablet.lua',
}

files {
    'html/tag.html', -- Graffiti-Textur (DUI)
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
    'ds_karte',
}
