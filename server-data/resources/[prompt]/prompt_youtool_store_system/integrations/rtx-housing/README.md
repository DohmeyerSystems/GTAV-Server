# YouTool Store - rtx_housing Integration

Integrates YouTool Furniture Store with [rtx_housing](https://rtx-dev.gitbook.io/rtxdev/rtx-housing-system).

Supports **QBCore**, **QBX**, and **ESX** frameworks automatically (rtx_housing exports are framework-agnostic).

## How It Works

1. Player buys furniture in the YouTool store tablet
2. Player selects which property to furnish at checkout
3. YouTool calls `AddPropertyFurniture` for each purchased item
4. Items are added to the property's interior furniture inventory
5. Player can place items using the rtx_housing furniture menu

Furniture is stored **per-property** (not per-player). Items go to the "inside" side by default.

## Setup

### Step 1 — Register YouTool props in rtx_housing

Copy the auto-patch config file into rtx_housing's configs folder:

```
zz_youtool_props.lua  →  rtx_housing/configs/zz_youtool_props.lua
```

This file is loaded automatically by rtx_housing (via the `configs/*.lua` glob in its
fxmanifest). On every server start it reads `catalog.json` from the YouTool resource
and injects any props that aren't already registered into `Config.Furnitures`.

- No existing rtx_housing files are modified.
- If rtx_housing updates and adds new props, they won't be duplicated.
- If you add new props to the YouTool catalog, they appear automatically on next restart.

### Step 2 — Restart

Restart both resources (or restart the server):

```
restart rtx_housing
restart prompt_youtool_store_system
```

### Verify

Check server console for:
```
[YouTool RTX Patch] Injected XXX props into Config.Furnitures (YYYY catalog items checked)
[YouTool RTX-Housing] Adapter loaded (pure exports, no SQL)
[YouTool Store] Housing adapter: rtx_housing
```

## File Structure

```
integrations/rtx-housing/
  client/
    config.lua              -- integration config (enabled, debug)
    sync.lua                -- stub (no client registration needed)
  server/
    adapter.lua             -- housing adapter implementation
  zz_youtool_props.lua      -- copy this into rtx_housing/configs/
  README.md                 -- this file
```

## Requirements

- rtx_housing (tested on 28.0 and 30.6)
- prompt_youtool_store_system

## Known issue in rtx_housing 30.x

rtx_housing 30 loads a property's furniture only when someone enters the property. Until then its
`AddPropertyFurniture` export reports success but the item is never saved, and it is dropped as soon as
the furniture loads. YouTool checks for this before delivering: if the property's furniture is not loaded
yet, the purchase is refunded and the player is told to enter the property once and buy again. After the
owner has entered once, deliveries work until the next server restart.

rtx_housing 30 also lets players sell unplaced furniture back (`Config.FurnitureSystem.sellback`) for a
percentage of rtx_housing's own price. For props rtx_housing already ships, that price can be higher than
the YouTool price, so a player could buy cheap in the store and sell back for profit. Set
`sellback = { enabled = false }` unless you have checked your prices.

## Exports Used

| Export | Source | Purpose |
|---|---|---|
| `exports.rtx_housing:GetPlayerOwnedProperties(source)` | Server | List player's properties |
| `exports.rtx_housing:AddPropertyFurniture(propertyId, side, model)` | Server | Add furniture to property |

## Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| "No housing system detected" | rtx_housing not started | Ensure `rtx_housing` is running |
| "You don't own any property" | Player has no owned property | Player must buy/be given a property first |
| "You don't own this property" | Property ID mismatch | Player must select a property they own |
| Items not visible in furniture menu | rtx_housing may need restart | Restart rtx_housing after adding items |
| "catalog.json not found" in console | YouTool resource not started | Ensure `prompt_youtool_store_system` starts before or alongside `rtx_housing` |
| "Config.Furnitures not loaded" | Patch loaded before furniture.lua | File must be named `zz_youtool_props.lua` (z sorts after f) |
