fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_poker_texas_holdem_script'
description 'Texas Hold\'em Poker - Prop-based multiplayer poker system'
version '1.3.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

server_scripts {
    'server/*.lua',
}

client_scripts {
    'client/*.lua',
}

ui_page 'nui/index.html'

files {
    'nui/**',
    'localization/*.lua',
    'mp3/*.mp3',
    'data/prompt_poker_sounds.dat54.rel',
    'audiodirectory/prompt_poker.awc',
}

data_file 'AUDIO_WAVEPACK'  'audiodirectory'
data_file 'AUDIO_SOUNDDATA' 'data/prompt_poker_sounds.dat'
data_file 'DLC_ITYP_REQUEST' 'stream/prompt_casino_yt.ytyp'

dependencies {
    'ox_lib',
    -- Targeting is ox_target OR qb-target, auto-detected via Config.Target.
    -- Not listed as a hard dependency so the resource boots with either one.
}

escrow_ignore {
    -- OPEN by default: customers may read/modify everything EXCEPT the core
    -- poker engine (server/game.lua, server/betting.lua) and the synced chair
    -- animation system (client/chair_anim.lua), which stay encrypted.
    -- Their tunables (rules, offsets, clips, models) all live in config.lua (open).

    'config.lua',
    'fxmanifest.lua',
    'localization/*.lua',
    'nui/**/*',

    -- Server (game.lua + betting.lua omitted on purpose = encrypted)
    'server/framework.lua',
    'server/creator.lua',
    'server/main.lua',
    'server/_debug.lua',
    'server/_profile.lua',
    'server/diag.lua',

    -- Client (chair_anim.lua omitted on purpose = encrypted)
    'client/_target.lua',
    'client/main.lua',
    'client/creator.lua',
    'client/nui.lua',
    'client/hud.lua',
    'client/tables.lua',
    'client/props.lua',
    'client/anims.lua',
    'client/keybinds.lua',
    'client/chip_stacks.lua',
    'client/ready_chip.lua',
    'client/label_tracker.lua',
    'client/profile.lua',
    'client/soundtest.lua',
    'client/diag.lua',
}

dependency '/assetpacks'