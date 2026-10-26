fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_mdt'
description 'Polizei-Computer: Akten, Fahrzeuge, Fahndungen, Berichte, Strafkatalog, Leitstelle'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/strafkatalog.lua',
    'config/shared.lua',
}

client_script 'client/main.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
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
    'oxmysql',
    'qbx_core',
    'ds_police',
}
