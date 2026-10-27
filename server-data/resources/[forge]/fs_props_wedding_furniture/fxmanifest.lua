fx_version 'cerulean'
games {'gta5'}

description 'https://discord.plebmasters.de/'
author 'Pleb Masters: Forge Studios'
version '1.0'

this_is_a_map 'yes'

-- Registers the prop archetypes so the models can be spawned by script
-- (housing scripts, CreateObject) and not only placed from a ymap.
data_file 'DLC_ITYP_REQUEST' 'stream/ytyp/fs_nora_weddingpack_furniture.ytyp'

dependency '/assetpacks'