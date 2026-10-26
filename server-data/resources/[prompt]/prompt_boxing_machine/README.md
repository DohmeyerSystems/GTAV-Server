# prompt_boxing_machine

Arcade punch-score machine: paired ped + cabinet animations, live DUI screen on the prop,
global all-time leaderboard, pay-per-play.

## Layout

| folder | role |
|---|---|
| `config.lua` + `config/*.lua` | every owner-editable knob: modules, language, bridges, payment, machines, gameplay, leaderboard, stats, creator |
| `bridge/` | one open file per third-party integration point (framework, money, notify, target, textui, points, stats) — see Bridges below |
| `hooks/` | owner reactions/gates, auto-created from `.example.lua` templates on first boot — see Hooks below |
| `shared/` | the engine — `util.lua` (helpers + logger), `locale.lua` (`loc()`), `hooks.lua` (the Hooks service) |
| `modules/` | sessions, paired clip driver, viewer replay, screen, machine registry, leaderboard, creator placer, boot diagnostics |
| `localization/` | one file per language, read at runtime — see Language below |
| `stream/` | `arcade_boxing_machine` prop + ytyp + the two clip dictionaries |
| `data/machines.json` | runtime — placed cabinets (config-defined ones stay in `config/machines.lua`) |
| `data/leaderboard.json` | runtime — global all-time board, one row per player (their best) |

## Flow

`enter (presses the button — round 1 armed) → idle ⟲ → punch → idle ⟲ → [E] pay again →
start (energized re-press) → idle ⟲ → punch … → [X] exit`

- One round = one paid button press = one punch. `enter` arms round one; every further
  round is armed by the energized `start` re-press (that's what that clip was authored for).
  After a punch the ped falls back into the idle loop and chooses: play again or leave.
- **The minigame is a 3-level circle ladder** (`html/minigame.html`, NUI, E to hit): a
  selector sweeps the ring, hit as close to the gold arc as possible. Each level is faster
  with a smaller arc. How far you get picks the tier: miss L1 → light 800–2000 · miss L2 →
  light 2000–4000 · reach L3 but miss → medium 4000–7000 · hit the L3 arc → high 7000–10000 ·
  secret bonus circle → 10000–12000. Inside the band, the score is the **weighted blend of
  every circle's closeness** (`minigame.levelWeights`, default 1/1.5/2.5) — a 90% final hit
  after two 30% circles lands at 60% of the band, not 90%; 10000 needs all three near-perfect.
  The bonus circle is scored on its own hit. All knobs in `Config.Gameplay.minigame`
  (speeds/arcs/weights) and `Config.Gameplay.scoring` (bands). The server owns the
  outcome→score mapping; the client only reports outcome + closeness.
- **Machine states follow the real cabinet, on authored loops.** Free machines loop
  `close_loop` (pad latched up); the button press drops the pad; armed machines sway on
  the ped-paired idle; a punch latches the pad (peak-freeze on the drop-back variants)
  and hands over to `close_loop` at clip end until the re-press or exit. Late joiners see
  occupied machines on `open_loop`.
- **Hit sounds** ship in the resource's own wave bank (`promptboxing/promptboxing`,
  9 ADPCM one-shots authored to the exact clip lengths) and fire from the cabinet at
  punch-clip start via `PlaySoundFromEntity` — 3D, per-client, zero network traffic.
- **Score ticker**: while the number rolls up the cabinet clicks once per equal slice of
  the score (`Config.Gameplay.scoreTick`, vanilla casino bet-scroll sound). Because the screen
  eases the number in, the clicks machine-gun at the start and stretch out as the digits crawl
  — the count audibly slows down with itself. Distance-gated, no assets.
- **Machine voice**: 17 reaction lines laddered by score in `Boxing.Reactions`
  (`shared/util.lua`) — one is picked at random from the band the score falls in and plays
  from the cabinet when the roll-up lands, so it never spoils the number; the top band is
  open-ended so bonus scores react too. Plus 6 **attract lines** (`Boxing.IdleLines`) that
  goad the player who has stepped up but not swung yet (`Config.Gameplay.idleVoice` paces
  them). Adding a line = drop a wave in the bank + name it in the list.
- All voice lines are run through a **cheap-cabinet-speaker pass** before packing
  (500 Hz–4.5 kHz band, boxy mid bump, heavy compression, light grit) and land at 1/2.5 the
  raw recording's loudness. Source pass: `tools_voice_dsp.py` (repo root).
  The wavepack name is glued on purpose: no shared `audiodirectory`, no `dlc_` prefix
  (prefixed banks read as versions of other same-prefix banks).
- Clips all start and end on the same frame, so each next clip is scheduled exactly at the
  end of the previous one — seamless by authoring, no blend-overlap tricks.
- The whole clip set is authored in one shared space: every non-enter clip starts and ends
  at the same stance offset, so clip switches never move the ped. The ped is attached for
  the whole session; on exit it is repositioned to the authored stance point.
- Every ped clip has a frame-matched prop twin played on the cabinet from the same clock.
- The minigame (client seam) only reports how far you got and how close you hit; the
  **server maps that to tier + score**; punches are cooldown- and session-validated.
- The screen is one DUI replace-textured onto the model (`prompt_boxing_screen` slot) —
  all cabinets show the same global board by design.

## Hooks — react without editing code

Owner hook files live in `hooks/` and are never touched by updates:

| file | side | use |
|---|---|---|
| `hooks/hooks_shared.lua` | both | evaluated on the client (visibility) **and** re-run on the server (authority) — write a check once |
| `hooks/hooks_client.lua` | client only | UI-side gates/reactions |
| `hooks/hooks_server.lua` | server only | authoritative gates/reactions |

Each is auto-created from its `.example.lua` template the first time the resource boots
(gitignored — updates never overwrite your edits). Every handler runs in `pcall` and **fails
open**: a broken hook never blocks play and never crashes the resource.

| feature.event | kind | fires |
|---|---|---|
| `machine.canPlay` | gate | before a session starts — both the initial press and the paid re-press; return `false` to block |
| `machine.onStart` | react | a session begins |
| `machine.onScore` | react | a punch lands |
| `machine.onRecord` | react | fires when the score beats the GLOBAL all-time high (`previous` = the old global high) |
| `machine.onEnd` | react | the session ends (`reason`: `left`\|`timeout`\|`dropped`\|`removed`\|`moved`) |
| `creator.canPlace` | gate | after the ACE/`devMode` check, before a `/boxarcade` placement is saved |

Handlers can be global (`global.<event>`, every machine) or per-machine (`entries['cfg_1'].<event>`,
keyed by machine id — see `config/machines.lua` for how ids are assigned). For a gate to pass,
**both** `hooks_shared.lua` and the side-specific file must return non-`false`.

## Bridges

Every third-party integration point is one open file in `bridge/`, auto-detected at boot, each
with its own `Custom*` hatch to override the detection entirely:

| file | detects | hatch |
|---|---|---|
| `bridge/framework.lua` | qbox → qbcore → esx → standalone | `CustomGetName(src)` |
| `bridge/money.lua` | BigDaddy-Money → framework native → free (standalone) | `CustomCharge(src, amount, account, reason)` + `Config.Payment.moneySystem = 'custom'` |
| `bridge/notify.lua` | ox_lib → qb → esx → native | `CustomNotify(msg, kind)` + `Config.notify = 'custom'` |
| `bridge/target.lua` | ox_target → qb-target → none | open file — extend `doAdd`/`doRemove` directly |
| `bridge/textui.lua` | qb → native | `CustomShowUI(text)` / `CustomHideUI()` + `Config.textUI = 'custom'` |
| `bridge/points.lua` | — (internal proximity scanner, not a third-party bridge) | — |
| `bridge/stats.lua` | manual pick: rtx_gym / vms_gym / OT_skills / devhub_skillTree | `CustomStatAward(src, deltas)` + `Config.Stats.provider = 'custom'` |

`framework`, `target`, `notify` and `textUI` default to `'auto'` in `config.lua` — set any of
them to force a specific system instead of detecting one.

## Placing machines — `/boxarcade`

`Config.Machines.list` ships with **33 default placements** at busy spots (Legion, Vespucci,
Del Perro, Vinewood, the casino, Sandy Shores, Paleto, Chumash…), plus `config/mappacks.lua`
presets for Prompt maps that activate only when the map runs. Remove any you don't want —
or clear the list and place your own in-game:

- `/boxarcade [price]` — enter placement mode: scroll = rotate (±5°), ↑/↓ = height (drops
  ground-snap), `G` = toggle ground-snap back on, Enter = confirm, Backspace = cancel. An
  optional price sets that machine's per-play cost.
- `/boxarcade move` — the nearest placed machine within 3 m re-enters the ghost loop
- `/boxarcade remove` — nearest placed machine within 3 m; press again within 5 s to confirm
- `/boxarcade price <n>` — set/clear the price on the nearest placed machine
- `/boxarcade list` — print ids, distances and prices to F8
- `/boxarcade dump` — print a full diagnostics block to the **server console** — this is what
  to paste when asking for support

Placed machines persist to `data/machines.json` (not the config file) and survive restarts.
Machines defined in `config/machines.lua` are locked: `move`/`remove` refuse them by design —
edit the config and restart instead.

**Access** — grant the ACE:

```
add_ace group.admin prompt_boxing.creator allow
```

— or set `Config.devMode = true` on a dev server. The two are intentionally independent:
`devMode` bypasses *only* the creator ACE, never `Config.debug`; `Config.debug` never grants
creator access either. Playing the machine itself needs no permission at all.

## Exports (server)

```lua
exports.prompt_boxing_machine:GetLeaderboard()                   --> { { name, score, at }, ... }
exports.prompt_boxing_machine:GetMachines()                      --> { { id, coords, heading, price?, occupiedBy? }, ... }
exports.prompt_boxing_machine:IsMachineOccupied(id)               --> serverId | false
exports.prompt_boxing_machine:AddMachine(coords, heading, opts)   --> id | nil, err   -- opts = { price?, persist = true }
exports.prompt_boxing_machine:RemoveMachine(id)                   --> true | false, err
```

`AddMachine` with `opts.persist = false` places a RAM-only machine — gone on restart, never
written to `data/machines.json`. Use the hooks above to react to plays; there's no separate
broadcast-event surface.

## Language

`Config.language` in `config.lua`: `'auto'` follows the `ox:locale` convar (default `en`), or
set one of the 12 shipped codes directly —

`en` `es` `fr` `de` `pt` `ru` `zh` `ko` `sv` `no` `fi` `ar`

A missing key in a translated file falls back to English, then to the raw key itself — never
an error. Add another language by copying `localization/en.lua` and translating every value;
the filename is the code.

## Debug commands (`Config.debug = true`)

- `/boxplay [id]` — start a session on the nearest (or given) machine, same path as the target
- `/boxpunch` — same as pressing E (punch when armed, pay + re-press when spent)
- `/boxstop` — leave the machine
- `/boxanim <enter|start|idle|idleroll|light|medium|high> [variant]` — raw clip preview on
  your ped + the nearest cabinet; no args = stop

These gate on `Config.debug`, separately from `/boxarcade` above (which is always registered
and gated on the ACE/`devMode` instead).

## Asset notes

- The cabinet's collision is the full visual mesh including the bag (play-tested as shipped).
- No exit clip exists in the animation set; exit is a reposition + blend-out by design.
