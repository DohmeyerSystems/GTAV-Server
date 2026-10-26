# nolag_properties Integration

## Overview

This integration bridges the YouTool furniture store with `nolag_properties` (v2.4.0+).

### What it does

**Client-side (youtool_catalog.lua inside NoLag):**
- Reads the YouTool `catalog.json`
- Registers all items into NoLag's furniture config using `InsertFurnitureCategory` and `InsertFurniture`
- Items appear in both a custom "YouTool Store" category AND mapped to existing NoLag categories (sofas, tables, etc.)
- This enables players to see, place, and sell YouTool furniture inside NoLag's decorator UI

**Server-side (adapter.lua):**
- Uses `exports.nolag_properties:GetAllProperties(identifier, 'user', false)` to list player-owned houses
- Uses `exports.nolag_properties:AddStoredFurniture(propertyId, modelName, 'inside')` to add purchased furniture to the property stash
- Supports single and bulk furniture additions with ownership verification

### Exports Used

```lua
-- Adds furniture directly to a property's storage (stored state)
exports.nolag_properties:AddStoredFurniture(propertyId, furnitureName, environment) → boolean

-- Alternative: gives furniture as ox_inventory item (NOT used by default)
exports.nolag_properties:GiveFurnitureToPlayer(playerId, furnitureName) → boolean
```

### Required NoLag File

Copy this file from our integration into NoLag's folder:

```
FROM: prompt_youtool_store_system/integrations/nolag-properties/nolag_install/youtool_catalog.lua
TO:   nolag_properties/custom/furniture/youtool_catalog.lua
```

This runs within NoLag's resource (client context) and registers all catalog items.
NoLag auto-loads everything in `custom/furniture/*.lua` via its fxmanifest.

### Requirements

- `nolag_properties` v2.4.0+ must be running
- `oxmysql` for DB queries
- YouTool props must be registered in NoLag's `FurnitureConfig` (`youtool_catalog.lua` handles this)
- For images: place `.webp` files at `nolag_properties/web/build/images/props/<model>.webp`

### Testing Checklist

1. Start server with both `nolag_properties` and `prompt_youtool_store_system`
2. Check console for `[YouTool NoLag] Sync complete: X items...`
3. Enter nolag decorator mode → verify YouTool items appear in furniture menu
4. Purchase items via YouTool checkout → select a property
5. Enter property → verify items appear in furniture stash
6. Place and sell items from the nolag decorator

### Caveats

- **Images**: Custom YouTool props need `.webp` images in nolag's `web/build/images/props/` folder. Without images, items show as blank in the nolag UI.
- **Escrow**: Most nolag_properties code is Tebex-escrowed. The `AddStoredFurniture` and `GiveFurnitureToPlayer` exports are the only documented integration points.
- **FurnitureConfig validation**: `AddStoredFurniture` may internally call `GetFurnitureDataFromObject()` to validate the model exists in `FurnitureConfig`. This works only if NoLag loads the custom furniture on the server side. Currently `custom/furniture/*.lua` is loaded as client scripts only in NoLag's fxmanifest, so server validation may fail for custom items.
- **Export vs. UI flow**: Items bought through NoLag's own UI succeed because client and server share its internal flow. External scripts rely on the server export, which can enforce extra validation.
- **Load order**: nolag_properties must start BEFORE prompt_youtool_store_system. The sync uses a configurable delay (default 5s) to wait for nolag's globals to be available.
- **Category mapping**: YouTool categories are mapped to nolag's built-in categories. Unmapped categories fall back to `decals`.
