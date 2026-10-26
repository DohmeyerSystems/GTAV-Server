fx_version "cerulean"

game "gta5"

author 'Project X'

description 'FM Lapuerta Police Department Elevator Script'

version '1.0'

shared_scripts {
    '@ox_lib/init.lua',
    "config/config.lua",
}

client_scripts {
    "encrypted/client/client.lua",
}

lua54 "yes"

escrow_ignore {
    'config/config.lua',
}

dependency '/assetpacks'
dependency '/assetpacks'