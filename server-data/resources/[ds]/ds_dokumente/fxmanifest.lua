fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_dokumente'
description 'Ausweis/Führerschein/Waffenschein vorzeigen, Fahrschule, Waffenbehörde, Bürgeramt'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/server.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'oxmysql',
    'qbx_core',
    'ds_vehiclekeys',
}
