fx_version 'cerulean'
game 'gta5'
lua54 'yes'
version '1.0.21'
name 'qs-shellcreator'
author 'Quasar Store'

shared_scripts {
    '@ox_lib/init.lua',

    'shared/functions.lua',
    'shared/utils.lua',

    'config/main.lua',
    'config/builder.lua',
    'locales/locale.lua',
}

client_scripts {
    'qs-matrix/client/kit.lua',
    'custom/client.lua',
    'client/custom/**',
    'client/modules/**',
    'client/main.lua'
}

ox_libs {
    'table',
    'math'
}

-- ui_page 'http://localhost:3005/'
ui_page 'web/build/index.html'

files {
    'web/build/**',
    'web/images/**',
    'textures/**',

    'locales/*.json',
    'custom/**'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/webhooks.lua',
    'custom/server.lua',
    'server/modules/**',
    'server/main.lua',
    'qs-matrix/server/kit.lua',
    'qs-matrix/server/api.lua',
    'server/matrix/manifest.lua',
    'server/matrix/host.lua',
    'server/matrix/layout.lua',
    'server/matrix/photos.lua',
    'server/matrix/types/*.lua',
}

dependencies {
    '/onesync',
    'ox_lib',
    'qs-shellcreator-props'
}

escrow_ignore {
    'client/custom/**',
    'server/custom/**',
    'custom/**/*',

    'server/webhooks.lua',

    'config/*',
    'locales/*',
    'types.lua',
    'textures/**'
}

dependency '/assetpacks'