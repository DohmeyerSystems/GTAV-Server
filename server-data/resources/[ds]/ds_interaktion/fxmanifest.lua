fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_interaktion'
description 'Umgebung: Geldautomaten, Bankschalter, Getränkeautomaten, Hinsetzen auf Bänke und Stühle – per [E] und ox_target'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_script 'client.lua'

dependencies {
    'ox_lib',
    'ox_target',
}
