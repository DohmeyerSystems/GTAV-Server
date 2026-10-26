fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'prompt_audio'
description 'Shared custom audio DATA for all maps: the AWC wave bank + dat54 (SimpleSounds + prompt_audio_soundset). No logic, no dependencies. Map scripts load the bank (RequestScriptAudioBank "dlc_promptaudio/prompt_audio") and play from the SoundSet. Kept as one resource to avoid FiveM audio-pool limits. Wavepack folder is UNIQUELY named (dlc_promptaudio) — multiple resources mounting the same folder name ("audiodirectory") collide and ALL their banks fail to load.'
version '1.0.7'

files {
    'data/prompt_audio_sounds.dat54.rel',
    'dlc_promptaudio/prompt_audio.awc',
    'dlc_promptaudio/awc.nametable',
}

data_file 'AUDIO_WAVEPACK'  'dlc_promptaudio'
data_file 'AUDIO_SOUNDDATA' 'data/prompt_audio_sounds.dat'

-- ── MRPD MERGE: relocated dat151 (occlusion / audio gamedata) ─────────────────
-- Moved here from prompt_ba_mrpd as part of the map merge — prompt_audio loads EARLY
-- (server.cfg), which is better for the FiveM audio mount-pool limit. The file is
-- already present in audio/. Keep these COMMENTED while prompt_ba_mrpd is still active
-- (otherwise the dat151 double-loads). activate_merged_map.ps1 strips the --MRPDTOGGLE
-- prefix (and disables prompt_ba_mrpd); revert_merged_map.ps1 restores it.
data_file 'AUDIO_GAMEDATA' 'audio/prompt_mrpd_game.dat'
files { 'audio/prompt_mrpd_game.dat151.rel' }


dependency '/assetpacks'