fx_version "cerulean"
use_fxv2_oal "yes"
lua54 'yes'
game "gta5"

author "Prompt Studio & Adaz"
version '1.8.1'

-- Protected engine files (client/ server/ shared/) load as ORDERED script
-- entries: escrow encryption breaks LoadResourceFile, so ox_lib require can't
-- read them - shared/init.lua serves them to require() from a registry instead.
-- The order below is the dependency order; do not shuffle it.
shared_scripts {
    '@ox_lib/init.lua',
    'shared/init.lua',
    'shared/spot_ids.lua',
    'shared/hooks.lua',
}

client_scripts {
    'client/audio.lua',
    'client/state.lua',
    'client/utils.lua',
    'client/registry.lua',
    'client/interact.lua',
    'client/sync.lua',
    'client/points.lua',
    'client/map_blips.lua',
    'client/callbacks.lua',
    'client/keybinds.lua',
    'client/boxing_ring.lua',
    'client/events.lua',
    'client/shop.lua',
    'client/shop_tune.lua',
    'client/buff_hud.lua',
    'client/placement.lua',
    'client/gym_builder.lua',
    'client/main.lua',
    'groups/client_despawn.lua',
}

server_scripts {
    'groups/server_overrides.lua',
    'server/map_registry.lua',
    'server/utils.lua',
    'server/stats.lua',
    'server/state.lua',
    'server/supplements.lua',
    'server/legacy_events.lua',
    'server/registry.lua',
    'server/callbacks.lua',
    'server/events.lua',
    'server/exports.lua',
    'server/threads.lua',
    'server/creator.lua',
    'server/boxing_ring.lua',
    'server/main.lua',
    'membership/server_membership.lua',
    'groups/server_manager.lua',
}

escrow_ignore {
    'config/**',
    'web/**',
    'web_creator/**',
    'web_shop/**',
    'locales/**',
    'hooks/**',
    'groups/**',
    'membership/**',
    'stats/**',
    'exports.md',
    'DOCUMENTATION.md'
}

files {
    'config/client.lua',
    'config/config_c.lua',
    'config/config_s.lua',
    'web/**/*',
    'web_creator/index.html',
    'web_creator/style.css',
    'web_creator/app.js',
    'web_creator/fa/**',
    'web_shop/**/*',
    'locales/*',

    'data/promptgym.dat54.rel',
    'audiodirectory/promptgym.awc',
    'stream/**/*'
}

data_file 'AUDIO_WAVEPACK'  'audiodirectory'
-- Bank/rel names use a GLUED unique prefix (promptgym, not prompt_gym): the
-- engine treats '<base>_<x>' audio files as versions of the same '<base>' pack,
-- so prompt_gym would collide with any other prompt_* audio resource.
data_file 'AUDIO_SOUNDDATA' 'data/promptgym.dat'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vin_chu.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/prompt_gym_vend.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymlegpress.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymspeedbagwall.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymspeedbag_yt.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymrowpull_yt.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymlatpull_yt.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gympullmachine1_yt.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/vision_gymbike_yt.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/m25/prompt_m25gym.ytyp'
-- Hologram menu plane (stream/holo; source in docs/assets/holomenu). The shop falls back to a 2D overlay if the model is missing
data_file 'DLC_ITYP_REQUEST' 'stream/holo/prompt_gym_holomenu.ytyp'

ui_page 'web_creator/index.html'
dependency '/assetpacks'