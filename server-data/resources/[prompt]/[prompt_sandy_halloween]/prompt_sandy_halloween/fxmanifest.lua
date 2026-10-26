fx_version 'cerulean'
game 'gta5'

this_is_a_map 'yes'
author 'Prompt Mods | Darkvanar'
description 'Prompt Sandy Halloween Content - Conditional IPL Loading!'

lua54 'yes'
version '1.0.6'

shared_script 'config.lua'

-- Server: owned-map check, knock test command, Loch Ness timer
server_scripts {
    'sv_halloween_loader.lua',
    'sv_knocks.lua',
    'sv_lochness.lua'
}

-- Client: IPL loading, sound helpers (first), 3:11 knocks, Loch Ness, prop/area sounds, bell, situations, scare director, dev sound test
client_scripts {
    'cl_halloween_loader.lua',
    'cl_audio.lua',
    'cl_knocks.lua',
    'cl_lochness.lua',
    'cl_propsounds.lua',
    'cl_ambience.lua',
    'cl_situations.lua',
    'cl_director.lua',
    'cl_soundtest.lua'
}

files {
    'promptsh_halloween/promptsh_sounds.awc',
    'promptsh_halloween/promptsh_lochness.awc',
    'data/promptsh_sounds.dat54.rel'
}

-- unique glued wavepack base 'promptsh' (no shared 'audiodirectory', no 'prompt_' prefix)
data_file 'AUDIO_WAVEPACK' 'promptsh_halloween'
-- stem only: the engine appends '54.rel' itself
data_file 'AUDIO_SOUNDDATA' 'data/promptsh_sounds.dat'

escrow_ignore {
    '**' -- released unescrowed: every file stays readable and editable
}
dependency '/assetpacks'