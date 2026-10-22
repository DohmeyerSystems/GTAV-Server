fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_rucksack'
description 'Rucksäcke in drei Größen: eigenes Fach-Inventar, öffnet sich mit dem Inventar, auch aus Kofferraum/Ablage öffnbar, Rucksack auf dem Rücken'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'
server_script 'server.lua'

dependencies {
    'ox_lib',
    'ox_inventory',
}
