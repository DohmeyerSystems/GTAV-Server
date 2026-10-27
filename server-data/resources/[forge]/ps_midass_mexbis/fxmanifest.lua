fx_version 'cerulean'
games {'gta5'}

description 'https://discord.plebmasters.de/'
author 'Pleb Masters: Forge Studios'
version '1.4'

this_is_a_map 'yes'

data_file 'AUDIO_GAMEDATA' 'audio/ps_mexikaner_bistro_game.dat'
data_file 'AUDIO_GAMEDATA' 'audio/fs_mexikaner_game.dat'

files {
    'audio/*.dat151.rel',
}

escrow_ignore {
    'stream/ybn/*',
    'stream/base/*',
  }
dependency '/assetpacks'