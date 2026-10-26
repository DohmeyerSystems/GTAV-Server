-- =============================================================================
-- prompt_train — Departure Board Configuration
-- Each entry in TRAIN_BOARDS defines one station zone with its boards,
-- blip, zone boundary and per-station destination labels.
--
-- Board types:
--   Built-in (dui + img)  — replaces an existing in-world texture with a DUI
--   Spawned  (spawn)      — creates a new prop at the given coordinates
--
-- Spawn prop types:
--   'hanging'  — overhead hanging board model
--   'standing' — floor-standing kiosk model
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Default departure table layout (shared across boards that have no track col)
-- Override individual fields per-board when needed.
-- ---------------------------------------------------------------------------
local DEFAULT_BOARD_TABLE = {
    type   = 'table',
    key    = 'departures',

    orderBy = { 'time', 'eta', 'destination', 'status' },
    maxRows = 6,

    x = 22, y = 664, width = 980, height = 350,

    row = {
        height = 52,
        gap    = 6,
        alignY = 'center',
        background = {
            radius = 4,
            color  = 'rgba(7, 11, 18, 0.0)',
            odd    = 'rgba(255, 255, 255, 0.03)',
            even   = 'rgba(255, 255, 255, 0.06)',
        },
    },

    columns = {
        { key = 'eta',         order = 1, x = 18, width = 150, align = 'left',   overflow = 'fit',      fontSize = 22, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
        { key = 'destination', order = 2, x = 168, width = 490, align = 'left',   overflow = 'ellipsis', fontSize = 26, fontWeight = 700, letterSpacing = 0.8, color = '#F3F6FB' },
        { key = 'status',      order = 3, x = 801, width = 165, align = 'center', overflow = 'fit',      fontSize = 22, fontWeight = 700, letterSpacing = 0.6, color = '#8EEA7A' },
    },
}

-- ---------------------------------------------------------------------------
-- Shared clock element (top-right corner of every board)
-- ---------------------------------------------------------------------------
local CLOCK_ELEMENT = {
    type          = 'text',
    key           = 'currentTime',
    x             = 800, y = 560, width = 200, height = 40,
    align         = 'right',
    fontSize      = 48,
    fontWeight    = 700,
    letterSpacing = 1.0,
    color         = '#F3F6FB',
}

local CASE_CLOCK_ELEMENT = {
    type          = 'text',
    key           = 'currentTime',
    x             = 873, y = 0, width = 200, height = 40,
    align         = 'right',
    fontSize      = 24,
    fontWeight    = 700,
    letterSpacing = 1.0,
    color         = '#F3F6FB',
}

-- ---------------------------------------------------------------------------
-- Helper: builds a station-name label element
-- ---------------------------------------------------------------------------
local function stationLabel(text, isCase)
    return {
        type          = 'text',
        key           = 'stationName',
        value         = text,
        x             = isCase and 0 or 20, y = isCase and 0 or 560, width = isCase and 180 or 400, height = isCase and 26 or 40,
        align         = 'right',
        fontSize      = isCase and 24 or 48,
        fontWeight    = 700,
        letterSpacing = 1.0,
        color         = '#F3F6FB',
    }
end

-- =============================================================================
-- TRAIN_BOARDS — one entry per physical station zone
-- =============================================================================

---@class BoardColumn
---@field key           string
---@field order         integer
---@field x             number
---@field width         number
---@field align         'left'|'center'|'right'
---@field overflow      'fit'|'ellipsis'
---@field fontSize      number
---@field fontWeight    number
---@field letterSpacing number
---@field color         string

---@class BoardElement
---@field type    'text'|'table'
---@field key     string
---@field value?  string   Static text value (text elements only)
---@field columns? BoardColumn[]

---@class BoardSpawnEntry
---@field type    'hanging'|'standing'
---@field coords  vec4[]

---@class BoardDui
---@field width  integer   DUI texture width in pixels
---@field height integer   DUI texture height in pixels
---@field txd    string    Texture dictionary name to override
---@field txn    string    Texture name to override

---@class BoardDefinition
---@field id       string
---@field img?     string          Fallback image path (used when DUI is not active)
---@field dui?     BoardDui        Built-in texture override (replaces game texture)
---@field spawn?   BoardSpawnEntry[]  Props to spawn in the world
---@field elements BoardElement[]

---@class TrainBoardZone
---@field id                  string
---@field stations            string[]                         Station IDs covered by this zone
---@field stationTracks?      table<string, integer>           Track number per station (for multi-track stations)
---@field stationDestinations table<string, table<string, string>>  route → display label, per station
---@field blip                { enable: boolean, label: string, coords: vec3 }
---@field zone                { points: vec3[], thickness: number }
---@field boards              BoardDefinition[]

---@type TrainBoardZone[]
return {

    -- =========================================================================
    -- Paleto Bay
    -- =========================================================================
    {
        id       = 'paleto_main',
        stations = { 'paletobay' },

        -- Which track each station is on (Paleto has only one track)
        stationTracks = {
            paletobay = 1,
        },

        -- What destination label to show for each outgoing route
        stationDestinations = {
            paletobay = {
                lossantos = 'Los Santos',
                sandy     = 'Sandy Shores',
            },
        },

        blip = {
            enable = true,
            sprite = 79, -- blip icon | https://docs.fivem.net/docs/game-references/blips/#blips
            label  = 'Paleto Bay Train Station',
            coords = vec3(162.98, 6371.36, 31.59),
        },

        zone = {
            points = {
                vec3(152.0, 6318.0, 32.0),
                vec3(235.0, 6370.0, 32.0),
                vec3(206.0, 6430.0, 32.0),
                vec3(109.0, 6380.0, 32.0),
            },
            thickness = 22.0,
        },

        boards = {
            {
                id  = 'paleto_departures_a',
                img = 'txt/default.png',

                -- Replaces the game's built-in Paleto station board texture
                dui = {
                    width  = 1024,
                    height = 1024,
                    txd    = 'i45pt_pts_int',
                    txn    = 't_i45pt_pts_bordlist_01a_diffuse',
                },

                elements = {
                    CLOCK_ELEMENT,
                    DEFAULT_BOARD_TABLE,
                    stationLabel('PALETO BAY'),
                },
            },
            {
                id  = 'paleto_departures_case',
                img = 'txt/default_case.png',

                dui = {
                    width  = 1024,
                    height = 128,
                    txd    = 'i45pt_pts_ticketmachine_case',
                    txn    = 'i45pt_pts_displace_emissive_01',
                },

                elements = {
                    CASE_CLOCK_ELEMENT,
                    stationLabel('PALETO BAY', true),

                    -- Paleto board has an extra 'track' column
                    {
                        type    = 'table',
                        key     = 'departures',
                        maxRows = 2,

                        x = 22, y = 48, width = 980, height = 350,

                        row = {
                            height = 34,
                            gap    = 6,
                            alignY = 'center',
                            background = {
                                radius = 4,
                                color  = 'rgba(7, 11, 18, 0.0)',
                                odd    = 'rgba(255, 255, 255, 0.03)',
                                even   = 'rgba(255, 255, 255, 0.06)',
                            },
                        },

                        columns = {
                            { key = 'eta',         order = 1, x = 13, width = 150, align = 'left',   overflow = 'fit',      fontSize = 14, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
                            { key = 'destination', order = 2, x = 263, width = 490, align = 'left',   overflow = 'ellipsis', fontSize = 14, fontWeight = 700, letterSpacing = 0.8, color = '#F3F6FB' },
                            { key = 'status',      order = 3, x = 801, width = 165, align = 'center', overflow = 'fit',      fontSize = 14, fontWeight = 700, letterSpacing = 0.6, color = '#8EEA7A' },
                        },
                    },
                },
            },
        },
    },

    -- =========================================================================
    -- Sandy Shores
    -- =========================================================================
    {
        id       = 'sandy_shores',
        stations = { 'sandy' },

        stationDestinations = {
            sandy = {
                lossantos = 'Los Santos',
                paleto    = 'Paleto Bay',
            },
        },

        blip = {
            enable = true,
            sprite = 79, -- blip icon | https://docs.fivem.net/docs/game-references/blips/#blips
            label  = 'Sandy Shores Train Station',
            coords = vec3(1906.71, 3580.61, 46.92),
        },

        zone = {
            points = {
                vec3(1935.0, 3572.0, 38.0),
                vec3(1876.0, 3539.0, 38.0),
                vec3(1855.0, 3579.0, 38.0),
                vec3(1913.0, 3611.0, 38.0),
            },
            thickness = 12.0,
        },

        boards = {
            {
                id = 'sandy_board',

                -- Spawned props (no built-in board texture at this location)
                spawn = {
                    {
                        type   = 'hanging',
                        coords = {
                            vec4(1889.23, 3563.09, 40.64, 30.0),
                            vec4(1878.77, 3557.04, 40.64, 30.0),
                        },
                    },
                },

                elements = {
                    CLOCK_ELEMENT,
                    DEFAULT_BOARD_TABLE,
                    stationLabel('SANDY SHORES'),
                },
            },
        },
    },

    -- =========================================================================
    -- Los Santos (two tracks)
    -- =========================================================================
    {
        id       = 'ls_main',
        stations = { 'lossantos1', 'lossantos2' },

        -- Each platform has its own track number shown on the board
        stationTracks = {
            lossantos1 = 1,
            lossantos2 = 2,
        },

        stationDestinations = {
            lossantos1 = {
                lossantos = 'Sandy Shores',
                sandy     = 'Paleto Bay',
            },
            lossantos2 = {
                lossantos = 'Sandy Shores',
                sandy     = 'Paleto Bay',
            },
        },

        blip = {
            enable = true,
            sprite = 79, -- blip icon | https://docs.fivem.net/docs/game-references/blips/#blips
            label  = 'Los Santos Train Station',
            coords = vec3(748.29, -553.68, 27.95),
        },

        zone = {
            points = {
                vec3(726.0, -512.0, 27.0),
                vec3(759.0, -525.0, 27.0),
                vec3(760.0, -605.0, 27.0),
                vec3(703.0, -631.0, 27.0),
                vec3(665.0, -618.0, 27.0),
                vec3(691.0, -560.0, 27.0),
                vec3(709.0, -531.0, 27.0),
            },
            thickness = 22.0,
        },

        boards = {
            {
                id  = 'ls_departures_a',
                img = 'txt/default_tracks.png',

                -- Replaces the LS station's built-in board texture
                dui = {
                    width  = 1024,
                    height = 1024,
                    txd    = 'i45pt_tsls_int',
                    txn    = 't_i45pt_pts_bordlist_01a_diffuse',
                },

                elements = {
                    CLOCK_ELEMENT,
                    stationLabel('LOS SANTOS'),

                    -- LS board has an extra 'track' column
                    {
                        type    = 'table',
                        key     = 'departures',
                        orderBy = { 'time', 'eta', 'track', 'destination', 'status' },
                        maxRows = 6,

                        x = 22, y = 664, width = 980, height = 350,

                        row = {
                            height = 52,
                            gap    = 6,
                            alignY = 'center',
                            background = {
                                radius = 4,
                                color  = 'rgba(7, 11, 18, 0.0)',
                                odd    = 'rgba(255, 255, 255, 0.03)',
                                even   = 'rgba(255, 255, 255, 0.06)',
                            },
                        },

                        columns = {
                            { key = 'eta',         order = 1, x = 13, width = 150, align = 'left',   overflow = 'fit',      fontSize = 22, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
                            { key = 'track',       order = 2, x = 118, width = 150, align = 'left',   overflow = 'fit',      fontSize = 22, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
                            { key = 'destination', order = 3, x = 263, width = 490, align = 'left',   overflow = 'ellipsis', fontSize = 26, fontWeight = 700, letterSpacing = 0.8, color = '#F3F6FB' },
                            { key = 'status',      order = 4, x = 801, width = 165, align = 'center', overflow = 'fit',      fontSize = 22, fontWeight = 700, letterSpacing = 0.6, color = '#8EEA7A' },
                        },
                    },
                },
            },
            {
                id  = 'ls_departures_case',
                img = 'txt/default_case.png',

                dui = {
                    width  = 1024,
                    height = 128,
                    txd    = 'i45pt_tsls_ticketmachine_case',
                    txn    = 'i45pt_lsts_displace_emissive_01',
                },

                elements = {
                    CASE_CLOCK_ELEMENT,
                    stationLabel('LOS SANTOS', true),

                    -- LS board has an extra 'track' column
                    {
                        type    = 'table',
                        key     = 'departures',
                        maxRows = 2,

                        x = 22, y = 48, width = 980, height = 350,

                        row = {
                            height = 34,
                            gap    = 6,
                            alignY = 'center',
                            background = {
                                radius = 4,
                                color  = 'rgba(7, 11, 18, 0.0)',
                                odd    = 'rgba(255, 255, 255, 0.03)',
                                even   = 'rgba(255, 255, 255, 0.06)',
                            },
                        },

                        columns = {
                            { key = 'eta',         order = 1, x = 13, width = 150, align = 'left',   overflow = 'fit',      fontSize = 14, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
                            { key = 'track',       order = 2, x = 118, width = 150, align = 'left',   overflow = 'fit',      fontSize = 14, fontWeight = 700, letterSpacing = 0.6, color = '#A7B1C2' },
                            { key = 'destination', order = 3, x = 263, width = 490, align = 'left',   overflow = 'ellipsis', fontSize = 14, fontWeight = 700, letterSpacing = 0.8, color = '#F3F6FB' },
                            { key = 'status',      order = 4, x = 801, width = 165, align = 'center', overflow = 'fit',      fontSize = 14, fontWeight = 700, letterSpacing = 0.6, color = '#8EEA7A' },
                        },
                    },
                },
            },
        },
    },

    -- =========================================================================
    -- Power Station
    -- =========================================================================
    {
        id       = 'power_station',
        stations = { 'power_station' },

        stationDestinations = {
            power_station = {
                lossantos = 'Los Santos',
            },
        },

        blip = {
            enable = true,
            sprite = 79, -- blip icon | https://docs.fivem.net/docs/game-references/blips/#blips
            label  = 'Power Station Train Station',
            coords = vec3(2620.65, 1681.13, 27.6),
        },

        zone = {
            points = {
                vec3(2634.0, 1653.0, 26.0),
                vec3(2603.0, 1649.0, 26.0),
                vec3(2604.0, 1710.0, 26.0),
                vec3(2633.0, 1716.0, 26.0),
            },
            thickness = 15.0,
        },

        boards = {
            {
                id = 'power_station_board',

                spawn = {
                    {
                        type   = 'standing',
                        coords = {
                            vec4(2617.58, 1698.64, 26.7, 180.0),
                            vec4(2619.94, 1670.93, 26.7, 180.0),
                        },
                    },
                },

                elements = {
                    CLOCK_ELEMENT,
                    DEFAULT_BOARD_TABLE,
                    stationLabel('POWER STATION'),
                },
            },
        },
    },
}
