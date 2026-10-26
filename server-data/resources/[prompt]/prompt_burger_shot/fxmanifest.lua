fx_version 'bodacious'
game 'gta5'
this_is_a_map 'yes'
author 'Prompt Mods Studio'
version '1.0.5'

files {
    'marlon_bs_main.xml'
}

data_file 'TIMECYCLEMOD_FILE' 'marlon_bs_main.xml'

escrow_ignore {
    -- timecycle + manifest + compatibility replacements (must be readable to copy)
    'marlon_bs_main.xml',
    'compatibility/**',
    'stream/_manifest.ymf',

    -- every non-model asset type, anywhere under stream
    'stream/**/*.ymap',
    'stream/**/*.ybn',
    'stream/**/*.ytyp',
    'stream/**/*.ytd',
    'stream/**/*.ydd',
    'stream/**/*.yft',
    'stream/**/*.ymf',
    'stream/**/*.ymt',
    'stream/**/*.ycd',
    'stream/**/*.xml',

    -- location folders are fully open (delete a folder to remove that location)
    'stream/beach/**',
    'stream/chumash/**',
    'stream/ghetto/**',
    'stream/highway/**',
    'stream/vinewood/**',

    -- shared assets: only the .ydr models outside unlocked/ stay escrowed
    'stream/base(do not delete)/unlocked/**',
}

dependency '/assetpacks'