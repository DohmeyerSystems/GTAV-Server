-- ════════════════════════════════════════════════════════════════════════════
--  TEXT UI BRIDGE (OPEN, client). Native backend draws only WHILE shown —
--  the draw thread dies with Hide(), so idle cost stays zero.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

TextUI = { shown = false, text = nil }

local mode
local function resolve()
    if mode then return mode end
    local m = Config.textUI or 'auto'
    if m ~= 'auto' then mode = m return mode end
    mode = GetResourceState('qb-core') == 'started' and 'qb' or 'native'
    return mode
end

-- The native renderer truncates a single substring at 99 BYTES (unicode counts
-- double/triple) — long control strings lost their tail. CELL_EMAIL_BCON takes
-- up to 10 substrings, so feed the text in chunks split on UTF-8 boundaries.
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
    CreateThread(function()
        while TextUI.shown do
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
    end)
end

function TextUI.Show(text)
    if TextUI.shown and TextUI.text == text then return end
    local m = resolve()
    TextUI.text = text
    if m == 'custom' and CustomShowUI then
        pcall(CustomShowUI, text)
        TextUI.shown = true
        return
    elseif m == 'qb' then
        local ok = pcall(function() exports['qb-core']:DrawText(text, 'left') end)
        if ok then TextUI.shown = true return end
    end
    local wasShown = TextUI.shown
    TextUI.shown = true
    if not wasShown then nativeLoop() end
end

function TextUI.Hide()
    if not TextUI.shown then return end
    TextUI.shown = false
    TextUI.text = nil
    local m = resolve()
    if m == 'custom' and CustomHideUI then pcall(CustomHideUI) return end
    if m == 'qb' then pcall(function() exports['qb-core']:HideText() end) end
end

-- function CustomShowUI(text) end
-- function CustomHideUI() end
