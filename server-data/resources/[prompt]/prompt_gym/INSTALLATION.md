# Gym Animations Installation Guide

## Requirements
- **ox_lib** (required for animations and UI)
- **ox_target** (optional, for third-eye interactions)

## Installation

1. Place the `prompt_gym` folder in your `resources` directory
2. Add to your `server.cfg`:
```cfg
ensure ox_lib
ensure ox_target  # Optional but recommended
ensure prompt_gym
```

## Optional: Disable ox_target Default Entity Options

If you want to remove default options (Snap to Ground, Copy Hash, etc.) from ALL entities server-wide, add this to your `server.cfg`:

```cfg
# Disable ox_target default entity options (admin/debug tools)
setr ox_target:defaults 0
```

**Note:** This affects ALL resources using ox_target, not just the gym. Only use this if you want to disable default options server-wide.

If you keep the defaults enabled, they may appear on gym equipment alongside the custom animation options. This is controlled by ox_target's configuration, not this resource.

## Developer API

This resource includes a **tracking API** that allows external scripts to hook into gym activity for progression systems, statistics, achievements, and more!

### Available Events

- **`gym:exerciseStarted`** - Triggered when a player starts using equipment
- **`gym:exerciseCompleted`** - Triggered when a player completes an exercise

### Quick Example

```lua
-- In your external script's server.lua
AddEventHandler('gym:exerciseStarted', function(data)
    print(string.format("%s started using %s", data.playerName, data.machineType))
end)

AddEventHandler('gym:exerciseCompleted', function(data)
    print(string.format("%s completed %s in %d seconds", 
        data.playerName, data.machineType, data.duration))
    
    -- Award XP, update stats, check achievements, etc.
end)
```

📚 **See `api/EXAMPLES.md` for complete documentation and examples!**
📂 **Check `api/README.md` for API overview and integration guide!**

### Testing the API

To enable API test logging:
1. Set `Config.Debug = true` in `config.lua`
2. Uncomment `'api/gym_api_test.lua'` in `fxmanifest.lua` (optional)
3. Restart the resource
4. Watch the console for colored event logs when using equipment

---

## Configuration

### Customizing Equipment Names

Open `config.lua` and modify the `label` field for each equipment:

```lua
Props = {
    speedbag = {
        label = "Use Punching Bag",  -- ⭐ Change this!
        -- ... rest of config
    }
}
```

### Customizing Messages

Modify the `Messages` section in `config.lua`:

```lua
Messages = {
    open = "Start Exercise",      -- Text when equipment is available
    close = "Stop Exercise",       -- Text when equipment is in use
    menuTitle = "Gym Equipment Menu",  -- Menu title for /testanims
}
```

### Enable/Disable Gym Locations

In `config.lua`, find the `GymLocations` section:

```lua
GymLocations = {
    vinewood = { enabled = true },   -- Set to false to disable
    grove = { enabled = true },
    -- ... more locations
}
```

## Commands

- `/testanims` - Opens the gym equipment menu (for testing/admin)

## Features

- **Dual Targeting System**: Automatically uses ox_target if available, falls back to ox_lib zones
- **Prop Synchronization**: Equipment states sync across all players
- **Multiple Gym Locations**: Vinewood, Grove Street, Paleto Bay, Sandy Shores
- **Customizable Labels**: All equipment names and messages can be customized
- **Entity Sets**: Toggle gym areas (weights, martial arts, etc.)

## Support

For issues or questions, please refer to the configuration guide in `config.lua` (see the header comments for detailed customization instructions).

