fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_mrpd_terminal'
description 'MRPD in-world police terminal — DUI overlay on your existing MDT (wasabi_mdt, p_mdt, lb-tablet, redutzu-mdt, kartik-mdt, night_shifts_mdt, CDE CAD, qb-policejob + LonexCAD/Sonoran betas)'
author 'Prompt Studio'
version '1.2.2'

-- Transparency policy (docs/ARCHITECTURE.md): the extension surface stays
-- plaintext — the adapter/framework contracts and the reference adapters —
-- so server devs can write their own adapters against the escrowed build.
escrow_ignore {
    'config.lua',
    'shared/adapter_interface.lua',
    'framework/_registry.lua',
    'adapters/null.lua',
    'adapters/qb_policejob.lua',
    'adapters/showcase.lua',
}

-- Hybrid: script + streamed prop assets (the spawnable DUI-screen versions of
-- the static monitors). Required so the ytyp's prop hashes are usable from
-- CreateObject in client/control.lua's hide+spawn dance.
this_is_a_map 'yes'

data_file 'DLC_ITYP_REQUEST' 'stream/prompt_mrpd_terminal_monitors.ytyp'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/adapter_interface.lua',
    'config.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/db.lua',
    'server/permissions.lua',
    -- framework layer (identity axis) — loads BEFORE adapters; add new
    -- frameworks here (one line) + a framework/<id>.lua module
    'framework/_registry.lua',
    'framework/qb.lua',
    'framework/qbx.lua',
    'framework/esx.lua',
    'adapters/null.lua',
    'adapters/qb_policejob.lua',
    'adapters/wasabi_mdt.lua',
    'adapters/lb_tablet.lua',
    'adapters/p_mdt.lua',
    'adapters/redutzu_mdt.lua',
    'adapters/kartik_mdt.lua',
    'adapters/nightshifts.lua',
    'adapters/lonexcad.lua',
    'adapters/cdecad.lua',
    'adapters/sonoran.lua',
    'adapters/showcase.lua',
    'adapters/_detection.lua',
    'server/main.lua',
    'server/views.lua',
    'server/debug.lua',
}

client_scripts {
    'client/main.lua',
    'client/dui.lua',
    'client/control.lua',
    'client/target.lua',
    'client/calibration.lua',
    'client/bridge.lua',
}

ui_page 'html/nui-input.html'

files {
    'html/index.html',
    'html/styles.css',
    'html/app.js',
    'html/views/*.html',
    'html/nui-input.html',
}

dependencies {
    'ox_lib',
    -- The TARGET system is soft-detected at runtime (ox_target preferred,
    -- qb-target supported) — deliberately NOT a hard dependency here: a
    -- qb-target-only server must still be able to START the resource.
    -- oxmysql is OPTIONAL — without it the terminal runs in standalone mode
    -- (empty data lists, no DB-backed lookups). With it + a real police adapter,
    -- full functionality. Set Config.showcase = true in standalone testing.
}

dependency '/assetpacks'