fx_version "cerulean"
use_fxv2_oal "yes"
lua54 'yes'
game "gta5"

author "Override Studio - https://override.studio"
description "Complete Casino System - Prompt Edition"
version '1.5.1'

shared_scripts {
    '@ox_lib/init.lua',
    'shared.lua'
}

client_scripts {
    'config/editable/client.lua',
    'client/*.lua',
    "client/games/*.lua"
}

server_scripts {
    'config/editable/server.lua',
    'server/**/*',
}

files {
    'config/config.lua',
    'web/**/*',
    'locales/*.json',
}

data_file 'DLC_ITYP_REQUEST' 'stream/ovr_casino.ytyp'

escrow_ignore {
    'config/**/*'
}

dependencies {
    'ox_lib',
	'/gameBuild:2060',
    'prompt_chinese_casino',
}

ui_page 'web/nui/index.html'

dependency '/assetpacks'