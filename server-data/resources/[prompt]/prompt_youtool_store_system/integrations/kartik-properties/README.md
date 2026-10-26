# YouTool × kartik-properties Integration

Delivers YouTool purchases into **kartik-properties** properties.
Auto-detected: if `kartik-properties` is started, this adapter is used.
**Nothing to copy into kartik-properties.**

> **New in YouTool 1.0.1, not tested in-game yet.** Built with the
> kartik-properties developer against the export he added for YouTool and
> tested against its documented behaviour, but not yet on a live
> kartik-properties server. If a purchase doesn't show up in the Delivered
> tab, run `youtool_setup <playerId>` and send the console block to Prompt
> Studio.

## Requirements

- **kartik-properties with the `AddPropertyFurniture` export** (added for
  YouTool; update to the latest version). The setup check reports an older
  build with a `[FAIL]` line.
- Start `kartik-properties` before `prompt_youtool_store_system` in `server.cfg`.

## How delivery works

Purchases arrive **unplaced** in the property. The owner places them from the
**Delivered** tab in kartik-properties' furniture modeler.

- Players can buy for properties they own and for properties they lease
  (what `GetCitizenProperties` returns). Checked on the server at delivery time.
- Products kartik-properties doesn't list are added to its furniture catalogue
  the first time they are delivered, marked not for sale, so its own furniture
  shop doesn't sell them. YouTool adds them again whenever kartik-properties
  restarts, so delivered pieces stay placeable.
- kartik-properties limits how many pieces a property holds. When a property
  is full, the pieces that didn't fit are refunded at the price paid and the
  rest is kept.
- Delivered pieces never pay anything back in kartik-properties: removing one
  puts it back in the house.

## Verify

Console on start:

```
[YouTool Store] Housing adapter: kartik-properties
  [ OK ] kartik-properties: furniture delivery export found
```

Then with a property owner online: `youtool_setup <playerId>` (server console)
delivers one test coffee cup into their first property.
