-- ════════════════════════════════════════════════════════════════════════════
--  SHOWERS — locker-room showers, open to everyone   (OPEN config)
--  Hooks: hooks/hooks_client.lua -> showers (canUse / onStart / onEnd, entry id = shower index).
-- ════════════════════════════════════════════════════════════════════════════

Config.Showers = {
    -- Players shower as long as they like and stop with X or ESC.
    zoneSize       = vec3(1.4, 1.4, 2.0), -- target box on each stand point
    promptDistance = 0.8,                 -- [E] prompt range when there is no target system

    -- Water from the shower head. ent_sht_* effects are bursts, so it is re-fired every repeatMs.
    water = { asset = 'core', name = 'ent_sht_water', scale = 1.0, repeatMs = 2500 },

    -- stand = where the player stands and faces (x, y, z, heading); head = where the water comes out.
    spots = {
        -- north wall, facing south
        { stand = vec4(453.221, -1008.902, 29.022, 174.938), head = vec3(453.268921, -1008.90973, 30.3247185) },
        { stand = vec4(451.714, -1008.902, 29.022, 174.938), head = vec3(451.762177, -1008.90973, 30.3247185) },
        { stand = vec4(450.189, -1008.902, 29.022, 174.938), head = vec3(450.2367,   -1008.90973, 30.3247185) },
        { stand = vec4(448.668, -1008.902, 29.022, 174.938), head = vec3(448.715485, -1008.90973, 30.3247185) },
        -- south wall, facing north
        { stand = vec4(448.763, -1012.415, 29.022, 354.938), head = vec3(448.715485, -1012.40753, 30.3247185) },
        { stand = vec4(450.243, -1012.415, 29.022, 354.938), head = vec3(450.19516,  -1012.40753, 30.3247185) },
        { stand = vec4(451.765, -1012.415, 29.022, 354.938), head = vec3(451.716583, -1012.40753, 30.3247185) },
        { stand = vec4(453.280, -1012.415, 29.022, 354.938), head = vec3(453.232452, -1012.40753, 30.3247185) },
    },
}
