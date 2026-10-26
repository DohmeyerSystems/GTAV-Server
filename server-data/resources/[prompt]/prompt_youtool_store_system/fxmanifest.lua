fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_youtool_store_system'
author 'PROMPT STUDIO'
description 'YouTool furniture store: tablet shopping, cart and checkout into 11 housing scripts (+ lb-phone / sky_phone app), store markup, stock and freight. QBCore, QBox, ESX and standalone.'
version '1.0.1'

-- Dependencies
-- ox_lib is the only HARD requirement. ox_target/qb-target are auto-detected
-- (Config.interactionMode) and oxmysql is only needed by housing adapters —
-- both are resolved at runtime so the resource still boots on a naked
-- standalone server. Listing them here would make FiveM refuse to start.
dependencies {
  'ox_lib',
}

-- ox_lib
shared_script '@ox_lib/init.lua'

-- Shared scripts (loaded on both client and server)
shared_scripts {
  'config.lua',                  -- declares Config
  'config/*.lua',                -- feature configs append to it (incl. delivery_layout)
  'shared/config_internal.lua',  -- engine constants, fill only what the owner didn't set
  'shared/util.lua',             -- YOUTOOL namespace: paths, logger
  'shared/locale.lua',           -- loc() + L, from localization/<lang>.lua
  'shared/hooks.lua',            -- Hooks.gate / Hooks.fire, owner code in hooks/
  'shared/pricing.lua',
}

-- Client scripts
client_scripts {
  'client/target_wrapper.lua',   -- ox_target / qb-target shim (must load first)
  'client/main.lua',
  'client/roles.lua',
  'client/tablet.lua',
  'client/nui.lua',
  'client/targeting.lua',
  'client/phone.lua',
  'client/price_atlas_dui.lua',
  'client/price_admin_ui.lua',
  'client/entity_sets.lua',
  'client/placement_ghost.lua',
  'client/placements.lua',
  'client/sets.lua',
  'client/preview.lua',
  'client/freight_unload.lua',
  'client/freight_truck.lua',
  'client/notices.lua',          -- on-screen notices (no chat)

  -- Housing integrations (modular)
  'integrations/qs-housing/client/sync.lua',
  'integrations/ps-housing/client/sync.lua',
  'integrations/nolag-properties/client/sync.lua',
  'integrations/bcs-housing/client/sync.lua',
  'integrations/rtx-housing/client/sync.lua',
  'integrations/rxscripts/client/sync.lua',
  'integrations/brutal-housing/client/sync.lua',
  'integrations/vms-housing/client/sync.lua',
}

-- Server scripts
server_scripts {
  '@oxmysql/lib/MySQL.lua',
  'server/db_guard.lua',        -- stubs MySQL when oxmysql is absent (must be first)
  'server/guard.lua',           -- input checks + rate limits for client events (before any handler)
  'server/framework.lua',
  'server/showcase.lua',        -- demo mode; inert unless Config.Showcase.enabled (must precede adapters)
  'server/stores.lua',
  'server/roles.lua',
  'server/adapters/init.lua',
  'server/price_admin.lua',
  'server/markup.lua',
  'server/entity_sets.lua',
  'server/main.lua',
  'server/vault.lua',
  'server/sales.lua',
  'server/stock.lua',
  'server/freight.lua',
  'server/freight_shipments.lua',
  'server/freight_capture.lua',
  'server/placements.lua',
  'server/sets.lua',

  -- Housing integrations (modular)
  'integrations/qs-housing/server/adapter.lua',
  'integrations/qs-housing/server/catalog_sync.lua',
  'integrations/ps-housing/server/adapter.lua',
  'integrations/nolag-properties/server/adapter.lua',
  'integrations/bcs-housing/server/adapter.lua',
  'integrations/rtx-housing/server/adapter.lua',
  'integrations/rxscripts/server/adapter.lua',
  'integrations/brutal-housing/server/adapter.lua',
  'integrations/vms-housing/server/adapter.lua',
  'integrations/rcore-housing/server/adapter.lua',
  'integrations/prp-property/server/adapter.lua',
  'integrations/kartik-properties/server/adapter.lua',

  -- Setup check: housing detection + install verification (console: youtool_setup)
  'server/setup_check.lua',

  -- Tester / diagnostic commands (loaded last so it sees globals).
  -- Disable via Config.TestCommands.enabled = false in config.lua.
  'server/test_commands.lua',
}

-- NUI
ui_page 'html/index.html'

-- Files accessible by NUI and client
files {
  'html/index.html',
  'html/i18n.js',
  'html/notices.js',
  'html/notices.css',
  'html/style.css',
  'html/app.js',
  'html/manager.css',
  'html/manager.js',
  'html/phone.html',
  'html/price_atlas.html',
  'html/pricetag_atlas.html',
  -- Manager-mode assets (top-down map render + per-zone prop renders + data)
  'html/manager_assets/map.webp',
  'html/manager_assets/zones_data.js',
  'html/manager_assets/zone_catalog_data.js',
  'html/manager_assets/zones/*.webp',
  -- Only the data files the client reads. Everything listed here can be downloaded
  -- by any player, so sales, vaults, roles and carts stay server-side.
  'data/catalog.json',
  'data/price_tag_manifest.json',
  'images/*.webp',
  'images/tablet/tablet.svg',
  'images/tablet/screen_mask.svg',
  'images/tablet/youtoollogo.webp',
  'localization/*.lua',          -- read with LoadResourceFile, never run as scripts

  -- Integration configs (loadable by client)
  'integrations/qs-housing/client/config.lua',
  'integrations/ps-housing/client/config.lua',
  'integrations/nolag-properties/client/config.lua',
  'integrations/bcs-housing/client/config.lua',
  'integrations/rtx-housing/client/config.lua',
  'integrations/rxscripts/client/config.lua',
  'integrations/brutal-housing/client/config.lua',
  'integrations/vms-housing/client/config.lua',
}

-- Open files (not encrypted by Tebex escrow). Escrow only ever encrypts .lua:
-- html/js/css, images and data/*.json always ship readable.
escrow_ignore {
  -- Owner settings
  'fxmanifest.lua',
  'config.lua',
  'config/*.lua',
  'integrations/qs-housing/client/config.lua',
  'integrations/ps-housing/client/config.lua',
  'integrations/nolag-properties/client/config.lua',
  'integrations/bcs-housing/client/config.lua',
  'integrations/rtx-housing/client/config.lua',
  'integrations/rxscripts/client/config.lua',
  'integrations/brutal-housing/client/config.lua',
  'integrations/vms-housing/client/config.lua',
  'integrations/rcore-housing/client/config.lua',
  'integrations/prp-property/client/config.lua',
  'integrations/kartik-properties/client/config.lua',
  'localization/*.lua',
  'hooks/*.lua',

  -- Bridges: framework + money, target, and the housing adapters, so owners can
  -- adapt them to a modified or updated script
  'server/framework.lua',
  'client/target_wrapper.lua',
  'integrations/qs-housing/server/adapter.lua',
  'integrations/qs-housing/client/sync.lua',
  'integrations/ps-housing/server/adapter.lua',
  'integrations/ps-housing/client/sync.lua',
  'integrations/nolag-properties/server/adapter.lua',
  'integrations/nolag-properties/client/sync.lua',
  'integrations/bcs-housing/server/adapter.lua',
  'integrations/bcs-housing/client/sync.lua',
  'integrations/rtx-housing/server/adapter.lua',
  'integrations/rtx-housing/client/sync.lua',
  'integrations/rxscripts/server/adapter.lua',
  'integrations/rxscripts/client/sync.lua',
  'integrations/brutal-housing/server/adapter.lua',
  'integrations/brutal-housing/client/sync.lua',
  'integrations/vms-housing/server/adapter.lua',
  'integrations/rcore-housing/server/adapter.lua',
  'integrations/prp-property/server/adapter.lua',
  'integrations/kartik-properties/server/adapter.lua',
  'integrations/vms-housing/client/sync.lua',
  'integrations/qs-housing/server/catalog_sync.lua',

  -- Files owners copy into their housing script
  'integrations/nolag-properties/nolag_install/youtool_catalog.lua',
  'integrations/bcs-housing/bcs_install/youtool_furniture.lua',
  'integrations/rtx-housing/zz_youtool_props.lua',
  'integrations/rxscripts/rxhousing_install/youtool_catalog.lua',
  'integrations/brutal-housing/brutal_install/youtool_catalog.lua',

  -- Admin diagnostics (/youtool_diag, /youtool_testall)
  'server/test_commands.lua',

  -- Install guides
  'integrations/qs-housing/README.md',
  'integrations/ps-housing/README.md',
  'integrations/nolag-properties/README.md',
  'integrations/bcs-housing/README.md',
  'integrations/rtx-housing/README.md',
  'integrations/rxscripts/README.md',
  'integrations/brutal-housing/README.md',
  'integrations/vms-housing/README.md',
  'integrations/rcore-housing/README.md',
  'integrations/prp-property/README.md',
  'integrations/kartik-properties/README.md',
}

dependency '/assetpacks'