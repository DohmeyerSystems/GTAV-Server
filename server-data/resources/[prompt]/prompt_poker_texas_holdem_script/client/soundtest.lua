-- ============================================================
-- client/soundtest.lua — /testpokersounds command
-- Plays all 4 custom poker sounds sequentially
-- ============================================================

RegisterCommand('testpokersounds', function()
    local sounds = {
        { name = 'card_dealing',         label = 'Card Dealing' },
        { name = 'card_dealing_lighter', label = 'Card Dealing (Lighter)' },
        { name = 'chips_drop',           label = 'Chips Drop' },
        { name = 'lotofcardsstock',      label = 'Card Shuffle' },
    }

    CreateThread(function()
        -- Try native AWC first
        local bankLoaded = RequestScriptAudioBank('audiodirectory/prompt_poker', false)
        if not bankLoaded then
            local attempts = 0
            while not RequestScriptAudioBank('audiodirectory/prompt_poker', false) do
                Wait(10)
                attempts = attempts + 1
                if attempts > 200 then break end
            end
            bankLoaded = attempts <= 200
        end

        if bankLoaded then
            print('^2=== Testing Poker Sounds (Native AWC) ===^0')
            for _, s in ipairs(sounds) do
                print(('  ^2Playing: %s^0'):format(s.label))
                local soundId = GetSoundId()
                PlaySoundFromEntity(soundId, s.name, PlayerPedId(), 'prompt_poker_soundset', false, 0)
                Wait(2000)
                ReleaseSoundId(soundId)
            end
        else
            print('^3=== Testing Poker Sounds (NUI mp3 Fallback) ===^0')
            for _, s in ipairs(sounds) do
                print(('  ^3Playing: %s (mp3)^0'):format(s.label))
                SendNUIMessage({ action = 'poker:playSound', file = s.name })
                Wait(2000)
            end
        end

        print('^2=== Done ===^0')
    end)
end, false)
