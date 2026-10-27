fx_version 'cerulean'
game 'gta5'

description 'fs_ls_park IPL variant loader'
author 'Pleb Masters: Forge Studios'
version '1.4'

shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'

lua54 'yes'

escrow_ignore {
    'config.lua'
}

dependency '/assetpacks'