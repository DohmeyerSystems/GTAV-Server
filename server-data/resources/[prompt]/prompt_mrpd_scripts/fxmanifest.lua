fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_mrpd_scripts'
author 'PROMPT STUDIO'
description 'MRPD — unified police feature pack (training, custody, gym, elevator, anims, PA). Multi-framework, multi-target, fully localizable.'
version '1.4.0'

dependencies {
    'ox_lib',
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'config/*.lua',        -- per-module config (Config.Elevator, …)
    'shared/util.lua',
    'shared/locale.lua',
    'shared/hooks.lua',    -- gate/react hooks service (Hooks.gate / Hooks.fire)
    'bridge/framework.lua',
    'bridge/weapons.lua',  -- training weapon provider (ox_inventory adapter / custom / loadout)
    'bridge/notify.lua',
}

client_scripts {
    'bridge/target.lua',
    'bridge/textui.lua',
    'client/init.lua',
    'modules/interiors/client.lua',
    -- modules (utils before client where a module needs it)
    'modules/elevator/utils.lua',
    'modules/elevator/client.lua',
    'modules/gym/client.lua',
    'modules/anims/client/utils.lua',
    'modules/anims/client/sync.lua',
    'modules/anims/client/carry.lua',
    'modules/anims/client/interact.lua',
    'modules/anims/client/duo.lua',
    'modules/anims/client/convoy.lua',
    'modules/anims/client/main.lua',
    'modules/custody/client.lua',
    'modules/training/client/weapons.lua',  -- unified training weapon give/remove (range + CQB)
    'modules/training/client/client.lua',
    'modules/training/client/range.lua',
    -- audio: hallway PA + sanctuary bed (client-only; plays from the shared prompt_audio bank)
    'modules/audio/voice_pool.lua',   -- generated: Config.Audio.voicePool / .beds
    'modules/audio/client.lua',
    'modules/banners/client.lua',     -- exterior banners IPL toggle (synced)
    'modules/showers/client.lua',     -- locker-room showers (client-only)
}

server_scripts {
    'server/init.lua',
    'modules/elevator/server.lua',
    'modules/gym/server.lua',
    'modules/anims/server/cleanup.lua',
    'modules/anims/server/main.lua',
    'modules/anims/server/duo.lua',
    'modules/anims/server/convoy.lua',
    'modules/custody/server.lua',
    'modules/training/server/server.lua',
    'modules/training/server/range.lua',
    'modules/banners/server.lua',
}

files {
    'localization/*.lua',
    'html/mugplate.html',
    'modules/elevator/html/elevator_display.html',
    'modules/custody/html/*.html',
    'modules/training/html/*.html',
    'modules/training/html/*.webp',
    'modules/training/html/*.png',
    'modules/training/html/fonts/*.woff2',
}

data_file 'DLC_ITYP_REQUEST' 'stream/prompt@mrpd.ytyp'   -- anims animated-prop types
data_file 'DLC_ITYP_REQUEST' 'stream/prompt@mrpd2.ytyp'  -- anims mrpd2 pack (chairs, weapon, vend)

-- Training's focused-input bridge. Only ONE ui_page allowed per resource; only training needs one
-- (its DUIs are render-targets and need no ui_page). Other modules use lib.inputDialog.
ui_page 'modules/training/html/nui_bridge.html'

-- ── OPEN FILES ──────────────────────────────────────────────────────────────
-- Kept out of escrow so server owners can configure and plug in their own
-- framework / target / notify / text-UI without ever touching protected logic.
escrow_ignore {
    'config.lua',
    'config/*.lua',
    'bridge/*.lua',
    'localization/*.lua',
    'hooks/*.lua',
}

dependency '/assetpacks'