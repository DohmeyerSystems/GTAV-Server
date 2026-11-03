--──────────────────────────────────────────────────────────────────────────────
--  qs-mlocreator · Quasar Store
--
--  Everything is set up in game: open the studio (/mlocreator) and press the gear in
--  the header. Camera, gizmo, the MLO creator, the MLO editor, the ymap tool, the
--  occlusion tool, the collision viewer and cutter, the map resources, the build and
--  the language all live there, each field with its own explanation, and every change
--  is saved in the database — so updating the resource never wipes your tuning.
--
--  This file only holds what must be known BEFORE the server can read that database.
--  The prop catalogue stays a file: see config/catalog.lua.
--
--  Documentation: https://docs.quasar-store.com/
--──────────────────────────────────────────────────────────────────────────────

Config = {}

-- The language the resource starts on, until the database answers with the one that was
-- chosen in game. Files live in locales/* and you can add your own.
Config.Locale = 'en'

--──────────────────────────────────────────────────────────────────────────────
-- Framework. Add your own name on the left if you renamed the resource; adapters
-- live in custom/<framework>/client.lua and custom/<framework>/server.lua.
--──────────────────────────────────────────────────────────────────────────────
local frameworks = {
    ['es_extended'] = 'esx',
    ['qb-core']     = 'qb',
    ['qbx_core']    = 'qb',
}

Config.Framework = DependencyCheck(frameworks) or 'standalone'
Config.QBX       = GetResourceState('qbx_core') == 'started'

--──────────────────────────────────────────────────────────────────────────────
-- Appearance script (first running match wins). Used to restore the ped after a
-- slot build; the name is only reported, there is nothing to wire up.
--──────────────────────────────────────────────────────────────────────────────
local appearances = {
    ['qs-appearance']       = 'qs-appearance',
    ['illenium-appearance'] = 'illenium-appearance',
    ['fivem-appearance']    = 'fivem-appearance',
    ['esx_skin']            = 'esx_skin',
    ['qb-clothing']         = 'qb-clothing',
    ['qb-clothes']          = 'qb-clothes',
}

Config.Appearance = DependencyCheck(appearances) or 'standalone'

--──────────────────────────────────────────────────────────────────────────────
-- Keys. Every tool's keys have a default (listed in shared/keymap.lua, ACTIONS) and each
-- player can rebind their own in the studio: the keyboard button in the header. What you set
-- here replaces the default for everyone who has not rebound that action themselves.
--
-- The name on the left is '<group>.<action>' from shared/keymap.lua. The key on the right is
-- the key's code as a browser names it: 'KeyG', 'Digit4', 'F5', 'ArrowUp', 'PageDown',
-- 'Delete', 'BracketLeft'... (KEYS in the same file), optionally behind 'Ctrl+' or 'Shift+'.
-- Escape and Alt cannot be used (the pause menu and the studio's cursor key), and an action the
-- game reads in the world needs a key the game can see (KEYS rows with a `control`). A line
-- that breaks a rule is skipped with a warning in the console, and the default stays.
--
--   Config.Keys = {
--       ['editor.fly']          = 'KeyV',       -- MLO Editor: free camera on V instead of F
--       ['camera.up']           = 'Space',      -- every free camera climbs on Space
--       ['cutter_edit.isolate'] = 'KeyI',       -- refused: the game cannot read I
--       ['architect.save']      = 'Ctrl+KeyS',
--   }
--──────────────────────────────────────────────────────────────────────────────
Config.Keys = {
}
