# YouTool × vms_housing Integration

Delivers YouTool purchases into vms_housing properties. Auto-detected — if
`vms_housing` is started, this adapter is used (no setup steps for the catalog).

## Requirements

- **vms_housing with the YouTool exports** (the update published 2026-07-29 or
  later; v1.4.5+). On an older build the adapter refuses to activate and prints:
  `[YouTool VMS] vms_housing build lacks the YouTool exports (AddMultipleFurniture) — update vms_housing.`
- vms_housing itself needs a `mysql-async`-compatible DB layer. **oxmysql
  already provides it** (`provide 'mysql-async'`) — if you run oxmysql (any
  QBCore server does), there is nothing to install.
- Start order doesn't matter: the adapter waits up to 60s for vms_housing to
  come up before probing.

## What happens automatically

**Catalog registration.** vms_housing only accepts furniture models registered
in its `houses_furniture_list` table. On startup the adapter inserts every
YouTool catalog model that's missing (~1,777 of 2,112 — the rest ship with vms):

- `INSERT IGNORE` only — **rows vms ships (or you added) are never modified.**
- Our rows are tagged `metadata = {"source":"youtool"}` and re-priced on
  boot if your `EconomyScale` or multiplier changed. Only our rows, ever.
- The registered price = `catalogBase × EconomyScale × Config.VmsHousing.priceMultiplier`
  (default **1.5**). Premium on purpose: if players browse vms's own furniture
  menus, YouTool's physical store stays the cheaper option.
- Console on success: `[YouTool VMS] catalog: +N registered, K repriced (M already present)`.

**Note:** vms_housing loads its furniture list into memory at ITS start. On the
very first boot after installing YouTool, the registration happens after vms
already cached the list — **restart vms_housing once** (or the server) and the
models are live from then on.

## How delivery works

Purchases land in the property's **stash** (`houses_furniture.stored = 1`);
the player places them with vms_housing's own placement UI. Owner **or renter**
can receive deliveries (vms's access rule). One DB row per item — no size
ceilings.

Limits are respected and refunded fairly:

- **Per-model limits** (`Config.FurnitureLimitPerProperty` in vms) — checked
  before delivery; items over the limit are refunded with a clear message.
- **Global furniture limit** (`Config.FurnitureLimit` + upgrades) — if an order
  doesn't fully fit, the adapter delivers what fits and refunds the rest
  ("Some items exceeded this property's furniture limit (refunded)").
- The charged amount always matches the rows that actually landed — the
  adapter counts `houses_furniture` rows before/after rather than trusting
  return values.

## Error messages (customer-facing)

| vms reason | player sees |
|---|---|
| `environment` | This property doesn't allow furniture placement |
| `already_updating` | (auto-retried once) The property is busy with another delivery — try again in a moment |
| `model_is_not_available` | An item isn't registered with the housing system *(+ console warning — registration gap)* |
| `reached_furniture_limit` | The property's furniture limit (N) is reached |
| `reached_furniture_model_limit` | This property already has the maximum of one of these items |
| `property_not_found` | Property not found |

## Config

In `config/housing.lua`:

```lua
Config.VmsHousing = {
    priceMultiplier = 1.5,  -- premium for vms's own furniture menus
}
```

## Optional: images in vms's own menus

YouTool-registered models have no thumbnails in vms's furniture UI (vms expects
`vms_housing/html/images/furniture/<model>.webp`). YouTool's own store UI is
unaffected. If you want them there too: copy YouTool's `images/*.webp` (they
are already model-named) into that folder.

## Testing

Console: `youtool_vms_test` — 18-assertion battery (registration, ownership,
adds, limit trims, refund accounting). Needs a creator-made property owned by
the test citizenid; destructive to that property's furniture. Also
`youtool_testcheckout <serverId>` for a full money+checkout round-trip.

**Important:** properties must be created through vms_housing's own creator
(`/housing`) — hand-inserted `houses` rows crash inside vms's escrowed code.
