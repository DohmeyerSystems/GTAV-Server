--[[
    Prompt Sandy Halloween - dev sound test
    /hsound <name> [distance]  plays a bank sound in 3D from a visible boombox in front of you.
    Only the caller hears it (local prop). Disabled when Config.TestCommands = false.
    Bank helpers: cl_audio.lua (HalloweenAudio).
]]

-- pure helpers (no natives) - tested by tests/soundtest_spec.lua
HalloweenSoundTest = {
    Sounds = {
        'promptsh_knock_01', 'promptsh_knock_02', 'promptsh_knock_03', 'promptsh_knock_under',
        'promptsh_lochness_01', 'promptsh_lochness_02', 'promptsh_lochness_03',
        'promptsh_rope_creak', 'promptsh_chains', 'promptsh_toxic_bubble', 'promptsh_fire_crackle',
        'promptsh_ghost_wail', 'promptsh_ghost_whisper',
        'promptsh_amb_scream', 'promptsh_amb_howl', 'promptsh_amb_child_laugh', 'promptsh_amb_metal_creak',
        'promptsh_amb_bell',
        'promptsh_lochness_04', 'promptsh_lochness_05', 'promptsh_lochness_06',
        'promptsh_lochness_idle_01', 'promptsh_lochness_idle_02', 'promptsh_lochness_idle_03',
        'promptsh_lochness_idle_04', 'promptsh_lochness_idle_05', 'promptsh_lochness_idle_06',
        'promptsh_lochness_idle_07', 'promptsh_lochness_idle_08', 'promptsh_lochness_idle_09',
        'promptsh_lochness_idle_10', 'promptsh_lochness_idle_11', 'promptsh_lochness_idle_12',
        'promptsh_lochness_idle_13', 'promptsh_lochness_idle_14', 'promptsh_lochness_idle_15',
        'promptsh_elias_drone', 'promptsh_radio_static', 'promptsh_footsteps', 'promptsh_scream_gta', 'promptsh_scream_el',
        'promptsh_amb_owl', 'promptsh_amb_coyotes', 'promptsh_amb_dog_whimper', 'promptsh_amb_door_slam',
        'promptsh_amb_woman_sob', 'promptsh_amb_music_box', 'promptsh_amb_wind_chimes', 'promptsh_amb_whistle',
        'promptsh_amb_glass_break',
        -- Murder of 8 story sounds (played through the bridge in murder_of_8/client/halloween_audio.lua)
        'promptsh_m8_bell', 'promptsh_m8_breath_01', 'promptsh_m8_breath_02', 'promptsh_m8_door_creak',
        'promptsh_m8_body_thud', 'promptsh_m8_cell_slam', 'promptsh_m8_voss_help',
    },
}

-- 'lochness_02' / 'promptsh_lochness_02' (any case) -> 'promptsh_lochness_02', unknown -> nil
function HalloweenSoundTest.Resolve(name)
    if not name or name == '' then return nil end
    name = name:lower()
    if name:sub(1, 9) ~= 'promptsh_' then name = 'promptsh_' .. name end
    for _, s in ipairs(HalloweenSoundTest.Sounds) do
        if s == name then return s end
    end
    return nil
end

if Config.TestCommands then
    RegisterCommand('hsound', function(_, args)
        local sound = HalloweenSoundTest.Resolve(args[1])
        if not sound then
            print('^3usage: /hsound <name> [distance m, default 10]^7')
            for _, s in ipairs(HalloweenSoundTest.Sounds) do print('  ' .. s:sub(10)) end
            return
        end
        local dist = tonumber(args[2]) or 10.0

        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped) + GetEntityForwardVector(ped) * dist - vector3(0.0, 0.0, 1.0)
        local model = GetHashKey('prop_boombox_01')
        RequestModel(model)
        local deadline = GetGameTimer() + 2000
        while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(0) end
        local obj = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
        SetModelAsNoLongerNeeded(model)
        FreezeEntityPosition(obj, true)

        local bank = HalloweenAudio.BankFor(sound)
        local loaded = HalloweenAudio.LoadBank(bank)
        print(('^2[hsound] %s at %.0f m, bank %s %s, speaker %s^7'):format(sound, dist, bank,
            loaded and 'loaded' or 'NOT reported loaded', obj ~= 0 and 'ok' or 'FAILED'))

        -- own sound id so the looping sounds (bubbling, fire, radio, drone) stop too
        local soundId = GetSoundId()
        PlaySoundFromEntity(soundId, sound, obj, HalloweenAudio.Set, false, 0)
        Wait(12000) -- longest one-shot is 8 s
        StopSound(soundId)
        ReleaseSoundId(soundId)
        if DoesEntityExist(obj) then DeleteEntity(obj) end
        HalloweenAudio.ReleaseBank(bank)
    end, false)
end
