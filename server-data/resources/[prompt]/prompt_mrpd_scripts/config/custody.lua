-- CUSTODY — mugshot, briefing room, briefing TV/whiteboard, memorial. (OPEN config)
-- debug + showcase are the GLOBAL flags (config.lua / Config.access); not redefined here.
Config.Custody = {}

-- Instructor / control access (briefing TV + briefing layout toggle).
-- Access = jobs + minGrade (PRIMARY) OR the ace (bypass) OR global showcase.
-- Jobs default to Config.access.jobs (the police departments) — set here only to override:
--   jobs = { 'police', 'lspd' }   (list)   or   job = 'police'   (single).
-- minGrade defaults to 0 (ANY officer instructs — works on every grade ladder). Raise it to
-- restrict to supervisors; the right number depends on the server's own police grade ladder.
Config.Custody.InstructorAccess = {
    minGrade = 0,                            -- 0 = any officer; raise per your grade ladder
    ace      = 'mrpd.briefing.instructor',   -- optional bypass (admins / standalone, no-framework)
}

-- DUI config for the mugshot display screen
Config.Custody.MugshotScreen = {
    url       = 'modules/custody/html/mugshot.html',
    width     = 512,
    height    = 512,
    txdName   = 'prompt_mrpd_mug_txd',
    texName   = 'prompt_mrpd_mug_tex',
    origTxd   = '',  -- fill after identifying screen prop texture
    origTex   = '',  -- fill after identifying screen prop texture
}

-- Camera position (where the scripted camera spawns)
-- Calibrate with /mugcam
Config.Custody.CameraPos     = vector3(466.3878, -993.2617, 29.6277)
Config.Custody.CameraHeading = 269.0
Config.Custody.CameraPitch   = -0.6
Config.Custody.CameraFov     = 40.0

-- Camera controls
Config.Custody.CamPanLimit   = 15.0   -- max degrees horizontal from center
Config.Custody.CamTiltLimit  = 10.0   -- max degrees vertical from center
Config.Custody.CamZoomMin    = 20.0
Config.Custody.CamZoomMax    = 70.0
Config.Custody.CamZoomStep   = 5.0
Config.Custody.CamSensitivity = 2.0

-- Suspect stand mark (where suspect should be placed)
-- Calibrate with /mugmark
Config.Custody.SuspectMark = vector3(0.0, 0.0, 0.0)

-- ══════════════════════════════════════════════════════════════════════
-- BRIEFING ROOM
-- ══════════════════════════════════════════════════════════════════════

Config.Custody.BriefingRoom = {
    interiorCoords = vector3(455.907745, -999.011841, 27.4721947),
    toggleCoords   = vector3(461.1028, -979.0048, 28.71919),
    zoneCenter     = vector3(463.68, -981.95, 28.64),
    zoneRadius     = 55.0,
    defaultMode    = 'classroom',
    entitySets = {
        classroom = 'briefingroomdesks',
        briefing  = 'briefingroomchairs',
    },
    stateKey = 'mrpd_briefing_mode',
}

-- ══════════════════════════════════════════════════════════════════════
-- BRIEFING TV / LAPTOP (Interactive screen)
-- ══════════════════════════════════════════════════════════════════════

Config.Custody.BriefingTV = {
    rooms = {
        room1 = {
            -- Smaller DUI zone (just covers the room itself)
            duiZone = {
                coords   = vector3(466.241, -981.516, 31.114),
                size     = vector3(14.7, 8.328, 6.0),
                rotation = 0.0,
            },

            -- Laptop config (DUI is 512×512; canvas inside is 16:9 via padding-bottom hack to match TV)
            laptop = {
                model      = `prompt_mrpd_p_cs_laptop_02`,
                origTxd    = 'prompt_mrpd_p_cs_laptop_02',
                origTex    = 'script_rt_briefingscreen_laptop',
                width      = 512,
                height     = 512,
                txdName    = 'mrpd_brief_laptop_room1_txd',
                texName    = 'mrpd_brief_laptop_room1_tex',
                -- Camera for control mode (from /briefcam)
                cam = {
                    pos     = vector3(460.3593, -981.9353, 29.3302),
                    heading = -89.270,
                    pitch   = -18.724,
                    fov     = 30.0,
                },
                -- 3D screen corners (from /briefcam)
                corners = {
                    tl = vector3(460.8258, -981.7513, 29.2946),
                    tr = vector3(460.8260, -982.1257, 29.2939),
                    bl = vector3(460.7823, -981.7509, 29.0520),
                },
            },

            -- TV config (16:9 landscape display)
            tv = {
                origTxd = 'prompt_mrpd_briefscreen',
                origTex = 'script_rt_briefingscreen_tv',
                width   = 1024,
                height  = 576,
                txdName = 'mrpd_brief_tv_room1_txd',
                texName = 'mrpd_brief_tv_room1_tex',
            },
        },
    },

    -- URL whitelist — Discord CDN only (YouTube/Twitch blocked by DUI CEF context)
    allowedUrlPatterns = {
        '^https?://cdn%.discordapp%.com/',
        '^https?://media%.discordapp%.net/',
        '^https?://images%-ext%-%d+%.discordapp%.net/',
    },

    -- Whiteboard limits (anti-spam)
    maxObjects       = 200,
    maxStrokePoints  = 500,
    maxTextLength    = 200,
    maxUrlLength     = 500,
}

-- ══════════════════════════════════════════════════════════════════════
-- MEMORIAL ROOM — Pay Respect
-- ══════════════════════════════════════════════════════════════════════
-- Corners (from in-game): (429.955,-977.492,29.115), (431.741,-977.583,29.115),
-- (431.751,-972.990,29.115), (429.838,-973.007,29.327)

Config.Custody.Memorial = {
    zoneCenter   = vector3(430.82, -975.27, 28.17),
    zoneSize     = vector3(2.0, 4.6, 2.0),
    zoneRotation = 0.0,
    promptText   = '[F] Pay Respect',
    anim = {
        dict = 'mp_player_int_uppersalute',
        name = 'mp_player_int_salute',
    },
}
