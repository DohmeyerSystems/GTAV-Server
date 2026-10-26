Config = Config or {}

Config.Interiors = {
    -- Debug logging moved to the standard per-module toggle: Config.Debug.interiors (config.lua).
    groups = {
        mrpd = {
            ipls     = { 'prompt_mrpd_milo_' },
            interior = vec3(455.907745, -999.011841, 27.4721947),
            boxes = {
                { coords = vec3(451.6886,  -990.6602,  35.0301), size = vec3(47.2788, 48.1110, 28.4537), rotation = 0.0 },
                { coords = vec3(443.4848, -1020.1691,  25.3529), size = vec3(10.8861, 21.1870,  5.4887), rotation = 0.0 },
                { coords = vec3(467.3353,  -983.6640,  24.5250), size = vec3(12.5630, 75.2618,  5.6207), rotation = 0.0 },
            },
        },
        bereau = {
            ipls     = { 'tuco_mrpd_int' },
            interior = vec3(442.90274, -991.2584, 40.315834),
            boxes = {
                { coords = vec3(449.8939, -991.1537, 39.3347), size = vec3(48.1581, 46.1396, 8.6518), rotation = 0.0 },
            },
        },
    },
}
