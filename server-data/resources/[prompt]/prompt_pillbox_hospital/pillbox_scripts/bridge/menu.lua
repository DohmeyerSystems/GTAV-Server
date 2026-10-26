-- ════════════════════════════════════════════════════════════════════════════
--  MENU BRIDGE   (OPEN FILE — client)
--  Menu.open(id, title, options)
--    options = { { title, icon?, disabled?, onSelect? }, … }   (ox_lib context-menu shape)
--  'auto': ox_lib's context menu if running. Without ox_lib: CustomMenu if you define it.
--  (A built-in fallback panel is pending design approval.)
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

Menu = {}

local warned = false

local function mode()
    local m = (Config and Config.menu) or 'auto'
    if m ~= 'auto' then return m end
    return PILLBOX.hasOxLib() and 'ox_lib' or 'custom'
end

function Menu.open(id, title, options)
    if mode() == 'ox_lib' then
        exports.ox_lib:registerContext({ id = id, title = title, options = options })
        exports.ox_lib:showContext(id)
        return true
    end
    if CustomMenu then
        local ok, err = pcall(CustomMenu, id, title, options)
        if not ok then PILLBOX.error('menu', 'CustomMenu: %s', tostring(err)) end
        return ok
    end
    if not warned then
        warned = true
        PILLBOX.error('menu', 'no menu available: start ox_lib or define CustomMenu in bridge/menu.lua')
    end
    return false
end

-- ── CUSTOM MENU HOOK ──────────────────────────────────────────────────────────
-- Used when ox_lib is not running (or Config.menu = 'custom'):
--   function CustomMenu(id, title, options) exports.my_menu:Open(title, options) end
