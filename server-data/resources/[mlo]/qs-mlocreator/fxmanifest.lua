fx_version 'cerulean'
game 'gta5'
lua54 'yes'

use_experimental_fxv2_oal 'yes'

name 'qs-mlocreator'
author 'Quasar Store'
version '1.1.38'
description 'QS MLO Creator'

-- ui_page 'http://localhost:3005/'
ui_page 'web/build/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/functions.lua',
    'shared/utils.lua',
    'shared/model_stream.lua',
    'shared/cut_transfer.lua',

    'config/main.lua',
    'config/catalog.lua',
    'config/fences.lua',

    'shared/defaults.lua',
    'shared/keymap.lua',
    'shared/settings.lua',

    'shared/textures.lua',
    'shared/phys_materials.lua',
    'shared/meshwire.lua',
    'shared/mesh_uv.lua',
    'shared/rotation.lua',
    'shared/cutregion.lua',
    'shared/cut_visibility.lua',
    'shared/cut_hide.lua',
    'shared/cut_preview.lua',
    'shared/project_location.lua',
    'locales/locale.lua',
}

client_scripts {
    'custom/client.lua',
    'client/custom/**',
    'client/settings.lua',
    'client/nui.lua',
    'client/nui_focus.lua',
    'qs-matrix/client/kit.lua',
    'client/modules/**',
    'client/main.lua',
}

ox_libs {
    'table',
    'math',
}

files {
    'web/build/**',
    'web/images/**',
    'locales/*.json',
    'custom/**',
    'textures/**',
    'presets/**',
    'data/database/**',
    'data/editor/**',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/dotnet/QsMloCreator.Server.net.dll',
    'server/webhooks.lua',
    'custom/server.lua',
    'server/custom/**',
    'server/settings.lua',
    'server/js/database.js',
    'server/js/occl_scan.js',
    'server/js/transfer.js',
    'server/js/collfetch.js',
    'server/js/archrelay.js',
    'server/modules/**',
    -- Quasar Matrix: the kit first (qs-matrix/, never edited), then this script's half.
    'qs-matrix/server/kit.lua',
    'qs-matrix/server/api.lua',
    'server/matrix/manifest.lua',
    'server/matrix/host.lua',
    'server/matrix/common.lua',
    'server/matrix/types/*.lua',
    'server/version.lua',
    'server/main.lua',
}

dependencies {
    '/onesync',
    'ox_lib',
    'oxmysql'
}

escrow_ignore {
    'client/custom/**',
    'server/custom/**',
    'custom/**/*',
    'server/webhooks.lua',
    'config/*',
    'locales/*',
    'types.lua',
    'data/**'
}

dependency '/assetpacks'