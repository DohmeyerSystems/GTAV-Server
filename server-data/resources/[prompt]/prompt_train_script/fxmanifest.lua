fx_version "cerulean"
use_fxv2_oal "yes"
lua54 'yes'
game "gta5"
author "Adaz"
version '1.0.4.1'

dependencies {
    'ox_lib',
    'prompt_train_polar_express'
}

shared_script '@ox_lib/init.lua'

client_scripts {
    'config/client.lua',
	'client/lights.lua',
	'client/**/*',
}

server_scripts {
    'config/server.lua',
	'server/**/*',
}

files {
    'locales/*.json',
    'routes.json',
    'web/**/*',
    'config/boards.lua',
    'config/client.lua',
    'config/config.lua',
    'data/prompt_train.dat54.rel',
    'audiodirectory/prompt_train.awc',
    'trains13.dat',
    'trains14.dat',
    'traintracks.xml'
}

ui_page 'web/ui/index.html'

-- TRAIN META
data_file 'DLC_ITYP_REQUEST' 'stream/prompt_trainscript_props.ytyp'
data_file 'AUDIO_WAVEPACK'  'audiodirectory'
data_file 'AUDIO_SOUNDDATA' 'data/prompt_train.dat'
data_file 'DLC_ITYP_REQUEST' 'stream/prompt_trainscript_props.ytyp'
data_file 'TRAINTRACK_FILE' 'traintracks.xml'

escrow_ignore {
    'config/**/*',
    'client/pa.lua',
    'data/**/*',
    'audiodirectory/**/*',
}
dependency '/assetpacks'