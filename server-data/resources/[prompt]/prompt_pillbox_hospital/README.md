# prompt_pillbox_hospital

Pillbox Hill Medical Center — MLO plus two scripted features:

- **MRI scanner** — lie on the bed, an operator slides it into the bore, runs the scan (pulsing bore light + progress), slides it back out. One patient at a time, fully synced.
- **Elevators** — two shafts, four floors (B2 · B1 · Main · Rooftop). Step into a cabin, press **E**, pick a floor on the button panel; the trip is a fade → teleport → fade. (`Config.Elevator.interaction = 'target'` puts a target sphere on the cabin instead.)

Multi-framework (qbox / qb-core / ESX / standalone), multi-target (ox_target / qb-target / none), 12 languages, owner hooks, exports.

## Requirements

- **None.** Everything below is detected automatically and used when present.
- Optional: ox_lib — used for text prompts, notifications, the scan progress circle and the MRI operator menu. Without ox_lib the prompts, notifications and progress bar fall back to native GTA UI; the operator menu then needs a `CustomMenu` in `pillbox_scripts/bridge/menu.lua`.
- Optional: ox_target or qb-target. Without either, interactions fall back to an on-screen `[E]` prompt.
- Optional: qbx_core / qb-core / es_extended for job-based staff access. Standalone servers use an ACE instead.

## Install

1. Drop the folder into `resources/` and `ensure prompt_pillbox_hospital` **after** your framework / target / ox_lib.
2. Everything is open to everyone out of the box. To restrict the MRI controls or the elevators to medical staff, flip `operatorAccess` / `access` in the module configs and set `Config.access.jobs` to your EMS job names (standalone: grant the `pillbox.access` ACE).
3. Start the server once: `pillbox_scripts/hooks/hooks_*.lua` are created from the `.example` templates.

## Configuration (open files)

All script files live in `pillbox_scripts/`; the map files live in `stream/`.

| File (in `pillbox_scripts/`) | What |
|---|---|
| `config.lua` | modules on/off, language, framework / target / notify / text-UI / progress / menu selection, staff access, debug |
| `config/mri.lua` | bed model + positions, interaction zones, prompt radius, timings, scan light, patient offsets |
| `config/elevator.lua` | floors (button engraving + name key), the two shafts' cabin points, E-prompt or target, radii, staff-only toggle |
| `localization/<lang>.lua` | every player-facing string (`en` is the fallback for missing keys) |
| `hooks/hooks_shared|client|server.lua` | your gates and reactions (see below) |
| `bridge/*.lua` | framework / target / notify / text-UI / progress / menu / proximity adapters, `custom` hooks |

## Hooks

Every interaction is gated (`can*`, return `false` to block) and reported (`on*`). Client gates only hide options; the server re-checks every one. Handlers fail open.

| Feature | id | Gates | Reactions | ctx (server) |
|---|---|---|---|---|
| `mri` | `bed` | `canUse` | `onStart`, `onEnd { reason }` | `{ source }` |
| `mri` | `controls` | `canOperate` | `onScanStart`, `onScanComplete` | `{ source = operator, patient }` |
| `elevator` | floor id (`b2` `b1` `main` `roof`) | `canAccess` | `onTravel` | `{ source, elevatorId, floor, fromFloor }` |

Rooftop for staff only, in `pillbox_scripts/hooks/hooks_server.lua`:

```lua
elevator = { entries = { ['roof'] = { canAccess = function(ctx) return Framework.HasAccess(ctx.source) end } } }
```

## Exports

| Side | Export | Returns |
|---|---|---|
| server | `IsMedic(src)` | staff per `Config.access` |
| server | `IsMriOccupied()` | bool |
| server | `GetMriState()` | `{ patient, bedPosition, scanning }` |
| server | `ReleaseMriPatient()` | bool — force the current patient off |
| client | `IsOnMri()` | bool |
| client | `OpenElevator(elevatorId, floorId)` | opens the panel as if standing in that cabin |
| client | `TeleportToFloor(elevatorId, floorId)` | server-checked trip (player must be at that shaft) |

## Commands

| Command | Who | What |
|---|---|---|
| `/pillbox` | anyone | bridge / module / language report (client + server console) |
| `/pillboxtest notify|ui|target` | `Config.debug` | bridge self-tests |
| `/pillbox_debugdump` | console or ACE `command.pillbox_debugdump` | remote-support snapshot — paste this in a ticket |
| `/pillbox_mri_test` | ACE `command.pillbox_mri_test` | solo MRI run: lie → in → scan → out → up |
| `/pillbox_mri_operator` | same ACE | run the operator sequence for whoever is on the bed |
| `/pillbox_mri_offset x y z [rx ry rz]` | `Config.debug`, while on the bed | try a patient offset live, prints the config line |

## Debug & support

`Config.debug = true` (everything) or `Config.Debug.mri / .elevator` (one module). Real failures always print. Send us the `/pillbox_debugdump` output with any ticket.
