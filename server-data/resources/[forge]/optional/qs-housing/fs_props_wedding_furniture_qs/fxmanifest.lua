fx_version 'cerulean'
games { 'gta5' }

description 'https://discord.plebmasters.de/'
author 'Pleb Masters: Forge Studios'
version '1.0'

lua54 'yes'

client_scripts {
    'client.lua'
}

files {
    'images/*.png'
}

-- The prop models themselves live in the streaming resource.
dependency 'fs_props_wedding_furniture'

dependency '/assetpacks'