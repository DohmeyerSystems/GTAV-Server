-- AUDIO — hallway PA announcements + sanctuary ambient bed. (OPEN config)
-- Plays from the shared `prompt_audio` bank/dat54 — that resource holds the awc + dat files and
-- MUST load first (it's ensured early in server.cfg). This file is just the tunable runtime config;
-- the generated clip list lives in modules/audio/voice_pool.lua.
Config.Audio = Config.Audio or {}

-- AWC banks to load before playing (RequestScriptAudioBank). Registered globally by prompt_audio.
Config.Audio.banks = {
  'dlc_promptaudio/prompt_audio',   -- one bank, all sounds (voices + bed); pool-friendly
}

-- voices=true -> each announcement is a RANDOM clip from Config.Audio.voicePool (voice_pool.lua).
-- speakers   -> one clip plays from ALL of them in the same tick (synchronized PA).
-- gapMin/gapMax = period between announcements (ms). range = trigger distance per speaker (m).
Config.Audio.sounds = {
  {
    label    = 'Hallway PA announcements',
    voices   = true,
    set      = 'prompt_audio_soundset',  -- SoundSet in the prompt_audio dat54 (holds every voice)
    speakers = {
      { x = 448.53979492188, y = -995.51690673828, z = 36.153865814209 },
      { x = 469.57678222656, y = -977.98986816406, z = 34.529281616211 },
      { x = 455.22415161133, y = -1007.986328125,  z = 34.556888580322 },
    },
    mode = 'pulse', gapMin = 120000, gapMax = 180000, range = 50.0,
  },
}

-- Sanctuary ambient bed: linger in this ox_lib poly zone (R5_memorial) for `lingerMs` -> `bed` loops
-- from `play`; leave -> it stops. `points` = footprint (3 captured corners + 4th computed). `thickness`
-- = activation height. `debug = true` draws the zone + play point in-game (set false once you're happy).
Config.Audio.bedZones = {
  {
    bed       = 'sanctuary_loop',                              -- a Config.Audio.beds sound; in prompt_audio_soundset
    play      = { x = 433.898, y = -974.865, z = 33.510 },     -- anchor the loop emits from
    lingerMs  = 15000,
    thickness = 5.0,
    debug     = false,   -- set true to redraw the zone + play point in-game
    points = {                                                 -- R5_memorial footprint
      { x = 438.139, y = -968.394, z = 29.115 },
      { x = 438.894, y = -979.988, z = 29.115 },
      { x = 427.892, y = -980.490, z = 29.115 },
      { x = 427.137, y = -968.896, z = 29.115 },               -- 4th corner (computed)
    },
  },
}
