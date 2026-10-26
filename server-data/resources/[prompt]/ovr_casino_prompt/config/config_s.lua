return {
    ---@param source number
    ---@param gameType? 'blackjack' | 'poker' | 'roulette' | 'slots' | 'bar' | 'cashier' | 'luckywheel'
    ---@return boolean
    canUseCasino = function(source, gameType)
        if not gameType then
            return true -- if gameType is not provided, we are just checking if player can use casino in general, so we return true to allow access to casino interior and let individual games handle access themselves
        else
            return true -- allow access to all games by default, you can add custom logic here to restrict access to specific games based on player permissions, inventory items, etc.
        end
    end,

    logging = {
        enabled = false, -- enable or disable logging

        method = 'ox_lib', -- ox_lib | discord | console | custom (check server.log in editable/server.lua)
        discordWebhook = 'your_discord_webhook_here', -- only for discord logging method
    },

    luckywheel = {
        entryFee = 1000, -- cost to spin the wheel
        chanceReaction = {
            [10] = 'win_huge', -- rewards with chance <= 10
            [20] = 'win_big',  -- rewards with chance > 10 and <= 20
            -- other rewards will be considered as 'win'
        },

        enableCarModsCommand = false, --[[
            adds /casino_carmods command to get a vehicle mods data to add to podium/car/mods in config/config.lua

            should be enabled only when configuring script
        ]]

        freeSpin = {
            enabled = true, -- enable or disable free spin
            cooldown = 24, -- cooldown in hours

            saveMethod = 'auto', -- auto | json | mysql (requires oxmysql)
            autoCreateTable = true -- only for mysql, will create the table if it doesn't exist
        },

        -- VISUAL slice width (optional, per reward): `size`
        --   Controls how WIDE a slice is drawn, independently of `chance` (odds).
        --   Read it as a relative "percent of the wheel" — totals are auto-
        --   normalised, so they need NOT add up to 100 (e.g. 120 is fine).
        --     * Omit `size` on every reward -> slices size themselves from odds (default look).
        --     * Set `size` on some rewards  -> those use it; the remaining
        --       rewards split the leftover space equally. (If your set sizes
        --       already total >= 100, the auto-sized slices get nothing — give
        --       them an explicit size too.)
        --   Use this to make a rare prize (e.g. a 0.1% car) a big, visible slice.
        rewards = {
            {
                chance = 25.2, -- chance to win this reward
                type = 'item', -- item | chips | podium_car | car | custom
                name = 'money', -- item name for item or chips rewards
                label = 'Lucky Spin', -- auto-detected label for items, but you can also set it manually, used for items, chips and custom rewards
                amount = 1, -- amount of the item or chips to give
                -- size = 15, -- optional: force this slice's visual width (see note above)
                onWin = function(source) end -- only for custom rewards, this function will be called when the reward is won, you can give any reward you want here
            },
            {
                chance = 27.5,
                type = 'item',
                name = 'casino_champagne',
                label = 'Champagne Toast',
                amount = 1
            },
            {
                chance = 22,
                type = 'item',
                name = 'money',
                label = "High Roller's Cash",
                amount = 10000
            },
            {
                chance = 8,
                type = 'item',
                name = 'md_diamondring',
                label = 'Diamond Ring',
                amount = 1
            },
            {
                chance = 10,
                type = 'item',
                name = 'casino_penthouse',
                label = 'Penthouse Suite Night',
                amount = 1
            },
            {
                chance = 1,
                type = 'custom',
                label = 'Custom',
                onWin = function(source)
                    return true

                    --- you can trigger any custom reward here
                end
            },
        }
    },

    roulette = {
        bettingDuration = 30, -- time for players to place their bets in seconds

        --[[
            maxBet — limit per bet:
              false                              - disabled (no limit)
              { type = 'chips', amount = 10 }    - at most 10 chip items per bet (regardless of denomination)
              { type = 'value', amount = 500  }  - monetary value of the bet (chips × chipsValue) cannot exceed 500
        ]]
        maxBet = { type = 'chips', amount = 10 },

        multipliers = {
            number = 7,   -- specific numbers (betId 1-38)
            color = 2,    -- RED / BLACK (betId 39-40)
            parity = 2,   -- EVEN / ODD (betId 41-42)
            half = 2,     -- 1to18 / 19to36 (betId 43-44)
            dozen = 2,    -- 1st/2nd/3rd 12 (betId 45-47)
            column = 2,   -- 2to1 columns (betId 48-50)
        }
    },

    blackjack = {
        bettingDuration = 15, -- time for players to place their bets in seconds

        standOrHitDuration = 10, -- time for players to decide whether to stand or hit in seconds
    },

    slots = {
        spinDuration = {4, 6}, -- time of spinning the reels in seconds, can be a fixed number or a range (min, max)

        symbols = {
            plum = { multiplier = 1.5, chance = 7.0 },      -- Plum - x1.5 bet, 7% chance
            cherry = { multiplier = 2.5, chance = 5.0 },    -- Cherry - x2.5 bet, 5% chance
            melon = { multiplier = 5.0, chance = 1.0 },     -- Melon - x5 bet, 1% chance
            bell = { multiplier = 7.5, chance = 0.65 },     -- Bell - x7.5 bet, 0.65% chance
            seven = { multiplier = 10.0, chance = 0.55 },   -- Seven - x10 bet, 0.55% chance
            jackpot = { multiplier = 25.0, chance = 0.25 }, -- Jackpot - x25 bet, 0.25% chances
        },
    },

    poker = {
        bettingDuration = 10, -- time for players to place their bets in seconds

        foldOrPlayDuration = 15, -- time for players to decide whether to fold or play in seconds

        anteBonuses = {
            straightFlush = 5,  -- Poker: 5:1
            threeOfAKind = 4,   -- Three of a Kind: 4:1
            straight = 1,       -- Straight: 1:1
            -- Other hands do not receive a bonus
        },

        -- Payouts for Pair Plus (independent of the dealer)
        pairPlusPayouts = {
            straightFlush = 40, -- Poker: 40:1
            threeOfAKind = 30,  -- Three of a Kind: 30:1
            straight = 6,       -- Straight: 6:1
            flush = 4,          -- Flush: 4:1
            pair = 1,           -- Pair: 1:1
            -- High card loses
        },

        dealerQualifies = 'Q', -- Dealer must have at least a Queen to play
    }
}