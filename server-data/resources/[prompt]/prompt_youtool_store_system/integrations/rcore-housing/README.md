# YouTool × rcore_housing Integration

Delivers YouTool purchases into rcore_housing properties. Auto-detected: if
`rcore_housing` is started, this adapter is used. **Nothing to copy or edit.**

## Requirements

- **rcore_housing 1.1.4 or newer.** Older builds list no apartments for their
  owners, so players in a starter apartment can't check out. The setup check
  reports an older version with a `[FAIL]` line.
- Start `rcore_housing` before `prompt_youtool_store_system` in `server.cfg`.

## What happens automatically

**No catalog step.** The first time a model is delivered, rcore adds it to its
furniture list (`rcore_housing_furniture`, `is_addon = 1`) with the item name,
the YouTool picture, a matching rcore category, and the **corporate base price**
(not the price the buyer paid: rcore buys stock back at 100% of this price).
rcore keeps that row from then on. Models rcore already ships keep rcore's own
name, picture and price.

## How delivery works

Purchases go into the property's **furniture stock**; the owner places them
with rcore's furniture editor. Properties the player owns or rents can receive
deliveries (what `GetPlayerProperties` returns). Ownership is checked on the
server at delivery time.

`Config.RcoreHousing.deliveryDelay` in `config/housing.lua`:

- `0` (default): straight into stock.
- Above `0` (minutes): rcore's own delivery runs. After that many minutes a box
  and pallet appear in the property's DELIVERY zone and the owner carries it in.
  YouTool sends one delivery per product, so an order of 3 different products
  becomes 3 boxes. The property needs a DELIVERY zone (`/housing` → property →
  zones).

If rcore refuses a product, that product is refunded at the price paid and the
rest of the order is kept.

## Heads-up: rcore's own furniture shop

rcore's default `Config.Furniture.Shop.Locations` puts its furniture shop NPC
at `vec4(2746.39, 3469.59, 55.66)`, inside the YouTool store in Sandy Shores.
Move or remove that entry in `rcore_housing/config.lua` so players don't get two
furniture shops in one spot. The setup check warns while they overlap.

## Verify

Console on start:

```
[YouTool Store] Housing adapter: rcore_housing
  [ OK ] Housing: rcore_housing 1.1.4
  [ OK ] rcore_housing: furniture delivery export found
```

Then with a property owner online: `youtool_setup <playerId>` (server console)
delivers one test coffee cup into their first property.
