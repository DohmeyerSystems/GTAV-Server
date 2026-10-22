fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_koerper'
description 'Körper-Ansicht (F3): Kleidung als Items an-/ausziehen, Verletzungen je Körperzone, Erste Hilfe, Behandlung durch MFA/Arzt/Sanitäter, Notaufnahme'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/verletzung.lua',
    'client/ui.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/kleidung.lua',
    'server/verletzung.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'ox_target',
    'oxmysql',
    'qbx_core',
    'illenium-appearance',
}
