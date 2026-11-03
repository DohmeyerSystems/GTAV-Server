--──────────────────────────────────────────────────────────────────────────────
--  Quasar Store · Real Estate Agency Configuration
--──────────────────────────────────────────────────────────────────────────────

Config = Config or {}

Config.Agency = {
    enabled = true, -- master switch for the whole real-estate agency system

    defaultCommissionRate = 5,  -- default commission (%) an agency takes on a sale
    maxCommissionRate = 25,     -- highest commission (%) an agency may set
    minListPrice = 10000,       -- minimum price a property can be listed for

    -- Quick boss-menu access for members with permission. Set any field to false to disable just that path.
    bossMenuAccess = {
        enabled = true,                                  -- allow quick boss-menu access
        command = 'agencymenu',                          -- chat command to open it (false = off)
        keyMapping = false,                              -- keybind to open it, e.g. 'F6' (false = off)
        keyMappingDescription = 'Open Real Estate Boss Menu', -- label shown in the keybind settings
    },

    -- Map blip for the agency location.
    blip = {
        sprite = 374, -- blip icon id
        color = 2,    -- blip color id
        scale = 0.8   -- blip size
    },

    -- Permissions a brand-new agency member starts with (the boss can change them afterwards).
    defaultPermissions = {
        canAccessStash = true,        -- open the agency stash
        canAccessWardrobe = true,     -- open the agency wardrobe
        canManageMembers = false,     -- hire/fire and edit member permissions
        canManageListings = false,    -- create/edit property listings
        canManageProperties = false,  -- manage owned properties
        canAccessFinance = false,     -- view agency finances
        canWithdraw = false,          -- withdraw from the agency account
        canSellHouses = true,         -- sell houses to clients
        canBuyHouses = false,         -- buy houses for the agency
        canSetCommission = false,     -- change the commission rate
        canAccessBossMenu = true      -- open the boss menu
    },

    -- Agency stash (shared storage).
    stashConfig = {
        maxWeight = 100000, -- stash capacity (grams)
        slots = 50          -- number of stash slots
    },

    -- Agency wardrobe (shared outfits).
    wardrobeConfig = {
        outfitSlots = 10 -- how many outfits can be saved
    },

    -- In-world interaction points at the agency (stash / wardrobe / boss menu).
    interactions = {
        interactDistance = 2.0, -- how close (m) you must be to interact
        marker = {
            type = 2,                              -- marker type id
            scale = vec3(0.35, 0.35, 0.35),        -- marker size
            bobUpAndDown = true,                   -- make the marker bob
            zOffset = 0.15,                        -- marker height offset (m)
        },
        -- Marker colors (RGB) for each interaction point.
        points = {
            stash = { markerColor = { r = 59, g = 130, b = 246 } },
            wardrobe = { markerColor = { r = 168, g = 85, b = 247 } },
            boss_menu = { markerColor = { r = 245, g = 158, b = 11 } },
        }
    }
}
