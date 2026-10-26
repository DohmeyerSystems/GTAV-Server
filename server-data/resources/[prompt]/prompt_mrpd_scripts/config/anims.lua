-- ANIMS — 49 job-gated animated props. Interaction routed through the Target bridge;
-- access via the framework bridge + per-spot jobs (falls back to DefaultJobs). Labels localized.

-- Per-spot flags (all optional):
--   enabled = false   -> hides + blocks the spot entirely (no target option, reserve denied).
--   jobs = { ... }    -> job allowlist; {} falls back to Config.Anims.DefaultJobs (cops).
--   jobs = 'all'      -> open to EVERY player (inmate-facing spots, e.g. the mugshot cart).
-- Per-spot/global custom logic (guards, on-use side effects) lives in hooks/hooks_*.lua,
-- keyed by the spot `id` below. See those files for the canUse/onStart/onEnd API.
Config.Anims = {}
Config.Anims.DefaultJobs = { 'police', 'lspd', 'bcso' }
Config.Anims.ZoneRadius = 45.0
Config.Anims.PropSearchRadius = 0.3
Config.Anims.BlendSpeed = 2.5   -- ped anim blend in/out rate between phases (~1/seconds, so 2.5 ≈ 400ms). Higher = snappier, lower = softer.

-- Carried items: a prop pinned to the hand + an upper-body hold loop, walkable. A `singleShot` spot
-- hands one over via `carriedItem` after its anim finishes (the vend machine -> coffee). Data-driven so
-- the same subsystem serves future items (donut, …). Values validated in the anim lab; no offset needed
-- (bone 28422 seats the cup correctly at 0,0,0). prop_fib_coffee + the drinking dicts are base-game.
Config.Anims.CarriedItems = {
    coffee = {
        label    = 'Coffee',
        model    = 'prop_fib_coffee',
        bone     = 28422,                                       -- BONETAG_R_PH_HAND; via GetPedBoneIndex
        holdDict = 'amb@world_human_drinking@coffee@male@base',
        holdClip = 'base',
        sipDict  = 'amb@world_human_drinking@coffee@male@idle_a',
        sipClips = { 'idle_a', 'idle_b', 'idle_c' },
    },
}

Config.Anims.Spots = {
    -- =====================================================================
    -- ARMORY GUN LOCKERS (2)
    -- =====================================================================
    {
        id         = 'armory_gunlocker_1',
        label      = 'Gun Locker',
        model      = 'prompt_mrpd_armorygunlocker',
        animModel  = 'prompt_mrpd_armorygunlocker_anim',
        animOffset = vec3(-0.1657, 0.0050, -1.1506),
        coords     = vec4(462.0558, -1011.4459, 29.2722, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_armorygunlocker_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'armorygunlocker_ped',                   flag = 1 },
        offset     = vec3(1.1, -0.05, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'armory_gunlocker_2',
        label      = 'Gun Locker',
        model      = 'prompt_mrpd_armorygunlocker',
        animModel  = 'prompt_mrpd_armorygunlocker_anim',
        animOffset = vec3(-0.1657, 0.0050, -1.1506),
        coords     = vec4(462.0558, -1009.8518, 29.2722, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_armorygunlocker_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'armorygunlocker_ped',                   flag = 1 },
        offset     = vec3(1.1, -0.05, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },

    -- =====================================================================
    -- CHANGE LOCKER DOORS (10)
    -- =====================================================================
    {
        id         = 'changelocker_door_1',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(457.5114, -1012.6920, 28.1035, 0.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_2',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(455.8355, -1012.6920, 28.1035, 0.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_3',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(456.6720, -1012.6920, 28.1035, 0.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_4',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(461.0692, -1010.1732, 28.1036, 90.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_5',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(456.2521, -1012.6920, 28.1035, 0.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_6',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(461.0692, -1009.7560, 28.1036, 90.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_7',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(457.0907, -1012.6920, 28.1035, 0.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_8',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(461.0692, -1011.4285, 28.1036, 90.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_9',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(461.0692, -1011.0130, 28.1036, 90.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'changelocker_door_10',
        label      = 'Change Locker',
        model      = 'prompt_mrpd_changelocker1_door',
        animModel  = 'prompt_mrpd_changelocker1_anim',
        coords     = vec4(461.0692, -1010.5925, 28.1036, 90.0),
        openPropAnim  = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker1_animation', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped',  name = 'changelocker1_ped',                   flag = 1 },
        propAnim      = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker2_animation', flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped',  name = 'changelocker2_ped',                   flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_changelocker3_animation', flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped',  name = 'changelocker3_ped',                   flag = 1 },
        offset     = vec3(0.0, 0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },

    -- =====================================================================
    -- EVIDENCE LOCKER (1)
    -- =====================================================================
    {
        id         = 'evdlocker_1',
        label      = 'Evidence Locker',
        model      = 'prompt_mrpd_evdlocker',
        animModel  = 'prompt_mrpd_evdlocker_anim',
        animOffset = vec3(0.0056, -0.0015, -0.9456),
        coords     = vec4(443.4107, -1029.3569, 23.7802, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdlocker_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evd_locker_ped',                  flag = 1 },
        offset     = vec3(1.4, 0.8, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },

    -- =====================================================================
    -- EVIDENCE PLAN TABLE (1)
    -- =====================================================================
    {
        id         = 'evdplantable_1',
        label      = 'Evidence Plan Table',
        model      = 'prompt_mrpd_evdplantable',
        animModel  = 'prompt_mrpd_evdplantable_anim',
        animOffset = vec3(-0.0057, 0.0388, -0.6187),
        coords     = vec4(443.3067, -1027.6357, 23.4682, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdplantable_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdplantable_ship2_ped',             flag = 1 },
        offset     = vec3(0.0, 1.05, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },

    -- =====================================================================
    -- EVIDENCE SHELF 2 (10)
    -- =====================================================================
    {
        id         = 'evdshelf2_1',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(467.5202, -985.2725, 29.1983, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_2',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(463.7298, -1019.9949, 23.4615, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_3',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(451.1874, -971.1882, 29.2015, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_4',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(462.0188, -1013.9040, 23.4643, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_5',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(441.4857, -1025.7148, 23.9352, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_6',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(438.6888, -1017.4749, 23.9352, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_7',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(460.4079, -982.7998, 40.0030, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_8',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(443.3087, -1025.0508, 23.9352, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_9',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(445.1298, -1022.1868, 23.9352, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf2_10',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf2',
        animModel  = 'prompt_mrpd_evdshelf2_anim',
        animOffset = vec3(0.0010, -0.0029, -1.0944),
        animHeadingOffset = 90.0,
        coords     = vec4(448.0078, -1022.9869, 23.9352, 90.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf2_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf2_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.6, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },

    -- =====================================================================
    -- EVIDENCE SHELF 4 (12)
    -- =====================================================================
    {
        id         = 'evdshelf4_1',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(462.0278, -1011.8557, 23.4599, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_2',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(456.8935, -971.2396, 29.2046, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_3',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(457.9385, -968.7301, 36.9153, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_4',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(458.9040, -974.3582, 36.9153, 90.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_5',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(443.3067, -1022.1859, 23.9308, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_6',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(458.4954, -978.4522, 39.9972, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_7',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(449.5887, -979.3038, 39.9972, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_8',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(438.6888, -1019.3148, 23.9328, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_9',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(438.6888, -1026.6509, 23.9328, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_10',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(462.3163, -982.7929, 39.9972, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_11',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(448.0067, -1024.8127, 23.9328, 90.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf4_12',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf4',
        animModel  = 'prompt_mrpd_evdshelf4_anim',
        animOffset = vec3(-0.0006, 0.0006, -1.0957),
        animHeadingOffset = 90.0,
        coords     = vec4(445.1307, -1022.8608, 23.9308, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf4_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf4_ped',                   flag = 1 },
        offset     = vec3(0.9, -0.04, 0.98),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },

    -- =====================================================================
    -- EVIDENCE SHELF 5 (4)
    -- =====================================================================
    {
        id         = 'evdshelf5_1',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf5',
        animModel  = 'prompt_mrpd_evdshelf5_anim',
        animOffset = vec3(-0.0004, 0.0051, -1.1034),
        animHeadingOffset = 180.0,
        coords     = vec4(443.3077, -1022.8608, 23.9377, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf5_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf5_ped',                   flag = 1 },
        offset     = vec3(-0.02, -0.81, 1.0),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf5_2',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf5',
        animModel  = 'prompt_mrpd_evdshelf5_anim',
        animOffset = vec3(-0.0004, 0.0051, -1.1034),
        animHeadingOffset = 180.0,
        coords     = vec4(438.6877, -1022.9808, 23.9332, 270.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf5_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf5_ped',                   flag = 1 },
        offset     = vec3(-0.02, -0.81, 1.0),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf5_3',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf5',
        animModel  = 'prompt_mrpd_evdshelf5_anim',
        animOffset = vec3(-0.0004, 0.0051, -1.1034),
        animHeadingOffset = 180.0,
        coords     = vec4(448.0097, -1017.5068, 23.9374, 90.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf5_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf5_ped',                   flag = 1 },
        offset     = vec3(-0.02, -0.81, 1.0),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'evdshelf5_4',
        label      = 'Evidence Shelf',
        model      = 'prompt_mrpd_evdshelf5',
        animModel  = 'prompt_mrpd_evdshelf5_anim',
        animOffset = vec3(-0.0004, 0.0051, -1.1034),
        animHeadingOffset = 180.0,
        coords     = vec4(445.1397, -1025.7148, 23.9332, 180.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_evdshelf5_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'evdshelf5_ped',                   flag = 1 },
        offset     = vec3(-0.02, -0.81, 1.0),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },

    -- =====================================================================
    -- TECH BODY CAM SHELF (2)
    -- =====================================================================
    {
        id         = 'techbodycshelf_1',
        label      = 'Body Cam Shelf',
        model      = 'prompt_mrpd_techbodycshelf',
        animModel  = 'prompt_mrpd_techbodycshelf_anim',
        animOffset = vec3(0.0, 0.0, -0.8441),
        coords     = vec4(467.9397, -990.2418, 28.9482, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_techbodycshelf_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'techbodyshelf_ped',                    flag = 1 },
        offset     = vec3(0.0, 0.72, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },
    {
        id         = 'techbodycshelf_2',
        label      = 'Body Cam Shelf',
        model      = 'prompt_mrpd_techbodycshelf',
        animModel  = 'prompt_mrpd_techbodycshelf_anim',
        animOffset = vec3(0.0, 0.0, -0.8441),
        coords     = vec4(466.3947, -990.2418, 28.9482, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_techbodycshelf_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'techbodyshelf_ped',                    flag = 1 },
        offset     = vec3(0.0, 0.72, 1.0),
        rotation   = vec3(0.0, 0.0, 180.0),
        jobs       = {},
    },

    -- =====================================================================
    -- TECH DESK (1)
    -- =====================================================================
    {
        id         = 'techdesk_1',
        label      = 'Tech Desk',
        model      = 'prompt_mrpd_techdesk',
        animModel  = 'prompt_mrpd_techdesk_anim',
        animOffset = vec3(-0.0954, -0.0695, -1.1337),
        coords     = vec4(464.3607, -988.0618, 29.2412, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_techdesk_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'techdesk_ped',                   flag = 1 },
        offset     = vec3(0.77, -0.51, 1.0),
        rotation   = vec3(0.0, 0.0, 90.0),
        jobs       = {},
    },

    -- =====================================================================
    -- FOOT DRONE WALL (1) — note: typo "promtp" matches MLO
    -- =====================================================================
    {
        id         = 'footdronewall_1',
        label      = 'Drone Wall',
        model      = 'promtp_mrpd_footdronewall',
        animModel  = 'prompt_mrpd_footdronewall_anim',
        animOffset = vec3(0.0, 0.0846, -1.5784),
        coords     = vec4(467.8611, -985.8266, 29.6612, 0.0),
        propAnim   = { dict = 'prompt@mrpd@prop', name = 'prompt_mrpd_footdronewall_animation', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped',  name = 'footdronewall_ped',                   flag = 1 },
        offset     = vec3(0.0, -0.7, 1.0),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },

    -- =====================================================================
    -- LISTENING CHAIRS (4) — mrpd2 pack. Static MLO prop <-> animatable twin.
    -- left  = prompt_mrpd_listeninganimprop2 -> prompt_listening_chair_left
    -- right = prompt_mrpd_listeninganimprop1 -> prompt_listening_chair_right
    -- enter/loop/exit map to open/loop/close. Attach offsets from the anim-lab tuning.
    -- =====================================================================
    {
        id         = 'listening_chair_left_1',
        label      = 'Sit',
        model      = 'prompt_mrpd_listeninganimprop2',
        animModel  = 'prompt_listening_chair_left',
        animOffsetLocal   = true,                          -- offset is in the prop's local frame (rotated by heading)
        animOffset        = vec3(-0.1149, 0.1714, -0.5087), -- measured in Blender (Kabsch) vs the static origin
        animHeadingOffset = -160.769,                       -- baked Z-rotation; flip sign in-game if mirrored
        coords     = vec4(463.4608, -1002.2299, 28.6242, 250.5569),
        openPropAnim  = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_enter', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_enter',        flag = 1 },
        propAnim      = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_loop',  flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_loop',         flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_exit',  flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_exit',         flag = 1 },
        offset     = vec3(0.050, -0.700, 0.990),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'listening_chair_left_2',
        label      = 'Sit',
        model      = 'prompt_mrpd_listeninganimprop2',
        animModel  = 'prompt_listening_chair_left',
        animOffsetLocal   = true,                          -- offset is in the prop's local frame (rotated by heading)
        animOffset        = vec3(-0.1149, 0.1714, -0.5087), -- measured in Blender (Kabsch) vs the static origin
        animHeadingOffset = -160.769,                       -- baked Z-rotation; flip sign in-game if mirrored
        coords     = vec4(455.5013, -1002.2299, 28.6242, 250.5569),
        openPropAnim  = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_enter', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_enter',        flag = 1 },
        propAnim      = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_loop',  flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_loop',         flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_left_exit',  flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_left_exit',         flag = 1 },
        offset     = vec3(0.050, -0.700, 0.990),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'listening_chair_right_1',
        label      = 'Sit',
        model      = 'prompt_mrpd_listeninganimprop1',
        animModel  = 'prompt_listening_chair_right',
        animOffsetLocal   = true,                           -- offset is in the prop's local frame (rotated by heading)
        animOffset        = vec3(-0.0012, 0.2341, -0.5850), -- measured in Blender (Kabsch) vs the static origin
        animHeadingOffset = 168.561,                        -- baked Z-rotation; flip sign in-game if mirrored
        coords     = vec4(463.4528, -1001.0579, 28.7002, 281.2190),
        openPropAnim  = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_enter', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_enter',        flag = 1 },
        propAnim      = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_loop',  flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_loop',         flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_exit',  flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_exit',         flag = 1 },
        offset     = vec3(-0.090, -0.660, 0.989),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'listening_chair_right_2',
        label      = 'Sit',
        model      = 'prompt_mrpd_listeninganimprop1',
        animModel  = 'prompt_listening_chair_right',
        animOffsetLocal   = true,                           -- offset is in the prop's local frame (rotated by heading)
        animOffset        = vec3(-0.0012, 0.2341, -0.5850), -- measured in Blender (Kabsch) vs the static origin
        animHeadingOffset = 168.561,                        -- baked Z-rotation; flip sign in-game if mirrored
        coords     = vec4(455.4933, -1001.0579, 28.7002, 281.2190),
        openPropAnim  = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_enter', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_enter',        flag = 1 },
        propAnim      = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_loop',  flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_loop',         flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd2',     name = 'prompt@listening_chair_right_exit',  flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped2', name = 'listening_chair_right_exit',         flag = 1 },
        offset     = vec3(-0.090, -0.660, 0.989),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },

    -- =====================================================================
    -- WEAPON CLEANING TABLES (4) — mrpd2 pack. Loop-only (no open/close).
    -- d1n_mrpd_garage_large_cleaning_weapons_table_equip_01 -> prompt_weapon_cleaning
    -- Anim offset measured in Blender (Kabsch): ~1.04m Z drop; heading already aligned (no 180 needed).
    -- =====================================================================
    {
        id         = 'weapon_cleaning_1',
        label      = 'Clean Weapon',
        model      = 'd1n_mrpd_garage_large_cleaning_weapons_table_equip_01',
        animModel  = 'prompt_weapon_cleaning',
        animOffsetLocal = true,                          -- offset in prop local frame
        animOffset      = vec3(0.0306, 0.0011, -1.0378), -- measured in Blender (Kabsch); heading already aligned
        coords     = vec4(428.7816, -988.9447, 23.3822, 180.0),
        propAnim   = { dict = 'prompt@mrpd2',     name = 'prompt@weapon_cleaning', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped2', name = 'weapon_cleaning',        flag = 1 },
        offset     = vec3(-0.010, -1.165, 1.000),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'weapon_cleaning_2',
        label      = 'Clean Weapon',
        model      = 'd1n_mrpd_garage_large_cleaning_weapons_table_equip_01',
        animModel  = 'prompt_weapon_cleaning',
        animOffsetLocal = true,                          -- offset in prop local frame
        animOffset      = vec3(0.0306, 0.0011, -1.0378), -- measured in Blender (Kabsch); heading already aligned
        coords     = vec4(426.1322, -988.9447, 23.3822, 180.0),
        propAnim   = { dict = 'prompt@mrpd2',     name = 'prompt@weapon_cleaning', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped2', name = 'weapon_cleaning',        flag = 1 },
        offset     = vec3(-0.010, -1.165, 1.000),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'weapon_cleaning_3',
        label      = 'Clean Weapon',
        model      = 'd1n_mrpd_garage_large_cleaning_weapons_table_equip_01',
        animModel  = 'prompt_weapon_cleaning',
        animOffsetLocal = true,                          -- offset in prop local frame
        animOffset      = vec3(0.0306, 0.0011, -1.0378), -- measured in Blender (Kabsch); heading already aligned
        coords     = vec4(424.2604, -986.6912, 23.3822, 90.0),
        propAnim   = { dict = 'prompt@mrpd2',     name = 'prompt@weapon_cleaning', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped2', name = 'weapon_cleaning',        flag = 1 },
        offset     = vec3(-0.010, -1.165, 1.000),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },
    {
        id         = 'weapon_cleaning_4',
        label      = 'Clean Weapon',
        model      = 'd1n_mrpd_garage_large_cleaning_weapons_table_equip_01',
        animModel  = 'prompt_weapon_cleaning',
        animOffsetLocal = true,                          -- offset in prop local frame
        animOffset      = vec3(0.0306, 0.0011, -1.0378), -- measured in Blender (Kabsch); heading already aligned
        coords     = vec4(424.2604, -984.0315, 23.3822, 90.0),
        propAnim   = { dict = 'prompt@mrpd2',     name = 'prompt@weapon_cleaning', flag = 1 },
        pedAnim    = { dict = 'prompt@mrpd@ped2', name = 'weapon_cleaning',        flag = 1 },
        offset     = vec3(-0.010, -1.165, 1.000),
        rotation   = vec3(0.0, 0.0, 0.0),
        jobs       = {},
    },

    -- =====================================================================
    -- VEND COFFEE (6) — mrpd2 pack. singleShot: plays the vend anim ONCE, then the machine
    -- hands the player a coffee (carriedItem='coffee'); walk/sip/X-drop handled by carry.lua.
    -- prop_vend_coffe_01 -> prompt_vend_coffee. Mesh aligns ~1:1 (Kabsch ~0 offset, heading ~0)
    -- so no animOffset. Ped attach (offset/rotation) from the lab tuning.
    -- =====================================================================
    {
        id          = 'vend_coffee_1',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(447.4552, -1004.2798, 28.1095, 0.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },
    {
        id          = 'vend_coffee_2',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(440.0908, -1001.6830, 28.1095, 90.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },
    {
        id          = 'vend_coffee_3',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(461.7568, -976.9118, 28.1095, 180.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },
    {
        id          = 'vend_coffee_4',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(456.6455, -973.3939, 28.1095, 0.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },
    {
        id          = 'vend_coffee_5',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(434.9775, -986.2986, 28.5134, 0.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },
    {
        id          = 'vend_coffee_6',
        label       = 'Get Coffee',
        model       = 'prop_vend_coffe_01',
        animModel   = 'prompt_vend_coffee',
        singleShot  = true,
        carriedItem = 'coffee',
        coords      = vec4(426.6965, -995.8282, 28.5134, 90.0),
        propAnim    = { dict = 'prompt@mrpd2',     name = 'prompt@vend_coffee', flag = 0 },
        pedAnim     = { dict = 'prompt@mrpd@ped2', name = 'vend_coffee_ped',    flag = 0 },
        offset      = vec3(0.0, -0.84, 1.0),
        rotation    = vec3(0.0, 0.0, 0.0),
        jobs        = {},
    },

    -- ── MUG CART (root-motion) — mrpd2 pack ──────────────────────────────────────
    -- One static cart in the MLO. Standard flow since the ped2 round-4 pack: the clips are authored
    -- IN-PLACE (root motion removed), so the ped is freeze-pinned at offset like every other spot and
    -- the cart plays its own synced clips (enter/idle/exit phase-locked to the ped). The cart itself is
    -- shelf-style — spawned anim twin + CreateModelHide. animOffset measured in Blender (Kabsch,
    -- 0.14mm). offset/rotation = where the player stands → TUNE in-game.
    {
        id         = 'mugcart_1',
        label      = 'Use Cart',
        model      = 'prompt_mrpd_mugcart',   -- static, in the MLO
        animModel  = 'prompt_mugcart',        -- spawned anim twin
        animOffsetLocal   = true,
        animOffset        = vec3(-0.0079, 0.0017, -0.4105),
        animHeadingOffset = 100.224,
        coords     = vec4(468.8115, -995.4656, 28.5347, 169.9035),
        openPropAnim  = { dict = 'prompt@mrpd2',     name = 'prompt@mugcart_enter', flag = 1 },
        openPedAnim   = { dict = 'prompt@mrpd@ped2', name = 'mugcart_enter',         flag = 1 },
        propAnim      = { dict = 'prompt@mrpd2',     name = 'prompt@mugcart_idle',  flag = 1 },
        pedAnim       = { dict = 'prompt@mrpd@ped2', name = 'mugcart_loop',          flag = 1 },
        closePropAnim = { dict = 'prompt@mrpd2',     name = 'prompt@mugcart_exit',  flag = 1 },
        closePedAnim  = { dict = 'prompt@mrpd@ped2', name = 'mugcart_exit',          flag = 1 },
        -- Nameplate: the twin's script_rt_mugplate face shows the doer's display
        -- name (framework char name / standalone fallback), synced to everyone
        -- via the phase relay. rt = the rendertarget name (script_rt_ prefix
        -- stripped). Cleared automatically on exit / X / disconnect.
        nameplate = { rt = 'mugplate' },
        -- Scripted mugshot camera (doer only, world-space): eases from the gameplay
        -- cam over the ENTER clip, holds through the idle, eases back over EXIT.
        -- rot = pitch/roll/yaw; fov optional (default 50.0). TUNE in-game.
        camera = {
            pos = vec3(466.873, -993.379, 29.427),
            rot = vec3(0.0, 0.0, 269.937),
        },
        offset     = vec3(-0.03, -0.67, 1.0),  -- player stands vs cart — orbited 180° around the prop.
                                               -- z=1.0 = standing ped-ORIGIN height (freeze-pin places the
                                               -- ped origin; the old root-motion path ground-snapped instead)
        rotation   = vec3(0.0, 0.0, 0.0),      -- facing — the 180° orbit folds the prior 180 → 0
        -- the mugshot is an INMATE action: 'all' opens it to every player ({}
        -- would fall back to the cop DefaultJobs and lock the inmates out).
        -- Gate it to your custody flow via the 'mugcart_1' canUse hook if needed.
        jobs       = 'all',
    },

    -- =====================================================================
    -- DUO SPOTS (interrogation) — one entry per chair (in-game collected coords).
    -- coords.w (heading) is a FALLBACK only: the real heading is resolved live
    -- from the placed chair entity at scene start (static map geometry — every
    -- client reads the same value).
    -- =====================================================================
    {
        id         = 'intertable_1',
        label      = 'Interrogate',
        duo        = 'intertable',                  -- key into Config.Anims.Duo.Scenes
        model      = 'apa_mp_h_din_chair_12',
        animModel  = 'prompt_intertable',
        animOffsetLocal   = true,
        animOffset        = vec3(-0.0084, -0.574, -0.0038),
        animHeadingOffset = -0.33,
        coords     = vec4(459.7448, -1002.0584, 28.1277, 0.0),
        offset     = vec3(1.250, 1.200, 1.000),     -- ment (lead) seat vs the twin — STANDARD field
        rotation   = vec3(0.0, 0.0, 100.0),         -- ment facing — STANDARD field
        jobs       = {},
    },
    {
        id         = 'intertable_2',
        label      = 'Interrogate',
        duo        = 'intertable',
        model      = 'apa_mp_h_din_chair_12',
        animModel  = 'prompt_intertable',
        animOffsetLocal   = true,
        animOffset        = vec3(-0.0084, -0.574, -0.0038),
        animHeadingOffset = -0.33,
        coords     = vec4(459.7134, -1001.1321, 28.1277, 0.0),
        offset     = vec3(1.250, 1.200, 1.000),
        rotation   = vec3(0.0, 0.0, 100.0),
        jobs       = {},
    },
    {
        id         = 'intertable_3',
        label      = 'Interrogate',
        duo        = 'intertable',
        model      = 'apa_mp_h_din_chair_12',
        animModel  = 'prompt_intertable',
        animOffsetLocal   = true,
        animOffset        = vec3(-0.0084, -0.574, -0.0038),
        animHeadingOffset = -0.33,
        coords     = vec4(451.8633, -1002.1295, 28.1277, 0.0),
        offset     = vec3(1.250, 1.200, 1.000),
        rotation   = vec3(0.0, 0.0, 100.0),
        jobs       = {},
    },
    {
        id         = 'intertable_4',
        label      = 'Interrogate',
        duo        = 'intertable',
        model      = 'apa_mp_h_din_chair_12',
        animModel  = 'prompt_intertable',
        animOffsetLocal   = true,
        animOffset        = vec3(-0.0084, -0.574, -0.0038),
        animHeadingOffset = -0.33,
        coords     = vec4(451.8638, -1001.1318, 28.1277, 0.0),
        offset     = vec3(1.250, 1.200, 1.000),
        rotation   = vec3(0.0, 0.0, 100.0),
        jobs       = {},
    },
    -- PRISON BENCHES (park scene) — user-collected coords; heading resolves LIVE
    -- off the placed bench (coords.w = probe-miss fallback only).
    -- offset/rotation = the COP's stand-point vs the bench (STANDARD fields);
    -- the zek's stand-point is the scene's zekAnchor. Both TUNE via config passes.
    {
        id          = 'prison_bench_1',
        label       = 'Seat inmate',
        pickupLabel = 'Pick up inmate',
        duo         = 'prison_bench',
        model       = 'prompt_mrpd_custbench',
        coords      = vec4(463.9348, -995.1594, 28.3712, 0.0),
        offset      = vec3(1.330, 0.650, 0.760),  -- = zekAnchor: the pair is authored
        rotation    = vec3(0.0, 0.0, 90.0),       --   from ONE shared origin (like intertable)
        jobs        = {},
    },
    {
        id          = 'prison_bench_2',
        label       = 'Seat inmate',
        pickupLabel = 'Pick up inmate',
        duo         = 'prison_bench',
        model       = 'prompt_mrpd_custbench',
        coords      = vec4(463.9348, -993.3005, 28.3712, 0.0),
        offset      = vec3(1.330, 0.650, 0.760),  -- = zekAnchor: the pair is authored
        rotation    = vec3(0.0, 0.0, 90.0),       --   from ONE shared origin (like intertable)
        jobs        = {},
    },
}

-- Build lookup by id
Config.Anims.SpotById = {}
for i, spot in ipairs(Config.Anims.Spots) do
    Config.Anims.SpotById[spot.id] = spot
end

-- =====================================================================
-- DUO SCENES — cop-led two-player synchronized interactions (interrogation).
-- Mechanism (validated in prompt_anim_lab): local anim twin over a model-hidden
-- static, freeze-pinned seats, GetNetworkTime() rendezvous, each client drives
-- both peds locally. Lead = 'ment' (cop), partner = 'zek' (compliant).
-- A duo PLACEMENT is a normal Config.Anims.Spots entry with `duo = '<sceneId>'`
-- (see the commented template at the end of the Spots list): the spot's standard
-- model/animModel/animOffset*/coords/offset/rotation fields place the twin and
-- the ment (lead) seat; the SHARED anim data lives once below — mirroring how
-- Config.Anims.CarriedItems is a shared sub-table.
-- =====================================================================
Config.Anims.Duo = {
    PartnerRadius = 3.0,     -- partner search radius (m)
    BeginLeadMs   = 1000,    -- rendezvous lead for scene start (must exceed worst latency + load)
    BeatLeadMs    = 500,     -- rendezvous lead for beats
    -- convoy -> bench handoff: keep the convoy ALIVE while the cop walks the
    -- held pair onto the authored origin, then crossfade the hold straight into
    -- the enter pair (no teleport, no cuff-idle flash — the hold pose IS the
    -- enter's frame 0). false = old flow BOTH directions: release the convoy up
    -- front + classic teleport/pre-pose begin, and pickup -> convoy re-approach.
    SeamlessHandoff = true,
    -- the handoff approach walk (convoy -> seat): how long the cop gets to walk
    -- the held pair onto the origin, and how close/aligned counts as "there"
    -- (the seat pin corrects the remainder invisibly). On timeout the swap
    -- still fires from wherever he stands — degrades to a small snap.
    Approach = { timeoutMs = 4000, arriveDist = 0.30, arriveHeading = 20.0 },
    -- pickup -> convoy chain: how long the held stand-up end pose waits for the
    -- convoy pairing before releasing normally (gate reject / drop fallback)
    ChainHoldMs = 2500,
    Scenes = {
        -- Per-scene flag: zekExit = false -> the SUBJECT cannot end the scene
        -- (X notifies instead; server ignores his stop request). Only the lead
        -- releases him — his X, his disconnect, or an admin end. Never strands:
        -- the zek is only locked while the lead is pinned in the same scene.
        intertable = {
            -- an interrogation: the suspect does not get to stand up and walk out
            zekExit = false,
            -- when the cop ends the interrogation, both stand up and he
            -- auto-resumes the walking escort with the subject (convoy chain)
            chainConvoy = true,
            twin    = 'prompt_intertable',       -- spawned local anim prop (spots mirror it as animModel)
            -- Blender Kabsch vs the static origin (rms 4um, 1165/1165 verts) — the
            -- measured reference; each duo spot carries these as standard fields
            animOffsetLocal   = true,
            animOffset        = vec3(-0.0084, -0.574, -0.0038),
            animHeadingOffset = -0.33,
            propDict = 'prompt@mrpd2',
            pedDict  = 'prompt@mrpd@ped2',
            -- zek (partner) seat anchor vs the TWIN (freeze-pin position + facing);
            -- the ment (lead) seat is the spot's standard offset/rotation fields
            zekAnchor = { x = 1.250, y = 1.200, z = 1.000, rz = 100.0 },
            -- scripted camera while in the scene: ONE shared shot for both players,
            -- anchored to the twin (twin-local coords)
            camera = {
                lookAt = { x = 0.0, y = 0.0, z = 1.1 },
                pos    = { x = 1.150, y = -1.110, z = 1.8 },
            },
            variants = {
                enter    = { prop = 'prompt@intertable_enter',    ment = 'intertable_ment_enter',    zek = 'intertable_zek_enter' },
                idle     = { prop = 'prompt@intertable_idle',     ment = 'intertable_ment_idle',     zek = 'intertable_zek_idle' },
                assault1 = { prop = 'prompt@intertable_assault1', ment = 'intertable_ment_assault1', zek = 'intertable_zek_assault1' },
                assault2 = { prop = 'prompt@intertable_assault2', ment = 'intertable_ment_assault2', zek = 'intertable_zek_assault2' },
                assault3 = { prop = 'prompt@intertable_assault3', ment = 'intertable_ment_assault3', zek = 'intertable_zek_assault3' },
            },
            beats = { 'assault1', 'assault2', 'assault3' },   -- cop's E-menu, in order
        },
        -- PARK scene: cop seats the inmate (synced enter pair), then goes FREE
        -- while the inmate loops on the bench indefinitely; any authorized cop
        -- collects him later (synced exit pair). No prop clips in the pack ->
        -- the placed bench static itself is the shared anchor (no twin, no hide).
        prison_bench = {
            park    = true,
            noProp  = true,
            -- after the PICKUP exit pair completes, the cop auto-starts a CONVOY
            -- with the collected inmate (stand up -> straight into the escort hold)
            chainConvoy = true,
            pedDict = 'prompt@mrpd@ped2',
            -- zek stand-point vs the BENCH origin (freeze-pin before the enter
            -- clip sits him). Tuned in-game via /duotune (Del export).
            zekAnchor = { x = 1.330, y = 0.650, z = 0.760, rz = 90.0 },
            variants = {
                enter = { ment = 'prison_bench_police_enter', zek = 'prison_bench_zek_enter' },
                loop  = { zek = 'prison_bench_zek_loop' },     -- parked idle: zek only
                exit  = { ment = 'prison_bench_police_exit',  zek = 'prison_bench_zek_exit' },
            },
        },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- CONVOY (escort hold) — the cop walks freely, the inmate rides ATTACHED with
-- the authored hold pair on both upper bodies. Validated in prompt_anim_lab.
-- Trigger: a target option on PLAYER peds (targetEnabled) and/or the exports —
-- police jobs can replace their default escort with:
--   exports.prompt_mrpd_scripts:StartConvoy(targetServerId)  -- client
--   exports.prompt_mrpd_scripts:StopConvoy()                 -- client
--   exports.prompt_mrpd_scripts:IsConvoying()                -- client
--   exports.prompt_mrpd_scripts:StartConvoy(copSrc, zekSrc)  -- server
--   exports.prompt_mrpd_scripts:StopConvoy(src)              -- server
-- Hooks ('anims' feature, id 'convoy'): canUse (the cop), canPartner (the
-- inmate — e.g. require cuffed), onStart, onEnd. See hooks_server.example.lua.
-- ═══════════════════════════════════════════════════════════════════════════
Config.Anims.Convoy = {
    enabled       = true,
    targetEnabled = true,           -- false = exports-only (no target option on players)
    label         = 'Convoy',       -- localization key
    -- cop job allowlist ({} -> Config.Anims.DefaultJobs = police/lspd/bcso;
    -- standalone framework = open). Enforced server-side AND used client-side
    -- to HIDE the target option for non-cops.
    jobs          = {},
    -- only show/allow on targets currently playing a knownCuffIdles anim: hides
    -- the option on un-cuffed players (client), and the inmate's own client
    -- refuses a pairing while not cuffed. The server cannot probe anims, so the
    -- HARD "cuffed" authority is your canPartner hook — see hooks_shared.example.lua.
    requireCuffed = true,
    -- start transition: the inmate WALKS to the hold point and the attach fires
    -- on arrival (<=0.35m) instead of teleport-snapping into the offset; the hold
    -- anims + arm IK engage only once attached. Timeout -> instant attach
    -- fallback (blocked/stuck). enabled=false restores the old immediate snap.
    approach = { enabled = true, timeoutMs = 2500 },
    dict    = 'prompt@mrpd@ped2',
    copClip = 'police_follow',
    zekClip = 'zek_follow',
    -- attach at the ENTITY MATRIX (-1 = no bone, fully rigid): any skeleton bone
    -- transmits some of the cop's anim — pelvis (qb's 11816) his breathing, even
    -- SKEL_ROOT (0) a slight gait nudge while walking
    bone    = -1,
    -- authored truth extracted from the .ycd: zek root rel cop root at frame 0 of
    -- follow/bench-enter (and last frame of bench-exit — all three pairs agree)
    offset  = { x = -0.305, y = 0.444, z = 0.000, rz = 3.4 },  -- inmate on the cop's LEFT
    -- inmate LEGS while attached (attached peds run zero locomotion): a stock
    -- full-body gait switched by the cop's live speed. Dict verified via
    -- CodeWalker — note the anim@ prefix; clips are idle/walk only (no run).
    base = {
        dict = 'anim@move_m@prisoner_cuffed',
        idle = 'idle',
        walk = 'walk',
    },
    walkAt    = 0.4,                -- m/s: cop above this -> inmate base = walk, else idle
    -- the hold clips are WALK-GAIT cycles: while the cop stands still both are
    -- frozen at this frame (0..1) or the authored arm pump saws through the inmate
    holdPhase = 0.0,
    -- IK-glue the cop's grip hand to the inmate (SET_IK_TARGET, re-asserted per
    -- frame — one-update validity is R*-documented). offset is BONE-LOCAL.
    -- Useful inmate bone TAGs: 45509 SKEL_L_UpperArm, 61163 SKEL_L_Forearm,
    --                          40269 SKEL_R_UpperArm, 28252 SKEL_R_Forearm.
    armIk = {
        enabled = true,
        hand    = 'left',           -- cop's LEFT hand (inmate walks on his left)
        bone    = 40269,            -- SKEL_R_UpperArm — the zek's NEAR shoulder
        offset  = { x = 0.260, y = 0.070, z = -0.070 },          -- lab-tuned (/convoyik Del export)
        flags   = 0,                -- IK_TARGET_FLAGS (+64 = also solve hand orientation)
        blendMs = 300,
    },
    -- third-party cuff idles: the active one is captured at start and crossfaded
    -- back on stop, so a police job's cuffed pose survives a convoy round trip
    knownCuffIdles = {
        { dict = 'mp_arresting', clip = 'idle' },                -- qb-policejob / wasabi / most esx
    },
}
