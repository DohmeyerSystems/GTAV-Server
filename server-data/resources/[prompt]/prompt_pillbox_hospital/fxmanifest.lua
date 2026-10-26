fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_pillbox_hospital'
author 'PROMPT STUDIO'
description 'Pillbox Hill Medical Center — MLO + MRI scanner + teleport elevators. Multi-framework, multi-target, fully localizable.'
version '1.0.2'

this_is_a_map 'yes'

-- All script files live in this folder; the core loaders read this key to find them.
script_dir 'pillbox_scripts'

-- No dependencies. ox_lib, ox_target / qb-target and the framework are detected at
-- runtime and used when present — listing them here would make FiveM refuse to start
-- on servers that don't have them.

shared_scripts {
    'pillbox_scripts/config.lua',
    'pillbox_scripts/config/*.lua',        -- per-module config (Config.MRI, Config.Elevator)
    'pillbox_scripts/shared/util.lua',
    'pillbox_scripts/shared/callback.lua', -- PILLBOX.register / PILLBOX.call
    'pillbox_scripts/shared/locale.lua',
    'pillbox_scripts/shared/hooks.lua',    -- gate/react hooks service (Hooks.gate / Hooks.fire)
    'pillbox_scripts/bridge/framework.lua',
    'pillbox_scripts/bridge/notify.lua',
}

client_scripts {
    'pillbox_scripts/bridge/target.lua',
    'pillbox_scripts/bridge/textui.lua',
    'pillbox_scripts/bridge/points.lua',
    'pillbox_scripts/bridge/progress.lua',
    'pillbox_scripts/bridge/menu.lua',
    'pillbox_scripts/client/init.lua',
    'pillbox_scripts/modules/mri/client.lua',
    'pillbox_scripts/modules/elevator/client.lua',
}

server_scripts {
    'pillbox_scripts/server/init.lua',
    'pillbox_scripts/modules/mri/server.lua',
    'pillbox_scripts/modules/elevator/server.lua',
}

files {
    'pillbox_scripts/localization/*.lua',
    'pillbox_scripts/modules/elevator/html/elevator.html',
    'pillbox_scripts/modules/elevator/html/pillbox_logo.png',
    'meta/gtxd.meta',
}

-- texture dictionary parenting: base -> details -> decals -> props -> exterior (child looks up its parent)
data_file 'GTXD_PARENTING_DATA' 'meta/gtxd.meta'

ui_page 'pillbox_scripts/modules/elevator/html/elevator.html'

-- ── OPEN FILES ──────────────────────────────────────────────────────────────
-- Kept out of escrow so server owners can configure and plug in their own
-- framework / target / notify / text-UI without ever touching protected logic.
escrow_ignore {
    'fxmanifest.lua',
    'README.md',
    'pillbox_scripts/config.lua',
    'pillbox_scripts/config/*.lua',
    'pillbox_scripts/bridge/*.lua',
    'pillbox_scripts/localization/*.lua',
    'pillbox_scripts/hooks/*.lua',

    -- map: every non-model asset type, anywhere under stream
    'stream/**/*.ymap',
    'stream/**/*.ybn',
    'stream/**/*.ytyp',
    'stream/**/*.ytd',
    'stream/**/*.ydd',
    'stream/**/*.yft',
    'stream/**/*.ymf',
    'stream/**/*.ymt',
    'stream/**/*.ycd',
    'stream/**/*.gfx',

    -- vanilla replacements + unlocked model folders are fully open;
    -- only the .ydr models outside these folders stay escrowed
    'stream/vanilla/**',
    'stream/props/unlocked/**',
    'stream/int1/unlocked/**',
    'stream/int2/unlocked/**',

    -- pre-merged files for our other maps (buyers copy them into both resources)
    'compatibility/**',
    'meta/gtxd.meta',
}

dependency '/assetpacks'