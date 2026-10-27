fx_version 'cerulean'
games {  'gta5' }

description 'https://discord.plebmasters.de/'
author 'Pleb Masters: Forge Studios'
version '1.1'

this_is_a_map 'yes'

data_file('DLC_ITYP_REQUEST')('stream/monitor_props/ch_dlc_int_06_ch.ytyp')

escrow_ignore {
    'stream/dt1_10_build3.ydr',
    'stream/*.ytd',
    'stream/*.yft'
  }
dependency '/assetpacks'