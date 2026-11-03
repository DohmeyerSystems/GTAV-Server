--[[
	These custom shells are a collaboration between Quasar Store and SubhaMPro.
	Designed by SubhaMPro (https://subhampro.tebex.io/), integrated and distributed by Quasar Store.
]]

fx_version 'cerulean'

game 'gta5'

lua54 'yes'

version '5.5.49'

name 'qs-housing'
author 'Quasar Store'

ui_page 'web/build/index.html'
-- ui_page 'http://localhost:3005/'

shared_scripts {
	'@ox_lib/init.lua',
	'shared/*.lua',

	'config/main.lua',
	'config/pets.lua',
	'config/furniture.lua',
	'config/assistant.lua',
	'config/agency.lua',

	'locales/locale.lua',
}

client_scripts {
	'qs-matrix/client/kit.lua',
	'client/custom/**',
	'client/*.lua',
	'client/modules/**'
}

server_scripts {
	'@oxmysql/lib/MySQL.lua',

	'config/webhooks.lua',
	'config/fivemanage.lua',

	'server/custom/**/**.lua',

	'server/modules/db/main.lua',
	'server/modules/db/creator.lua',
	'server/modules/db/decorate.lua',
	'server/modules/db/furnitureOrder.lua',
	'server/modules/db/furniture.lua',
	'server/modules/db/furnitureShop.lua',
	'server/modules/db/metakey.lua',
	'server/modules/db/agency.lua',

	'server/*.lua',
	'server/modules/*.lua',
	'qs-matrix/server/kit.lua',
	'qs-matrix/server/api.lua',
	'server/matrix/manifest.lua',
	'server/matrix/host.lua',
	'server/matrix/photos.lua',
	'server/matrix/types/*.lua'
}

ox_libs {
	'table',
	'math'
}

files {
	'web/build/**',
	'web/images/**',
	'web/sounds/**',
	'music/*',

	'locales/**'
}

dependencies {
	'ox_lib',
	'bob74_ipl',
	'screenshot-basic',
	'/gameBuild:3095'
}

data_file 'DLC_ITYP_REQUEST' 'stream/qs_gradient_00.ytyp'

escrow_ignore {
	'config/*.lua',
	'client/custom/**',
	'server/custom/**',
	'server/webhooks',
	'server/modules/metakey.lua',
	'server/modules/smartphone_battery_bridge.lua',
	'music/**',
}

dependency '/assetpacks'