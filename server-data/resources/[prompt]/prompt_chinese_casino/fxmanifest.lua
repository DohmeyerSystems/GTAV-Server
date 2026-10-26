fx_version 'cerulean'
game 'gta5'

lua54 'yes'

author 'Prompt Studio | Igro45'
description 'Four Dragon Casino $ Triad HQ'
version '1.0.2'

this_is_a_map 'yes'

shared_scripts {
    'lib_init.lua',
    'config.lua',
}

client_scripts {
    'client/ipl.lua',
    'client/framework.lua',
    'client/target_wrapper.lua',
    'client/elevator.lua',
    'client/entitysets.lua',
    'client/dancers.lua',
    'client/debug_placer.lua',
}

server_scripts {
    'server/custom_check.lua',
    'server/framework.lua',
    'server/entitysets.lua',
    'server/dancers.lua',
    'server/debug_placer.lua',
}

dependencies {
    '/server:5104',
}

escrow_ignore {
    -- Config (user-editable)
    'config.lua',
    'lib_init.lua',

    -- Server scripts (user-editable: custom checks, framework, persistence)
    'server/custom_check.lua',
    'server/framework.lua',
    'server/entitysets.lua',
    'server/dancers.lua',

    -- Client scripts (user-editable: framework, interaction, features)
    'client/ipl.lua',
    'client/framework.lua',
    'client/target_wrapper.lua',
    'client/elevator.lua',
    'client/entitysets.lua',
    'client/dancers.lua',

    -- Debug (conditional on Config.testCommands)
    'client/debug_placer.lua',
    'server/debug_placer.lua',

    -- Data (writable state persistence)
    'data/entitysets_state.json',
    'data/dancers_state.json',

    -- Stream: vanilla replacements
    'stream/[vanilla]/**/*',

    -- Stream: all ymaps
    'stream/**/*.ymap',

    -- Stream: all ytyps
    'stream/**/*.ytyp',

    -- Stream: all manifests
    'stream/**/*.ymf',

    -- Stream: all collisions
    'stream/**/*.ybn',

    -- Stream: all textures
    'stream/**/*.ytd',

    -- Stream: minimap
    'stream/[minimap]/**/*',

    -- Stream: detail YDRs (unlocked subfolders)
    'stream/[casino]/[unlocked]/**/*',
    'stream/[entrance_hall]/[unlocked]/**/*',
    'stream/[garage]/[unlocked]/**/*',
    'stream/[staircase]/[unlocked]/**/*',
    'stream/[triads]/[unlocked]/**/*',
    'stream/[vanilla]/[unlocked]/**/*',

    -- Compatibility patches
    '[compatibility_folder]/**/*',

    -- Documentation
    'documentation.txt',

    -- Audio & timecycle
    'i45pt_chinacasino_tc.xml',
    'audio/**/*',
}

data_file 'TIMECYCLEMOD_FILE' 'i45pt_chinacasino_tc.xml'
data_file 'DLC_ITYP_REQUEST' 'stream/[ytyps]/i45pt_ch_casino_props.ytyp'
-- dat151 + dat54s merged into the shared prompt_audio resource (2026-07-19);
-- only the wavepack (the awc wave banks) stays here.
data_file "AUDIO_WAVEPACK" "audio/sound/casino_emitter"

files {
    'i45pt_chinacasino_tc.xml',
    "audio/sound/casino_emitter/casino_track_01.awc",
    "audio/sound/casino_emitter/prompt_interior_walla.awc",
}

dependency '/assetpacks'