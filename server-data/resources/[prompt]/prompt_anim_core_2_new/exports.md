# Exports API Documentation

This document describes all available exports for the gym system. The API has been updated with new, more flexible exports while maintaining backward compatibility with deprecated functions.

---

## Table of Contents
- [Deprecated Exports](#deprecated-exports)
- [New/Current Exports](#newcurrent-exports)
- [Stat Exports](#stat-exports)
- [Supplement Exports](#supplement-exports)
- [Client Exports](#client-exports)
- [Usage Examples](#usage-examples)

---

## Deprecated Exports

These exports are still functional but will show warnings when used. They are maintained for backward compatibility but should be replaced with the new API.

### `SpawnGymEquipment`
**⚠️ DEPRECATED** - Use native location-based API instead

Spawns a single piece of gym equipment at a specific location.

**Syntax:**
```lua
local success = exports['prompt_anim_core_2_new']:SpawnGymEquipment(equipmentType, coords, heading, locationName, instanceName)
```

**Parameters:**
- `equipmentType` (string) - Type of equipment (e.g., "speedbag", "leg_press", "gymbike")
- `coords` (vector3) - Spawn coordinates
- `heading` (number) - Direction the equipment faces (0-360)
- `locationName` (string, optional) - Location identifier (auto-detected if omitted)
- `instanceName` (string, optional) - Unique identifier (auto-generated if omitted)

**Returns:**
- `success` (boolean) - True if equipment was spawned successfully

---

### `DespawnGymEquipment`
**⚠️ DEPRECATED** - Use native location-based API instead

Removes a previously spawned piece of equipment.

**Syntax:**
```lua
local success, error = exports['prompt_anim_core_2_new']:DespawnGymEquipment(instanceName)
```

**Parameters:**
- `instanceName` (string) - Unique identifier of the equipment to remove

**Returns:**
- `success` (boolean) - True if equipment was removed
- `error` (string, optional) - Error message if removal failed

---

### `GetEquipmentTypes`
**⚠️ DEPRECATED** - Use `GetAvailableEquipmentTypes` instead

Returns a list of all available equipment types.

**Syntax:**
```lua
local types = exports['prompt_anim_core_2_new']:GetEquipmentTypes()
```

**Returns:**
- `types` (table<number, string>) - Array of equipment type names

---

### `IsEquipmentBusy`
**⚠️ DEPRECATED** - Limited to custom spawned equipment only

Checks if a specific equipment instance is currently in use.

**Syntax:**
```lua
local isBusy = exports['prompt_anim_core_2_new']:IsEquipmentBusy(instanceName)
```

**Parameters:**
- `instanceName` (string) - Equipment instance identifier

**Returns:**
- `isBusy` (boolean) - True if equipment is being used

---

### `GetSpawnedEquipment`
**⚠️ DEPRECATED** - Use `GetLocationEquipment` or `GetAllLocations` instead

Returns all custom-spawned equipment data.

**Syntax:**
```lua
local equipment = exports['prompt_anim_core_2_new']:GetSpawnedEquipment()
```

**Returns:**
- `equipment` (table<string, CustomEquipmentData>) - Map of instance names to equipment data

---

## New/Current Exports

These are the recommended exports for managing gym locations and equipment.

### `CreateGymLocation`
Creates a new gym location with optional equipment.

**Syntax:**
```lua
local success, error = exports['prompt_anim_core_2_new']:CreateGymLocation(locationName, data)
```

**Parameters:**
- `locationName` (string) - Unique identifier for the location
- `data` (table) - Location configuration:
  - `coords` (vector3, required) - Center point of the gym location
  - `renderDistance` (number, optional) - Custom render distance for this location
  - `requireMembership` (boolean, optional) - Explicit membership requirement for this location: `true` = always required, `false` = never required (e.g. prison gyms). Omit to use the standard membership rules. Only relevant while the membership system is enabled.
  - `blip` (boolean, optional, default `true`) - Set `false` to create this location without a map blip.
  - `props` (table, optional) - Equipment to spawn at this location:
    - Key: Equipment type (string)
    - Value: Array of vector4 positions (x, y, z, heading)

**Returns:**
- `success` (boolean) - True if location was created
- `error` (string, optional) - Error message if creation failed

**Example:**
```lua
local success = exports['prompt_anim_core_2_new']:CreateGymLocation('my_gym', {
    coords = vec3(100.0, 200.0, 50.0),
    renderDistance = 75.0,
    props = {
        speedbag = {
            vec4(105.0, 205.0, 50.0, 90.0),
            vec4(105.0, 207.0, 50.0, 90.0)
        },
        gymbike = {
            vec4(110.0, 200.0, 50.0, 180.0)
        }
    }
})
```

---

### `RemoveGymLocation`
Removes an entire gym location and all its equipment.

**Syntax:**
```lua
local success = exports['prompt_anim_core_2_new']:RemoveGymLocation(locationName)
```

**Parameters:**
- `locationName` (string) - Location identifier to remove

**Returns:**
- `success` (boolean) - True if location was removed

---

### `AddEquipmentToLocation`
Adds equipment to an existing gym location.

**Syntax:**
```lua
local success, count = exports['prompt_anim_core_2_new']:AddEquipmentToLocation(locationName, equipmentType, coords)
```

**Parameters:**
- `locationName` (string) - Target location identifier
- `equipmentType` (string) - Type of equipment to add
- `coords` (vector4 or table<vector4>) - Single position or array of positions

**Returns:**
- `success` (boolean) - True if equipment was added
- `count` (number, optional) - Number of equipment pieces added

**Example:**
```lua
-- Add single equipment
local success = exports['prompt_anim_core_2_new']:AddEquipmentToLocation('vinewood', 'leg_press', vec4(100, 200, 50, 180))

-- Add multiple equipment at once
local success = exports['prompt_anim_core_2_new']:AddEquipmentToLocation('vinewood', 'speedbag', {
    vec4(100, 200, 50, 90),
    vec4(100, 202, 50, 90),
    vec4(100, 204, 50, 90)
})
```

---

### `RemoveEquipmentFromLocation`
Removes equipment from a gym location.

**Syntax:**
```lua
local success, count = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation(locationName, equipmentType, coords, tolerance)
```

**Parameters:**
- `locationName` (string) - Target location identifier
- `equipmentType` (string) - Type of equipment to remove
- `coords` (vector4 or table<vector4> or nil) - Specific positions to remove, or nil to remove all
- `tolerance` (number, optional) - Distance tolerance for position matching (default: 0.1)

**Returns:**
- `success` (boolean) - True if equipment was removed
- `count` (number, optional) - Number of equipment pieces removed

**Example:**
```lua
-- Remove all leg presses from location
local success = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation('vinewood', 'leg_press', nil)

-- Remove specific equipment by position
local success = exports['prompt_anim_core_2_new']:RemoveEquipmentFromLocation('vinewood', 'speedbag', vec4(100, 200, 50, 90), 0.5)
```

---

### `GetLocationEquipment`
Retrieves all equipment at a specific location.

**Syntax:**
```lua
local equipment = exports['prompt_anim_core_2_new']:GetLocationEquipment(locationName)
```

**Parameters:**
- `locationName` (string) - Location identifier

**Returns:**
- `equipment` (table<string, vector4[]> or nil) - Map of equipment types to position arrays, or nil if location doesn't exist

**Example:**
```lua
local equipment = exports['prompt_anim_core_2_new']:GetLocationEquipment('vinewood')
if equipment then
    for equipmentType, positions in pairs(equipment) do
        print(string.format("%s: %d pieces", equipmentType, #positions))
    end
end
```

---

### `GetAllLocations`
Returns all gym locations and their data.

**Syntax:**
```lua
local locations = exports['prompt_anim_core_2_new']:GetAllLocations()
```

**Returns:**
- `locations` (table<string, table>) - Map of location names to location data

**Example:**
```lua
local locations = exports['prompt_anim_core_2_new']:GetAllLocations()
for locationName, locationData in pairs(locations) do
    print(string.format("Location: %s at %s", locationName, locationData.coords))
end
```

---

### `GetAvailableEquipmentTypes`
Returns all available equipment types defined in the configuration.

**Syntax:**
```lua
local types = exports['prompt_anim_core_2_new']:GetAvailableEquipmentTypes()
```

**Returns:**
- `types` (string[]) - Array of equipment type names

**Example:**
```lua
local types = exports['prompt_anim_core_2_new']:GetAvailableEquipmentTypes()
-- Returns: {"speedbag", "leg_press", "gymbike", "gymlatpull", "benchpress",
--           "pullupbar", "pushups", "situps", "yogamat", ...}
--
-- Use this to stay compatible with OLDER anim_core installs: filter your
-- props against it before calling CreateGymLocation, which rejects the WHOLE
-- location on the first unknown equipment type. Ships in every build.
```

---

### `GetDynamicLocation`
Returns the stored record of a location created via `CreateGymLocation` (nil for config locations / unknown names).

**Syntax:**
```lua
local record = exports['prompt_anim_core_2_new']:GetDynamicLocation(locationName)
```

**Returns:**
- `record` (table?) - `{ coords, renderDistance?, props, requireMembership?, blip, _createdBy? }`

---

### `SetLocationMembership`
Updates a dynamic location's membership requirement live (no reload). Used by the Gym Builder's membership toggle internally.

**Syntax:**
```lua
local success = exports['prompt_anim_core_2_new']:SetLocationMembership(locationName, requireMembership)
```

**Parameters:**
- `locationName` (string) - Dynamic location identifier
- `requireMembership` (boolean|nil) - `true`/`false` to force; `nil` to return to standard rules

**Returns:**
- `success` (boolean) - False if the location doesn't exist or isn't dynamic

---

### `SetLocationBlip`
Updates a dynamic location's map blip live (no reload). Twin of `SetLocationMembership`. Used by the Gym Builder's blip toggle internally.

**Syntax:**
```lua
local success = exports['prompt_anim_core_2_new']:SetLocationBlip(locationName, enabled)
```

**Parameters:**
- `locationName` (string) - Dynamic location identifier
- `enabled` (boolean) - `true` to show a blip, `false` to hide it

**Returns:**
- `success` (boolean) - False if the location doesn't exist or isn't dynamic

---

## Stat Exports

Server-side access to the player stat store (`stats.definitions` in `config/config_s.lua`). Names and shapes match rtx_gym's stat API, so a script written against `exports['rtx_gym']` ports with a resource-name swap. Every write takes the same path a rep takes: the 0–100 clamp, the client effect refresh, and — when `stats.provider` is not `'internal'` — the redirect into the third-party stat system.

Stat names are the `name` fields of `stats.definitions`: `speed`, `stamina`, `combat`, `strength`, `lung_capacity` by default, plus any you add there.

### `GetStats`
**Syntax:**
```lua
local all  = exports['prompt_anim_core_2_new']:GetStats(source)
local lung = exports['prompt_anim_core_2_new']:GetStats(source, 'lung_capacity')
```

**Parameters:**
- `source` (number) - Player server ID
- `stat` (string, optional) - One stat name

**Returns:**
- With `stat`: `number` (0–100), or `nil` for an unknown stat
- Without: `table` `{ [stat] = number }` with every registered stat (a copy — editing it changes nothing)

Under a third-party provider this reads the provider's values back through `stats.providerMap`, exactly as `/gymstats` does.

### `UpdateStats`
**Syntax:**
```lua
local applied = exports['prompt_anim_core_2_new']:UpdateStats(source, { strength = 2.5, stamina = -1 })
```

**Parameters:**
- `source` (number) - Player server ID
- `deltas` (table) - `{ [stat] = amount }`; unknown stats, non-numbers and zeros are dropped

**Returns:**
- `applied` (table) - The deltas actually written after the 0–100 clamp (a stat already at 100 reports `0` gained)
- `{}` - Nothing written: the player could not be found
- `nil` - Nothing attempted: a third-party provider owns progression (the gains were pushed to it), or no valid delta was passed

### `AddStats`
**Syntax:**
```lua
local applied = exports['prompt_anim_core_2_new']:AddStats(source, 'lung_capacity', 5)
```

**Parameters:**
- `source` (number) - Player server ID
- `stat` (string) - A registered stat name
- `amount` (number) - Must be above `0`

**Returns:** as `UpdateStats` with `{ [stat] = amount }`; `nil` with a console warning when `stat` is unknown or `amount` is not above `0`.

### `RemoveStats`
**Syntax:**
```lua
local applied = exports['prompt_anim_core_2_new']:RemoveStats(source, 'strength', 10)
```

**Parameters:** as `AddStats`. The amount is subtracted; a stat never drops below `0`.

**Example — a swimming job that trains lung capacity:**
```lua
RegisterNetEvent('myswim:lapDone', function()
    exports['prompt_anim_core_2_new']:AddStats(source, 'lung_capacity', 0.2)
end)
```

---

## Supplement Exports

Supplements are timed buffs attached to inventory item names (`supplements.items` in `config/config_s.lua`). Normally the buff fires when the item is used; these exports let any script fire or read them directly — a custom shop, a vending script's purchase hook, a quest reward.

### `ActivateSupplement`
**Syntax:**
```lua
local started = exports['prompt_anim_core_2_new']:ActivateSupplement(source, 'twerks_candy')
```

**Parameters:**
- `source` (number) - Player server ID
- `name` (string) - An item name that appears in `supplements.items`

**Returns:** `true` when the buff started; `false` when the name is not mapped, the item is on cooldown (the player is told), or supplements are disabled (default under a third-party stat provider).

### `GetActiveSupplements`
**Syntax:**
```lua
local active = exports['prompt_anim_core_2_new']:GetActiveSupplements(source)
-- { twerks_candy = { label = 'Twerks Candy', expiresAt = 1788912345, minutesLeft = 4, gains = { stamina = 1.10 }, decay = {} } }
```

**Returns:** `table` keyed by item name, empty when nothing is active. Expired buffs are pruned as part of the call.

### `ClearSupplements`
**Syntax:**
```lua
exports['prompt_anim_core_2_new']:ClearSupplements(source)
```

**Returns:** `true`. Wipes the player's active buffs and cooldowns and persists the empty record — an admin reset, or a test fixture.

### `GetExhaustion`
**Syntax:**
```lua
local fatigue = exports['prompt_anim_core_2_new']:GetExhaustion(source)   -- { legs = 0.5, arms = 0.3 }
```

**Returns:** the player's current per-muscle-group fatigue, `{}` when `exhaustion.enable` is off or the player is rested.

**Wiring a vending script (utility_vending example).** Their machine sells the item; the buff fires on use through the inventory, so nothing is needed. On a server with **no inventory** (`Config.NoFramework`), call `ActivateSupplement(source, item)` from their `Config.Functions.TryToBuy` success path instead.

---

## Client Exports

For other client scripts (death, cuffs, admin tools, jobs) that need to know or control whether the local player is using a machine.

### `IsPlayerAnimated`
**Syntax:**
```lua
local animating, spotId = exports['prompt_anim_core_2_new']:IsPlayerAnimated()
```

**Returns:**
- `animating` (boolean) - Is the local player currently using a machine?
- `spotId` (string?) - Occupied spot id (`'<location>:<type>:<n>'`)

### `StopPlayerAnim`
**Syntax:**
```lua
local stopped = exports['prompt_anim_core_2_new']:StopPlayerAnim(instant)
```

**Parameters:**
- `instant` (boolean, optional) - `true` forces cleanup even mid-rep (death / dragged away); default behaves like the X keybind

**Returns:**
- `stopped` (boolean) - False if nothing was active

**Example:**
```lua
AddEventHandler('baseevents:onPlayerDied', function()
    exports['prompt_anim_core_2_new']:StopPlayerAnim(true)
end)
```

### `GetStats`
**Syntax:**
```lua
local all  = exports['prompt_anim_core_2_new']:GetStats()
local lung = exports['prompt_anim_core_2_new']:GetStats('lung_capacity')
```

**Parameters:**
- `stat` (string, optional) - One stat name

**Returns:**
- With `stat`: `number`, or `nil` if it is not a registered stat
- Without: `table` `{ [stat] = number }`, a copy of the last table the server pushed (zeros until the first push after login)

The server pushes on login and after every change, so this is always current. Under a third-party stat provider the server pushes zeros on purpose (the provider owns the gameplay effects) — read the provider instead on that path.

---

## Usage Examples

### Creating a Complete Gym

```lua
-- Create a new gym location with equipment
local success = exports['prompt_anim_core_2_new']:CreateGymLocation('sandy_gym', {
    coords = vec3(1850.0, 3700.0, 34.0),
    renderDistance = 100.0,
    props = {
        speedbag = {
            vec4(1855.0, 3705.0, 34.0, 90.0),
            vec4(1855.0, 3707.0, 34.0, 90.0)
        },
        leg_press = {
            vec4(1860.0, 3700.0, 34.0, 180.0)
        },
        gymbike = {
            vec4(1865.0, 3698.0, 34.0, 270.0),
            vec4(1865.0, 3700.0, 34.0, 270.0)
        }
    }
})

if success then
    print("Sandy Shores gym created successfully!")
end
```

### Dynamically Adding Equipment

```lua
-- Add more equipment to an existing location
exports['prompt_anim_core_2_new']:AddEquipmentToLocation('sandy_gym', 'gymlatpull', {
    vec4(1870.0, 3705.0, 34.0, 0.0),
    vec4(1872.0, 3705.0, 34.0, 0.0)
})
```

### Managing Equipment Lifecycle

```lua
-- When your resource starts, create a gym
AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    
    exports['prompt_anim_core_2_new']:CreateGymLocation('my_custom_gym', {
        coords = vec3(500.0, 500.0, 100.0),
        props = {
            speedbag = { vec4(505.0, 505.0, 100.0, 90.0) }
        }
    })
end)

-- When your resource stops, clean up
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    
    -- The gym system will auto-cleanup resources created by your resource
    -- But you can manually remove if needed:
    exports['prompt_anim_core_2_new']:RemoveGymLocation('my_custom_gym')
end)
```

### Checking Available Equipment

```lua
-- Get all equipment types
local types = exports['prompt_anim_core_2_new']:GetAvailableEquipmentTypes()
print(string.format("Available equipment types: %d", #types))

-- Get equipment at a specific location
local equipment = exports['prompt_anim_core_2_new']:GetLocationEquipment('vinewood')
if equipment then
    for equipType, positions in pairs(equipment) do
        print(string.format("%s: %d units", equipType, #positions))
    end
end
```

---

## Equipment Types Reference

Available equipment types (as of current config):
- `bench` - Bench press
- `vin_chu` - Pull-up bar
- `leg_press` - Leg press machine
- `speedbag` - Wall-mounted speed bag
- `gymbike` - Stationary bike
- `gymlatpull` - Lat pulldown machine
- `gympullmachine1` - Pull machine type 1 (seated cable row)
- `gympullmachine2` - Pull machine type 2 (chest press)
- `gymrowpull` - Rowing pull machine
- `gymspeedbag` - Free-standing speed bag

---

## Notes

- All location and equipment management is automatically synchronized to all clients
- Equipment created by a resource is automatically cleaned up when that resource stops
- The new API is location-based, making it easier to manage entire gyms
- Deprecated exports will continue to work but show console warnings
- All coordinates should use vector3 for positions and vector4 for positions with heading
