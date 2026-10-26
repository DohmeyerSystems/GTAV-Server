PROMPT SANDY HALLOWEEN
======================

Install
-------
1. Put prompt_sandy_halloween in your resources and add `ensure prompt_sandy_halloween`
   AFTER your mapdata (cfx_prompt_sandy_mapdata) and Sandy maps.
2. The script detects which Sandy maps you own and loads only their Halloween decorations.
   Street decorations (sandy_halloween_streets) load for everyone.

Console:  halloween_status  - owned maps with Halloween content
Client:   /halloween_ipls   - loaded Halloween IPLs

Lights and performance
----------------------
Every Halloween light (props and lod lights) runs 20:00-05:00 only. Decorations draw to 80 m,
the big banners and signs to 500 m, the Loch Ness monster to 300 m.
Lod lights (the distant glow) are split per map and switch on with that map's decorations, so a map you
don't own shows no Halloween glow in the distance.


Files to replace (optional, for the full Halloween look)
-------------------------------------------------------
Some maps need edited files: lamps / props swapped for Halloween versions,
Halloween props inside interiors. They are in files_to_replace/ and are NOT streamed.

BACK UP THE ORIGINAL FILES FIRST and put them back after Halloween.
Find the file with the same name inside the map resource and overwrite it.

prompt_sandy_church
  d1n_ext_church_ymap.ymap               stream/custom/ymap/
  d1n_props_ext_church_ymap.ymap         stream/custom/ymap/
  prompt_sandy_church_lodlights.ymap     stream/interiors/church/
  prompt_sandy_church_distantlights.ymap stream/interiors/church/
  prompt_sandy_rc_int.ytyp               stream/interiors/root_cellar/

prompt_sandy_downtown
  sm_cs4_sandydt_shops2.ymap               stream/Exterior/unlocked/
  prompt_sandy_downtown_lodlights.ymap     stream/Exterior/unlocked/
  prompt_sandy_downtown_distantlights.ymap stream/Exterior/unlocked/

prompt_sandy_hospital2
  i45pt_s_hosp_land_01.ymap                   stream/unlocked/exterior/
  prompt_sandy_hospitalv2_lodlights.ymap      stream/unlocked/exterior/
  prompt_sandy_hospitalv2_distantlights.ymap  stream/unlocked/exterior/
  i45pt_s_hsp_int.ytyp                        stream/

Always replace a lodlights file together with its distantlights file.
Keep prompt_sandy_halloween running while the replaced files are installed
(the replaced interiors use Halloween props from this resource).


3:11 knocks
-----------
At in-game 03:11 every player in Sandy Shores hears three slow knocks from the nearest
wall or door (from their car when driving, from under the ground out in the open).
Settings: config.lua -> Config.Knocks (Enabled, Hour, Minute, Zones, SearchRadius, Debug).
Test right away (admin / server console):  halloween_knock <playerId>


Loch Ness
---------
At night (21:00-05:00 in-game) the monster in the lake roars every 15-30 real minutes.
Everyone hears the same roar at the same moment, from the monster's spot, across the whole town.
Needs the beaches map (the monster is part of its Halloween decorations).
Between roars, players near the lake (~400 m) hear growls and breathing every 1-3 minutes.
Settings: config.lua -> Config.Lochness (Enabled, MinMinutes, MaxMinutes, NightFrom, NightTo, Position,
IdleMinSeconds, IdleMaxSeconds, IdleHearRange).
Test right away (admin / server console):  halloween_lochness [1-6]


Prop sounds
-----------
Rope creaks at the hanging corpses, chains at the torture cages, bubbling toxic barrels, the burning
house (01:00-03:00, while the fire is visible - its smoke and glow too; Config.HousesFire), and
ghost wails/whispers (22:00-04:00, while the night-only ghosts are visible).
A spot only plays while a player is within ~40 m, and only if that map is owned.
At night (21:00-05:00) each map also has its own area sound: a low drone at the church crypt,
dispatch radio static at the sheriff station, a ghostly child's laugh at the university and
whispers around the hospital.
One-shot props close together sound as a group: when you arrive, 2-3 sounds within ~10 s, then one
every 15-25 s while you stay (never the same prop twice in a row; the burst again after 2 min away).
The bubbling, fire, drone and radio loops run continuously while you're near.
Settings: config.lua -> Config.PropSounds (Enabled, Range, ClusterRadius, BurstMin/Max, AmbientGap,
ReburstAfter, MinSpacing, GhostFrom, GhostTo,
NightFrom, NightTo).


Scare director
--------------
At night, each player has their own "director" deciding what they hear and when, so sounds never
pile up or repeat. Tension builds while on foot in Sandy or the desert around it - faster when
alone, near Halloween props or standing still - and drains in vehicles and during the day.
  low  tension: far sounds (owl, coyotes, wind chimes, music box, howl, whistle), every 25-45 s
  mid  tension: nearer sounds (door slam, dog, sobbing, metal creak, glass, scream), every 20-35 s
  high tension: something close - footsteps behind you, a ghostly laugh, whispers - then 60-90 s
                where only far sounds play (every 40-60 s), so it is never dead silent
Each sound plays once before any repeats, never from the same direction twice, with slight random
pitch/volume. The Loch Ness roar, the midnight bell (3 tolls), the 3:11 knocks and the screamer
count as scares too and reset the tension. Only that player hears the director's sounds.
Settings: config.lua -> Config.Director (Intensity = 'calm' | 'normal' | 'intense', gaps, distances).
Note: with Config.Director.Enabled = false the footsteps behind you don't play either.
Murder of 8 (the detective story resource): while a player is on the case, their own scare director
runs and ours steps back for them (prop sounds, knocks, Loch Ness and the bell carry on). Its
scare sounds play through this sound bank in 3D - from the figure itself - when both resources run.


Situations
----------
At night in Sandy, only the player it happens to hears it:
- Footsteps on the dirt 3 m behind you (the director plays them at peak tension).
- Screamer: once per night, a scream right behind you 5-20 seconds after entering the root cellar,
  the church or the hospital. Turn off with Config.Situations.Screamer.Enabled = false.
Settings: config.lua -> Config.Situations.
