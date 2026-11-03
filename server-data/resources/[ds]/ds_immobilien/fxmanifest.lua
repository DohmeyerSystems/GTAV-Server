fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_immobilien'
description 'Immobilien: Häuser, Wohnungen, Penthäuser, Garagen – Kauf/Miete, Makler, Schlüssel, Nebenkosten, Einbruch, Möbel & Bilder, Grundstücksgrenze, Tore'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/quasar_texte.lua',
    'shared/quasar_katalog.lua',
    'shared/quasar.lua',
    'shared/grenze.lua',
}

client_scripts {
    'client/main.lua',
    'client/moebel.lua',
    'client/ausstattung.lua',
    'client/grundstueck.lua',
    'client/verwaltung.lua',
    'client/schilder.lua',
    'client/upgrades.lua',
    'client/einbruch.lua',
    'client/alltag.lua',
    'client/haustiere.lua',
    'client/agentur.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/verwaltung.lua',
    'server/upgrades.lua',
    'server/einbruch.lua',
    'server/alltag.lua',
    'server/haustiere.lua',
    'server/agentur.lua',
    'server/grundstueck.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/bild.html',
    'html/moebel/*.png',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
}
