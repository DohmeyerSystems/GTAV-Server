# Prompt Anim Core - Documentation

Complete documentation for the gym equipment system with advanced location management, dynamic equipment spawning, and boxing ring features.

---

## Table of Contents

- [Overview](#overview)
- [Configuration](#configuration)
  - [Location Structure](#location-structure)
  - [Clear Location Feature](#clear-location-feature)
  - [Equipment Types](#equipment-types)
  - [Boxing Ring](#boxing-ring)
- [Gym Builder](#gym-builder)
- [Exports API](#exports-api)
  - [Location Management](#location-management)
  - [Equipment Management](#equipment-management)
  - [Utility Functions](#utility-functions)
  - [Client Exports](#client-exports)
- [Usage Examples](#usage-examples)
- [Advanced Features](#advanced-features)
  - [Hooks (Custom Logic)](#hooks-custom-logic)
  - [Sound Cues](#sound-cues)
  - [Rest Animation](#rest-animation)
  - [Client-Server Synchronization](#client-server-synchronization)

---

## Overview

Prompt Anim Core is a comprehensive gym equipment system for FiveM that provides:
- Dynamic gym location management
- Multiple equipment types with synchronized animations
- Boxing ring for PvP matches
- Automatic object clearing for gym locations
- Integration with ox_target and ox_lib
- Client-server synchronization
- Resource-based cleanup

---

## Configuration

### Location Structure

Locations are defined in `config/config_c.lua` under the `locations` table:

```lua
locations = {
    ['location_name'] = {
        coords = vec3(x, y, z),           -- Required: Center point of the gym
        renderDistance = 100.0,            -- Optional: Custom render distance (default from main config)
        
        clearLocation = {                  -- Optional: Clear default objects from location
            radius = 20.0,                 -- Radius around coords to clear objects
            additionalObjects = {          -- Additional models to clear (beyond clearLocationModels)
                "prop_custom_model_1",
                "prop_custom_model_2"
            }
        },
        
        props = {                          -- Equipment to spawn at this location
            speedbag = {
                vec4(x, y, z, heading),
                vec4(x, y, z, heading)
            },
            leg_press = {
                vec4(x, y, z, heading)
            },
            bench = {
                -- Simple format: bar attaches to player
                vec4(x, y, z, heading),
                -- Extended format: bar spawns at fixed position
                {coords = vec4(x, y, z, h), bar = vec4(x, y, z, h)}
            }
        }
    }
}
```

#### Location Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `coords` | `vector3` | ✅ | Center coordinates of the gym location |
| `renderDistance` | `number` | ❌ | Custom render distance (overrides global setting) |
| `clearLocation` | `table` | ❌ | Configuration for clearing default objects |
| `props` | `table` | ❌ | Equipment to spawn at this location |

### Clear Location Feature

The `clearLocation` feature automatically hides default game objects (like vanilla gym equipment) when players enter your custom gym location.

```lua
clearLocation = {
    radius = 20.0,              -- Search radius around location coords
    additionalObjects = {       -- Additional models to hide
        "your_custom_model",
        "another_model"
    }
}
```

**How it works:**
1. When a player enters the gym location, the system searches for objects within the specified radius
2. Objects matching models from `clearLocationModels` (global) and `additionalObjects` (local) are hidden
3. Hidden objects are tracked and automatically restored when the player leaves
4. Objects are also restored on script restart

**Global Clear Models** (defined in `clearLocationModels`):
- Bench press variants (`prop_muscle_bench_*`)
- Exercise bikes (`prop_exer_bike_*`)
- Weight equipment (`prop_weight_*`, `prop_barbell_*`)
- Yoga mats (`prop_yoga_mat_*`)
- Pull-up bars and dip bars
- Prison gym equipment

### Equipment Types

Available equipment types with their configurations:

| Equipment Type | Model | Description |
|---------------|-------|-------------|
| `bench` | `vision_gymbarbell` | Bench press (supports bar attachment) |
| `vin_chu` | `vin_chu` | Pull-up bar |
| `leg_press` | `vision_gymlegpress` | Leg press machine |
| `speedbag` | `vision_gymspeedbagwall` | Wall-mounted speed bag |
| `gymbike` | `vision_gymbike` | Stationary bike |
| `gymlatpull` | `vision_gymlatpull` | Lat pulldown machine |
| `gympullmachine1` | `vision_gympullmachine1` | Seated cable row |
| `gympullmachine2` | `vision_gympullmachine2` | Chest press machine |
| `gymrowpull` | `vision_gymrowpull` | Rowing pull machine |
| `gymspeedbag` | `vision_gymspeedbag` | Free-standing speed bag |
| `benchpress` | `prompt_m25_gymbench` | Bench press with rack (Mansion DLC animation) |
| `pullupbar` | `prompt_m25_gympullup` | Pull-up bar (Mansion DLC animation) |
| `pushups` | `prop_yoga_mat_02` | Push-up mat |
| `situps` | `prop_yoga_mat_02` | Sit-up mat |
| `yogamat` | `prop_yoga_mat_02` | Yoga mat (pose sequence) |
| `treadmill` | `apa_p_apdlc_treadmill_s` | Treadmill (continuous, three speeds) |

**Machines that share a prop model** — `pushups`, `situps` and `yogamat` all use `prop_yoga_mat_02`, so a single placed mat offers **one target option per exercise** instead of needing a mat each. This is automatic: the target lists every equipment type whose `model` matches the placed one, and the exercise the player picks is relayed to other players and to late joiners so everyone sees the same one. Add another mat exercise to `config.props` and it appears on existing mats with no extra wiring.

Each equipment type includes:
- `model` - Prop model hash/name
- `animations` - Object animation dictionaries
- `playerAnimation` - Player animation and positioning
- `prop` - Optional attached props (e.g., barbell)
- `muscles` - Cosmetic muscle labels shown in the training summary
- `sequence` - Pose ladder (yoga mat): `E` advances a pose, `X` exits through the current pose's clip
- `modes` - Speed ladder (treadmill): `E` steps up, stats tick per completed loop cycle
- `noPin` - Skip the seat freeze-pin, for machines whose clips carry root motion

**One `E` press is one repetition.** There is no per-press repeat count — a
player performs a set by pressing `E` for each rep. (A `repetitions` key was
documented here in earlier versions; nothing ever read it, and it has been
removed from the shipped config.)

### Boxing Ring

Boxing ring configuration for PvP matches:

```lua
boxingRing = {
    enable = true,                          -- Enable/disable boxing ring feature
    model = "vision_gymboxingring",         -- Boxing ring model
    coords = {                              -- Spawn locations
        vec4(x, y, z, heading),
        vec4(x, y, z, heading)
    }
}
```

---

## Gym Builder

`/gymcreator` opens the **Gym Builder** — a custom NUI panel (not the old ox_lib debug menu, which has been removed along with the old ox_lib group menu). Access is gated the same as before, by `gymCreator.restricted`/`canAccess` in `config/config_s.lua`.

The panel lists every gym location in three groups:

- **Groups** — fully editable. Create a group, then add/move/delete props by placing them in the world (scroll to rotate, Enter to place). Every action — creating a group, adding a prop, moving a prop, deleting a prop — **auto-persists immediately** to `groups/saved_groups.json`; there is no Save button. Props spawn live and incrementally, so the gym is always in sync with what's on disk.
- **Config locations** (from `config/config_c.lua`) — shown **read-only**.
- **Script locations** (registered by other resources via `CreateGymLocation`) — shown **read-only**, grouped by the resource that created them.

Read-only (config and script) locations each expose two overridable flags in the panel:

- `requireMembership` — require membership to use equipment at that location
- `blip` — show a map blip for that location

Toggling either flag from the panel does **not** edit `config_c.lua` or the owning script — it writes a per-location override to `groups/location_overrides.json` and pushes it live if the location is currently active. Precedence is: **UI override > the value the export/config passed > engine default**. Config locations and legacy `CreateGymLocation` calls that never set `requireMembership`/`blip` are unaffected until you set an override, and continue to work exactly as before.

The in-world placement view shows a heading arrow (in front of the prop, pointing along its facing) and a green dot marking where the player will stand/sit for that equipment type. There is no wall or collision detection — placement is purely visual guidance.

---

## Exports API

### Location Management

#### `CreateGymLocation`

Creates a new gym location with optional equipment.

```lua
exports['prompt_anim_core_2_new']:CreateGymLocation(locationName, data)
```

**Parameters:**
- `locationName` (string) - Unique identifier for the location
- `data` (table) - Location configuration
  - `coords` (vector3) **Required** - Center point coordinates
  - `renderDistance` (number) - Optional custom render distance
  - `requireMembership` (boolean) - Optional explicit membership requirement for this location. `true` = always requires membership, `false` = never requires it. When omitted, the standard membership rules apply (global toggle, exempt list, group flag). Ignored while the membership system is disabled.
  - `blip` (boolean) - Optional, default `true`. Set `false` to create this location without a map blip (useful for gyms inside interiors — prisons, police stations).
  - `clearLocation` (table) - Optional object clearing configuration
    - `radius` (number) - Clearing radius
    - `additionalObjects` (string[]) - Additional models to clear
  - `props` (table) - Optional equipment configuration
    - Key: Equipment type name
    - Value: Array of vector4 coordinates

**Returns:**
- `success` (boolean) - True if location was created
- `error` (string?) - Error message if creation failed

**Example:**
```lua
local success, error = exports['prompt_anim_core_2_new']:CreateGymLocation('sandy_gym', {
    coords = vec3(1850.0, 3700.0, 34.0),
    renderDistance = 100.0,
    clearLocation = {
        radius = 25.0,
        additionalObjects = {
            "prop_old_gym_equipment"
        }
    },
    props = {
        speedbag = {
            vec4(1855.0, 3705.0, 34.0, 90.0),
            vec4(1855.0, 3707.0, 34.0, 90.0)
        },
        leg_press = {
            vec4(1860.0, 3700.0, 34.0, 180.0)
        }
    }
})

if not success then
    print("Error creating gym: " .. (error or "unknown"))
end
```

---

#### `RemoveGymLocation`

Removes an entire gym location and all its equipment.

```lua
exports['prompt_anim_core_2_new']:RemoveGymLocation(locationName)
```

**Parameters:**
- `locationName` (string) - Location identifier to remove

**Returns:**
- `success` (boolean) - True if location was removed

**Example:**
```lua
local success = exports['prompt_anim_core_2_new']:RemoveGymLocation('sandy_gym')
```

---

#### `GetDynamicLocation`

Returns the stored record of a dynamically created location (created via `CreateGymLocation`), or `nil` for config locations / unknown names.

```lua
local record = exports['prompt_anim_core_2_new']:GetDynamicLocation(locationName)
-- record = { coords, renderDistance?, props, requireMembership?, _createdBy? }
```

---

#### `SetLocationMembership`

Updates a dynamic location's membership requirement live (no reload needed). Used internally by the Gym Builder's membership toggle; available for your own systems too.

```lua
local success = exports['prompt_anim_core_2_new']:SetLocationMembership(locationName, requireMembership)
```

**Parameters:**
- `locationName` (string) - Dynamic location identifier
- `requireMembership` (boolean|nil) - `true`/`false` to force, `nil` to fall back to standard rules

**Returns:**
- `success` (boolean) - `false` if the location doesn't exist or isn't dynamic

---

#### `SetLocationBlip`

Updates a dynamic location's map blip live (no reload needed). Twin of `SetLocationMembership`. Used internally by the Gym Builder's blip toggle; available for your own systems too.

```lua
local success = exports['prompt_anim_core_2_new']:SetLocationBlip(locationName, enabled)
```

**Parameters:**
- `locationName` (string) - Dynamic location identifier
- `enabled` (boolean) - `true` to show a blip, `false` to hide it

**Returns:**
- `success` (boolean) - `false` if the location doesn't exist or isn't dynamic

---

### Equipment Management

#### `AddEquipmentToLocation`

Adds equipment to an existing gym location.

```lua
exports['prompt_anim_core_2_new']:AddEquipmentToLocation(locationName, equipmentType, coords)
```

**Parameters:**
- `locationName` (string) - Target location identifier
- `equipmentType` (string) - Type of equipment to add
- `coords` (vector4 or vector4[]) - Single position or array of positions

**Returns:**
- `success` (boolean) - True if equipment was added
- `count` (number?) - Number of equipment pieces added

**Example:**
```lua
-- Add single equipment
local success, count = exports['prompt_anim_core_2_new']:AddEquipmentToLocation(
    'sandy_gym',
    'leg_press',
    vec4(100.0, 200.0, 50.0, 180.0)
)

-- Add multiple equipment at once
local success, count = exports['prompt_anim_core_2_new']:AddEquipmentToLocation(
    'sandy_gym',
    'speedbag',
    {
        vec4(100.0, 200.0, 50.0, 90.0),
        vec4(100.0, 202.0, 50.0, 90.0),
        vec4(100.0, 204.0, 50.0, 90.0)
    }
)

print(string.format("Added %d pieces of equipment", count))
```

---

#### `RemoveEquipmentFromLocation`

Removes equipment from a gym location.

```lua
exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation(locationName, equipmentType, coords, tolerance)
```

**Parameters:**
- `locationName` (string) - Target location identifier
- `equipmentType` (string) - Type of equipment to remove
- `coords` (vector4 or vector4[] or nil) - Specific positions to remove, or nil to remove all
- `tolerance` (number?) - Distance tolerance for position matching (default: 0.1)

**Returns:**
- `success` (boolean) - True if equipment was removed
- `count` (number?) - Number of equipment pieces removed

**Example:**
```lua
-- Remove all leg presses from location
local success, count = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation(
    'sandy_gym',
    'leg_press',
    nil
)

-- Remove specific equipment by position (with tolerance)
local success, count = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation(
    'sandy_gym',
    'speedbag',
    vec4(100.0, 200.0, 50.0, 90.0),
    0.5  -- 0.5 meter tolerance
)

print(string.format("Removed %d pieces of equipment", count))
```

---

### Utility Functions

#### `GetLocationEquipment`

Retrieves all equipment at a specific location.

```lua
exports['prompt_anim_core_2_new']:GetLocationEquipment(locationName)
```

**Parameters:**
- `locationName` (string) - Location identifier

**Returns:**
- `equipment` (table<string, vector4[]>?) - Map of equipment types to position arrays, or nil if location doesn't exist

**Example:**
```lua
local equipment = exports['prompt_anim_core_2_new']:GetLocationEquipment('sandy_gym')
if equipment then
    for equipmentType, positions in pairs(equipment) do
        print(string.format("%s: %d pieces", equipmentType, #positions))
        for i, pos in ipairs(positions) do
            print(string.format("  #%d: %.2f, %.2f, %.2f (heading: %.2f)", 
                i, pos.x, pos.y, pos.z, pos.w))
        end
    end
end
```

---

#### `GetAllLocations`

Returns all gym locations and their data.

```lua
exports['prompt_anim_core_2_new']:GetAllLocations()
```

**Returns:**
- `locations` (table<string, table>) - Map of location names to location data

**Example:**
```lua
local locations = exports['prompt_anim_core_2_new']:GetAllLocations()
for locationName, locationData in pairs(locations) do
    print(string.format("Location: %s at %s", locationName, locationData.coords))
    if locationData.clearLocation then
        print(string.format("  Clear radius: %.2f", locationData.clearLocation.radius))
    end
end
```

---

#### `GetAvailableEquipmentTypes`

Returns all available equipment types defined in the configuration.

```lua
exports['prompt_anim_core_2_new']:GetAvailableEquipmentTypes()
```

**Returns:**
- `types` (string[]) - Array of equipment type names

**Example:**
```lua
local types = exports['prompt_anim_core_2_new']:GetAvailableEquipmentTypes()
print("Available equipment types:")
for _, equipmentType in ipairs(types) do
    print("  - " .. equipmentType)
end
-- Output: bench, vin_chu, leg_press, speedbag, gymbike, etc.
```

---

### Client Exports

Busy-state query + self-service cancel for the local player, so other scripts (death, cuff, admin-teleport, jobs) can detect that a player is pinned to a machine and pull them out cleanly instead of leaving them frozen.

#### `IsPlayerAnimated`

```lua
local animating, spotId = exports['prompt_anim_core_2_new']:IsPlayerAnimated()
```

**Returns:**
- `animating` (boolean) - Is the local player currently using a machine?
- `spotId` (string?) - The occupied spot id (`'<location>:<type>:<n>'`)

#### `StopPlayerAnim`

```lua
local stopped = exports['prompt_anim_core_2_new']:StopPlayerAnim(instant)
```

**Parameters:**
- `instant` (boolean?) - `true` forces cleanup even mid-rep (use for death / being dragged away); default is a graceful stop like the X keybind

**Returns:**
- `stopped` (boolean) - `false` if nothing was active

**Example — free the ped on death:**
```lua
AddEventHandler('baseevents:onPlayerDied', function()
    exports['prompt_anim_core_2_new']:StopPlayerAnim(true)
end)
```

---

## Usage Examples

### Creating a Complete Gym on Resource Start

```lua
AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    
    -- Create a new gym location with equipment and object clearing
    local success, error = exports['prompt_anim_core_2_new']:CreateGymLocation('custom_gym', {
        coords = vec3(500.0, 500.0, 100.0),
        renderDistance = 75.0,
        clearLocation = {
            radius = 30.0,
            additionalObjects = {
                "prop_old_equipment"
            }
        },
        props = {
            speedbag = {
                vec4(505.0, 505.0, 100.0, 90.0),
                vec4(505.0, 507.0, 100.0, 90.0)
            },
            leg_press = {
                vec4(510.0, 500.0, 100.0, 180.0)
            },
            gymbike = {
                vec4(515.0, 498.0, 100.0, 270.0),
                vec4(515.0, 500.0, 100.0, 270.0)
            },
            bench = {
                -- Simple format: bar attaches to player
                vec4(520.0, 505.0, 100.0, 0.0),
                -- Extended format: bar at fixed position
                {
                    coords = vec4(520.0, 510.0, 100.0, 0.0),
                    bar = vec4(520.0, 510.0, 100.8, 0.0)
                }
            }
        }
    })
    
    if success then
        print("Custom gym created successfully!")
    else
        print("Failed to create gym: " .. (error or "unknown error"))
    end
end)
```

### Dynamic Equipment Management

```lua
-- Add equipment dynamically during gameplay
RegisterCommand('addgymequip', function(source, args)
    local equipmentType = args[1] or 'speedbag'
    local coords = GetEntityCoords(PlayerPedId())
    local heading = GetEntityHeading(PlayerPedId())
    
    local success, count = exports['prompt_anim_core_2_new']:AddEquipmentToLocation(
        'custom_gym',
        equipmentType,
        vec4(coords.x, coords.y, coords.z, heading)
    )
    
    if success then
        print(string.format("Added %d x %s", count, equipmentType))
    else
        print("Failed to add equipment")
    end
end)

-- Remove nearby equipment
RegisterCommand('removegymequip', function(source, args)
    local equipmentType = args[1] or 'speedbag'
    local coords = GetEntityCoords(PlayerPedId())
    
    local success, count = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation(
        'custom_gym',
        equipmentType,
        vec4(coords.x, coords.y, coords.z, 0.0),
        5.0  -- 5 meter tolerance
    )
    
    if success then
        print(string.format("Removed %d x %s", count, equipmentType))
    else
        print("Failed to remove equipment")
    end
end)
```

### Automatic Cleanup on Resource Stop

```lua
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    
    -- Cleanup is automatic, but you can manually remove if needed
    exports['prompt_anim_core_2_new']:RemoveGymLocation('custom_gym')
    print("Gym cleaned up")
end)
```

### Inspecting Gym Locations

```lua
RegisterCommand('listgyms', function()
    local locations = exports['prompt_anim_core_2_new']:GetAllLocations()
    
    print("=== Gym Locations ===")
    for locationName, locationData in pairs(locations) do
        print(string.format("\nLocation: %s", locationName))
        print(string.format("  Coords: %s", locationData.coords))
        print(string.format("  Render Distance: %.2f", locationData.renderDistance or 100.0))
        
        if locationData.clearLocation then
            print(string.format("  Clear Radius: %.2f", locationData.clearLocation.radius))
            if locationData.clearLocation.additionalObjects then
                print(string.format("  Additional Clear Objects: %d", #locationData.clearLocation.additionalObjects))
            end
        end
        
        local equipment = exports['prompt_anim_core_2_new']:GetLocationEquipment(locationName)
        if equipment then
            local totalEquipment = 0
            for equipType, positions in pairs(equipment) do
                totalEquipment = totalEquipment + #positions
                print(string.format("  - %s: %d units", equipType, #positions))
            end
            print(string.format("  Total Equipment: %d", totalEquipment))
        end
    end
end)
```

---

## Advanced Features

### Resource-Based Cleanup

The system automatically tracks which resource created each location and equipment. When a resource stops, all its gym locations and equipment are automatically removed and synchronized to all clients.

```lua
-- Resource A creates a gym
exports['prompt_anim_core_2_new']:CreateGymLocation('resource_a_gym', {...})

-- When Resource A stops, 'resource_a_gym' is automatically removed
```

### Multi-Format Bench Configuration

Benches support two coordinate formats:

```lua
-- Simple format: Barbell attaches to player during exercise
bench = {
    vec4(100.0, 200.0, 50.0, 0.0)
}

-- Extended format: Barbell spawns at fixed world position
bench = {
    {
        coords = vec4(100.0, 200.0, 50.0, 0.0),  -- Bench position
        bar = vec4(100.0, 200.0, 50.8, 0.0)       -- Barbell position
    }
}
```

### Hooks (Custom Logic)

Per-spot gates and lifecycle reactions live in the `hooks/` folder — `hooks_server.lua` (authoritative), `hooks_client.lua` (visibility / local reactions), and `hooks_shared.lua` (evaluated on BOTH sides). The live files are auto-created from the bundled `.example` templates on first start; edit the live files, they survive updates.

Feature key is `anim`; spot ids look like `'<locationName>:<equipType>:<n>'` (e.g. `'vinewood:speedbag:1'`).

**Events per spot (global and/or per-entry):**
- `canUse(ctx)` — return `false` to block the interaction (server side is authoritative)
- `onStart(ctx)` — fired once when the player is posed and the session begins
- `onRep(ctx)` — fired for every **completed** rep (server side) — the place to wire XP, drug, or third-party stat systems
- `onEnd(ctx)` — fired once when the spot is freed (stop, disconnect, or forced)

Every handler runs in `pcall` and **fails open** — a broken hook never blocks play and never crashes the resource.

```lua
-- hooks/hooks_server.lua
return {
    anim = {
        global = {
            canUse = function(ctx)
                -- e.g. block during a server event
                return not GlobalState.lockdown
            end,
        },
        entries = {
            ['vinewood:speedbag:1'] = {
                onStart = function(ctx) print(ctx.source, 'started', ctx.spotId) end,
            },
        },
    },
}
```

### Stats — the list, adding a stat, exports

The stat set is one ordered list in `config/config_s.lua`:

```lua
stats = {
    definitions = {
        { name = 'speed',         decay = 0.02,  icon = 'person-running', iconColor = '#3b82f6', colorScheme = 'blue'   },
        { name = 'stamina',       decay = 0.02,  icon = 'heart-pulse',    iconColor = '#22c55e', colorScheme = 'green'  },
        { name = 'combat',        decay = 0.015, icon = 'hand-fist',      iconColor = '#ef4444', colorScheme = 'red'    },
        { name = 'strength',      decay = 0.01,  icon = 'shield-halved',  iconColor = '#f59e0b', colorScheme = 'yellow' },
        { name = 'lung_capacity', decay = 0.01,  icon = 'water',          iconColor = '#06b6d4', colorScheme = 'cyan'   },
    },
    rates = { gymbike = { stamina = 0.1, lung_capacity = 0.05 }, ... },
    decrease = { enable = true, multiplier = 1.0 },
}
```

Everything else follows from it: storage defaults, the decay loop, the `/gymstats` menu, the training summary and the stat exports. Order = display order.

| Stat | Trained by | Effect (`applyGymStats`, `config/client.lua`) |
|---|---|---|
| `speed` | leg press, treadmill | sprint speed |
| `stamina` | bike, rowing, yoga, mats, pull-ups, treadmill | stamina regen, swim speed, sprint |
| `combat` | speed bags, wing chun dummy | melee damage |
| `strength` | pulls, bench, mats | melee resistance, health regen |
| `lung_capacity` | bike, rowing, treadmill | underwater breath: 10 s at 0 up to 50 s at 100 (the engine's cap) |

**Adding a stat** (say `flexibility`):

1. Append `{ name = 'flexibility', decay = 0.01, icon = 'child-reaching', iconColor = '#a855f7', colorScheme = 'grape' }` to `definitions`
2. Grant it in `rates`: `yogamat = { stamina = 0.1, flexibility = 0.2 }`
3. Add `stats_flexibility_title` and `stats_flexibility_desc` to every `locales/*.json` you ship
4. Optional: its gameplay effect — one line in `applyGymStats` (`config/client.lua`)
5. Optional: a `providerMap` entry per third-party provider that has an equivalent skill; an unmapped stat is simply not pushed

No engine file changes. `/gymstats`, the training summary, decay and the exports pick it up at the next restart.

**Upgrading with an old `config_s.lua`:** a config without `definitions` keeps working — the engine logs `config_s.lua has no stats.definitions (pre-1.7 config)` and runs the original four with that file's `decrease.<stat>` values. Lung capacity only exists once the new `definitions` block is in your config.

**Stat exports** — `GetStats` / `UpdateStats` / `AddStats` / `RemoveStats` (server) and `GetStats` (client), rtx_gym-compatible names. Contract and examples in `exports.md`.

### Supplements — item buffs and the shop

Any inventory item can grant a timed gym buff. anim_core ships **no items**: `supplements.items` in `config/config_s.lua` names items your server already has — QBCore's `twerks_candy` / `water_bottle` / `coffee`, ox_inventory's `water`, MXC utility_vending's sodas and chocolates. Only names your inventory actually knows are watched for use; the boot log lists them:

```
[SUPPLEMENTS] 4 of 14 mapped items found: coffee, snikkel_candy, twerks_candy, water_bottle
```

```lua
supplements = {
    enable = 'auto',      -- off under a third-party stat provider unless forced with true
    inventory = 'auto',   -- 'ox_inventory' | 'qb' | 'none'
    items = {
        twerks_candy = { duration = 5, cooldown = 5, gains = { stamina = 1.10 } },
        water_bottle = { exhaustion = 'clear' },
        protein      = { duration = 60, cooldown = 60, gains = { strength = 1.15 }, decay = { strength = 0.5 } },
    },
}
```

| Field | Effect |
|---|---|
| `gains = { stat = mult }` | multiplies what a rep grants while active |
| `decay = { stat = mult }` | multiplies that stat's decay while active (`0.5` = half as fast, `0` = frozen) |
| `exhaustion = 'clear'` | wipes muscle fatigue on use |
| `duration`, `cooldown` | minutes, real time — they keep running while the player is offline |

Active buffs show as icons with a draining ring in a screen corner; turn it off or move it with `buffHud` in `config_c.lua` (`enable`, `position`).

**Hooks.** The shop and the buffs answer to `hooks/` like the machines do. Feature `shop`: `canOpen` (server and client), `canBuy` (server — return false and the purchase is refused, nothing is charged), `onBuy` (`ctx.code` is `bought` or `consumed`), `onOpen` / `onClose` (client). Feature `supplements`, keyed by item name: `canActivate` (blocks a buff however it started — shop, inventory use, or the export), `onActivate`, `onExpire`. Every handler is pcall'd and fails open.

Overlapping buffs take the **highest** multiplier per stat; they never stack. Buffs persist (`gym_supplements` metadata on QB/QBX/ESX, `stats/player_supplements.json` on standalone).

**How use is observed.** ox_inventory: through its `usedItem` event, no changes to your items. qb-inventory: qb-core allows one handler per item, so anim_core registers only names nobody else owns and logs the ones it skipped — expect most default consumables to be owned by `qb-smallresources`; those still work through the shop's instant-consume path.

**Third-party stat providers.** With `stats.provider` set, supplements default to **off** (the provider's own booster items may already scale gains). Force with `enable = true`; a boot warning names any mapped item that looks like a provider booster (`protein`, `creatine`, `preworkout`, `testosterone`).

**Turning the shop off.** `supplements.shop.enable = false` in `config_s.lua` removes it everywhere: placed shops stop offering a menu, map vending machines are left alone, and the server refuses any purchase. Item buffs keep working — `supplements.enable = false` is the switch for those. To keep placed shops but leave the map's machines alone, empty `shop.worldModels` in `config_c.lua` instead.

**The shop.** Place a **Supplement Shop** from the Gym Builder like any machine. It sells `supplements.shop.items` at your prices, charging `moneyType`; a prop model listed in `supplements.shop.byModel` sells its own rows instead (rows may share one item and name a hand `prop` for the animation, so the shipped lists are GTA's own snacks and drinks: Meteorite, EgoChaser, P's & Q's, Sprunk, eCola, Junk Energy, five coffees, each with a label and a price); the item lands in the bag and buffs on use. If the item cannot be given (no inventory, bag full, name unknown to the inventory) the buff applies on the spot instead. Set `supplements.shop.instantUse = true` (or `instantUse = true` on one row) to always consume at the machine, even where the inventory could carry it. A consumed purchase plays the item's `use` animation (`eat`, `drink` or `coffee`, clips and hand props in `config_c.lua` `useAnims`); items used from an inventory are animated by the inventory. The menu is a hologram beside the machine: ↑ ↓ or the mouse wheel to browse, E or Enter to buy (the menu closes and the player steps up to the machine for the purchase animation), Backspace to close; servers where the plane cannot stream get the same menu as an overlay. While the menu is open the browsing player's own body is hidden from their view (`shop.hidePed`), since it otherwise stands between the camera and the panel; it returns for the purchase. The view can also move to a fixed shot of the machine (`shop.camera`: `offset`, `look`, `fov`, `blend`, `side` — `auto` flips it to whichever side sees the panel past the player — and `enable = false` to keep the normal view). The purchase plays a machine sound (`buyAnim.sounds`: our own `snack` / `sprunk` / `coffee` clips from the `promptgym` bank, each with a time; a game soundset such as `PURCHASE` from `HUD_LIQUOR_STORE_SOUNDSET` works the same way). Model, hologram offset and whether the panel follows the camera (`faceCamera`) are in `config_c.lua` (`props.supplement_shop`), with per-model overrides of those and of the purchase spot in `shop.byModel`. Stand next to a machine and run `/gymshoptune` (Gym Builder permission) for a live tuner: nudge the panel and the stand spot, loop the purchase animation, and print the ready-made `byModel` line; pick any prop, but avoid one a vending script claims. Vending machines that are already in the map open the same shop when their model is listed in `shop.worldModels` (snack, soda, water and coffee machines by default), nothing to place. The list is skipped while any resource named in `shop.worldSkipIf` is running (MXC's `cfx-mxc-vendingmachines` and `utility_vending` by default), because those own the same props — placed shops keep working, and since their sodas, chocolates and coffee are in the mapping, their machines still start anim_core buffs. Running one of them? You don't need our shop at all — add anim_core's item names to their config; the buff fires on use.

**Player feedback.** Toasts on start, expiry and cooldown; active buffs at the bottom of `/gymstats`; a `(×1.15)` marker on boosted stats in the training summary.

### Third-Party Stat Providers (rtx_gym / vms_gym / OT_skills / devhub_skillTree)

If your server already runs **rtx_gym**, **vms_gym**, **OT_skills**, or **devhub_skillTree** for its stat/XP economy, anim_core can feed **their** database instead of its own — every completed rep is pushed through the provider's public exports, and anim_core becomes the equipment + animation layer. Set it in `config/config_s.lua`:

```lua
stats = {
    enable = true,
    provider = 'vms_gym', -- 'internal' | 'rtx_gym' | 'vms_gym' | 'OT_skills' | 'devhub_skillTree'
    providerMap = {
        vms_gym = {
            speed = 'condition', stamina = 'condition',
            combat = 'strenght', strength = 'strenght', -- 'strenght' = vms's exact (misspelled) skill name
        },
        rtx_gym = { ... }, -- fill with the stat names from rtx_gym's own documentation
        OT_skills = {
            strength = 'strength', stamina = 'stamina',
            combat = 'strength', speed = 'stamina', -- OT ships no unarmed/agility skill; remap if you registered your own
        },
        devhub_skillTree = {
            -- devhub feeds a whole CATEGORY, not per-stat: all four point at one
            -- category ('personal' = its built-in fitness tree). Split across
            -- categories only if you built them.
            strength = 'personal', stamina = 'personal',
            combat = 'personal', speed = 'personal',
        },
    },
    xpScale = { -- XP-based providers only (see below)
        OT_skills = 1.0,
        devhub_skillTree = 20,
    },
}
```

With a provider set:
- Per-rep gains go to the provider (`AddStats` / `addSkill` / `addXP` / `addXp`), mapped through `providerMap`. anim_core's own stat storage is never written.
- The provider owns **decay, item boosters, and gameplay effects** — anim_core's stat decay loop and its own sprint/melee/resistance modifiers are disabled automatically (no double-buffing).
- `/gymstats` shows the provider's values; with vms_gym, OT_skills, and devhub_skillTree it opens the provider's own menu.
- Provider booster items (e.g. vms steroids) only multiply the provider's *internal* training loop — to make them apply to anim_core reps too, scale the deltas in `server.statMultiplier` (`config/server.lua`).
- If the provider resource isn't started, gains are dropped with a console warning (never silently written to the wrong store).

**XP-based providers (OT_skills, devhub_skillTree).** These store *XP*, not a 0–100 stat. anim_core's small per-rep stat deltas (e.g. `0.1`–`0.4`) are pushed as XP; fractional XP is banked per player and flushed as whole XP (nothing lost to rounding). `stats.xpScale` is **per-provider** because each system needs a different magnitude:
- **OT_skills** — reps fire every 1–2s, so the raw deltas already land near a natural XP-per-minute pace; `1.0` needs no per-machine retuning.
- **devhub_skillTree** — feeds a *category* (skills inside are unlocked with points, not per-stat). Its levels need ~100 XP, so it wants a bigger push — default `20`. All gym XP goes to the mapped category (`personal` by default = devhub's fitness tree: Run Faster, More Stamina, More Max HP…).

For any other stat/XP system, use the `onRep` hook instead.

### Training summary

When a player leaves a machine they receive one notification naming the muscles
worked, the reps performed, and each stat's gain and new total:

```
Pull-Up Bar — 12 reps
Back · Biceps
Strength  +1.2 → 13.6 / 100
Stamina   +1.2 → 8.4 / 100
```

It follows `stats.enable` — there is no separate switch, because the summary
only reports what stat tracking already did.

**It is suppressed automatically when `stats.provider` is not `'internal'.`**
On a provider path anim_core pushes gains blind and never learns the player's
real totals, and reading them back clamps to 0-100 — a devhub player on 4000 XP
would display as `100 / 100`. Those providers ship their own stats UI; use it.

It is also silent when the session produced no reps, and when every gain
clamped to zero because the stat is already at 100.

**Muscle names** are cosmetic labels, set per machine in `config/config_c.lua`:

```lua
benchpress = {
    model = "prompt_m25_gymbench",
    muscles = { 'chest', 'triceps' },
    ...
}
```

Each entry is a locale key suffix resolved as `muscle_<key>` from
`locales/*.json`. Omit `muscles` to hide the muscle line — the reps and stats
still show, so machines registered by other resources need no change.

These are deliberately separate from `exhaustion.muscleGroups`: that table pools
fatigue into coarse buckets (the bench press is correctly `arms` for fatigue but
wrong as a display label), returns a single group rather than a list, and cannot
distinguish push-ups from sit-ups on a shared mat.

**Drawing it yourself.** Replace `client.trainingSummary(data)` in
`config/client.lua`. The payload is the contract:

| field | type | meaning |
|---|---|---|
| `data.machine` | `string` | equipType, e.g. `'benchpress'` |
| `data.muscles` | `string[]` or `nil` | locale suffixes, e.g. `{ 'chest', 'triceps' }` |
| `data.reps` | `number` | completed reps this session |
| `data.gains` | `table<string, number>` | stats granted this session |
| `data.totals` | `table<string, number>` | new totals, same keys as `gains` |

The call is wrapped in `pcall`, so an error in your implementation logs a warning
and is otherwise harmless.

### Sound Cues

Each equipment type can define 3D sound cues that play **per prop, locally on every client, synced to the animation that client renders** — no networking involved. Add a `sounds` block to the machine in `config_c.lua`:

```lua
sounds = {
    set   = 'promptgym',         -- default soundset for the cues below
    range = 40.0,                -- audible/trigger range (meters)
    start = { name = '...' },    -- machine taken (entrance)
    rep   = { name = '...' },    -- each rep, fires with the prop motion
    stop  = { name = '...' },    -- machine released (exit)
    loop  = { name = '...' },    -- continuous while occupied (seamlessly loopable sound)
}
```

Per-cue `set`/`range` override the defaults. Native GTA soundset/name pairs work too. Exact clip lengths for authoring cue audio are listed in `docs/anim_durations.md`.

### Rest Animation

By default the rest pose (between reps) is the exercise clip held at its end frame. Machines whose player clip is a large visible motion can define a dedicated rest **loop** instead — it replicates cleanly to all viewers:

```lua
restAnimation = {
    dict = 'amb@prop_human_seat_muscle_bench_press@base',
    name = 'base',
    -- flag = 1 (loop) is the default
},
```

The bench ships configured this way.

### Client-Server Synchronization

Version 1.3.0 replaced the synchronization engine. The server no longer spawns any entity — it is a pure state broker (spot reservations, phase relays, a snapshot for late joiners). Every client renders its **own local machine prop**, viewers freeze-pin the user's ped at the shared seat anchor (no floating/sliding on machine collision), and reps are replayed on each client's own prop in step with the replicated ped animation. Benefits: no networked-object desync, no ownership migration, correct visuals for late joiners, and identical cleanup whether a player stops normally or crashes.

Location and equipment changes remain synchronized via:
- `gym:locationCreated` - New location added
- `gym:locationRemoved` - Location removed
- `gym:refreshLocation` - Location equipment updated

### Interaction Systems

The script supports multiple interaction systems (configured in `config_c.lua`):
- `auto` - Automatically detects ox_target or falls back to textUI
- `ox_target` - Uses ox_target for equipment interaction
- `textUI` - Uses ox_lib text prompts
- `custom` - Implement your own interaction system

### Custom Progress Bar

You can implement custom progress bar displays:

```lua
progressBar = 'custom',
customProgressBar = function(machine, duration)
    -- Your custom progress bar implementation
    exports['your-progress']:Start(duration)
    return true  -- Return true when completed
end
```

### Custom Tooltip / Interaction Hints

`customProgressBar` only fires once the player has already pressed the key to
start a rep, which is too late to tell them *which* key that is. `customTooltip`
is the seam for the hints themselves — it is called when the player gets **on** a
machine and again when they get **off** it:

```lua
customTooltip = function(machine, show)
    if show then
        lib.showTextUI('[E] Train  \n[X] Stop')
    else
        lib.hideTextUI()
    end
end
```

- `machine` is the `config.props` key (`'benchpress'`, `'treadmill'`, ...). On a
  mat shared by several exercises it is the exercise actually chosen, not the
  prop's default.
- `show` is `true` on mount, `false` on exit — including exits you did not ask
  for (death, being dragged out of the zone, resource stop), so a tooltip opened
  here is always closed again.
- It runs in **both** `progressBar` modes and is empty by default, so it is safe
  to add hints on top of the built-in UI. Note that `progressBar = 'custom'`
  hides the built-in hint panel along with the built-in bar — this is what
  replaces it.

---

## Notes

- All coordinates use `vector3` for positions and `vector4` (x, y, z, heading) for positioned objects
- Equipment and locations are automatically synchronized across all clients
- The `clearLocation` feature only hides objects; they are restored when players leave or the script restarts
- **Map blips:** one blip per gym location (config locations, groups, and script-created locations), driven by a replicated registry (`GlobalState['gym:map']`) so blips add/remove and toggle **live for every player** with no restart. Each blip is labelled by the location's own `name`, or by `blip.label` in `config_c.lua` when it has none. `blip.enable` is the master on/off.
- Equipment created by a resource is automatically cleaned up when that resource stops
- All distance values are in meters
- Headings are in degrees (0-360)
- The export table name equals your resource **folder name** — the examples assume `prompt_anim_core_2_new`; adjust if you rename the folder
- **Troubleshooting:** set `debug = true` in `config/config_s.lua` to relay every client's sync log into the server console; set `ultraDebug = true` on top of it to stream doer + viewer animation state twice a second while a machine is in use
- **Updating from 1.2.x:** drop-in (configs and exports are backward compatible), but the update adds new files — do a **full server restart** and have clients **reconnect**; a plain `restart` will not pick the new files up
- **Updating from 1.6.x:** the update adds a server file — do a **full server restart** (a plain `restart` will not load it). Configs are backward compatible; take the new `stats.definitions` block from `config_s.lua` to get lung capacity, and delete any `GetStats` / `AddStats` exports you added to `config/server.lua` yourself — they ship built in now
- **Updating from 1.7.x:** new server and client files plus a streamed prop — **full server restart and clients reconnect**. Take the new `supplements` block from `config_s.lua` and the `supplement_shop` entry from `config_c.lua`; the six new functions in `config/server.lua` (`getSupplements`, `setSupplements`, `itemExists`, `itemLabel`, `chargeMoney`, `giveItem`) are optional — without them buffs are in-memory and the shop is free

---

**Version:** 1.8.0  
**Dependencies:** ox_lib (required), ox_target (optional)  
**License:** As per resource license
