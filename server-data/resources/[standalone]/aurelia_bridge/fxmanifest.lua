fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'aurelia_bridge'
author 'Aurelia-Life'
description 'Brücke zwischen dem Aurelia-Life x SystemBOT (Discord) und dem Server: Kick, Bann (Qbox-Tabelle bans), Whitelist (ds_whitelist), Ankündigungen (ds_admin)'
version '2.1.0'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config.lua',
    'server.lua',
}

dependencies {
    'oxmysql',
}
