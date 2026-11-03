return {
    ['testburger'] = {
        label = 'Test Burger',
        weight = 220,
        degrade = 60,
        client = {
            image = 'burger_chicken.png',
            status = { hunger = 200000 },
            anim = 'eating',
            prop = 'burger',
            usetime = 2500,
            export = 'ox_inventory_examples.testburger'
        },
        server = {
            export = 'ox_inventory_examples.testburger',
            test = 'what an amazingly delicious burger, amirite?'
        },
        buttons = {
            {
                label = 'Lick it',
                action = function(slot)
                    print('You licked the burger')
                end
            },
            {
                label = 'Squeeze it',
                action = function(slot)
                    print('You squeezed the burger :(')
                end
            },
            {
                label = 'What do you call a vegan burger?',
                group = 'Hamburger Puns',
                action = function(slot)
                    print('A misteak.')
                end
            },
            {
                label = 'What do frogs like to eat with their hamburgers?',
                group = 'Hamburger Puns',
                action = function(slot)
                    print('French flies.')
                end
            },
            {
                label = 'Why were the burger and fries running?',
                group = 'Hamburger Puns',
                action = function(slot)
                    print('Because they\'re fast food.')
                end
            }
        },
        consume = 0.3
    },

    ['bandage'] = {
        label = 'Bandage',
        weight = 115,
    },

    ['burger'] = { label = 'Burger', weight = 220 }, -- [ds_alltag] verzehrbar über qbx_consumables (Qualität aus Metadaten)

    ['sprunk'] = {
        label = 'Sprunk',
        weight = 350,
        client = {
            status = { thirst = 200000 },
            anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop = { model = `prop_ld_can_01`, pos = vec3(0.01, 0.01, 0.06), rot = vec3(5.0, 5.0, -180.5) },
            usetime = 2500,
            notification = 'Erfrischend.'
        }
    },

    ['parachute'] = {
        label = 'Parachute',
        weight = 8000,
        stack = false,
        client = {
            anim = { dict = 'clothingshirt', clip = 'try_shirt_positive_d' },
            usetime = 1500
        }
    },

    ['garbage'] = {
        label = 'Garbage',
    },

    ['paperbag'] = {
        label = 'Paper Bag',
        weight = 1,
        stack = false,
        close = false,
        consume = 0
    },

    ['panties'] = {
        label = 'Knickers',
        weight = 10,
        consume = 0,
        client = {
            status = { thirst = -100000, stress = -25000 },
            anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop = { model = `prop_cs_panties_02`, pos = vec3(0.03, 0.0, 0.02), rot = vec3(0.0, -13.5, -1.5) },
            usetime = 2500,
        }
    },

    ['lockpick'] = {
        label = 'Lockpick',
        weight = 160,
    },

    -- Handy (ds_handy): Gerät, Nummer steckt in der SIM-Karte
    ['phone'] = {
        label = 'iFruit 18',
        weight = 190,
        stack = false,
        consume = 0,
        description = 'Smartphone. Ohne SIM-Karte nur Notrufe.',
        client = { export = 'ds_handy.benutzen' },
    },

    ['simkarte'] = {
        label = 'SIM-Karte',
        weight = 2,
        stack = false,
        consume = 0,
        description = 'Benutzen: ins Handy einlegen.',
        client = { export = 'ds_handy.simEinlegen' },
    },

    ['ladekabel'] = {
        label = 'Ladekabel',
        weight = 60,
        description = 'Lädt das Handy im Fahrzeug (Motor an) und zu Hause.',
    },

    ['powerbank'] = {
        label = 'Powerbank',
        weight = 220,
        stack = false,
        consume = 0,
        description = 'Benutzen: Handy anstecken / abstecken.',
        client = { export = 'ds_handy.powerbank' },
    },

    ['mustard'] = {
        label = 'Mustard',
        weight = 500,
        client = {
            status = { hunger = 25000, thirst = 25000 },
            anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop = { model = `prop_food_mustard`, pos = vec3(0.01, 0.0, -0.07), rot = vec3(1.0, 1.0, -1.5) },
            usetime = 2500,
            notification = 'You... drank mustard'
        }
    },

    ['water'] = {
        label = 'Wasser',
        weight = 500,
        client = {
            status = { thirst = 200000 },
            anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop = { model = `prop_ld_flow_bottle`, pos = vec3(0.03, 0.03, 0.02), rot = vec3(0.0, 0.0, -1.5) },
            usetime = 2500,
            cancel = true,
            notification = 'Erfrischend.'
        }
    },

    ['armour'] = {
        label = 'Bulletproof Vest',
        weight = 3000,
        stack = false,
        client = {
            anim = { dict = 'clothingshirt', clip = 'try_shirt_positive_d' },
            usetime = 3500
        }
    },

    ['clothing'] = {
        label = 'Clothing',
        consume = 0,
    },

    ['money'] = {
        label = 'Money',
    },

    ['black_money'] = { label = 'Schwarzgeld', weight = 0, description = 'Markierte Scheine aus Straftaten – müssen gewaschen werden' }, -- [ds_krimi]

    ['id_card'] = {
        label = 'Personalausweis',
    },

    ['driver_license'] = {
        label = 'Führerschein',
    },

    ['weaponlicense'] = {
        label = 'Waffenschein',
    },

    ['lawyerpass'] = {
        label = 'Anwaltsausweis',
    },

    ['radio'] = {
        label = 'Funkgerät',
        weight = 350,
        stack = false,
        allowArmed = true,
        consume = 0,
        description = 'Handfunkgerät. Behördenkanäle 1–10 nur mit Berechtigung, ab Kanal 11 Jedermannfunk. Laden im Fahrzeug.',
        client = {
            export = 'ds_funk.benutzen' -- [ds_funk] statt qbx_radio
        }
    },

    ['frachtkiste'] = {
        label = 'Frachtkiste',
        weight = 1000,
        stack = false,
        close = true,
        consume = 0,
        description = 'Versiegelte Frachtkiste einer Spedition (ds_firmen).',
        server = { export = 'ds_firmen.frachtkiste' }, -- [ds_firmen] Aufbrechen = Inhalt entnehmen
    },

    ['aufzugkarte'] = {
        label = 'Schlüsselkarte',
        weight = 10,
        stack = false,
        close = true,
        description = 'Karte für eine Etage im Aufzug (ds_aufzug). Aufdruck zeigt Gebäude und Etage.',
    },

    ['crew_tablet'] = {
        label = 'Tablet',
        weight = 600,
        stack = false,
        consume = 0,
        description = 'Verschlüsseltes Tablet. Für Mitglieder einer Crew: Mitglieder, Ränge, Gebiete, Kasse und Ansagen.',
        client = {
            export = 'ds_gangs.tablet' -- [ds_gangs] Crew-Tablet
        }
    },

    ['jammer'] = {
        label = 'Radio Jammer',
        weight = 10000,
        allowArmed = true,
        client = {
            event = 'mm_radio:client:usejammer'
        }
    },

    ['radiocell'] = {
        label = 'AAA Cells',
        weight = 1000,
        stack = true,
        allowArmed = true,
        client = {
            event = 'mm_radio:client:recharge'
        }
    },

    ['advancedlockpick'] = {
        label = 'Advanced Lockpick',
        weight = 500,
    },

    ['screwdriverset'] = {
        label = 'Screwdriver Set',
        weight = 500,
    },

    ['electronickit'] = {
        label = 'Electronic Kit',
        weight = 500,
    },

    ['cleaningkit'] = {
        label = 'Cleaning Kit',
        weight = 500,
    },

    ['repairkit'] = {
        label = 'Reparaturkit', weight = 6000,
        description = 'Komplettreparatur: Motor, Karosserie, Dellen, Reifen und alle Verschleißteile (ca. 50 Sekunden)',
        server = { export = 'ds_mechaniker.reparaturkit' },
    },

    ['advancedrepairkit'] = {
        label = 'Advanced Repair Kit',
        weight = 4000,
    },

    ['diamond'] = {
        label = 'Diamant (lose)',
        weight = 1,
        description = 'Geschliffen, ca. 1 Karat – Herkunft besser nicht erwähnen', -- [ds_krimi] Juwelierraub, Ankauf beim Hehler
    },

    ['diamond_ring'] = {
        label = 'Diamantring',
        weight = 10,
        description = 'Gold mit Brillant', -- [ds_krimi] Juwelierraub, Ankauf beim Hehler
    },

    ['rolex'] = {
        label = 'Luxusuhr',
        weight = 150,
        description = 'Edelstahl/Gold, Seriennummer weggefeilt', -- [ds_krimi] Juwelierraub, Ankauf beim Hehler
    },

    ['goldbar'] = {
        label = 'Gold Bar',
        weight = 1500,
    },

    ['goldchain'] = {
        label = 'Goldkette',
        weight = 30,
        description = '585er Gold', -- [ds_krimi] Juwelierraub, Ankauf beim Hehler
    },

    ['10kgoldchain'] = {
        label = '10k Gold Chain',
        weight = 1500,
    },

    ['crack_baggy'] = {
        label = 'Crack Baggy',
        weight = 100,
    },

    ['cokebaggy'] = {
        label = 'Bag of Coke',
        weight = 100,
    },

    ['coke_brick'] = {
        label = 'Coke Brick',
        weight = 2000,
    },

    ['coke_small_brick'] = {
        label = 'Coke Package',
        weight = 1000,
    },

    ['xtcbaggy'] = {
        label = 'Bag of Ecstasy',
        weight = 100,
    },

    ['meth'] = {
        label = 'Methamphetamine',
        weight = 100,
    },

    ['oxy'] = {
        label = 'Oxycodone',
        weight = 100,
    },

    ['weed_ak47'] = {
        label = 'AK47 2g',
        weight = 200,
    },

    ['weed_ak47_seed'] = {
        label = 'AK47 Seed',
        weight = 1,
    },

    ['weed_skunk'] = {
        label = 'Skunk 2g',
        weight = 200,
    },

    ['weed_skunk_seed'] = {
        label = 'Skunk Seed',
        weight = 1,
    },

    ['weed_amnesia'] = {
        label = 'Amnesia 2g',
        weight = 200,
    },

    ['weed_amnesia_seed'] = {
        label = 'Amnesia Seed',
        weight = 1,
    },

    ['weed_og-kush'] = {
        label = 'OGKush 2g',
        weight = 200,
    },

    ['weed_og-kush_seed'] = {
        label = 'OGKush Seed',
        weight = 1,
    },

    ['weed_white-widow'] = {
        label = 'OGKush 2g',
        weight = 200,
    },

    ['weed_white-widow_seed'] = {
        label = 'White Widow Seed',
        weight = 1,
    },

    ['weed_purple-haze'] = {
        label = 'Purple Haze 2g',
        weight = 200,
    },

    ['weed_purple-haze_seed'] = {
        label = 'Purple Haze Seed',
        weight = 1,
    },

    ['weed_brick'] = {
        label = 'Weed Brick',
        weight = 2000,
    },

    ['weed_nutrition'] = {
        label = 'Plant Fertilizer',
        weight = 2000,
    },

    ['joint'] = {
        label = 'Joint',
        weight = 200,
    },

    ['rolling_paper'] = {
        label = 'Rolling Paper',
        weight = 0,
    },

    ['empty_weed_bag'] = {
        label = 'Empty Weed Bag',
        weight = 0,
    },

    ['firstaid'] = {
        label = 'First Aid',
        weight = 2500,
    },

    ['ifaks'] = {
        label = 'Individual First Aid Kit',
        weight = 2500,
    },

    ['painkillers'] = {
        label = 'Painkillers',
        weight = 400,
    },

    ['firework1'] = {
        label = '2Brothers',
        weight = 1000,
    },

    ['firework2'] = {
        label = 'Poppelers',
        weight = 1000,
    },

    ['firework3'] = {
        label = 'WipeOut',
        weight = 1000,
    },

    ['firework4'] = {
        label = 'Weeping Willow',
        weight = 1000,
    },

    ['steel'] = {
        label = 'Steel',
        weight = 100,
    },

    ['rubber'] = {
        label = 'Rubber',
        weight = 100,
    },

    ['metalscrap'] = {
        label = 'Metal Scrap',
        weight = 100,
    },

    ['iron'] = {
        label = 'Iron',
        weight = 100,
    },

    ['copper'] = {
        label = 'Copper',
        weight = 100,
    },

    ['aluminum'] = {
        label = 'Aluminium',
        weight = 100,
    },

    ['plastic'] = {
        label = 'Plastic',
        weight = 100,
    },

    ['glass'] = {
        label = 'Glass',
        weight = 100,
    },

    ['gatecrack'] = {
        label = 'Gatecrack',
        weight = 1000,
    },

    ['cryptostick'] = {
        label = 'Crypto Stick',
        weight = 100,
    },

    ['trojan_usb'] = {
        label = 'Trojan USB',
        weight = 100,
    },

    ['toaster'] = {
        label = 'Toaster',
        weight = 5000,
    },

    ['small_tv'] = {
        label = 'Small TV',
        weight = 100,
    },

    ['security_card_01'] = {
        label = 'Security Card A',
        weight = 100,
    },

    ['security_card_02'] = {
        label = 'Security Card B',
        weight = 100,
    },

    ['drill'] = {
        label = 'Drill',
        weight = 5000,
    },

    ['thermite'] = {
        label = 'Thermite',
        weight = 1000,
    },

    ['diving_gear'] = {
        label = 'Diving Gear',
        weight = 30000,
    },

    ['diving_fill'] = {
        label = 'Diving Tube',
        weight = 3000,
    },

    ['antipatharia_coral'] = {
        label = 'Antipatharia',
        weight = 1000,
    },

    ['dendrogyra_coral'] = {
        label = 'Dendrogyra',
        weight = 1000,
    },

    ['jerry_can'] = {
        label = 'Jerrycan',
        weight = 3000,
    },

    ['nitrous'] = {
        label = 'Nitrous',
        weight = 1000,
    },

    ['wine'] = {
        label = 'Wein',
        weight = 500,
    },

    ['grape'] = {
        label = 'Grape',
        weight = 10,
    },

    ['grapejuice'] = {
        label = 'Traubensaft',
        weight = 200,
    },

    ['coffee'] = {
        label = 'Kaffee',
        weight = 200,
    },

    ['vodka'] = {
        label = 'Wodka',
        weight = 500,
    },

    ['whiskey'] = {
        label = 'Whiskey',
        weight = 200,
    },

    ['beer'] = {
        label = 'Bier',
        weight = 200,
    },

    ['sandwich'] = {
        label = 'Belegtes Brötchen',
        weight = 200,
    },

    ['walking_stick'] = {
        label = 'Walking Stick',
        weight = 1000,
    },

    ['lighter'] = {
        label = 'Lighter',
        weight = 200,
    },

    ['binoculars'] = {
        label = 'Binoculars',
        weight = 800,
    },

    ['stickynote'] = {
        label = 'Sticky Note',
        weight = 0,
    },

    ['empty_evidence_bag'] = {
        label = 'Empty Evidence Bag',
        weight = 200,
    },

    ['filled_evidence_bag'] = {
        label = 'Filled Evidence Bag',
        weight = 200,
    },

    ['harness'] = {
        label = 'Harness',
        weight = 200,
    },

    ['handcuffs'] = {
        label = 'Handcuffs',
        weight = 200,
    },

    -- [ds_vehiclekeys] Fahrzeugschlüssel, metadata.plate = Kennzeichen
    ['fahrzeugschluessel'] = {
        label = 'Fahrzeugschlüssel',
        weight = 50,
        stack = false,
        close = true,
        description = 'Schlüssel für ein Fahrzeug',
    },

    -- [ds_mechaniker] Ersatzteile (Großhandel), Werkzeug und Notfall-Kit
    ['motoroel'] = { label = 'Motoröl (5 L)', weight = 4500, description = 'Für einen Ölwechsel' },
    ['kuehlerteile'] = { label = 'Kühler & Kühlmittel', weight = 5000, description = 'Kühler, Schläuche und Kühlmittel' },
    ['bremsbelaege'] = { label = 'Bremsbeläge & -scheiben', weight = 6000, description = 'Satz für eine Achse' },
    ['reifen'] = { label = 'Reifen', weight = 9000, description = 'Ein Reifen inkl. Montage-Material' },
    ['getriebeteile'] = { label = 'Kupplungs- & Getriebesatz', weight = 12000, description = 'Kupplung, Lager, Dichtungen' },
    ['motorteile'] = { label = 'Motor-Ersatzteile', weight = 8000, description = 'Kolben, Dichtungen, Zündkerzen, Riemen' },
    ['karosserieteile'] = { label = 'Karosserieteile', weight = 10000, description = 'Bleche, Stoßfänger, Scheiben, Lack' },
    ['werkzeugkasten'] = { label = 'Werkzeugkasten', weight = 7000, stack = false, description = 'Werkzeug für Reparaturen (Mechaniker)' },
    ['autoscheibe'] = { label = 'Autoscheibe', weight = 8000, description = 'Seiten-, Front- oder Heckscheibe inkl. Scheibenkleber' },
    ['autoshampoo'] = { label = 'Autoshampoo & Schwamm', weight = 800, description = 'Für eine Fahrzeugwäsche – am Fahrzeug [Alt] → Fahrzeug waschen' },
    ['autobatterie'] = { label = 'Autobatterie (12 V)', weight = 15000, description = 'Starterbatterie – Einbau in der Werkstatt (Werkzeugkasten)' },
    -- [ds_rucksack] Rucksäcke: Benutzen/Rechtsklick öffnet, öffnet sich beim Inventar automatisch mit (Inhalt: ds_rucksack/config.lua)
    ['rucksack_klein'] = { label = 'Daypack (20 L)', weight = 400, stack = false, close = false, consume = 0, description = 'Kleiner Rucksack: 10 Fächer, bis 10 kg', server = { export = 'ds_rucksack.benutzen' } },
    ['rucksack_mittel'] = { label = 'Rucksack (35 L)', weight = 900, stack = false, close = false, consume = 0, description = 'Rucksack: 20 Fächer, bis 20 kg', server = { export = 'ds_rucksack.benutzen' } },
    ['rucksack_gross'] = { label = 'Trekkingrucksack (65 L)', weight = 1800, stack = false, close = false, consume = 0, description = 'Großer Trekkingrucksack: 30 Fächer, bis 35 kg', server = { export = 'ds_rucksack.benutzen' } },

    ['starthilfekabel'] = { label = 'Starthilfekabel', weight = 1500, stack = false, description = 'Bei leerer Batterie: Haube auf, zweites Auto mit laufendem Motor daneben, [Alt] → Starthilfe' },
    ['diagnosegeraet'] = { label = 'OBD-Diagnosegerät', weight = 900, stack = false, description = 'Wird ans Fahrzeug angeschlossen und liest den Zustand aus (Werkstatt-Tablet)' },
    ['notfallkit'] = {
        label = 'Pannen-Notfallset', weight = 3000,
        description = 'Notreparatur: macht ein liegengebliebenes Fahrzeug fahrbereit bis zur Werkstatt',
        server = { export = 'ds_mechaniker.notfallkit' },
    },

    -- [ds] Lebensmittel und Getränke (verzehrbar über qbx_consumables)
    ['brezel'] = { label = 'Brezel', weight = 120 },
    ['kaesetoast'] = { label = 'Käsetoast', weight = 180 },
    ['hotdog'] = { label = 'Hotdog', weight = 200 },
    ['doener'] = { label = 'Döner', weight = 450 },
    ['pommes'] = { label = 'Pommes', weight = 250 },
    ['donut'] = { label = 'Donut', weight = 90 },
    ['schokoriegel'] = { label = 'Schokoriegel', weight = 60 },
    ['ecola'] = { label = 'eCola', weight = 350 },
    ['orangensaft'] = { label = 'Orangensaft', weight = 500 },
    ['energydrink'] = { label = 'Energy-Drink', weight = 300 },

    -- [ds_firmen] Zutaten und Rohstoffe (Großhandel, Herstellung in Firmen)
    ['broetchen'] = { label = 'Brötchen', weight = 60, description = 'Zutat (Imbiss, Café) – backt die Bäckerei' },
    ['hackfleisch'] = { label = 'Rinderhack (Patty)', weight = 150, description = 'Zutat für Burger und Döner' },
    ['salat'] = { label = 'Salat', weight = 100, description = 'Zutat' },
    ['tomate'] = { label = 'Tomate', weight = 100, description = 'Zutat' },
    ['kaese'] = { label = 'Käsescheibe', weight = 30, description = 'Zutat' },
    ['kartoffeln'] = { label = 'Kartoffeln', weight = 250, description = 'Zutat für Pommes' },
    ['frittieroel'] = { label = 'Frittieröl', weight = 1000, description = 'Zutat für Pommes' },
    ['wuerstchen'] = { label = 'Würstchen', weight = 60, description = 'Zutat für Hotdogs' },
    ['kaffeebohnen'] = { label = 'Kaffeebohnen', weight = 250, description = 'Zutat für Kaffee' },
    ['milch'] = { label = 'Milch', weight = 1000, description = 'Zutat' },
    ['mehl'] = { label = 'Mehl', weight = 1000, description = 'Zutat zum Backen' },
    ['zucker'] = { label = 'Zucker', weight = 1000, description = 'Zutat zum Backen' },
    ['hopfen'] = { label = 'Hopfen', weight = 500, description = 'Rohstoff zum Bierbrauen' },
    ['malz'] = { label = 'Malz', weight = 1000, description = 'Rohstoff zum Bierbrauen' },
    ['trauben'] = { label = 'Weintrauben', weight = 500, description = 'Rohstoff für Wein und Traubensaft' },
    -- [ds_firmen Phase 8] Lieferkette: Hof und Mühle
    ['getreide'] = { label = 'Getreide', weight = 500, description = 'Rohstoff: wird in der Mühle zu Mehl und Malz' },
    ['saatgut'] = { label = 'Saatgut', weight = 1000, description = 'Für den Hof: Getreide, Hopfen, Reben, Gemüse anbauen' },
    ['tierfutter'] = { label = 'Tierfutter', weight = 2000, description = 'Für den Hof: Kühe und Hühner füttern' },
    ['bierfass'] = { label = 'Bierfass (30 L)', weight = 35000, stack = false, description = 'Zum Zapfen bzw. Abfüllen (20 Flaschen)' },

    -- [ds_alltag] Kochen: Zutaten (24/7) und selbst gekochte Gerichte (Qualität 1–3 Sterne in den Metadaten)
    ['ei'] = { label = 'Ei', weight = 60, description = 'Zutat' },
    ['nudeln'] = { label = 'Spaghetti (500 g)', weight = 500, description = 'Zutat' },
    ['reis'] = { label = 'Reis (500 g)', weight = 500, description = 'Zutat' },
    ['haehnchen'] = { label = 'Hähnchenbrust', weight = 300, description = 'Zutat – roh, nicht essen' },
    ['zwiebel'] = { label = 'Zwiebel', weight = 100, description = 'Zutat' },
    ['paprika'] = { label = 'Paprika', weight = 150, description = 'Zutat' },
    ['speck'] = { label = 'Speckwürfel', weight = 150, description = 'Zutat' },
    ['butter'] = { label = 'Butter', weight = 250, description = 'Zutat' },
    ['steak'] = { label = 'Rindersteak', weight = 300, description = 'Zutat – roh, zum Braten oder Grillen' },
    ['ruehrei'] = { label = 'Rührei mit Speck', weight = 300 },
    ['pfannkuchen'] = { label = 'Pfannkuchen', weight = 300 },
    ['spaghetti_bolognese'] = { label = 'Spaghetti Bolognese', weight = 550 },
    ['bratkartoffeln'] = { label = 'Bratkartoffeln', weight = 450 },
    ['haehnchen_reis'] = { label = 'Hähnchen mit Reis', weight = 550 },
    ['steak_gegrillt'] = { label = 'Steak mit Ofenkartoffel', weight = 500 },
    ['verkohltes_essen'] = { label = 'Verkohltes Essen', weight = 300, description = 'Angebrannt. Essbar – aber nicht gut.' },

    -- [ds_krimi] Drogen und Werkzeug
    ['cannabis_samen'] = { label = 'Cannabis-Samen', weight = 2, description = 'Draußen einpflanzen (Benutzen) – braucht Wasser', client = { export = 'ds_krimi.samen' } },
    ['cannabis_knospe'] = { label = 'Cannabis-Blüten (1 g)', weight = 1 },
    ['gras_tuete'] = { label = 'Gras (5 g, abgepackt)', weight = 6 },
    ['koks_ziegel'] = { label = 'Kokain-Ziegel (1 kg)', weight = 1100 },
    ['koks_tuete'] = { label = 'Kokain (1 g, abgepackt)', weight = 2 },
    ['backpulver'] = { label = 'Backpulver', weight = 100, description = 'Haushalt … oder Streckmittel' },
    ['tuetchen'] = { label = 'Druckverschlusstütchen', weight = 1 },
    ['feinwaage'] = { label = 'Feinwaage', weight = 300, description = 'Benutzen: Drogen abpacken', client = { export = 'ds_krimi.feinwaage' } },
    ['duenger'] = { label = 'Pflanzendünger', weight = 500 },
    ['bohrer'] = { label = 'Akku-Bohrmaschine', weight = 2500 },
    ['hackgeraet'] = { label = 'Laptop mit Hacking-Tool', weight = 2200 },

    -- [ds_gangs] Graffiti
    ['spraydose'] = { label = 'Spraydose', weight = 400, description = 'Benutzen: Gang-Tag an eine Wand sprühen', client = { export = 'ds_gangs.spruehen' } },
    ['graffiti_entferner'] = { label = 'Graffiti-Entferner', weight = 900, description = 'Lösungsmittel – entfernt ein Graffiti (am Tag: Target-Auge)' },

    -- [ds_koerper] Kleidung als Item und Medizin (Behandlung in der Körper-Ansicht, F3)
    ['kleidungsstueck'] = { label = 'Kleidungsstück', weight = 400, stack = false, close = true, server = { export = 'ds_koerper.kleidung' } },
    ['pflaster'] = { label = 'Pflaster', weight = 10, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Kleine Schnittwunden' },
    ['verband'] = { label = 'Verband', weight = 80, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Blutungen stoppen, Wunden abdecken' },
    ['kuehlpack'] = { label = 'Kühlpack', weight = 150, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Gegen Prellungen' },
    ['brandsalbe'] = { label = 'Brandsalbe', weight = 60, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Leichte Verbrennungen' },
    ['schmerzmittel'] = { label = 'Schmerzmittel', weight = 20, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Lindert Schmerzen für einige Minuten' },
    ['medikit'] = { label = 'Erste-Hilfe-Set', weight = 900, close = true, client = { export = 'ds_koerper.oeffnen' }, description = 'Heilt ein wenig und versorgt leichte Verletzungen' },
    ['schiene'] = { label = 'Schiene', weight = 300, close = true, description = 'Provisorische Ruhigstellung (Personal)' },
    ['infusion'] = { label = 'Infusion', weight = 600, close = true, description = 'Volumenersatz bei Blutverlust (Personal)' },
    ['nahtset'] = { label = 'Nahtset', weight = 200, close = true, description = 'Wundnaht und OP (Arzt)' },
    ['gips'] = { label = 'Gips', weight = 800, close = true, description = 'Bruchversorgung im Krankenhaus (Arzt)' },
    -- [ds] Notfallversorgung (ds_medical)
    ['defibrillator'] = { label = 'Defibrillator (AED)', weight = 2500, stack = false, close = true, description = 'Rhythmusanalyse und Schock bei Kammerflimmern (Rettungsdienst). Wirkt auch aus dem abgestellten Notfallrucksack.' },
    ['adrenalin'] = { label = 'Adrenalin 1 mg', weight = 30, close = true, description = 'Reanimation: alle 3–5 Minuten bei Herz-Kreislauf-Stillstand (Rettungsdienst)' },
    ['leichensack'] = { label = 'Leichensack', weight = 1500, close = true, description = 'Nach erfolgloser Reanimation: Tod feststellen (Rettungsdienst)' },
    ['notfallrucksack'] = {
        label = 'Notfallrucksack', weight = 2200, stack = false, close = false, consume = 0,
        description = 'Rettungsdienst: 20 Fächer, bis 15 kg. Abgestellt neben dem Patienten nutzt du das Material direkt daraus.',
        server = { export = 'ds_rucksack.benutzen' },
        buttons = { { label = 'Abstellen', action = function(slot) exports.ds_medical:RucksackAbstellen(slot) end } },
    },
    ['rollstuhl'] = { label = 'Rollstuhl (gefaltet)', weight = 14000, stack = false, close = true, client = { export = 'ds_medical.rollstuhl' }, description = 'Aufstellen, hinsetzen oder jemanden schieben' },
    -- [ds] Fleeca Bank (ds_bank): Karte und PIN-Brief tragen ihre Daten in den Metadaten
    ['bankkarte'] = { label = 'Bankkarte', weight = 5, stack = false, close = true, description = 'Fleeca-Karte – mit PIN am Geldautomaten und Bankschalter. Kartenzahlung in Läden nur mit Karte.' },
    ['bankbrief'] = { label = 'Brief der Fleeca Bank', weight = 10, stack = false, close = true, client = { export = 'ds_bank.brief' }, description = 'Kontonummer und PIN – sicher aufbewahren!' },
    ['blutkonserve'] = { label = 'Blutkonserve', weight = 550, stack = true, close = true, description = 'Erythrozytenkonzentrat (ca. 300 ml). Blutgruppe auf dem Etikett – vor der Gabe Bedside-Test!' },
    ['bedsidetest'] = { label = 'Bedside-Test (AB0)', weight = 20, close = true, description = 'Testkarte zur Bestimmung der Blutgruppe am Patienten' },
    ['narkosemittel'] = { label = 'Narkosemittel', weight = 60, close = true, description = 'Für Operationen an wachen Patienten (Arzt)' },
    ['ultraschallgeraet'] = { label = 'Ultraschallgerät (tragbar)', weight = 1800, stack = false, close = true, description = 'eFAST-Untersuchung am Einsatzort (Notarzt)' },
    ['trage'] = { label = 'Trage (zusammengeklappt)', weight = 18000, stack = false, close = true, client = { export = 'ds_medical.trage' }, description = 'Aufstellen und Patienten fahren' },
    -- [ds_immobilien] Hausschlüssel (Metadaten: Objekt, Schlossversion), Rammbock der Polizei, gestohlene Möbel (Ankauf beim Hehler, ds_krimi)
    ['hausschluessel'] = { label = 'Hausschlüssel', weight = 30, stack = false, close = true, description = 'Öffnet die Tür, deren Adresse am Anhänger steht – bis das Schloss getauscht wird' },
    ['rammbock'] = { label = 'Rammbock', weight = 12000, stack = false, close = true, description = 'Türöffnung bei Durchsuchungen (Polizei)' },
    ['diebesgut_klein'] = { label = 'Kleines Diebesgut', weight = 2000, stack = true, close = true, description = 'Abgebaute Einrichtung – kauft nur ein Hehler' },
    ['diebesgut_mittel'] = { label = 'Diebesgut', weight = 8000, stack = true, close = true, description = 'Abgebaute Einrichtung – kauft nur ein Hehler' },
    ['haustierfutter'] = { label = 'Haustierfutter', weight = 400, stack = true, close = true, description = 'Eine Dose für Hund, Katze, Kaninchen oder Schwein – am Tier füttern' },
    ['diebesgut_gross'] = { label = 'Großes Diebesgut', weight = 20000, stack = true, close = true, description = 'Wertvolle Einrichtung – kauft nur ein Hehler' },
}
