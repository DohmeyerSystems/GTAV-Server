To remove location simply delete the folder with the name of the location

Any other additional Info: https://prompt-studio.gitbook.io/prompt-studio/civilian-maps/repair-garages
=== AUDIO (added by Prompt Studio) ===
Each location has native interior audio: room reverb/tone, muffling through
walls and doors (garage doors unmuffle as they open), a radio per shop and
ambient mechanic workshop sounds (air wrenches, tools).

Radio stations per location:
  city    - Radio Los Santos      beach  - Radio Mirror Park
  highway - LS Rock Radio         chumash - Blue Ark
  paleto  - Rebel Radio

NOTE: deleting a location folder cleanly disables that shop's audio too -
the occlusion file lives in the folder, and the radio + workshop sounds only
exist while the interior itself is loaded. Nothing is left behind.

Audio changes require a FULL server restart (audio data is cached), not just
a resource restart.

=== MAP BLIPS ===
Each location gets a map blip (default sprite 402). Configure in config.lua
under Config.Blips: enable/disable, sprite, color, scale, label - globally or
per location. Blips follow the location folder system automatically: if you
delete a location's folder, its blip is not created.

=== REMOVING CAR LIFTS ===
Don't want the animated lifts? Delete their entries from Config.Props in
config.lua (you can delete all of them). The shop interiors are unaffected -
entity sets are driven by Config.LocationCoords, so keep that table intact.
