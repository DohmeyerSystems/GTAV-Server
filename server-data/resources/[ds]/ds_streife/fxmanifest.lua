fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_streife'
description 'Arbeiten aus dem Streifenwagen: Kennzeichen-Scanner (ALPR, vorn/hinten) mit Abgleich gegen Fahndungen, Diebstahl und Fahrzeugpapiere, Verkehrskontrolle per Knopf (Leitstelle, Status, Protokoll im MDT), Einsatzausrüstung im Kofferraum (Kegel, Absperrung, Fackeln, Nagelband), Waffenhalterung, Sondersignal (Blaulicht, Sirenentöne, Presslufthorn), Flut-/Seiten-/Suchscheinwerfer, Radar'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/ausruestung.lua',
    'client/signal.lua',
    'client/radar.lua',
    'client/diagnose.lua',
}

server_scripts {
    'server/main.lua',
    'server/ausruestung.lua',
    'server/signal.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ds_police',
    'ds_mdt',
    'ox_inventory',
    'ox_target',
}
