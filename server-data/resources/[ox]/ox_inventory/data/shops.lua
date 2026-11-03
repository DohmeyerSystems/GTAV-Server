local shops = {
	General = {
		name = 'Shop',
		blip = {
			id = 59, colour = 69, scale = 0.8
		}, inventory = {
			-- [ds] Supermarkt-Sortiment, Preise wie im echten Leben (Kartenzahlung möglich)
			{ name = 'water', price = 1 },
			{ name = 'sprunk', price = 2 },
			{ name = 'ecola', price = 2 },
			{ name = 'orangensaft', price = 3 },
			{ name = 'energydrink', price = 2 },
			{ name = 'coffee', price = 2 },
			{ name = 'sandwich', price = 4 },
			{ name = 'brezel', price = 1 },
			{ name = 'kaesetoast', price = 3 },
			{ name = 'donut', price = 2 },
			{ name = 'schokoriegel', price = 1 },
			{ name = 'beer', price = 2 },
			-- [ds_alltag] Zutaten zum Kochen
			{ name = 'ei', price = 1 }, { name = 'milch', price = 3 }, { name = 'butter', price = 4 }, { name = 'mehl', price = 3 }, { name = 'zucker', price = 3 },
			{ name = 'nudeln', price = 2 }, { name = 'reis', price = 3 }, { name = 'kartoffeln', price = 3 }, { name = 'zwiebel', price = 1 },
			{ name = 'tomate', price = 1 }, { name = 'paprika', price = 2 }, { name = 'salat', price = 2 }, { name = 'kaese', price = 1 },
			{ name = 'broetchen', price = 1 }, { name = 'hackfleisch', price = 4 }, { name = 'haehnchen', price = 6 }, { name = 'speck', price = 3 },
			{ name = 'wuerstchen', price = 1 }, { name = 'steak', price = 12 },
			{ name = 'backpulver', price = 2 }, { name = 'tuetchen', price = 1 }, -- [ds_krimi] Haushalt
			{ name = 'haustierfutter', price = 3 }, -- [ds_immobilien] Haustiere
			{ name = 'pflaster', price = 3 }, -- [ds_koerper] Erste Hilfe
			{ name = 'verband', price = 6 },
			{ name = 'kuehlpack', price = 4 },
			{ name = 'schmerzmittel', price = 8 },
			{ name = 'brandsalbe', price = 9 },
			{ name = 'medikit', price = 45 },
			{ name = 'notfallkit', price = 450 }, -- [ds_mechaniker]
			{ name = 'autoshampoo', price = 8 },
			{ name = 'starthilfekabel', price = 25 },
			{ name = 'rucksack_klein', price = 45 }, -- [ds_rucksack]
			{ name = 'rucksack_mittel', price = 95 },
		}, locations = {
			vec3(25.7, -1347.3, 29.49),
			vec3(-3038.71, 585.9, 7.9),
			vec3(-3241.47, 1001.14, 12.83),
			vec3(1728.66, 6414.16, 35.03),
			vec3(1697.99, 4924.4, 42.06),
			vec3(1961.48, 3739.96, 32.34),
			vec3(547.79, 2671.79, 42.15),
			vec3(2679.25, 3280.12, 55.24),
			vec3(2557.94, 382.05, 108.62),
			vec3(373.55, 325.56, 103.56),
		}, targets = {
			-- [ds] Verkäufer hinter der Theke: ansprechen mit [E] oder Alt-Taste (Positionen ingame prüfen)
			{ ped = `mp_m_shopkeep_01`, loc = vec3(24.47, -1346.62, 28.5), heading = 271.66, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(-3039.54, 584.38, 6.91), heading = 17.27, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(-3242.97, 1000.01, 11.83), heading = 357.57, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1728.07, 6415.63, 34.04), heading = 242.95, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1697.6, 4922.9, 41.06), heading = 322.0, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1959.82, 3740.48, 31.34), heading = 301.57, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(549.13, 2670.85, 41.16), heading = 99.39, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(2677.47, 3279.76, 54.24), heading = 335.08, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(2556.66, 380.84, 107.62), heading = 356.67, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(372.66, 326.98, 102.57), heading = 253.73, distance = 3.0 },
		}
	},

	Liquor = {
		name = 'Liquor Store',
		blip = {
			id = 93, colour = 69, scale = 0.8
		}, inventory = {
			-- [ds] Getränkemarkt
			{ name = 'water', price = 1 },
			{ name = 'sprunk', price = 2 },
			{ name = 'ecola', price = 2 },
			{ name = 'orangensaft', price = 3 },
			{ name = 'grapejuice', price = 3 },
			{ name = 'beer', price = 2 },
			{ name = 'wine', price = 9 },
			{ name = 'vodka', price = 15 },
			{ name = 'whiskey', price = 25 },
			{ name = 'schokoriegel', price = 1 },
		}, locations = {
			vec3(1135.808, -982.281, 46.415),
			vec3(-1222.915, -906.983, 12.326),
			vec3(-1487.553, -379.107, 40.163),
			vec3(-2968.243, 390.910, 15.043),
			vec3(1166.024, 2708.930, 38.157),
			vec3(1392.562, 3604.684, 34.980),
			vec3(-1393.409, -606.624, 30.319)
		}, targets = {
			-- [ds] Verkäufer hinter der Theke: ansprechen mit [E] oder Alt-Taste (Positionen ingame prüfen)
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1134.2, -983.26, 45.41), heading = 277.24, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(-1221.58, -908.15, 11.33), heading = 35.49, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(-1486.59, -377.68, 39.16), heading = 139.51, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(-2966.39, 391.42, 14.04), heading = 87.48, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1165.32, 2710.79, 37.15), heading = 176.18, distance = 3.0 },
			{ ped = `mp_m_shopkeep_01`, loc = vec3(1392.6, 3606.4, 33.98), heading = 200.0, distance = 3.0 },
		}
	},

	YouTool = {
		name = 'YouTool',
		blip = {
			id = 402, colour = 69, scale = 0.8
		}, inventory = {
			{ name = 'autobatterie', price = 180 }, -- [ds_mechaniker] Einbau durch die Werkstatt
			{ name = 'starthilfekabel', price = 25 },
			{ name = 'lockpick', price = 10 },
			{ name = 'duenger', price = 12 }, -- [ds_krimi] (legal erhältlich)
			{ name = 'feinwaage', price = 35 },
			{ name = 'bohrer', price = 220 },
			{ name = 'spraydose', price = 9 }, -- [ds_gangs]
			{ name = 'graffiti_entferner', price = 22 },
			{ name = 'rucksack_klein', price = 45 }, -- [ds_rucksack]
			{ name = 'rucksack_mittel', price = 95 },
			{ name = 'rucksack_gross', price = 180 },
			{ name = 'crew_tablet', price = 450 }, -- [ds_gangs] Crew-Tablet (nur mit Gang nutzbar)
			{ name = 'radio', price = 150 }, -- [ds_funk] Funkgerät (Jedermannfunk ab Kanal 11; Kanäle 1–10 nur Behörden)
		}, locations = {
			vec3(2748.0, 3473.0, 55.67),
			vec3(342.99, -1298.26, 32.51)
		}, targets = {
			-- [ds] Verkäufer hinter der Theke: ansprechen mit [E] oder Alt-Taste (Positionen ingame prüfen)
			{ ped = `s_m_m_autoshop_01`, loc = vec3(2747.71, 3472.85, 54.67), heading = 255.08, distance = 3.0 },
		}
	},

	Ammunation = {
		name = 'Ammunation',
		blip = {
			id = 110, colour = 69, scale = 0.8
		}, inventory = {
			{ name = 'ammo-9', price = 5, },
			{ name = 'WEAPON_KNIFE', price = 200 },
			{ name = 'WEAPON_BAT', price = 100 },
			{ name = 'rucksack_mittel', price = 95 }, -- [ds_rucksack] Outdoor
			{ name = 'rucksack_gross', price = 180 },
			{ name = 'WEAPON_PISTOL', price = 1000, metadata = { registered = true }, license = 'weapon' }
		}, locations = {
			vec3(-662.180, -934.961, 21.829),
			vec3(810.25, -2157.60, 29.62),
			vec3(1693.44, 3760.16, 34.71),
			vec3(-330.24, 6083.88, 31.45),
			vec3(252.63, -50.00, 69.94),
			vec3(22.56, -1109.89, 29.80),
			vec3(2567.69, 294.38, 108.73),
			vec3(-1117.58, 2698.61, 18.55),
			vec3(842.44, -1033.42, 28.19)
		}, targets = {
			-- [ds] Verkäufer hinter der Theke: ansprechen mit [E] oder Alt-Taste (Positionen ingame prüfen)
			{ ped = `s_m_y_ammucity_01`, loc = vec3(-661.96, -933.53, 20.83), heading = 177.05, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(809.68, -2159.13, 28.62), heading = 1.43, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(1692.67, 3761.38, 33.71), heading = 227.65, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(-331.23, 6085.37, 30.45), heading = 228.02, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(253.63, -51.02, 68.94), heading = 72.91, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(23.0, -1105.67, 28.8), heading = 162.91, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(2567.48, 292.59, 107.73), heading = 349.68, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(-1118.59, 2700.05, 17.55), heading = 221.89, distance = 3.0 },
			{ ped = `s_m_y_ammucity_01`, loc = vec3(841.92, -1035.32, 27.19), heading = 1.56, distance = 3.0 },
		}
	},

	PoliceArmoury = {
		name = 'Police Armoury',
		groups = shared.police,
		firmenkonto = true, -- [ds_haushalt] bezahlt das Konto der Behörde (Wochenbudget aus der Staatskasse)
		blip = {
			id = 110, colour = 84, scale = 0.8
		}, inventory = {
			-- [ds_police] Dienstausrüstung ohne Waffenschein, nach Rang (grade); Einkaufspreise zahlt die Behörde
			{ name = 'handcuffs', price = 40 },
			{ name = 'radio', price = 250 },
			{ name = 'WEAPON_FLASHLIGHT', price = 30 },
			{ name = 'WEAPON_NIGHTSTICK', price = 60 },
			{ name = 'WEAPON_STUNGUN', price = 900, metadata = { registered = true, serial = 'POL' } },
			{ name = 'ammo-9', price = 1 },
			{ name = 'WEAPON_PISTOL', price = 650, metadata = { registered = true, serial = 'POL' }, grade = 1 },
			{ name = 'ammo-rifle', price = 2, grade = 2 },
			{ name = 'WEAPON_CARBINERIFLE', price = 1800, metadata = { registered = true, serial = 'POL' }, grade = 2 },
		},
		-- [ds_police] kein fester Ort: geöffnet über den Revier-Punkt „Waffenkammer“ (/pdpunkt)
	},

	Medicine = {
		name = 'Medicine Cabinet',
		firmenkonto = true, -- [ds] bezahlt das Konto der Wache/Klinik (Job des Käufers), nicht der Mitarbeiter
		groups = {
			['ambulance'] = 0,
			['krankenhaus'] = 0, -- [ds_koerper]
		},
		blip = {
			id = 403, colour = 69, scale = 0.8
		}, inventory = {
			-- [ds_medical] Notfallversorgung: Defibrillator, Adrenalin, Leichensack, Notfallrucksack, Rollstuhl (unten)
			{ name = 'firstaid', price = 120 },
			{ name = 'bandage', price = 5 },
			-- [ds_koerper] Behandlungsmaterial (Einkaufspreise, bezahlt vom Firmenkonto)
			{ name = 'pflaster', price = 2 },
			{ name = 'verband', price = 6 },
			{ name = 'kuehlpack', price = 4 },
			{ name = 'schmerzmittel', price = 9 },
			{ name = 'brandsalbe', price = 10 },
			{ name = 'schiene', price = 35 },
			{ name = 'infusion', price = 45 },
			{ name = 'nahtset', price = 60 },
			{ name = 'gips', price = 80 },
			{ name = 'adrenalin', price = 4 },
			{ name = 'leichensack', price = 25 },
			{ name = 'defibrillator', price = 1450 },
			{ name = 'notfallrucksack', price = 320 },
			{ name = 'rollstuhl', price = 240 },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'O-', label = 'Blutkonserve 0 negativ', description = 'Erythrozytenkonzentrat, Blutgruppe 0 negativ' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'O+', label = 'Blutkonserve 0 positiv', description = 'Erythrozytenkonzentrat, Blutgruppe 0 positiv' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'A-', label = 'Blutkonserve A negativ', description = 'Erythrozytenkonzentrat, Blutgruppe A negativ' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'A+', label = 'Blutkonserve A positiv', description = 'Erythrozytenkonzentrat, Blutgruppe A positiv' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'B-', label = 'Blutkonserve B negativ', description = 'Erythrozytenkonzentrat, Blutgruppe B negativ' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'B+', label = 'Blutkonserve B positiv', description = 'Erythrozytenkonzentrat, Blutgruppe B positiv' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'AB-', label = 'Blutkonserve AB negativ', description = 'Erythrozytenkonzentrat, Blutgruppe AB negativ' } },
			{ name = 'blutkonserve', price = 90, metadata = { gruppe = 'AB+', label = 'Blutkonserve AB positiv', description = 'Erythrozytenkonzentrat, Blutgruppe AB positiv' } },
			{ name = 'bedsidetest', price = 6 },
			{ name = 'narkosemittel', price = 35 },
			{ name = 'ultraschallgeraet', price = 3800 },
			{ name = 'trage', price = 900 },
		}, locations = {
			vec3(306.3687, -601.5139, 43.28406),
			vec3(1833.82, 3677.39, 34.28), -- [ds_medical] Sandy Shores (Reihenfolge = Config.Wachen)
			vec3(-255.32, 6320.69, 32.43), -- [ds_medical] Paleto Bay
		}, targets = {
			-- [ds_medical] ohne Target ist der Schrank bei inventory:target true nicht nutzbar
			{ loc = vec3(306.37, -601.51, 43.28), length = 1.0, width = 1.0, heading = 0.0, minZ = 42.8, maxZ = 44.3, distance = 2.0 },
			{ loc = vec3(1833.82, 3677.39, 34.28), length = 1.0, width = 1.0, heading = 0.0, minZ = 33.8, maxZ = 35.3, distance = 2.0 },
			{ loc = vec3(-255.32, 6320.69, 32.43), length = 1.0, width = 1.0, heading = 0.0, minZ = 31.9, maxZ = 33.4, distance = 2.0 },
		}
	},

	BlackMarketArms = {
		name = 'Black Market (Arms)',
		inventory = {
			{ name = 'WEAPON_DAGGER', price = 5000, metadata = { registered = false	}, currency = 'black_money' },
			{ name = 'WEAPON_CERAMICPISTOL', price = 50000, metadata = { registered = false }, currency = 'black_money' },
			{ name = 'at_suppressor_light', price = 50000, currency = 'black_money' },
			{ name = 'ammo-rifle', price = 1000, currency = 'black_money' },
			{ name = 'ammo-rifle2', price = 1000, currency = 'black_money' }
		}, locations = {
			vec3(309.09, -913.75, 56.46)
		}, targets = {

		}
	},

	VendingMachineDrinks = {
		name = 'Vending Machine',
		inventory = {
			{ name = 'water', price = 2 },
			{ name = 'sprunk', price = 2 },
			{ name = 'ecola', price = 2 },
		},
		model = {
			`prop_vend_soda_02`, `prop_vend_fridge01`, `prop_vend_water_01`, `prop_vend_soda_01`
		}
	},

	-- [ds] Weitere Automaten und Imbissbuden (Objekte in der Welt, geöffnet per [E] über ds_interaktion)
	VendingMachineSnacks = {
		name = 'Snackautomat',
		inventory = {
			{ name = 'schokoriegel', price = 2 },
			{ name = 'brezel', price = 2 },
			{ name = 'donut', price = 2 },
		},
	},

	VendingMachineCoffee = {
		name = 'Kaffeeautomat',
		inventory = {
			{ name = 'coffee', price = 2 },
		},
	},

	Imbiss = {
		name = 'Imbiss',
		inventory = {
			{ name = 'hotdog', price = 4 },
			{ name = 'burger', price = 7 },
			{ name = 'doener', price = 7 },
			{ name = 'pommes', price = 3 },
			{ name = 'ecola', price = 3 },
			{ name = 'sprunk', price = 3 },
			{ name = 'water', price = 2 },
		},
	},
}

-- [ds_orte] Verkäufer und Laden-Punkte, die das Team mit /orte verschoben hat (data/orte.json bzw. GlobalState.ds_orte).
-- Schlüssel: ox_inventory:shops.<Typ>.<Nr> (Verkäufer + Laden-Punkt) oder ox_inventory:shops.<Typ>.locations.<Nr>.
do
    local orte = GlobalState.ds_orte
    if type(orte) ~= 'table' then
        local ok, d = pcall(json.decode, LoadResourceFile('ds_orte', 'data/orte.json') or '')
        orte = ok and type(d) == 'table' and d or {}
    end
    for key, v in pairs(orte) do
        local typ, rest = key:match('^ox_inventory:shops%.(%w+)%.(.+)$')
        local shop = typ and shops[typ]
        if shop and type(v) == 'table' and v.x then
            local nr = tonumber(rest)
            local lnr = tonumber(rest:match('^locations%.(%d+)$') or '')
            if nr then
                if shop.targets and shop.targets[nr] then
                    shop.targets[nr].loc = vec3(v.x, v.y, v.z - 1.0)
                    shop.targets[nr].heading = v.w or shop.targets[nr].heading
                end
                if shop.locations and shop.locations[nr] then shop.locations[nr] = vec3(v.x, v.y, v.z) end
            elseif lnr and shop.locations and shop.locations[lnr] then
                shop.locations[lnr] = vec3(v.x, v.y, v.z)
            end
        end
    end
end

return shops
