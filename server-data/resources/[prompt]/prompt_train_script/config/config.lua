---@class StationConfig
---@field nodes       table<string, integer>  Route name → nearest rail node index
---@field resource?   string                  Optional station-specific resource name (for departure boards, ticket machines, etc)

---@class NpcTrainsConfig
---@field enable         boolean
---@field trainsPerRoute table<string, integer>

---@class PredictiveConfig
---@field spawnDistance       number  Spawn the real train when a player is within this range of the predicted position
---@field despawnDistance     number  Despawn once NO player is within this range (must be > spawnDistance)
---@field checkInterval       integer ms between prediction/proximity ticks
---@field cruiseSpeed         number  m/s virtual cruise speed
---@field acceleration        number  m/s² virtual acceleration after a station stop
---@field braking             number  m/s² virtual braking rate approaching a station
---@field brakingDistance     number  m before a station where a virtual train starts braking
---@field stationDwellMs      integer ms a virtual train waits at a station
---@field maxConcurrentSpawns integer max simultaneous materializations
---@field minSpawnSeparation  number  m: never materialize a train this close to an already-spawned one

---@class TrainConfig
---@field maxSpeed           number
---@field lightRenderingMode 'nearby'|'inside'   Rendering mode for wagon lights
---@field spawnOption        'always'|'predictive'
---@field predictive         PredictiveConfig
---@field routes             table<string, { id: integer, label: string }>
---@field stations           table<string, StationConfig>
---@field npcDriven          NpcTrainsConfig
---@field trainModels        string[]
---@field paStations         PaStation[]

---@class PaStation
---@field id       string
---@field stations string[]
---@field coords   vec3
---@field range    number

---@type TrainConfig
return {
    debug = true, -- Set to true to enable debug logs that can help identify issues and understand internal workings. Disable in production for better performance.
    interaction = 'auto', -- 'auto' | 'ox_target' | 'qb-target' | 'textui' | 'none'. 'auto' uses ox_target/qb-target when installed, otherwise falls back to 'textui': built-in [E] proximity prompts (ox_lib only, no target resource needed). 'none' disables sit + ticket machine interactions entirely.
    framework = 'auto',    -- 'auto' | 'qbx' | 'qb' | 'esx' | 'none'
    inventory = 'auto',    -- 'auto' | 'ox_inventory' | 'qb-inventory' | 'esx' | 'none'. With 'none' the script stores tickets itself (persisted to standalone_tickets.json, 24h validity, /trainticket to re-view) -- the full ticket system works without any inventory resource.
    paymentMethod = 'cash', -- 'cash' | 'bank'
    doorsAlwaysOpen = false, -- true = wagon doors stay open (RP scenes / screenshots), bypassing the ticket check; false = doors open only when a player walks up (and holds a ticket if requireTicketForDoors)

    -- -------------------------------------------------------------------------
    -- /trains command
    -- -------------------------------------------------------------------------
    trainsCommand = {
        enable      = true,
        restriction = false, -- false = all players | 'group.admin' = admins only | uses ox_lib's AddCommand
    },

    -- Routing bucket trains (loco + all carriages) are moved into after every spawn.
    -- 0 = default bucket — trains share the world with all players (standard setup).
    trainsBucket = 0,

    -- Entity lockdown mode to assume when spawning trains.
    -- Mirrors sv_entityLockdown: 'inactive' | 'relaxed' | 'strict'.
    -- When set to anything other than 'inactive', the server temporarily switches the
    -- spawn-owner's routing bucket to 'inactive' for the duration of the spawn callback,
    -- then restores the original mode. Read from sv_entityLockdown at startup by default.
    entityLockdown = GetConvar('sv_entityLockdown', 'inactive'),

    -- -------------------------------------------------------------------------
    -- NPC train spawn strategy
    -- 'always'     - every NPC train is physically spawned at startup and kept
    --                alive the whole time (legacy behaviour).
    -- 'predictive' - trains exist as server-side VIRTUAL trains: the server
    --                predicts where each one is, and only physically spawns a train
    --                once a player is within predictive.spawnDistance of the
    --                predicted position.
    -- -------------------------------------------------------------------------
    spawnOption = 'predictive', -- 'always' | 'predictive'

    predictive = {
        spawnDistance   = 400.0, -- m: materialize the real train when a player gets this close to the predicted position
        despawnDistance = 450.0, -- m: despawn when NO player is within this range. Keep it ABOVE spawnDistance -- the gap is hysteresis, it stops a player sitting right on the boundary from spawn/despawn flapping the train
        checkInterval   = 1000,  -- ms between prediction + proximity ticks
        cruiseSpeed     = 20.0,  -- m/s: virtual cruise speed; match how fast the real trains actually run or predictions drift between despawn and respawn
        acceleration    = 1.5,   -- m/s²: virtual acceleration pulling out of a station
        braking         = 2.0,   -- m/s²: virtual braking rate approaching a station
        brakingDistance = 100.0, -- m: distance before a station at which a virtual train starts braking (mirrors SetTrackBrakingDistance on the real train)
        stationDwellMs  = 20000, -- ms a virtual train waits at each config station before departing
        maxConcurrentSpawns = 2, -- max trains materializing at once (same limit the respawn path uses)
        minSpawnSeparation = 250.0, -- m: never materialize a train this close to an ALREADY SPAWNED train (checked against every route -- tracks overlap), so consists can't pop in on top of each other; the virtual spacing (collision.stopDistance) keeps them apart on the same rail anyway, this is the hard backstop
    },

    -- -------------------------------------------------------------------------
    -- Train blips
    -- -------------------------------------------------------------------------
    trainBlips = {
        enable     = true,
        interval   = 2000,  -- ms between blip updates | higher = better performance, worse accuracy, lower = more accurate but more expensive
        sprite     = 795,    -- blip sprite ID | https://docs.fivem.net/docs/game-references/blips/#blips
        color      = 0,     -- blip colour (0 = white) | https://docs.fivem.net/docs/game-references/blips/#blip-colors
        scale      = 0.8,
        shortRange = true, -- false = always visible on minimap
        -- Placeholders: {id} = train index | {route} = route key | {routeLabel} = route display name
        label      = 'Train #{id} - {routeLabel}',
    },

    -- 'nearby' - lights rendered for all tracked wagons within range
    -- 'inside' - lights rendered only when player is inside a wagon
    lightRenderingMode = 'nearby',

    -- -------------------------------------------------------------------------
    -- Anti-collision / same-track spacing
    -- A train catching up to another ahead of it ON THE SAME RAIL slows and waits
    -- until the gap reopens. Works for trains on the same route AND for different
    -- routes that share track. (GTA does no train-vs-train spacing; this is scripted.)
    -- Tune with the /train_spacing console command (debug=true) watching the gaps.
    -- -------------------------------------------------------------------------
    collision = {
        enable          = true,
        checkInterval   = 500,    -- ms between spacing checks
        stopDistance    = 720.0,  -- follower HOLDS when the loco-to-loco gap to the leader ahead drops below this (covers consist length + margin)
        resumeDistance  = 1040.0, -- ...and RESUMES once the gap reopens past this (must be > stopDistance)
        sameRailLateral = 8.0,    -- max sideways offset (m) to treat two trains as on the SAME rail; lower it if trains on a nearby parallel track falsely hold
        sameDirectionDot = 0.3,   -- only follow a train heading the SAME way (dot of forward vectors > this). Stops opposite-direction trains (double track / head-on at a self-crossing) from deadlocking each other. Lower toward 0.1 if follows are missed on sharp curves.
    },

    -- -------------------------------------------------------------------------
    -- Routes
    -- `id`    - GTA track ID passed to CreateMissionTrain
    -- `label` - Human-readable name shown on departure boards
    -- -------------------------------------------------------------------------
    routes = {
        lossantos = { id = 25, label = 'Los Santos'   },
        sandy     = { id = 24, label = 'Sandy Shores' },
    },

    -- Order matters: first entry is the locomotive.
    -- -------------------------------------------------------------------------
    trainModels = {
        'sloco', -- locomotive
        'rest',  -- passenger car
        'scab',  -- cab / control car
        'coal',  -- freight car
    },

    -- -------------------------------------------------------------------------
    -- Additive train registry (scalable)
    --
    -- Each custom train ships its own trains.xml in its own data resource, which
    -- APPENDS one config to the global pool. CREATE_MISSION_TRAIN takes a numeric
    -- index, and the appended index is positional - it shifts if vanilla configs
    -- change or another train resource loads first. So we do NOT hardcode it:
    -- at runtime the client finds each consist by a unique carriage model
    -- (`signature` - no vanilla config contains these), caches it, and reuses it
    -- for every spawn + respawn. `expectedIndex` is a fast-path hint: we probe it
    -- first (1 spawn) and only fall back to a full scan if it moved.
    --
    -- To add a new train later: ship its data resource, add an entry here.
    -- -------------------------------------------------------------------------
    additiveTrains = {
        polar = { signature = 'rest', expectedIndex = 28 },
    },
    defaultTrain = 'polar', -- which additiveTrains entry createTrainJob spawns

    -- How far past expectedIndex the fallback scan looks before giving up.
    trainConfigScanWindow = 40,

    -- -------------------------------------------------------------------------
    -- Stations
    -- `nodes`      - route → nearest rail node index (NPC pathfinding)
    -- `resource`   - optional station-specific resource name

    -- -------------------------------------------------------------------------
    stations = {
        paletobay = {
            nodes = { lossantos = 667, sandy = 667 },
            resource = 'prompt_trainstation_paleto'
        },
        sandy = {
            nodes = { lossantos = 4151, sandy = 1511 },
            resource = 'prompt_sandy_train_station'
        },
        power_station = {
            nodes = { lossantos = 1691 },
        },
        lossantos1 = {
            nodes      = { lossantos = 2357 },
            resource = 'prompt_trainstation_ls'
        },
        lossantos2 = {
            nodes      = { lossantos = 2925 },
            resource = 'prompt_trainstation_ls'
        },
    },

    -- -------------------------------------------------------------------------
    -- NPC-driven trains
    -- -------------------------------------------------------------------------
    npcDriven = {
        -- Set to false to disable all NPC trains
        enable = true,

        -- one-sync OrphanMode KeepEntity(2). Verified in FiveM source: KeepEntity only stops
        -- the SERVER's auto-GC. It does NOT stop client-side deletes, and it EXEMPTS delinked
        -- carriages from cleanup so they linger as strays forever -- it trades the respawn storm
        -- for permanent ghost carriages. Left OFF; applyOrphanMode stays disabled.
        keepTrainsOnOwnerChange = false,

        -- Auto-rebuild (despawn whole set + respawn) a consist the integrity monitor confirms is
        -- GENUINELY broken: a carriage physically missing, or one left behind AND stopped while
        -- the loco drives on. Deliberately ignores "far but still moving" reads (stale migration
        -- coords) so it can't destroy a healthy consist. Throttled + circuit-broken so it can't
        -- storm. false = monitor logs only ("WOULD REBUILD"); manual train_rebuild always works.
        autoRebuild = true,

        -- Periodically delete "ghost" carriages: train cars not linked to ANY tracked loco,
        -- confirmed against the owners' live consist view (so attached cars are never touched,
        -- even ones whose netId we failed to record). Deletes client-side since the server
        -- often can't resolve a carriage by netId. false = disable.
        ghostCleanup = true,

        -- Self-healing count maintenance. Every OTHER creation path is 1:1 replacement (initial
        -- spawn, entityRemoved respawn, rebuild); when one fails (host congestion, a rebuild that
        -- can't respawn, a train no player is near) nothing restores the count, so a long busy
        -- session ratchets 7 -> 2 and never climbs back. This tops a short route back up to
        -- trainsPerRoute, ONE train per pass (gentle -- never a storm). false = disable.
        autoReconcile = true,

        -- How many NPC trains are spawned per route
        trainsPerRoute = {
            lossantos = 5,
            sandy     = 2,
        },
    },

    -- -------------------------------------------------------------------------
    -- PA (Public Announcement) zones
    -- Defines where announcements are played and which stations trigger them.
    -- -------------------------------------------------------------------------
    paStations = {
        {
            id       = 'pa_los_santos',
            stations = { 'lossantos1', 'lossantos2' },
            coords   = {
                vec3(750.78826904297,-553.30810546875,30.700424194336),
                vec3(729.34802246094,-540.60327148438,29.295478820801),
                vec3(699.28149414062,-559.35711669922,28.643213272095)
            },
            range    = 150.0,
        },
        {
            id       = 'pa_paleto_bay',
            stations = { 'paletobay' },
            coords   = {
                vec3(163.89987182617,6374.240234375,34.643081665039),
                vec3(164.55766296387,6353.2260742188,34.280838012695),
                vec3(197.61514282227,6359.4233398438,34.326309204102)
            },
            range    = 120.0,
        },
        {
            id       = 'pa_sandy_shores',
            stations = { 'sandy' },
            coords   = {
                vec3(1886.5106201172,3561.4189453125,41.949321746826),
                vec3(1905.6604003906,3580.166015625,41.714744567871)
            },
            range    = 120.0,
        },
        {
            id       = 'pa_power_station',
            stations = { 'power_station' },
            coords   = vec3(2618.63, 1689.50, 31.40),
            range    = 70.0,
        },
    },

    tickets = {
        -- Default price if a station doesn't have a specific price set in the `prices` table
        defaultPrice = 50,
        -- Set to true to require a valid train_ticket item to open wagon doors.
        -- Players without a ticket will be blocked and shown a notification.
        requireTicketForDoors = true,
        prices = {
            -- ['paletobay'] = 30,
            -- ['lossantos1'] = 80,
        },
        machines = {
            {
                station = 'paletobay',
                label   = 'Paleto Bay',
                coords = {
                    vec3(168.706, 6380.335, 30.486),
                    vec3(169.260, 6379.342, 30.486),
                    vec3(169.814, 6378.349, 30.486),
                    vec3(170.338, 6377.475, 30.486),
                    vec3(170.864, 6376.466, 30.486),
                    vec3(171.418, 6375.473, 30.486)
                },
                model = `i45pt_pts_ticketmachine_prop`,
                txd = 'i45pt_pts_ticketmachine_prop',
                txn = 'script_rt_ticketmachine_screen_paleto',
            },
            {
                station = 'lossantos1',
                label   = 'Los Santos',
                coords = {
                    vec3(750.512, -561.364, 26.842),
                    vec3(750.512, -562.502, 26.842),
                    vec3(750.512, -563.639, 26.842),
                    vec3(750.512, -564.657, 26.842),
                    vec3(750.512, -565.795, 26.842),
                    vec3(750.512, -566.932, 26.842),
                    vec3(751.257, -561.364, 26.842),
                    vec3(751.257, -562.502, 26.842),
                    vec3(751.257, -563.639, 26.842),
                    vec3(751.257, -564.657, 26.842),
                    vec3(751.257, -565.795, 26.842),
                    vec3(751.257, -566.932, 26.842)
                },
                model = `i45pt_tsls_ticketmachine_prop`,
                txd = 'i45pt_tsls_ticketmachine_prop',
                txn = 'script_rt_ticketmachine_screen',
            },
            {
                station = 'sandy',
                label   = 'Sandy Shores',
                coords = {
                    vec4(1916.157, 3584.894, 37.683, 30.0),
                    vec4(1917.341, 3583.006, 37.720, 30.0),
                    vec4(1904.789, 3585.678, 37.676, 120.0),
                    vec4(1914.542, 3587.909, 37.695, 30.0),
                    vec4(1913.350, 3589.730, 37.695, 30.0),
                    vec4(1905.714, 3574.654, 37.717, -60.0)
                },
                spawn = true,
                resource = 'prompt_sandy_train_station',
            },
        }
    }
}
