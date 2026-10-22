fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_logs'
description 'Zentrale Logs (Konsole + ein Discord-Kanal) für alle ds_*-Resources'
version '1.0.0'

shared_script '@ox_lib/init.lua'

server_scripts {
    'config.lua',
    'server.lua',
}

dependency 'ox_lib'
