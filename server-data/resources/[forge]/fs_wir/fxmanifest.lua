fx_version 'cerulean'
games {'gta5'}

description 'https://discord.plebmasters.de/'
author 'Pleb Masters: Forge Studios'
version '1.1'

this_is_a_map 'yes'


shared_script 'config.lua' 
client_script 'client.lua'
server_script 'server.lua'
ui_page 'html/index.html' 


files {
    'html/index.html',
    'html/script.js',
    'html/style.css'
}


lua54 'yes'


escrow_ignore {
    'stream/ybn/*',
    'stream/base/*',
  }
dependency '/assetpacks'