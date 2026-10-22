fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_arbeitsamt'
description 'Arbeitsamt + zivile Jobs: Müllabfuhr, Paketdienst, Busfahrer, LKW-Fahrer (Lohn pro Tour)'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'

server_scripts {
    '@qbx_core/modules/lib.lua',
    'server.lua',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_target',
}
