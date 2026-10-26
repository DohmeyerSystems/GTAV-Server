-- Sandy Shores Motel — property data for prompt_hotel_system.
--
-- This file is the ONLY thing that changes when the map changes. The booking
-- script contains no coordinates and no room lists; it reads them from here at
-- runtime. The script is OPTIONAL: without it this file is inert and the map
-- behaves exactly as it always has.
--
-- 31 rentable rooms, extracted from the room ymaps with CodeWalker 2026-08-06.
-- Origins and headings come straight out of each ymap's CMloInstanceDef; the
-- heading is 2*atan2(qz, qw) in degrees, verified against the LS Motel's
-- known-good values.
--
-- NOTE the map ships 32 room ymaps but only 31 rooms: prompt_sandy_motel_room_28
-- contains no interior at all, just a barrier and a blocked entrance door, so it
-- is deliberately absent below.
--
-- streaming = 'map': the map's own proximity_loader.lua owns IPL streaming here
-- (40m radius, and it refuses to spawn rooms behind the perimeter wall), so the
-- script only books rooms and never touches streaming.
HotelProperty = {
    label     = 'Sandy Motel',
    streaming = 'map',

    reception = {
        model    = 'a_m_y_business_01',
        coords   = vec4(1572.197, 3744.322, 35.029, 307.201),   -- captured in-game 2026-08-10
        scenario = 'WORLD_HUMAN_CLIPBOARD',
    },

    blip       = { label = 'Motel', sprite = 475, color = 4, scale = 0.7, shortRange = true },
    rentedBlip = { label = 'Motel Room', sprite = 40, color = 0, scale = 0.8 },

    -- Only the spawn point is ours to know: the drinks menu, ped model, idle
    -- animation and which account pays all come from the script's Config.Bar.
    bar = {
        bartenders = {
            vec4(1567.441, 3750.163, 35.029, 308.538),   -- captured in-game 2026-08-10
        },
    },

    -- One layout for every room (prompt_sandy_motel_room_col). The door offset
    -- and model are exact -- read from the archetype's own entrance-door entity
    -- in prompt_sandy_motel_room.ytyp, not measured in-game.
    -- Room bounds are x -3.52..1.96, y -4.99..4.03, z -1.46..1.53, so the
    -- probe (2.5m in from the door) lands well inside.
    variants = {
        sandy_room = {
            door        = vec3(-3.0729, -4.8800, -0.4662),
            doorModel   = 'prompt_sandy_motel_entrancedoor',
            probeInward = 2.5,
            -- captured in-game 2026-08-10 with /hotel_place
            amenities = {
                stash      = vec3(0.364, 1.847, -0.766),
                wardrobe   = vec3(1.378, -3.195, -0.312),
                shower     = vec3(-0.640, 3.868, -0.345),
                showerHead = vec3(-0.643, 3.468, 0.925),
            },
        },
    },

    roomTypes = {
        { id = 'motel', label = 'Motel Room', variants = { 'sandy_room' }, pricePerDay = 80 },
    },

    defaults = {
        maxDays = 14, graceDays = 1, maxRoomsPerPlayer = 1, maxGuests = 4,
        clearStashOnEviction = false,
    },

    -- num is the number a guest is told -- here that is the number painted on
    -- the door: 1-15 on the ground floor, 16-32 upstairs, counting the way you
    -- walk them. 28 is absent because room_28 has no interior. The trailing
    -- comment is the ymap the room came from.
    rooms = {
        { floor = 1, num = 1, ipl = 'prompt_sandy_motel_room_1',       origin = vec4(1615.8811, 3793.392, 35.5212, 38) },   -- room_1
        { floor = 1, num = 2, ipl = 'prompt_sandy_motel_room_2',       origin = vec4(1611.4862, 3790.025, 35.5212, 38) },   -- room_2
        { floor = 1, num = 3, ipl = 'prompt_sandy_motel_room_3',       origin = vec4(1607.138, 3786.635, 35.5212, 37.5) },   -- room_3
        { floor = 1, num = 4, ipl = 'prompt_sandy_motel_room_4',       origin = vec4(1602.7523, 3783.2698, 35.5212, 37.5) },   -- room_4
        { floor = 1, num = 5, ipl = 'prompt_sandy_motel_room_5',       origin = vec4(1584.3267, 3769.1545, 35.525, 37.5) },   -- room_5
        { floor = 1, num = 6, ipl = 'prompt_sandy_motel_room_6',       origin = vec4(1579.4215, 3765.361, 35.525, 37) },   -- room_6
        { floor = 1, num = 7, ipl = 'prompt_sandy_motel_room_7',       origin = vec4(1584.857, 3738.8958, 35.5094, 217.5) },   -- room_7
        { floor = 1, num = 8, ipl = 'prompt_sandy_motel_room_8',       origin = vec4(1589.3782, 3742.3655, 35.5094, 217.5) },   -- room_8
        { floor = 1, num = 9, ipl = 'prompt_sandy_motel_room_9',       origin = vec4(1593.9854, 3745.9006, 35.5094, 217.5) },   -- room_9
        { floor = 1, num = 10, ipl = 'prompt_sandy_motel_room_10',      origin = vec4(1598.9551, 3749.714, 35.5094, 217.5) },   -- room_10
        { floor = 1, num = 11, ipl = 'prompt_sandy_motel_room_11',      origin = vec4(1603.9347, 3753.5352, 35.5094, 217.5) },   -- room_11
        { floor = 1, num = 12, ipl = 'prompt_sandy_motel_room_12',      origin = vec4(1608.9058, 3757.3496, 35.5094, 217.5) },   -- room_12
        { floor = 1, num = 13, ipl = 'prompt_sandy_motel_room_13',      origin = vec4(1613.8806, 3761.167, 35.5094, 217.5) },   -- room_13
        { floor = 1, num = 14, ipl = 'prompt_sandy_motel_room_14',      origin = vec4(1618.8569, 3764.9854, 35.5094, 217.5) },   -- room_14
        { floor = 1, num = 15, ipl = 'prompt_sandy_motel_room_15',      origin = vec4(1623.8141, 3768.789, 35.5094, 217.5) },   -- room_15
        { floor = 2, num = 16, ipl = 'prompt_sandy_motel_room_16',      origin = vec4(1623.8063, 3768.7827, 39.1171, 217.5) },   -- room_16
        { floor = 2, num = 17, ipl = 'prompt_sandy_motel_room_17',      origin = vec4(1618.852, 3764.9812, 39.1171, 217.5) },   -- room_17
        { floor = 2, num = 18, ipl = 'prompt_sandy_motel_room_18',      origin = vec4(1613.8881, 3761.172, 39.1171, 217.5) },   -- room_18
        { floor = 2, num = 19, ipl = 'prompt_sandy_motel_room_19',      origin = vec4(1608.9235, 3757.3628, 39.1171, 217.5) },   -- room_19
        { floor = 2, num = 20, ipl = 'prompt_sandy_motel_room_20',      origin = vec4(1603.9431, 3753.5413, 39.1171, 217.5) },   -- room_20
        { floor = 2, num = 21, ipl = 'prompt_sandy_motel_room_21',      origin = vec4(1598.9609, 3749.7183, 39.1171, 217.5) },   -- room_21
        { floor = 2, num = 22, ipl = 'prompt_sandy_motel_room_22',      origin = vec4(1593.97, 3745.8887, 39.1171, 217.5) },   -- room_22
        { floor = 2, num = 23, ipl = 'prompt_sandy_motel_room_23',      origin = vec4(1589.0061, 3742.0798, 39.1171, 217.5) },   -- room_23
        { floor = 2, num = 24, ipl = 'prompt_sandy_motel_room_24',      origin = vec4(1584.0272, 3738.2593, 39.1192, 217.5) },   -- room_24
        { floor = 2, num = 25, ipl = 'prompt_sandy_motel_room_25',      origin = vec4(1571.7574, 3759.512, 39.1183, 37.5) },   -- room_25
        { floor = 2, num = 26, ipl = 'prompt_sandy_motel_room_26',      origin = vec4(1576.7369, 3763.3286, 39.1183, 37.5) },   -- room_26
        { floor = 2, num = 27, ipl = 'prompt_sandy_motel_room_27',      origin = vec4(1581.6475, 3767.1077, 39.1183, 38) },   -- room_27
        { floor = 2, num = 29, ipl = 'prompt_sandy_motel_room_29',      origin = vec4(1602.6605, 3783.2385, 39.1183, 38) },   -- room_29
        { floor = 2, num = 30, ipl = 'prompt_sandy_motel_room_30',      origin = vec4(1607.118, 3786.663, 39.1183, 38) },   -- room_30
        { floor = 2, num = 31, ipl = 'prompt_sandy_motel_room_31',      origin = vec4(1611.5133, 3790.0444, 39.1183, 38) },   -- room_31
        { floor = 2, num = 32, ipl = 'prompt_sandy_motel_room_32',      origin = vec4(1615.8811, 3793.392, 39.1183, 38) },   -- room_32
    },
}