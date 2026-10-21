fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_whitelist'
description 'Account-Whitelist (Datenbank) mit Admin-Befehlen'
version '1.0.0'

shared_script '@ox_lib/init.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config.lua',
    'server.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
}
