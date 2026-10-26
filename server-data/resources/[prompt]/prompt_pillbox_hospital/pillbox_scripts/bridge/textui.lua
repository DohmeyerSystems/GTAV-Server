-- ════════════════════════════════════════════════════════════════════════════
--  TEXT UI BRIDGE   (OPEN FILE — client)
--  TextUI.Show(text)  /  TextUI.Hide()
--  'auto': ox_lib if running, else qb-core's DrawText, else a native on-screen prompt
--  (drawn only while shown — idle cost zero). Config.textUI = 'custom' -> hooks below.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

TextUI = { shown = false, text = nil }

local nativeRunning = false

local function mode()
    local m = (Config and Config.textUI) or 'auto'
    if m ~= 'auto' then return m end
    if PILLBOX.hasOxLib() then return 'ox_lib' end
    if GetResourceState('qb-core') == 'started' then return 'qb' end
    return 'native'
end

-- The native renderer cuts one substring at 99 BYTES (non-Latin text counts double or
-- triple) — feed the text in chunks split on UTF-8 character boundaries.
local function addChunked(text)
    local i, n = 1, #text
    while i <= n do
        local j = math.min(i + 89, n)
        while j < n and j > i do
            local b = text:byte(j + 1)
            if b and b >= 0x80 and b < 0xC0 then j = j - 1 else break end
        end
        AddTextComponentSubstringPlayerName(text:sub(i, j))
        i = j + 1
    end
end

local function nativeLoop()
    if nativeRunning then return end
    nativeRunning = true
    CreateThread(function()
        while TextUI.shown and TextUI.text do
            BeginTextCommandDisplayText('CELL_EMAIL_BCON')
            addChunked(TextUI.text)
            SetTextFont(4)
            SetTextScale(0.38, 0.38)
            SetTextColour(255, 255, 255, 255)
            SetTextCentre(true)
            EndTextCommandDisplayText(0.5, 0.905)
            DrawRect(0.5, 0.921, 0.011 * (utf8.len(TextUI.text) or #TextUI.text) * 0.55 + 0.02, 0.042, 12, 10, 12, 170)
            Wait(0)
        end
        nativeRunning = false
    end)
end

function TextUI.Show(text)
    if TextUI.shown and TextUI.text == text then return end
    TextUI.text = text
    TextUI.shown = true
    local m = mode()
    if m == 'custom' and CustomShowUI then
        pcall(CustomShowUI, text)
    elseif m == 'ox_lib' then
        exports.ox_lib:showTextUI(text)
    elseif m == 'qb' then
        pcall(function() exports['qb-core']:DrawText(text, 'left') end)
    else
        nativeLoop()
    end
end

function TextUI.Hide()
    if not TextUI.shown then return end
    TextUI.shown = false
    TextUI.text = nil
    local m = mode()
    if m == 'custom' and CustomHideUI then
        pcall(CustomHideUI)
    elseif m == 'ox_lib' then
        exports.ox_lib:hideTextUI()
    elseif m == 'qb' then
        pcall(function() exports['qb-core']:HideText() end)
    end
end

-- ── CUSTOM TEXT UI HOOKS ──────────────────────────────────────────────────────
-- Used when Config.textUI = 'custom':
--   function CustomShowUI(text) exports['my_ui']:Show(text) end
--   function CustomHideUI()     exports['my_ui']:Hide() end
