-- ELEVATORS — floor-select teleport panel. (OPEN config)
-- Two shafts, each with a cabin point per floor. Using a shaft on any floor lands
-- you in the SAME shaft on the destination floor. Pure teleport (fade → move →
-- fade); no cabin prop, so it works on every server with zero extra assets.
Config.Elevator = {
    -- Floors, bottom → top. `button` is the engraving on the panel button,
    -- `name` is a localization key (localization/<lang>.lua).
    floors = {
        { id = 'b2',   button = '-2', name = 'elevator_floor_b2'   },
        { id = 'b1',   button = '-1', name = 'elevator_floor_b1'   },
        { id = 'main', button = '1',  name = 'elevator_floor_main' },
        { id = 'roof', button = 'R',  name = 'elevator_floor_roof' },
    },

    -- Shafts. One vec4 per floor id: x/y/z = where the player stands inside the
    -- cabin (also the interaction point), w = heading after arrival (facing out).
    elevators = {
        { id = 'left', points = {
            b2   = vec4(324.697, -588.416, 28.798, 343.296),
            b1   = vec4(322.335, -595.218, 38.260, 346.765),
            main = vec4(323.532, -595.533, 43.194, 345.502),
            roof = vec4(334.793, -585.403, 74.165, 341.801),
        } },
        { id = 'right', points = {
            b2   = vec4(321.264, -587.394, 28.798, 343.346),
            b1   = vec4(318.979, -593.986, 38.261, 337.352),
            main = vec4(320.195, -594.564, 43.193, 337.515),
            roof = vec4(331.534, -584.168, 74.165, 338.846),
        } },
    },

    -- How the panel is opened at a cabin point:
    --   'prompt' = walk in, an on-screen "[E] Use elevator" prompt appears, press E (default)
    --   'target' = ox_target / qb-target sphere on the cabin point (falls back to the prompt without a target resource)
    interaction    = 'prompt',
    interactRadius = 1.2,    -- prompt / target radius around each cabin point
    serverRadius   = 6.0,    -- server-side sanity: the rider must be this close to the shaft
    fadeMs         = 400,    -- screen fade out / in

    -- false = public elevators. true = medical staff only (Config.access).
    -- Per-floor restrictions (e.g. rooftop helipad) go in hooks/hooks_server.lua.
    access = false,
}
