--[[
    Welcome to the **qs-shellcreator configuration**!

    This configuration file contains essential settings to customize and optimize your shellcreator system. Before making any changes, please ensure you've reviewed each section of the documentation linked below, as it provides step-by-step instructions and detailed explanations for every configurable option.

    The settings in this file are built for flexibility. Feel free to adapt them to fit your server’s framework and create a seamless and immersive shellcreator experience for your players.

    Editable configurations are primarily located in the **client/custom/** and **server/custom/** directories, keeping your changes clean and organized.

    📄 **Direct Documentation Link:**
    Refer to the official documentation for full setup instructions and best practices: https://docs.quasar-store.com/
]]


Config = {}

--[[
    The first thing will be to choose our main language, here you can choose
    between the default languages that you will find within locales/*,
    if yours is not there, feel free to create it!

    Languages available by default:
        "ar",     -- العربية
        "bg",     -- Български
        "cs",     -- Čeština
        "da",     -- Dansk
        "de",     -- Deutsch
        "el",     -- Ελληνικά
        "en",     -- English
        "es",     -- Español
        "fa",     -- فارسی
        "fr",     -- Français
        "hi",     -- हिन्दी
        "hu",     -- Magyar
        "it",     -- Italiano
        "ja",     -- 日本語
        "ko",     -- 한국어
        "nl",     -- Nederlands
        "no",     -- Norsk
        "pl",     -- Polski
        "pt",     -- Português
        "ru",     -- Русский
        "sl",     -- Slovenščina
        "sv",     -- Svenska
        "th",     -- ไทย
        "tr",     -- Türkçe
        "zh-CN",  -- 简体中文
]]

Config.Locale    = 'en'
Config.Path      = 'nui://qs-shellcreator/web/' -- [ADV]  Base NUI path (keep if you didn't move /web).
Config.ImagePath = Config.Path .. 'images/'     -- [ADV]  Asset path for images.

--[[
    The current system will detect if you use qb-core or es_extended,
    but if you rename it, you can remove the value from Config.Framework
    and add it yourself after you have modified the framework files inside
    this script.

    Please keep in mind that this code is automatic, do not edit if
    you do not know how to do it.
]]

local frameworks            = {
    ['es_extended'] = 'esx',
    ['qb-core'] = 'qb',
    ['qbx_core'] = 'qb'
}

Config.Framework            = DependencyCheck(frameworks) or 'standalone'

Config.TargetWidth          = 5.0
Config.TargetHeight         = 5.0
Config.UseTarget            = false -- Set to true to enable targeting with either 'qb-target' or 'ox_target', or false to disable entirely.

-- Building Props Configuration
Config.Wall                 = joaat('qs_shellscreator_wall_01')
Config.Ground               = joaat('qs_shellscreator_floor_01')
Config.Roof                 = joaat('qs_shellscreator_floor_01') -- Roof uses same model as floor but positioned higher

Config.DefaultFloorTexture  = 'qs_shellscreator_floor_01'        -- Default floor model name when no specific floor texture is set

Config.WallPrefix           = 'qs_shellscreator_wall_'
Config.DefaultWallTexture   = '01' -- Default wall texture suffix when no specific wall texture is set

-- Custom Texture Configuration (runtime PNG-based textures)
Config.CustomTexturePrefix  = 'qs_shellscreator_custom_'
Config.CustomTextureEnabled = true -- Enable/disable custom texture system

-- If you have crash issues (pool size) you can reduce this value.
Config.MaxObjects           = 800

Config.GridSystem           = {
    gridSize = 25,
    gridSpacing = 2.07, -- (1.0 = 1x1, 2.0 = 2x2, 3.0 = 3x3)
    gridCenter = vector3(-1559.933837890625, -2605.013427734375, 1213.0),
}

Config.Exports              = {
    ['qs-housing-shell'] = {
        label = 'QS Housing (Shell)',
        export = [[{ model = '{MODEL}', stash = { maxweight = 1000000, slots = 5 } }]]
    },
    ['qs-housing-ipl'] = {
        label = 'QS Housing (IPL)',
        export = [[{
    exitCoords = {EXIT_COORDS},
    iplCoords = {SPAWN_COORDS},
    stash = { maxweight = 1000000, slots = 10 },
}]]
    },
    ['default'] = {
        label = 'Default',
        export = [[{
    spawnCoords = {SPAWN_COORDS},
    enterCoords = {EXIT_COORDS},
}]],
    },

    ['rtx_housing-shell'] = {
        label = 'RTX Housing (Shell)',
        export = [[["{MODEL}"] = {
    label = "{LABEL}",
    object = "{MODEL}",
    tags = {"Empty", "Apartment"},

    exitcoords = {coords = {EXIT_OFFSET_COORDS}, heading = {EXIT_HEADING}},
    managmentcoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    wardrobecoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    storagecoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    cookcoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me

    sinkcoords = {
        {coordswater = vector3(0.0, 0.0, 0.0), coordsplayer = vector3(0.0, 0.0, 0.0), heading = 0.0}, -- Change me
    },

    showercoords = {
        {coordswater = vector3(0.0, 0.0, 0.0), coordsplayer = vector3(0.0, 0.0, 0.0), heading = 0.0}, -- Change me
    },

    cleanpoints = {
        {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    },

    images = {},
}]]
    },
    ['rtx_housing-ipl'] = {
        label = 'RTX Housing (IPL)',
        export = [[["{MODEL}"] = {
    label = "{LABEL}",
    tags = {"Furnished", "Apartment"},

    exitcoords = {coords = {EXIT_COORDS}, heading = {EXIT_HEADING}},
    managmentcoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    wardrobecoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    storagecoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    cookcoords = {coords = vector3(0.0, 0.0, 0.0)}, -- Change me

    sinkcoords = {
        {coordswater = vector3(0.0, 0.0, 0.0), coordsplayer = vector3(0.0, 0.0, 0.0), heading = 0.0}, -- Change me
    },
    showercoords = {
        {coordswater = vector3(0.0, 0.0, 0.0), coordsplayer = vector3(0.0, 0.0, 0.0), heading = 0.0}, -- Change me
    },

    cleanpoints = {
        {coords = vector3(0.0, 0.0, 0.0)}, -- Change me
    },

    images = {},

    themes = {
        {
            id = "default",
            label = "Default",
            ipl = "",
            interiorId = 0,
        },
    },
}]]
    },

    ['esx_property-ipl'] = {
        label = 'ESX Property (IPL)',
        export = [[{
    label = "{LABEL}",
    value = "{MODEL}",
    positions = {
        Wardrobe = vec3(0.0, 0.0, 0.0), -- Change me
        Storage = vec3(0.0, 0.0, 0.0), -- Change me
    },
    type = "ipl",
    pos = {SPAWN_COORDS},
}]]
    },
    ['esx_property-shell'] = {
        label = 'ESX Property (Shell)',
        export = [[{
    label = "{LABEL}",
    value = "{MODEL}",
    positions = {
        Wardrobe = vector3(0.0, 0.0, 0.0), -- Change me
        Storage = vector3(0.0, 0.0, 0.0), -- Change me
    },
    type = "shell",
    pos = {EXIT_OFFSET_COORDS},
}]]
    },
    ['vms_housing-shell'] = {
        label = 'VMS Housing (Shell)',
        export = [[['{MODEL}'] = {
    label = '{LABEL}',
    tags = {'empty'},
    rooms = 1,
    model = '{MODEL}',
    doors = {
        x = {EXIT_OFFSET_X},
        y = {EXIT_OFFSET_Y},
        z = {EXIT_OFFSET_Z},
        heading = {EXIT_HEADING},
    },
    images = {},
}]]
    },

    ['ps-housing-ipl'] = {
        label = 'PS Housing (IPL)',
        export = [[["{MODEL}"] = {
    label = "{LABEL}",
    door = { x = {EXIT_X}, y = {EXIT_Y}, z = {EXIT_Z}, h = {EXIT_HEADING}, length = 1, width = 2 },
    imgs = {},
    shell = "{MODEL}",
}]]
    },
    ['ps-housing-shell'] = {
        label = 'PS Housing (Shell)',
        export = [[["{MODEL}"] = {
    label = "{LABEL}",
    doorOffset = { x = {EXIT_OFFSET_X}, y = {EXIT_OFFSET_Y}, z = {EXIT_OFFSET_Z}, h = {EXIT_HEADING}, width = 1.5 },
    stash = {
        maxweight = 100000,
        slots = 12,
    },
    imgs = {},
}]]
    },
}

Config.Debug                = true

--──────────────────────────────────────────────────────────────────────────────
-- Shell / IPL / MLO Editor Controls                                           [EDIT]
-- [INFO] Keybinds used in edit modes for interiors and placement tools.
--──────────────────────────────────────────────────────────────────────────────
ActionControls              = {
    leftClick              = { label = 'Left Click', codes = { 24 } },
    forward                = { label = 'Forward +/-', codes = { 33, 32 } },
    right                  = { label = 'Right +/-', codes = { 35, 34 } },
    up                     = { label = 'Up +/-', codes = { 52, 51 } },
    add_point              = { label = 'Add Point', codes = { 24 } },
    undo_point             = { label = 'Undo Last', codes = { 25 } },
    rotate_z               = { label = 'RotateZ +/-', codes = { 20, 73 } },
    rotate_z_scroll        = { label = 'RotateZ +/-', codes = { 17, 16 } },
    offset_z               = { label = 'Offset Z +/-', codes = { 44, 46 } },
    boundary_height        = { label = 'Z Boundary +/-', codes = { 20, 73 } },
    done                   = { label = 'Done', codes = { 191 } },
    cancel                 = { label = 'Cancel', codes = { 194 } },
    arrow_left             = { label = 'Previous', codes = { 174 } },
    arrow_right            = { label = 'Next', codes = { 175 } },
    -- Decorate (Modern Mode)
    place_object_on_ground = { label = 'Place Object on Ground', codes = { 47 } },
    toggle_free_mode       = { label = 'Toggle Free Mode', codes = { 167 } },
    toggle_cursor          = { label = 'Toggle Cursor', codes = { 166 } },
    toggle_editor_mode     = { label = 'Toggle Translate/Rotate', codes = { 311 } },
    toggle_gizmo_mode      = { label = 'Toggle Gizmo Mode', codes = { 244 } },
    toggle_free_camera     = { label = 'Toggle Free Camera', codes = { 170 } },
    focus_free_camera      = { label = 'Focus Object', codes = { 49 } },
    zoom                   = { label = 'Zoom +/-', codes = { 17, 16 } },

    -- DEPREACTED NEED TO CHECK
    set_any                = { label = 'Set', codes = { 24 } },
    set_position           = { label = 'Set Position', codes = { 24 } },
    add_garage             = { label = 'Add Garage', codes = { 24 } },
    increase_z             = { label = 'Z Boundary +/-', codes = { 180, 181 } },
    decrease_z             = { label = 'Z Boundary +/-', codes = { 21, 180, 181 } },
    change_player          = { label = 'Player +/-', codes = { 82, 81 } },
    change_shell           = { label = 'Change Shell +/-', codes = { 189, 190 } },
    select_player          = { label = 'Select Player', codes = { 191 } },
    change_outfit          = { label = 'Outfit +/-', codes = { 82, 81 } },
    delete_outfit          = { label = 'Delete Outfit', codes = { 178 } },
    select_vehicle         = { label = 'Vehicle +/-', codes = { 82, 81 } },
    spawn_vehicle          = { label = 'Spawn Vehicle', codes = { 191 } },
    leftApt                = { label = 'Previous Apartment', codes = { 174 } },
    rightApt               = { label = 'Next Apartment', codes = { 175 } },
    testPos                = { label = 'Test Pos', codes = { 47 } },
}
