# YouTool Store - brutal_housing Integration

Integrates YouTool Furniture Store with [Brutal Scripts Housing](https://docs.brutalscripts.com/site/scripts/housing).

## How It Works

```
YouTool Store (tablet) → Purchase → ownership check (server, SQL) → fwd net event → client fires brutal's local trigger → DB persist → arrival confirmed
```

1. Player buys items in the YouTool tablet
2. YouTool's server adapter checks ownership in brutal's own table: `SELECT id FROM brutal_housing WHERE owner = ?` (the player's framework identifier). Property ids become `'H' .. id`. Nothing is asked of the client, so it can't be faked.
3. Server fires `TriggerClientEvent('youtool:brutal:placeItem', src, propertyId, propModel)` per item, 250 ms apart
4. YouTool's client sync receives it and calls `TriggerEvent('brutal_housing:client:addFurniture', propertyId, propModel)` locally — same pattern Brutal documents
5. brutal_housing's handler persists it to `brutal_housing.furnitures` (JSON column, per-property)
6. YouTool reads that column back: an item counts as delivered only when a new entry with its model appears (within 10 s). Items brutal dropped, or that never reached a buyer who left, are refunded.

Why the indirection: Brutal's docs use `TriggerEvent` for `addFurniture`, which is client-local. If they registered the handler with `AddEventHandler` (no `RegisterNetEvent`), a direct server-side `TriggerClientEvent` would silently no-op. Routing through our own net event is robust either way.

**Important:** brutal validates every model against its own `Config.Furnitures` whitelist and silently drops unknown models. We inject YouTool's catalog as an extra `'YouTool Store'` category so all 2112 items become valid.

## Setup

### Step 1: Drop the catalog injection file

```
FROM: prompt_youtool_store_system/integrations/brutal-housing/brutal_install/youtool_catalog.lua
TO:   brutal_housing/configs/youtool_catalog.lua
```

This file reads `data/catalog.json` from YouTool at runtime and appends a `'YouTool Store'` category to brutal's `Config.Furnitures`. Without it, bulk YouTool purchases fail silently (only items already in brutal's stock catalog persist).

It only adds models brutal does not already ship, including brutal's own variants (the `options` of an item). brutal stores one furniture entry for every listing of a model, so a model listed twice is delivered twice. **If you installed an older copy of this file, replace it with the current one** (the setup check reports *"the YouTool install file is an old copy"*): the first copy listed all 2,112 models and doubled about 600 of them, and version 1 still doubled 73 of brutal's variant models.

### Step 2: Wire it into brutal_housing/fxmanifest.lua

In **both** the `client_scripts { ... }` and `server_scripts { ... }` blocks, add this line **right after** `'configs/furnitures.lua'`:

```lua
'configs/youtool_catalog.lua',
```

`fxmanifest.lua` is in brutal's `escrow_ignore`, so editing it is permitted.

**Every brutal_housing update replaces `fxmanifest.lua`.** Re-add both lines after each update.

### Step 3: Ensure dependencies in your server.cfg

```
ensure ox_lib
ensure brutal_housing
ensure prompt_youtool_store_system
```

Start `brutal_housing` before YouTool: YouTool picks its housing script once, one second after it starts. If brutal_housing was started later, restart YouTool.

### Step 4: Restart

```
restart brutal_housing
restart prompt_youtool_store_system
```

### Step 5: Verify

Check server console for:
```
[YouTool brutal_housing] registered 1411 items into Config.Furnitures["YouTool Store"] (701 already in brutal or duplicated, skipped)
[YouTool Store] Housing adapter: brutal_housing
```

## What the Adapter Does

- **Detects brutal_housing** via `GetResourceState('brutal_housing') == 'started'`
- **Resolves ownership** on the server from `brutal_housing.owner` (SQL), checked again for every purchase
- **Spawns + persists** by forwarding to client via `youtool:brutal:placeItem`, which then fires `brutal_housing:client:addFurniture` locally (the pattern Brutal's own docs use)
- **Confirms every item** in `brutal_housing.furnitures` before billing it
- **Stops before the 64 KB limit**: brutal sends a property's whole furniture list in one network message; YouTool stops at about 58 KB and refunds the rest

## File Structure

```
integrations/brutal-housing/
  client/
    config.lua    -- integration config (enabled, debug)
    sync.lua      -- placeItem bridge to brutal's client event (+ a hasKeyToHouse callback, unused)
  server/
    adapter.lua   -- adapter implementation
  README.md       -- this file
```

## Requirements

- brutal_housing (tested on 2.0.8 and 2.1.0)
- prompt_youtool_store_system
- ox_lib
- oxmysql

## Exports / Events Used

| Hook | Source | Purpose |
|---|---|---|
| `brutal_housing` table (`id`, `owner`, `furnitures`) | brutal | Ownership, the 64 KB size check and the arrival check |
| `brutal_housing:client:addFurniture` (client event) | brutal | Spawn + persist a single furniture item |
| `youtool:brutal:placeItem` (net event, client) | YouTool | Fires brutal's client-local `addFurniture` on the buyer's client |
| `lib.callback.register('youtool:brutal:hasKeyToHouse')` (client) | YouTool | Not used by the adapter (left from older versions) |

## Property IDs

Brutal uses **string** property IDs like `H245` (house) or `G34` (garage). The adapter lists houses as `H<id>` and strips the prefix for its SQL queries. Garages hold no furniture and are not listed.

## Verification (test commands)

`HousingAdapter.VerifyFurniturePlaced(source, houseId, model)` runs:

```sql
SELECT furnitures FROM brutal_housing WHERE id = ?
```

Then JSON-decodes the column and counts entries whose `obj` (the field brutal_housing 2.x uses), or else `model`, `Propname`, `propname`, `object` or `prop`, matches the given model. brutal's JSON shape is private, so the verifier accepts the common candidates.

If the verifier reports 0 after a successful purchase, inspect the JSON shape via:

```sql
SELECT id, JSON_EXTRACT(furnitures, '$[0]') AS first_item FROM brutal_housing WHERE id = '<your_house_id>';
```

Adjust the field-name list in `server/adapter.lua` to match what you find.

## Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| `Housing adapter: none` | brutal_housing not started yet when YouTool init runs | Add `ensure brutal_housing` before `start prompt_youtool_store_system` in server.cfg |
| `You don't own this property` | The player is not the `owner` of that property in `brutal_housing` (a key isn't enough) | Check `SELECT id, owner FROM brutal_housing WHERE id = <id>` against the player's identifier |
| `N of M item(s) never arrived in H<id> ... refunded` | brutal dropped the model (install file not loaded) or the buyer left during the delivery | Run `youtool_setup` and fix its `[FAIL]` lines. A `REFUND FAILED for <id>` line means the buyer had left: refund by hand |
| Some items arrive twice | An old copy of `configs/youtool_catalog.lua` | Copy the current file over it (Step 1) and restart brutal_housing |
| Verifier says 0 rows after a real purchase | Field-name mismatch in Brutal's JSON shape | Inspect `JSON_EXTRACT(furnitures, '$[0]')` and update `VerifyFurniturePlaced` |

## Notes

- **No bulk add** — Brutal exposes one event per item. Adapter loops (250 ms apart) and bills only what it finds in the table afterwards.
- **No client-side drag-and-drop trigger** — items are spawned in default position by Brutal's handler. Players reposition them via Brutal's own placement UI.
