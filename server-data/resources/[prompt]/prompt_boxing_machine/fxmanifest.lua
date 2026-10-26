fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_boxing_machine'
author 'Prompt Studio'
description 'Arcade boxing machine — punch-score cabinet with live screen and global leaderboard'
version '1.0.0'

-- No dependencies. ox_lib / ox_target / qb-target / frameworks are detected at
-- runtime and used when present — never required.

shared_scripts {
    'config.lua',          -- master first: declares Config
    'config/*.lua',        -- module configs append onto it
    'shared/util.lua',     -- Boxing.* helpers — everything below uses them
    'shared/locale.lua',   -- loc() — needs Config.language
    'shared/hooks.lua',    -- Hooks service — needs Boxing.logger
    'bridge/framework.lua',-- detection + verdict — needs all of the above
}

client_scripts {
    'bridge/notify.lua',
    'bridge/textui.lua',
    'bridge/target.lua',   -- consumes Bridge.whenReady from framework.lua
    'bridge/points.lua',
    'modules/screen/client.lua',
    'modules/minigame/client.lua',
    'modules/machines/client.lua',   -- needs screen + minigame + all bridges
    'modules/session/client.lua',    -- needs machines
    'modules/creator/client.lua',
}

server_scripts {
    'bridge/money.lua',
    'bridge/stats.lua',
    'modules/registry/server.lua',   -- machines exist before sessions
    'modules/leaderboard/server.lua',
    'modules/session/server.lua',
    'modules/creator/server.lua',
    'modules/diag/server.lua',
}

ui_page 'html/minigame.html'

files {
    'html/screen.html',
    'html/minigame.html',
    'localization/*.lua',           -- read via LoadResourceFile on the client
    'promptboxing/promptboxing.awc',
    'data/promptboxing.dat54.rel',
}

data_file 'DLC_ITYP_REQUEST' 'stream/arcade_boxing_machine_yt.ytyp'
-- unique GLUED wavepack name: no shared 'audiodirectory' (global collision) and no
-- underscore prefix ('dlc_x' reads as a version of other 'dlc_*' banks)
data_file 'AUDIO_WAVEPACK' 'promptboxing'
-- stem only: the engine appends '54.rel' itself
data_file 'AUDIO_SOUNDDATA' 'data/promptboxing.dat'

-- ── OPEN FILES ────────────────────────────────────────────────────────────────
-- Every owner-editable knob lives in an open file, and nothing else does.
escrow_ignore {
    'config.lua',
    'config/*.lua',
    'bridge/*.lua',
    'localization/*.lua',
    'hooks/*.lua',
    'html/*',
    'data/*',
    'README.md',
}

dependency '/assetpacks'