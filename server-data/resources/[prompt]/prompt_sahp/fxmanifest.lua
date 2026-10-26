fx_version 'bodacious'
game 'gta5'
this_is_a_map 'yes'
lua54 'yes'
version '1.0.4'

-- Entity set management
shared_script '@ox_lib/init.lua'
shared_script 'config.lua'
client_script 'entitysets_client.lua'
server_script 'entitysets_server.lua'

-- audio merged into shared prompt_audio (dat151) 2026-06-10; zip backup in
-- C:\Scripts\_backups\prompt_audio\sahp_audio_2026-06-10_night_pre-merge.zip


escrow_ignore {
    'stream/base_files/unlocked/**',
    'stream/freeway_placement/**',
    'stream/city_placement/unlocked/**',
    'config.lua',
    'entitysets_client.lua',
    'entitysets_server.lua',
    'stream/3d_logos_replace'
}


dependency '/assetpacks'