fx_version 'cerulean'

name 'Polar Express Train'
author 'Prompt Studio'
description 'Train Model that can be used along with prompt_train_script'

use_experimental_fxv2_oal 'yes'
lua54 'yes'
game 'gta5'
version '1.1.0'


-- replace_level_meta 'gta5'

-- This resource is now ADDITIVE: it ships only the polar consist (trains.xml)
-- plus its models + vehicle metas. The shared track network (traintracks.xml +
-- trainsN.dat) now lives in prompt_train_script. No gta5.meta needed — the
-- single-config trains.xml appends to the global train-config pool and the
-- script discovers its index by carriage signature at boot.

files {
	'trains.xml',
}

files {
	'data/**/vehicles.meta',
	'data/**/carvariations.meta',
	'data/**/carcols.meta',
	'data/**/handling.meta',
	'data/**/caraddoncontentunlocks.meta',
	'data/**/dlctext.meta',
}

shared_script '@ox_lib/init.lua'

data_file 'HANDLING_FILE'               'data/**/handling.meta'
data_file 'VEHICLE_METADATA_FILE'       'data/**/vehicles.meta'
data_file 'CARCOLS_FILE'                'data/**/carcols.meta'
data_file 'VEHICLE_VARIATION_FILE'      'data/**/carvariations.meta'
data_file 'CONTENT_UNLOCKING_META_FILE' 'data/**/caraddoncontentunlocks.meta'
data_file 'DLC_TEXT_FILE'           'data/**/dlctext.meta'
data_file 'TRAINCONFIGS_FILE' 'trains.xml'
data_file 'DLC_ITYP_REQUEST' 'stream/prompt_train.ytyp'


escrow_ignore {
    'stream/prompt_shared_train.ytd'
}
dependency '/assetpacks'