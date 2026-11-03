-- Voice Assistant — push-to-talk voice commands for in-house actions.
Config.VoiceAssistant = {
    enabled = true,              -- master toggle
    assistantName = 'Aura',      -- wake name used in hints/logs
    language = 'en-US',          -- JS speech language (en-US | tr-TR | es-ES | de-DE | fr-FR | pt-PT | pt-BR)
    pushToTalkKey = 'N',         -- key name from the Keys table
    cancelWaitKey = 'BACKSPACE', -- cancel key while Aura waits for follow-up
    cooldownMs = 1500,           -- minimum delay between commands
    stt = {                      -- speech-to-text
        requestTimeoutMs = 65000,
        minRecordMs = 450,
        maxRecordMs = 12000,
        mimeType = 'audio/webm',
    },
    tts = { -- text-to-speech
        enabled = true,
        requestTimeoutMs = 180000,
        speed = 1.0,
        speaker = 0,
        maxChars = 500,
        volume = 1.0,
    }
}
