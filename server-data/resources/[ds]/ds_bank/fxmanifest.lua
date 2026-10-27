fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_bank'
description 'Bank-Oberfläche (Glass & Motion) für Renewed-Banking: Bankschalter und Geldautomaten'
version '1.1.0'

shared_script '@ox_lib/init.lua'
client_script 'client.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'Renewed-Banking',
}
