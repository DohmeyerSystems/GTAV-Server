fx_version('cerulean')
game('gta5')

author 'PROMPT STUDIO'
description 'Logistics & Warehouse (+ warehouse script)'
version '1.9.0'
lua54 'yes'
this_is_a_map 'yes'

data_file 'DLC_ITYP_REQUEST' 'stream/interior_02/ytyp/prompt_dlclogistic_int2_props_def.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/anim/prompt_logi_testanim_ytyp.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/htl_trailers3_ramp.ytyp'


files{
	'stream/interior/ydr/prompt_v_ilev_fib_doore_r.ydr',
    'html/leaderboard.html',
    'localization/*.lua',
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/target_wrapper.lua',
    'client/utils.lua',
    'client/client.lua',
    'prompt_logistics_corp_script/dist/client/**/*.lua',
    'client/ui_adapter.lua',
}

server_scripts {
    'server/server.lua',
    'prompt_logistics_corp_script/dist/server/server_events.lua',
    'prompt_logistics_corp_script/dist/server/server_leaderboards.lua',
    'prompt_logistics_corp_script/dist/server/money.lua',
    'prompt_logistics_corp_script/dist/server/keys.lua',
    'prompt_logistics_corp_script/dist/server/validators.lua',
    'prompt_logistics_corp_script/dist/server/server.lua',
    'prompt_logistics_corp_script/dist/server/server_truck_delivery.lua',
    'prompt_logistics_corp_script/dist/server/server_api.lua',
}

server_exports {
    'getBoxCount',
    'getAvailableStock',
    'takeBoxes',
    'addBoxes',
    'getLeaderboard',
    -- API exports (Config.api)
    'isPlayerWorking',
    'getActiveDeliveries',
    'getDoorStates',
    'getStationStates',
    'setDoorState',
    'cancelPlayerJob',
    'setStockCount',
}

client_exports {
    'isWorking',
    'getDeliveryPhase',
}

escrow_ignore {
    'prompt_logistics_corp_script/dist/server/money.lua',
    'prompt_logistics_corp_script/dist/server/keys.lua',
    'prompt_logistics_corp_script/dist/server/validators.lua',
    'prompt_logistics_corp_script/dist/server/server_events.lua',
    'prompt_logistics_corp_script/dist/server/server_leaderboards.lua',
    'prompt_logistics_corp_script/dist/server/server_api.lua',
    'prompt_logistics_corp_script/dist/client/client_leaderboards.lua',
    'prompt_logistics_corp_script/dist/client/client_api.lua',
    'config.lua',
    'client/target_wrapper.lua',
    'client/ui_adapter.lua',
    'setup.html',
    'html/leaderboard.html',
    'localization/*.lua',
    'stream/propstoreplace/*',
    'stream/vanilla/*',
    'stream/exterior/*',
    'stream/interior_02/ydr/unlocked/*',
    'stream/interior_02/ymap/*',
    'stream/interior_02/ytyp/*',
    'stream/interior/ydr/unlocked/*',
    'stream/interior/ymap/*',
    'stream/interior/ytyp/*',
    'stream/**/*.ytd',
    'stream/**/*.ymf'
}

dependency '/assetpacks'


dependency '/assetpacks'