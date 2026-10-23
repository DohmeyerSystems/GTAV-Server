fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_karte'
description 'Eigene Karte: 5-stellige Postleitzahlen je Stadtteil, Adressen, Straßenkarte aus Spieldaten (Handy-App, Tablet), /plz-Wegpunkt'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/hausnummern.lua',
}

client_scripts {
    'client/main.lua',
    'client/scan.lua',
}

server_script 'server/main.lua'

-- html/karte.html wird von ds_handy und ds_tablet als iframe eingebunden
files {
    'data/plz.json',
    'data/karte.json',
    'karte.json', -- Ausweichdatei, falls data/ auf dem Server nicht beschreibbar ist
    'html/karte.html',
    'html/karte.css',
    'html/karte.js',
    'html/navi.js',
}

dependencies {
    'ox_lib',
}
