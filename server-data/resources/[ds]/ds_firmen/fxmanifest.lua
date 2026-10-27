fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ds_firmen'
description 'Firmen in Spielerhand: Gründung (Assistent, Branchen, Sitz Gewerbefläche/Immobilie/Business-Center), Rollen mit feinen Rechten, Personal, Firmenkonto, Lager/Regal, Selbstbedienung, Kasse, Großhandel, Herstellung, Pacht, Finanzjournal, Kunden, Angebote, Aufträge, Rechnungen (ds_billing), Artikel/Lagerjournal/Inventur, Filialen, Einkauf bei Firmen, Fuhrpark, Gastronomie (Kellner/Küche), Logistik (Frachtkisten), Übernahme von Job-Betrieben (LS Customs), Kundenaufträge (NPC) mit Ruf, Kredite, Anteile, Lieferverträge, Lieferkette (Hof, Mühle), Bewertungen, Inbetriebnahme (Vorlagen, Freigabe), Stellenanzeigen und Bewerbungen, Firmenverzeichnis (Handy, Website) – Büro-PC und Tablet'
version '2.9.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'config/rechte.lua',
    'config/namen.lua',
    'config/branchen.lua',
    'config/finanzen.lua',
    'config/betriebe.lua',
    'config/wachstum.lua',
    'shared/validierung.lua',
    'shared/rechte.lua',
    'shared/status.lua',
}

client_scripts {
    'client/tore.lua',
    'client/main.lua',
    'client/nui.lua',
    'client/npc.lua',
    'client/test.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/vorlagen.lua',
    'config/testpunkte.lua',
    'server/framework.lua',
    'server/audit.lua',
    'server/db.lua',
    'server/kern.lua',
    'server/takt.lua',
    'server/finanzen.lua',
    'server/personal.lua',
    'server/lager.lua',
    'server/standorte.lua',
    'server/einkauf.lua',
    'server/produktion.lua',
    'server/gruendung.lua',
    'server/api.lua',
    'server/kunden.lua',
    'server/buchhaltung.lua',
    'server/auftraege.lua',
    'server/betrieb.lua',
    'server/fuhrpark.lua',
    'server/gastro.lua',
    'server/logistik.lua',
    'server/betriebe.lua',
    'server/npc.lua',
    'server/kredite.lua',
    'server/anteile.lua',
    'server/vertraege.lua',
    'server/kette.lua',
    'server/bewertungen.lua',
    'server/stellen.lua',
    'server/wartung.lua',
    'server/inbetriebnahme.lua',
    'server/testmodus.lua',
    'server/tore.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/kontor.js',
    'html/betrieb.js',
    'html/gastro.js',
    'html/wachstum.js',
    'html/kette.js',
    'html/stellen.js',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'ox_target',
    'Renewed-Banking',
}
