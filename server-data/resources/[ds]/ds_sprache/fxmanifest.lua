fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_sprache'
description 'Sprache in der Nähe (auf pma-voice): gedämpft aus geschlossenen Autos und Gebäuden, Megafon in Einsatzfahrzeugen, Bühnen-Mikrofone (/buehne), stumm bei Bewusstlosigkeit und unter Wasser, Knebel.'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/hoeren.lua',
    'client/kreis.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'pma-voice',
}
