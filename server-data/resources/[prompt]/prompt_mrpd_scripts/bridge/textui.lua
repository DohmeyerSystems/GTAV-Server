-- ════════════════════════════════════════════════════════════════════════════
--  TEXT UI BRIDGE   (OPEN FILE — client)
--  TextUI.Show(text, opts)  /  TextUI.Hide()
--  ox_lib is the default (it's required anyway). Config.textUI = 'custom' -> hooks.
-- ════════════════════════════════════════════════════════════════════════════

TextUI = { shown = false }

local function mode()
    local m = (Config and Config.textUI) or 'auto'
    if m ~= 'auto' then return m end
    return 'ox_lib'        -- ox_lib is a hard dependency, so always available
end

function TextUI.Show(text, opts)
    local m = mode()
    if m == 'custom' and CustomShowUI then
        CustomShowUI(text, opts)
    elseif m == 'qb' then
        exports['qb-core']:DrawText(text, opts and opts.position or 'left')
    else
        lib.showTextUI(text, opts)
    end
    TextUI.shown = true
end

function TextUI.Hide()
    local m = mode()
    if m == 'custom' and CustomHideUI then
        CustomHideUI()
    elseif m == 'qb' then
        exports['qb-core']:HideText()
    else
        lib.hideTextUI()
    end
    TextUI.shown = false
end

-- ── CUSTOM TEXT UI HOOKS ──────────────────────────────────────────────────────
-- Used when Config.textUI = 'custom':
--   function CustomShowUI(text, opts) exports['my_ui']:Show(text) end
--   function CustomHideUI()           exports['my_ui']:Hide() end
