fx_version('cerulean')
game('gta5')

author 'James / PROMPT STUDIO'
description 'Prompt DLC Busines - mechanic garage'
version '1.1.1'
lua54 'yes'

files {
    'stream/anims/prompt_sandy_repair_anims.ytyp',
    'audio/promptrepairshops_game.dat151.rel',
    'audio/promptrepairshops_sounds.dat54.rel',
    'dlc_promptrepair/promptrepairshops.awc'

}

data_file 'DLC_ITYP_REQUEST' 'prompt_sandy_repair_anims.ytyp'
-- AUDIO_GAMEDATA/AUDIO_SOUNDDATA paths must be the '.dat' stem: the engine itself appends
-- '151.rel'/'54.rel' (rage metadatamanager formats path+schemaVersion+'.rel').
-- Full '.dat151.rel' here = client crash.
data_file 'AUDIO_GAMEDATA' 'audio/promptrepairshops_game.dat'
data_file 'AUDIO_SOUNDDATA' 'audio/promptrepairshops_sounds.dat'
data_file 'AUDIO_WAVEPACK' 'dlc_promptrepair'

escrow_ignore {
    'config.lua',
    'open_config.lua',
    'audio/**',
    'dlc_promptrepair/**',
    'stream/base/unlocked/**',
    'stream/beach/**',
    'stream/chumash/**',
    'stream/city/**',
    'stream/highway/**',
    'stream/paleto/**'

}

shared_scripts {
    'config.lua',
    'open_config.lua'
}

client_scripts {
    'client/*.lua'
}

server_scripts {
    'sv_loader.lua',
    'server/*.lua',
}

dependency '/assetpacks'
dependency '/assetpacks'