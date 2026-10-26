# YouTool × prp-property Integration

Delivers YouTool purchases into Prodigy Studios **prp-property** properties.
Auto-detected: if `prp-property` is started, this adapter is used. **Nothing to
copy into prp-property.**

## Requirements

- **prp-property 1.1.0 or newer** with **prp-bridge**, set up as Prodigy's
  installation guide says. Older builds only take furniture from their own
  list, so most YouTool products would be refused (and refunded); the setup
  check reports them with a `[FAIL]` line.
- The item **`placeable_furniture_item`** in your inventory (prp-property's
  installation guide, Items). Without it nothing can be delivered and the
  buyer is refunded.
- Start `prp-property` before `prompt_youtool_store_system` in `server.cfg`.

## How delivery works

Each piece arrives as an unplaced **Placeable Furniture** item with the
YouTool name and picture. prp-property puts it in a placed **furniture
storage** in the property, or, when there is none, in the property's
**mailbox**. The owner takes it out and places it with prp-property's furnish
mode, like furniture bought in prp-property itself.

- Players can buy for properties they own, and for properties where they hold
  a key or rent with the **FURNISH** privilege. Checked on the server at
  delivery time.
- The mailbox holds **5 pieces** and a placed **Furniture Storage**
  (prp-property furniture, Shelves) holds 12 in prp-property 1.1.0. Place one
  before buying bigger orders, and place what's in it before buying more.
- If the storage or mailbox fills up halfway through an order, the pieces
  that didn't fit are refunded at the price paid and the rest is kept. Empty
  the mailbox, then buy the rest.
- Models prp-property already lists keep prp-property's category (so a fridge
  works as a fridge). Other models get the closest prp-property category:
  storage furniture becomes a cabinet with storage, refrigerators become
  fridges, beds become beds, chairs and benches become seating; everything
  else is decoration.
- Removing a placed piece in prp-property gives the item back, not money, so
  there is no sell-back price to watch.

## Verify

Console on start:

```
[YouTool Store] Housing adapter: prp-property
  [ OK ] Housing: prp-property 1.1.0
```

Then with a property owner online: `youtool_setup <playerId>` (server console)
delivers one test coffee cup into their first property.
