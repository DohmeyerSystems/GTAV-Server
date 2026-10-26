# YouTool Store - bcs_housing Integration

Integrates YouTool Furniture Store with [bcs_housing](https://docs.baguscodestudio.com/paid_scripts/housing/about) (v4.x).

Supports **QBCore**, **QBX**, and **ESX** frameworks automatically.

## How It Works

1. Player buys furniture in the YouTool store tablet
2. YouTool writes the purchased items directly to the player's furniture column in the database (single atomic write — no race conditions)
3. Player uses `/furnish` inside any owned house to place purchased items

bcs_housing stores furniture **per-player**, not per-house. The player chooses which house to place items in via the `/furnish` command.

## Setup

### Step 1: Copy Furniture Catalog File

Copy the YouTool furniture catalog into bcs_housing's furniture folder:

```
FROM: prompt_youtool_store_system/integrations/bcs-housing/bcs_install/youtool_furniture.lua
TO:   bcs_housing/furniture/others/youtool_furniture.lua
```

This is a static Lua file containing all YouTool catalog items with unique labels and prices. bcs_housing auto-loads all files from `furniture/**/*.lua` on startup, so **no changes to bcs_housing's fxmanifest are needed**.

Without this file, items purchased through YouTool will not appear in the `/furnish` menu and cannot be sold back.

### Step 2: Turn on the furniture shop mode

In `bcs_housing/config/config.lua` set:

```lua
Config.EnableFurnitureShop = true
Config.FurnitureAsItem = false
```

bcs_housing ships with `EnableFurnitureShop = false`. In that mode `/furnish` sells straight from the catalogue and ignores the furniture a player owns, so YouTool purchases are stored but never shown to the player.

### Step 3: Restart

Restart both resources (or restart the server):

```
restart prompt_youtool_store_system
restart bcs_housing
```

No specific start order is required.

### Step 4: Verify

Check server console for:
```
[YouTool BCS-Housing] Adapter loaded | framework: qb | DB: players
```

And from bcs_housing's furniture loader, you should see your `youtool_furniture` path listed among the loaded furniture files.

## What the Adapter Does

- **Detects framework** (QBCore / QBX / ESX) automatically at startup
- **Checks house ownership** via `exports.bcs_housing:GetOwnedHomes()`
- **Writes furniture** directly to the correct DB table and column:
  - QBCore / QBX: `players.furniture` keyed by `citizenid`
  - ESX: `users.furniture` keyed by `identifier`
- **Batch writes** all purchased items in a single DB operation (avoids the race condition in bcs_housing's built-in `GiveFurniture` event)

## File Structure

```
integrations/bcs-housing/
  bcs_install/
    youtool_furniture.lua    <-- copy this into bcs_housing/furniture/others/
  client/
    config.lua               <-- integration config (enabled, debug)
    sync.lua                 <-- stub (bcs_housing loads furniture internally)
  server/
    adapter.lua              <-- housing adapter implementation
  README.md                  <-- this file
```

## Requirements

- bcs_housing v4.x (tested on 4.24.0)
- prompt_youtool_store_system
- oxmysql

## Exports Used

| Export | Source | Purpose |
|---|---|---|
| `exports.bcs_housing:GetOwnedHomes(identifier)` | Server | Check if player owns a house |

## Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| Items not in `/furnish` menu | `youtool_furniture.lua` missing from bcs_housing | Copy the file per Step 1, restart bcs_housing |
| "No housing system detected" | bcs_housing not started | Ensure `bcs_housing` is running |
| `/furnish` menu empty | No furniture area set | Use `/setarea` inside the house |
| "You don't own any house" | Player has no owned property | Player must buy/be given a house first |
| Duplicate items can't be sold | bcs_housing matches by label | Labels in youtool_furniture.lua are already unique (#2, #3, etc.) |
