Config = {}

Config.Debug = false
Config.ApplyDelay = 1000

-- The IPL choice is applied on resource start, player spawn, and command use.
-- Leave this at 0 unless another resource actively changes these IPLs later.
Config.ReapplyInterval = 0

-- Server commands require command.<name> ACE permission. Set either to false to disable.
Config.Commands = {
    switch = 'park_ipl',
    reapply = 'park_ipl_reapply'
}

-- Reapply after the streaming resource restarts, without losing server selections.
Config.MapResources = { 'fs_ls_park' }

-- The showcase menu previews seasons locally, without running shared admin commands.
Config.LocalPreviewResources = { fs_main = { fs_legion_park = true } }

-- Mandatory closures run after every variant. They have no command overrides.
Config.FixedIpls = {
    { name = 'niirl_hw_close', unlessResource = 'fs_harmony_wedding' },
    { name = 'niirl_lawyer_close', unlessResource = 'fs_citypark_law' }
}

Config.IplGroups = {
    {
        name = 'fs_legion_park',
        label = 'Legion Park',
        defaultChoice = 'summer',
        -- While fs_ls_mapping_halloween_2026 is started it takes the park over, so
        -- starting the Halloween addon is all it takes to switch the park across,
        -- unless a usable manual selection is active. Switch everyone to the others
        -- with /park_ipl summer, and hand the park back with /park_ipl auto.
        whenStarted = {
            { resource = 'fs_ls_mapping_halloween_2026', choice = 'halloween' }
        },
        choices = {
            summer = {
                load = {
                    'niirl_park_summer',
                    'niirl_park_distantlights',
                    'niirl_park_lodlights'
                },
                unload = {
                    'niirl_park_winter',
                    'niirl_park_halloween',
                    'fs_park_halloween_2026_lodlights',
                    'fs_park_halloween_2026_distantlights'
                }
            },
            winter = {
                load = {
                    'niirl_park_winter',
                    'niirl_park_distantlights',
                    'niirl_park_lodlights'
                },
                unload = {
                    'niirl_park_summer',
                    'niirl_park_halloween',
                    'fs_park_halloween_2026_lodlights',
                    'fs_park_halloween_2026_distantlights'
                }
            },
            -- Each variant carries its own lodlight pair and they are switched with
            -- the mapping, so no set is left glowing over lamps that are no longer
            -- there. The park's own niirl_park_* pair loads by default with
            -- fs_ls_park, so the Halloween choice has to unload it and summer and
            -- winter have to put it back. The parent (distantlights) is loaded
            -- before its child and unloaded after it.
            halloween = {
                -- Offered on every install, but the ymaps live in the addon. Without
                -- it started the switcher refuses the choice instead of unloading
                -- summer and leaving the park bare.
                requires = 'fs_ls_mapping_halloween_2026',
                load = {
                    'niirl_park_halloween',
                    'fs_park_halloween_2026_distantlights',
                    'fs_park_halloween_2026_lodlights'
                },
                unload = {
                    'niirl_park_summer',
                    'niirl_park_winter',
                    'niirl_park_lodlights',
                    'niirl_park_distantlights'
                }
            }
        }
    },
    -- These future interiors remain manually configurable.
    {
        name = 'fs_legion_park_flower_shop',
        label = 'Flower Shop MLO Preparation',
        defaultChoice = 'enabled',
        choices = {
            disabled = {
                unload = { 'niirl_flora_close' }
            },
            enabled = {
                load = { 'niirl_flora_close' }
            }
        }
    },
    {
        name = 'fs_legion_park_flower_shop_apartments',
        label = 'Flower Shop Apartments MLO Preparation',
        defaultChoice = 'enabled',
        choices = {
            disabled = {
                unload = { 'niirl_apt_close' }
            },
            enabled = {
                load = { 'niirl_apt_close' }
            }
        }
    }
}
