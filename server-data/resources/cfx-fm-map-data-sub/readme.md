# FM Maps Subscription – Installation Guide

Follow the steps in order. It takes about 5 minutes.
**You don't need to edit, move or delete any file inside our folders.**

---

## Before you start

- You need access to your server files (the folder that contains `resources` and `server.cfg`).
  If you use **txAdmin**, it's the *Server Data Folder* shown in txAdmin settings.
- Download our resources from **portal.cfx.re → Granted Assets**, using the **same Cfx.re account** that owns your server key.

---

## Step 1 – Stop the server

Always stop the server before adding or updating maps.

---

## Step 2 – Copy the folders

1. Unzip everything you downloaded.
2. Copy **all** our `cfx-fm-...` folders **directly** inside `resources`.

It must look like this:

```
resources/
├─ cfx-fm-map-data-sub/
│  ├─ fxmanifest.lua        <- this file must be right here
│  ├─ gta5.meta
│  └─ stream/
├─ cfx-fm-city-hall-exterior-sub/
├─ cfx-fm-aldente-interior-sub/
└─ ...
```

**Don't put our folders inside other folders** (for example `resources/[maps]/cfx-fm-map-data-sub`).
`cfx-fm-map-data-sub` loads some files from its exact path: inside another folder they stop working.

**Common mistake:** after unzipping, some folders end up doubled, like
`cfx-fm-map-data-sub/cfx-fm-map-data-sub/fxmanifest.lua`.
Open each folder: if you don't see `fxmanifest.lua` right away, move the inner folder up one level.

**Do not rename our folders.** The names must match the lines you'll add in Step 3.

---

## Step 3 – Add the maps to server.cfg

Open `server.cfg` with a text editor (txAdmin: **CFG Editor** in the left menu).
Choose **one** of the two blocks below and paste it **at the end** of the file.

- **City Hall** – choose one location with Block A or Block B. Never use both.
- **PDM** – there are two versions of the same map in different locations. The `ph` version is active.
  To use the `rh` version instead, put `#` in front of the `ph` line and remove `#` from the `rh` line. Never use both.

Lines that start with `#` are ignored by the server.

### Block A – City Hall at Legion Square

```
# ===== FM MAPS =====
ensure cfx-fm-map-data-sub

# City Hall - Legion Square
ensure cfx-fm-city-hall-exterior-sub
ensure cfx-fm-city-hall-interior-sub

# PDM - keep only ONE of these two lines active
ensure cfx-fm-pdm-interior-ph-v1-sub
# ensure cfx-fm-pdm-interior-rh-v1-sub

# Other maps
ensure cfx-fm-aldente-interior-sub
ensure cfx-fm-ammunation-big-sub
ensure cfx-fm-ammunation-small-sub
ensure cfx-fm-barber-shops-sub
ensure cfx-fm-beach-club-sub-01
ensure cfx-fm-bean-machine-v1-sub
ensure cfx-fm-binco-stores-interior-sub
ensure cfx-fm-csi-interior-01-sub
ensure cfx-fm-fleeca-banks-v2-sub
ensure cfx-fm-grotti-auto-interior-v1-sub
ensure cfx-fm-jewelry-interior-sub
ensure cfx-fm-lapuerta-pd-exterior-sub
ensure cfx-fm-lapuerta-pd-interior-sub
ensure cfx-fm-larrys-interior-v1-sub
ensure cfx-fm-ltd-gasoline-interior-sub
ensure cfx-fm-lucky-plucker-interior-sub
ensure cfx-fm-m-houses-01-sub
ensure cfx-fm-malibu-club-interior-sub
ensure cfx-fm-medical-center-v1-sub
ensure cfx-fm-moore-club-v1-sub
ensure cfx-fm-mrpd-interior-v1-sub
ensure cfx-fm-ponsonbys-interior-sub
ensure cfx-fm-rusty-garage-interior-sub
ensure cfx-fm-south-side-square-v1-sub
ensure cfx-fm-suburban-interior-sub
ensure cfx-fm-supermarkets-interior-v2-sub
ensure cfx-fm-towing-impound-exterior-sub
ensure cfx-fm-towing-impound-interior-sub
ensure cfx-fm-tuner-shop-interior-sub
# ===================
```

### Block B – City Hall in Little Seoul

```
# ===== FM MAPS =====
ensure cfx-fm-map-data-sub

# City Hall - Little Seoul
ensure cfx-fm-city-hall-exterior-ls-sub
ensure cfx-fm-city-hall-interior-ls-sub

# PDM - keep only ONE of these two lines active
ensure cfx-fm-pdm-interior-ph-v1-sub
# ensure cfx-fm-pdm-interior-rh-v1-sub

# Other maps
ensure cfx-fm-aldente-interior-sub
ensure cfx-fm-ammunation-big-sub
ensure cfx-fm-ammunation-small-sub
ensure cfx-fm-barber-shops-sub
ensure cfx-fm-beach-club-sub-01
ensure cfx-fm-bean-machine-v1-sub
ensure cfx-fm-binco-stores-interior-sub
ensure cfx-fm-csi-interior-01-sub
ensure cfx-fm-fleeca-banks-v2-sub
ensure cfx-fm-grotti-auto-interior-v1-sub
ensure cfx-fm-jewelry-interior-sub
ensure cfx-fm-lapuerta-pd-exterior-sub
ensure cfx-fm-lapuerta-pd-interior-sub
ensure cfx-fm-larrys-interior-v1-sub
ensure cfx-fm-ltd-gasoline-interior-sub
ensure cfx-fm-lucky-plucker-interior-sub
ensure cfx-fm-m-houses-01-sub
ensure cfx-fm-malibu-club-interior-sub
ensure cfx-fm-medical-center-v1-sub
ensure cfx-fm-moore-club-v1-sub
ensure cfx-fm-mrpd-interior-v1-sub
ensure cfx-fm-ponsonbys-interior-sub
ensure cfx-fm-rusty-garage-interior-sub
ensure cfx-fm-south-side-square-v1-sub
ensure cfx-fm-suburban-interior-sub
ensure cfx-fm-supermarkets-interior-v2-sub
ensure cfx-fm-towing-impound-exterior-sub
ensure cfx-fm-towing-impound-interior-sub
ensure cfx-fm-tuner-shop-interior-sub
# ===================
```

Save the file.

---

## Step 4 – Clear the cache

Delete the **`cache`** folder that is next to your `resources` folder.
It's safe: the server creates it again on start.

Do this every time you install or update a map.

---

## Step 5 – Start the server and check the console

Start the server and wait about 10 seconds. In the console you'll see a short **FM Maps** summary.

**Everything correct** – green message:

```
[FM Maps]  ----------------------------------------------------------------
[FM Maps]  All good! Your FM maps are installed correctly.
[FM Maps]  31 maps running   |   City Hall: Legion Square
[FM Maps]  ----------------------------------------------------------------
```

**Something to fix** – red message. Each problem comes with how to fix it:

```
[FM Maps]  ----------------------------------------------------------------
[FM Maps]  1 thing to fix, then restart the server:
[FM Maps]  1. Two City Hall versions are running (Legion Square and Little Seoul).
[FM Maps]     How to fix: In server.cfg keep only ONE City Hall (readme, Step 3).
[FM Maps]  ----------------------------------------------------------------
```

**No FM Maps message at all** – `cfx-fm-map-data-sub` didn't start.
Check that the folder is directly in `resources` (Step 2) and that `ensure cfx-fm-map-data-sub` is in `server.cfg` (Step 3).
Then look for red errors in the console that mention `cfx-fm-` (see Troubleshooting).

---

## Troubleshooting

**"Couldn't find resource cfx-fm-..."**
The folder is doubled (see Step 2) or was renamed. The folder name must be exactly the one written after `ensure`.

**"You lack the required entitlement..."**
The resources were downloaded with a different Cfx.re account than the one that owns your server key.
Download them again from portal.cfx.re with the correct account, or generate the server key with the account that bought the subscription.

**Missing buildings, floating objects or invisible walls**
Two versions of the same map are running. Check that:
- only one City Hall and only one PDM are active in `server.cfg`;
- you don't have old standalone versions of our maps in `resources` (same name without `-sub`). If you do, delete them;
- `cfx-fm-map-data-sub` is in `server.cfg`.

**The map looks old after an update**
Delete the `cache` folder (Step 4) and restart. Players can also clear their FiveM cache.

---

## Updating

1. Stop the server.
2. **Delete** the old folder completely, then copy the new one in its place. Don't copy the new files over the old ones.
3. Delete the `cache` folder.
4. Start the server.

---

## Support

For help, open a ticket in our Discord: [JOIN SERVER](https://discord.gg/TZeRjWeFKQ)
