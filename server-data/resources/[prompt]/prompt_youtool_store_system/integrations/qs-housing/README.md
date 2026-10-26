# qs-housing Integration

Seamlessly integrate YouTool Furniture Store with qs-housing decorator system.

## Features

- **Direct purchase to stash** - buy from YouTool, place via qs-housing decorator
- **Framework agnostic** - works with QBCore and ESX
- **Instant delivery** - items appear immediately in house stash (no restart needed)

## Requirements

| Dependency | Version | Notes |
|------------|---------|-------|
| qs-housing | **v5.3.19+** | Required for server-side `AddFurniture(category, item)` registration. v5.2.16–v5.3.18 still work but spam a deprecation warning per catalog item at boot. |
| oxmysql | Any | |
| ox_lib | Any | |

**IMPORTANT:** Requires qs-housing v5.2.16 or newer (ships with the `addDecorationToHouse` server export and the `AddFurniture(category, item)` registration export). Update qs-housing if you're on an older build.

## Installation

The integration is **enabled by default** when qs-housing is detected. No manual setup required.

### Manual Enable/Disable

Edit `integrations/qs-housing/client/config.lua`:

```lua
return {
    enabled = true,  -- Set to false to disable
}
```

## How It Works

```
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  YouTool Store  │────▶│  qs-housing API  │────▶│  Decorator      │
│  (Purchase)     │     │  (addDecoration) │     │  (Place items)  │
└─────────────────┘     └──────────────────┘     └─────────────────┘
```

1. Player opens YouTool tablet and purchases furniture
2. YouTool calls `exports['qs-housing']:addDecorationToHouse()` 
3. Items appear immediately in house stash
4. Player opens qs-housing decorator and places items

## Technical Details

The adapter uses two qs-housing exports:

**Server - Add decoration:**
```lua
exports['qs-housing']:addDecorationToHouse(0, houseId, {
    modelName = 'prop_name',
    coords = vec3(0.0, 0.0, 0.0),
    rotation = vec3(0.0, 0.0, 0.0),
    inStash = true,
    inHouse = false,
    house = houseId
})
```

**Client - Refresh cache:**
```lua
exports['qs-housing']:refreshCurrentDecorations()
```

This properly updates both the database AND qs-housing's memory cache for instant visibility.

## File Structure

```
integrations/qs-housing/
├── README.md           # This file
├── client/
│   ├── config.lua      # Integration settings
│   └── sync.lua        # Client script
└── server/
    └── adapter.lua     # Server adapter (uses qs-housing export)
```

## Troubleshooting

### Items not appearing in stash?

1. Check server console for `[YouTool QS-Housing]` messages
2. Verify you have the latest qs-housing patch with `addDecorationToHouse` export
3. Verify purchase succeeded (money deducted, console log)

### Export not found error?

```
SCRIPT ERROR: No such export addDecorationToHouse in resource qs-housing
```

Your qs-housing is older than v5.2.16. Update via Quasar's keymaster.

### Console errors?

Make sure qs-housing starts **before** prompt_youtool_store_system in your server.cfg.

## Support

- YouTool issues: Check `[YouTool]` console messages
- qs-housing issues: Update to v5.2.16+ via Quasar's keymaster, then reach Quasar Store support if anything still misbehaves
