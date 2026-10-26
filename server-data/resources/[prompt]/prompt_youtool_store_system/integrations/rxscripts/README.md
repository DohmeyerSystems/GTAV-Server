# YouTool Store - rxscripts (RxHousing) Integration

Integrates YouTool Furniture Store with [RxHousing](https://docs.rxscripts.xyz/scripts/general/housing) (rxscripts.xyz, v2.4.x).

## How It Works

```
YouTool Store (tablet) → Purchase → RxHousing.AddFurnitureToProperty → Property inventory → Place
```

1. Player opens YouTool Store at the furniture shop, buys items
2. YouTool calls `exports['RxHousing']:AddFurnitureToProperty(propertyId, 'YouTool Store', label, 'inventory', nil, price)` for each purchased item
3. Items appear in the property's inventory inside RxHousing's furniture menu
4. Player places them with RxHousing's built-in placer

RxHousing requires every furniture item to be present in `Config.Furniture` before it accepts the call. The catalog injection file registers all 2100+ YouTool items as a single `"YouTool Store"` category at server start.

## Setup

### Step 1: Copy the catalog injection file

```
FROM: prompt_youtool_store_system/integrations/rxscripts/rxhousing_install/youtool_catalog.lua
TO:   RxHousing/config/furniture/youtool_catalog.lua
```

This file reads YouTool's `data/catalog.json` at startup and registers every item under `Config.Furniture['YouTool Store']`. No items are duplicated by it — it only ever appends one new top-level category.

### Step 2: Update RxHousing's fxmanifest.lua

Open `RxHousing/fxmanifest.lua` and change one line in the `shared_script { ... }` block.

**Find:**
```lua
'config/furniture/furniture.lua',
```

**Replace with:**
```lua
'config/furniture/*.lua',
```

This makes RxHousing load every `.lua` file in `config/furniture/` (its own `furniture.lua` + our `youtool_catalog.lua`). Glob expansion is alphabetical, so RxHousing's catalog loads first and YouTool's category is appended afterwards.

`fxmanifest.lua` is in RxHousing's `escrow_ignore` list, so editing it is permitted.

**Every RxHousing update replaces `fxmanifest.lua`.** Redo this step after each update, or YouTool purchases are rejected because the "YouTool Store" category no longer loads.

### Step 3: Restart

```
restart RxHousing
restart prompt_youtool_store_system
```

Order doesn't matter — both will retry until the other is ready.

### Step 4: Verify

In the server console you should see:

```
[YouTool RxHousing] registered 2108 items into Config.Furniture["YouTool Store"]
[YouTool Store] Housing adapter: rxscripts
```

If either line is missing, check Troubleshooting below.

## What the Adapter Does

- **Detects RxHousing** — accepts both folder names `RxHousing` (default) and `rxscripts_housing` (renamed)
- **Checks ownership** via `exports['RxHousing']:GetOwnedProperties(identifier)`
- **Adds furniture** via `exports['RxHousing']:AddFurnitureToProperty(propertyId, 'YouTool Store', label, 'inventory', nil, price)`
- **Resolves labels** by reading `data/catalog.json` once at startup with the same disambiguation rule as the catalog injection file (e.g. duplicate item name "Bar Cooler" → "Bar Cooler", "Bar Cooler #2", "Bar Cooler #3")

## File Structure

```
integrations/rxscripts/
  rxhousing_install/
    youtool_catalog.lua   <-- copy this into RxHousing/config/furniture/
  client/
    config.lua            <-- integration config (enabled, debug)
    sync.lua              <-- stub (RxHousing reads Config.Furniture directly)
  server/
    adapter.lua           <-- housing adapter implementation
  README.md               <-- this file
```

## Requirements

- RxHousing v2.4.x or v2.5.x (tested on 2.5.0)
- prompt_youtool_store_system
- ox_lib
- oxmysql

## Exports Used

| Export | Source | Purpose |
|---|---|---|
| `exports['RxHousing']:GetOwnedProperties(identifier)` | Server | List player's owned properties |
| `exports['RxHousing']:AddFurnitureToProperty(...)` | Server | Add a purchased item to a property's inventory |

## Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| `[YouTool Store] Housing adapter: none` | RxHousing folder name differs from `RxHousing` and `rxscripts_housing` | Rename folder, or extend the detection list in `server/adapters/init.lua` |
| `catalog.json not found` | YouTool's resource name was changed | Update `CATALOG_RESOURCE` in `youtool_catalog.lua` to match |
| Items registered but `AddFurnitureToProperty` returns false | Property ID type mismatch — RxHousing may return string or number | Confirm by adding a `Debug` print in `getOwnedProperties` and aligning types |
| `RxHousing rejected the item` | Catalog injection didn't run before adapter looked up the label | Confirm Step 2 fxmanifest edit is saved; check the registration line is in the console |
| Duplicate label warning in RxHousing logs | Same item name appears in YouTool catalog AND elsewhere in RxHousing's own `furniture.lua` | Remove duplicates from upstream `furniture.lua` or change the YouTool category prefix in `youtool_catalog.lua` |

## Notes

- `refundEnabled = false` for the YouTool category — refunding through RxHousing would bypass YouTool's economy. Refunds should be handled inside YouTool if/when added.
- `deliveryTime = 0` — the player already paid in YouTool, so items appear instantly in property inventory.
