fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_zellen'
description 'Zellen im Revier: Team legt Zellen ingame an (/zellen), Polizei sperrt Gefesselte für kurze Strafen/Gewahrsam ein (Zeit läuft nur online, Effekten werden verwahrt, illegales in die Asservatenkammer). Längere Haft weiter per xt-prison.'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ds_police',
}
