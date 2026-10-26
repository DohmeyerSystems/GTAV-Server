-- MAP PACKS — preset machines that only appear when their map resource is
-- actually running on this server. (OPEN config)
--
-- Each entry names a map resource and the machines that belong to it. On boot
-- (after the server has finished starting resources) the registry probes each
-- resource with GetResourceState and registers the machines ONLY when the map
-- is started — so the same config ships safely to servers without the map.
--
-- Machine ids are stable: map_<resource>_<index> (hooks can key on them, e.g.
-- ['map_prompt_sandy_bar_1'] in hooks/hooks_server.lua). Like config machines
-- they cannot be moved/removed by /boxarcade — edit this file instead.
-- Authoring tip: place a machine with /boxarcade where you want it, then
-- /boxarcade list — F8 prints a ready-to-paste machine line for each entry.
--
-- Maps started AFTER boot are not re-probed until the next resource restart.
Config.MapPacks = {
    -- Ships with presets for Prompt Studio maps — inert unless you run them.
    {
        resource = 'prompt_sandy_downtown',
        machines = {
            { coords = vec3(1697.77, 3761.67, 33.66), heading = 209.7 },
        },
    },
    {
        resource = 'prompt_sandy_mechanic',
        machines = {
            { coords = vec3(1717.75, 3682.39, 33.97), heading = 297.9 },
        },
    },
    {
        resource = 'prompt_arcade_games',   -- keeps the boxing cabinet next to the arcade lineup
        machines = {
            { coords = vec3(1944.13, 3893.89, 31.60), heading = 302.2 },
        },
    },
}
