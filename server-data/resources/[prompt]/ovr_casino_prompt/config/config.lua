return {
    debug = false, -- enable debug prints, will print a lot of info about the casino, used for debugging and development, not recommended to enable on live servers
    chipsItem = 'casino_chips', -- 'casino_chips' (item) | 'bank' | 'money' | 'showcase' (free demo: each player gets a virtual bankroll, no real economy — ideal for standalone servers)
    autoRegisterChips = true, -- if chipsItem is missing AND the framework supports runtime item registration (currently QBCore only), auto-add it on startup
    fallbackCurrency = 'cash', -- 'cash' | 'bank' — what the casino bets with when chipsItem is missing and cannot be auto-registered
    showcaseBalance = 1000000, -- starting virtual bankroll per player when chipsItem = 'showcase'
    interaction = 'auto', -- auto, ox_target, qb-target, textUI, custom
    useAudio = true, -- enable/disable all casino sounds, speech, scenes and audio banks
    sharedPeds = true, -- if true, all players will see the same dealer outfits. If false, outfits will be random for each player
    chipsValue = 1, -- value of one chip in money, used for converting chips to money and vice versa, for example, if chipsValue is 10, 1 chip will be worth 10 money and if player wins 100 chips, they will win 1000 money

    blip = {
        enable = true, -- enable/disable blip, if disabled, no blip will be shown on the map
        sprite = 679, -- blip sprite, you can choose from https://docs.fivem.net/docs/game-references/blips/#blips
        color = 0, -- blip color, you can choose from https://docs.fivem.net/docs/game-references/blips/#blip-colors
        scale = 0.8, -- blip scale
        name = 'Diamond Casino & Resort' -- blip name
    },

    podium = {
        enable = true, -- enable/disable podium, if disabled car will not spawn and it will not be possible to win in luckywheel

        car = {
            model = `fmj`, -- model of the car on the podium

            -- mods for the car, use /casino_carmods when enableCarModsCommand is enabled in config_s.lua to get the mods for the car, ox_lib vehicleProperties format
            mods = '{"modHorns":57,"plateIndex":0,"modLightbar":-1,"modSpeakers":-1,"modSpoilers":1,"windowTint":1,"color1":0,"modRearBumper":-1,"modXenon":true,"modRightFender":-1,"modHydraulics":false,"modDoorSpeaker":-1,"color2":38,"modLivery":-1,"dashboardColor":0,"driftTyres":false,"modBackWheels":-1,"modRoofLivery":-1,"plate":"06UMO015","modHydrolic":-1,"modEngine":3,"engineHealth":1000,"modFrontWheels":38,"tankHealth":1000,"modShifterLeavers":-1,"modStruts":-1,"modWindows":-1,"modFrame":-1,"modAirFilter":-1,"modTrimA":-1,"modCustomTiresR":false,"doors":[],"modSideSkirt":-1,"modAerials":-1,"modBrakes":2,"modTurbo":true,"bulletProofTyres":false,"modFender":-1,"wheels":7,"modNitrous":-1,"dirtLevel":2,"modExhaust":-1,"extras":[],"paintType2":7,"modDashboard":-1,"modArchCover":-1,"paintType1":7,"modHood":-1,"modCustomTiresF":false,"windows":[2,3,4,5,7],"model":1426219628,"modSeats":-1,"modSteeringWheel":-1,"modGrille":-1,"modRoof":-1,"modSubwoofer":-1,"modVanityPlate":-1,"modEngineBlock":-1,"pearlescentColor":38,"tyreSmokeColor":[255,255,255],"neonColor":[255,0,255],"modOrnaments":-1,"interiorColor":0,"modDoorR":-1,"modTransmission":2,"modDial":-1,"xenonColor":255,"fuelLevel":70,"modTrunk":-1,"modTrimB":-1,"modSmokeEnabled":true,"modArmor":4,"bodyHealth":1000,"wheelWidth":0.6919971704483,"modSuspension":3,"neonEnabled":[false,false,false,false],"wheelColor":156,"tyres":[],"wheelSize":0.71399998664855,"oilLevel":5,"modAPlate":-1,"livery":-1,"modFrontBumper":2,"modTank":-1,"modPlateHolder":-1}'
        }
    },


    bar = {
        enable = true, -- enable/disable bar, if disabled, bartenders will not spawn and players won't be able to buy drinks
        priceType = 'chips', -- chips or money

        drinks = {
            {
                label = 'The Mount Whiskey Shot', -- label for the drink, used in menu
                price = 100, -- price for the drink, in chips or money depending on priceType
                intoxication = 1.3, -- how much the drink increases intoxication, used for drunk effects
                model = `p_whiskey_bottle_s`, -- model of the drink
                glass = `p_cs_shot_glass_2_s`, -- model of the glass used for the drink
                speech = {
                    intro = 'CHOOSE_MOUNT_WHISKY', -- speech when player selects the drink, used for bartenders with speech
                    pour = 'SERVE_DRINK_WHISKY' -- speech when bartender serves the drink, used for bartenders with speech
                }
            },
            {
                label = 'Richard\'s Whiskey Shot',
                price = 200,
                animType = 'whiskey',
                intoxication = 1.5,
                model = `ba_prop_battle_whiskey_bottle_s`,
                glass = `p_cs_shot_glass_2_s`,
                speech = {
                    intro = 'CHOOSE_RICHARDS_WHISKY',
                    pour = 'SERVE_DRINK_WHISKY'
                }
            },
            {
                label = 'Macbeth Whiskey Shot',
                price = 300,
                animType = 'whiskey',
                intoxication = 2.0,
                model = `ba_prop_battle_whiskey_bottle_2_s`,
                glass = `p_cs_shot_glass_2_s`,
                speech = {
                    intro = 'CHOOSE_MACBETH_WHISKY',
                    pour = 'SERVE_DRINK_WHISKY'
                }
            },
            {
                label = 'Vodka shot',
                price = 50,
                animType = 'whiskey',
                intoxication = 1.0,
                model = `ba_Prop_Battle_Decanter_02_S`,
                glass = `ba_prop_battle_shot_glass_01`,
                speech = {
                    intro = 'CHOOSE_DRINK',
                    pour = 'SERVE_DRINK_WHISKY'
                }
            },
        }
    },

    cashier = {
        enable = true, -- enable/disable cashier to exchange chips for money and vice versa

        -- models for cashiers, you can add more if you want, randomly chosen for each cashier ped
        models = {
            `U_F_M_CasinoCash_01`,
            `U_F_M_CasinoShop_01`
        }
    },

    -- models for chips, [value] = model
    chipModels = {
        [10] = `vw_prop_chip_10dollar_x1`,
        [50] = `vw_prop_chip_50dollar_x1`,
        [100] = `vw_prop_chip_100dollar_x1`,
        [500] = `vw_prop_chip_500dollar_x1`,
        [1000] = `vw_prop_chip_1kdollar_x1`,
        [5000] = `vw_prop_chip_5kdollar_x1`,
        [10000] = `vw_prop_chip_10kdollar_x1`,
    },

    -- models for high limit chips, [value] = model
    chipModelsHighLimit = {
        [1000] = `vw_prop_chip_1kdollar_x1`,
        [5000] = `vw_prop_chip_5kdollar_x1`,
        [10000] = `vw_prop_chip_10kdollar_x1`,
        [50000] = `vw_prop_chip_5kdollar_st`,
        [100000] = `vw_prop_chip_10kdollar_st`,
    },

    blackjack = {
        -- tables for blackjack, you can add more if you want
        tables = {
            `vw_prop_casino_blckjack_01b`,
            `ch_prop_casino_blackjack_01a`,
            `ch_prop_casino_blackjack_01b`,

            `johanni_jurassic_asset_blckjack_01b` -- tstudio exclusive
        },
    },

    poker = {
        -- tables for poker, you can add more if you want
        tables = {
            `vw_prop_casino_3cardpoker_01b`,
            `ch_prop_casino_poker_01a`,
            `ch_prop_casino_poker_01b`
        },
    },

    roulette = {
        -- ball model, don't change unless you know what you're doing
        ballHash = `vw_prop_roulette_ball`,

        -- tables for roulette, you can add more if you want
        tables = {
            `vw_prop_casino_roulette_01b`,
            `ch_prop_casino_roulette_01a`,
            `ch_prop_casino_roulette_01b`
        },
    },

    slots = {
        -- base bet amounts, you can add/remove as you like
        betAmounts = {
            1,
            5,
            10,
            25,
            50,
            100,
            250,
            500
        },

        models = {
            [`vw_prop_casino_slot_07a`] = {
                sound = 'dlc_vw_casino_slot_machine_td_npc_sounds',
                reela = `vw_prop_casino_slot_07a_reels`,
                reelb = `vw_prop_casino_slot_07b_reels`,
            },
        },
    },

    -- dealer outfits, no need to change
    dealers = {
        [0] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_WHITE_01`,
            components = {
                [0] = {3, 0}, [1] = {1, 0}, [2] = {3, 0}, [3] = {1, 0}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {3, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [1] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_ASIAN_01`,
            components = {
                [0] = {2, 2}, [1] = {1, 0}, [2] = {4, 0}, [3] = {0, 3}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [2] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_ASIAN_02`,
            components = {
                [0] = {2, 1}, [1] = {1, 0}, [2] = {2, 0}, [3] = {0, 3}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [3] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_ASIAN_01`,
            components = {
                [0] = {2, 0}, [1] = {1, 0}, [2] = {3, 0}, [3] = {1, 3}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {3, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [4] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_WHITE_01`,
            components = {
                [0] = {4, 2}, [1] = {1, 0}, [2] = {3, 0}, [3] = {0, 0}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [5] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_WHITE_02`,
            components = {
                [0] = {4, 0}, [1] = {1, 0}, [2] = {0, 0}, [3] = {0, 0}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [6] = {
            model = `S_M_Y_Casino_01`,
            voiceGroup = `S_M_Y_Casino_01_WHITE_01`,
            components = {
                [0] = {4, 1}, [1] = {1, 0}, [2] = {4, 0}, [3] = {1, 0}, [4] = {0, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {3, 0}, [10] = {1, 0}, [11] = {1, 0}
            },
            props = { [1] = {0, 0} }
        },
        [7] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_ASIAN_01`,
            components = {
                [0] = {1, 1}, [1] = {0, 0}, [2] = {1, 0}, [3] = {0, 3}, [4] = {0, 0},
                [6] = {0, 0}, [7] = {0, 0}, [8] = {0, 0}, [10] = {0, 0}, [11] = {0, 0}
            }
        },
        [8] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_ASIAN_02`,
            components = {
                [0] = {1, 1}, [1] = {0, 0}, [2] = {1, 1}, [3] = {1, 3}, [4] = {0, 0},
                [6] = {0, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {0, 0}, [11] = {0, 0}
            }
        },
        [9] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_ASIAN_01`,
            components = {
                [0] = {2, 0}, [1] = {0, 0}, [2] = {2, 0}, [3] = {2, 3}, [4] = {0, 0},
                [6] = {0, 0}, [7] = {0, 0}, [8] = {2, 0}, [10] = {0, 0}, [11] = {0, 0}
            }
        },
        [10] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_ASIAN_02`,
            components = {
                [0] = {2, 1}, [1] = {0, 0}, [2] = {2, 1}, [3] = {3, 3}, [4] = {1, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {3, 0}, [10] = {0, 0}, [11] = {0, 0}
            }
        },
        [11] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_LATINA_01`,
            components = {
                [0] = {3, 0}, [1] = {0, 0}, [2] = {3, 0}, [3] = {0, 1}, [4] = {1, 0},
                [6] = {1, 0}, [7] = {1, 0}, [8] = {0, 0}, [10] = {0, 0}, [11] = {0, 0}
            },
            props = { [1] = {0, 0} }
        },
        [12] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_LATINA_02`,
            components = {
                [0] = {3, 1}, [1] = {0, 0}, [2] = {3, 1}, [3] = {1, 1}, [4] = {1, 0},
                [6] = {1, 0}, [7] = {2, 0}, [8] = {1, 0}, [10] = {0, 0}, [11] = {0, 0}
            }
        },
        [13] = {
            model = `S_F_Y_Casino_01`,
            voiceGroup = `S_F_Y_Casino_01_LATINA_01`,
            components = {
                [0] = {4, 0}, [1] = {0, 0}, [2] = {4, 0}, [3] = {2, 1}, [4] = {1, 0},
                [6] = {1, 0}, [7] = {1, 0}, [8] = {2, 0}, [10] = {0, 0}, [11] = {0, 0}
            },
            props = { [1] = {0, 0} }
        },
    },
}
