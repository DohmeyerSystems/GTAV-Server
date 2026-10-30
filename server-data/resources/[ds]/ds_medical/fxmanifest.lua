fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_medical'
description 'Bewusstlosigkeit, Rettungsdienst (Wiederbeleben, Notruf, Dienst, Wache, Fuhrpark, Tragen, Trage), Krankenhaus-Respawn'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
    'config/notfall.lua',
    'config/klinik.lua',
    '@ds_orte/patch.lua', -- verschobene Orte (/orte) auf die Config anwenden
}

client_scripts {
    'client/main.lua',
    'client/rettung.lua',
    'client/notfall.lua',
    'client/ausruestung.lua',
    'client/klinik.lua',
}

server_scripts {
    'config/server.lua',
    'server/main.lua',
    'server/rettung.lua',
    'server/kreislauf.lua',
    'server/ausruestung.lua',
    'server/klinik.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/klinik.js',
    'html/klinik.css',
}

dependencies {
    'ds_orte',
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'qbx_core',
}
