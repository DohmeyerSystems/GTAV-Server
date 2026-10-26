-- ════════════════════════════════════════════════════════════════════════════
--  DELIVERY LAYOUT (open file) — where restock deliveries happen, per store
--
--  Ships matching the YouTool MLOs at their default positions; you only need to
--  edit this if you moved a store or something on your map blocks a spot.
--  To record a new point, stand on it in-game and run
--  /youtool_capture_spot <label> (admin): it appends a ready vec4 line to
--  data/captured_spots.txt.
--
--  Used by Config.Delivery modes 'auto', 'self' and 'logistics'.
-- ════════════════════════════════════════════════════════════════════════════

DeliveryLayout = {
  models = {
    pallet = 'prop_pallet_02a',      -- pallet placed on the dock spots
    box    = 'prop_cs_cardbox_01',   -- carried box
  },

  warehouses = {
    -- 'self' mode: the truck spawns at the store, the employee drives here,
    -- loads within loadRadius of loadPoint, and drives back to the dock.
    terminal = {
      label = 'YouTool Distribution — Terminal',
      truckModel = 'mule',
      loadPoint  = vec4(-1095.598, -2054.469, 13.526, 310.5),
      loadRadius = 25.0,
    },
    grapeseed = {
      label = 'YouTool Distribution — Grapeseed',
      truckModel = 'mule',
      loadPoint  = vec4(2906.741, 4462.881, 48.595, 142.3),
      loadRadius = 25.0,
    },
  },

  stores = {
    youtool_sandy = {
      warehouse  = 'grapeseed',
      dockCenter = vec3(2691.5, 3460.4, 55.4),
      -- 'self' mode truck spawn spots (the first free one is used).
      truckSpawns = {
        vec4(2701.342, 3452.177, 55.978, 155.8),
        vec4(2675.496, 3464.226, 55.894, 155.1),
      },
      -- Truck arrival zone: driving the loaded truck into this box delivers the
      -- pallets (the server checks the truck against the same box).
      dockZone = { center = vec3(2688.7, 3457.4, 56.2), size = vec3(3.5, 19.0, 4.0), rotation = 247.3 },
      -- Pallet spots on the dock. The number of spots is the most pallets one
      -- order can bring.
      dockSpots  = {
        vec4(2683.291, 3462.601, 55.335, 247.3),  -- front 1
        vec4(2685.008, 3461.870, 55.335, 247.3),  -- front 2
        vec4(2686.707, 3461.169, 55.341, 247.3),  -- front 3
        vec4(2688.459, 3460.452, 55.335, 247.3),  -- front 4
        vec4(2690.181, 3459.735, 55.335, 247.3),  -- front 5
        vec4(2691.904, 3459.018, 55.335, 247.3),  -- front 6
        vec4(2693.626, 3458.302, 55.335, 247.3),  -- front 7
        vec4(2695.348, 3457.586, 55.335, 247.3),  -- front 8
        vec4(2697.071, 3456.869, 55.335, 247.3),  -- front 9
        vec4(2692.713, 3461.056, 55.341, 247.3),  -- back 6
        vec4(2694.435, 3460.340, 55.341, 247.3),  -- back 7
        vec4(2696.157, 3459.624, 55.341, 247.3),  -- back 8
        vec4(2697.880, 3458.907, 55.341, 247.3),  -- back 9
        vec4(2699.868, 3458.518, 54.638, 247.3),  -- lower level 1
        vec4(2699.074, 3456.620, 54.639, 247.3),  -- lower level 2
      },
      storageDrops = {
        -- Storage drop points: each carried box goes to a random one (6 piles of 4)
        vec4(2701.852, 3470.018, 56.512, 157.3),
        vec4(2702.083, 3470.620, 56.504, 157.3),
        vec4(2701.387, 3470.212, 56.504, 157.3),
        vec4(2701.594, 3470.785, 56.507, 157.3),
        vec4(2703.246, 3473.337, 56.507, 157.3),
        vec4(2703.477, 3473.939, 56.499, 157.3),
        vec4(2702.781, 3473.531, 56.499, 157.3),
        vec4(2702.988, 3474.105, 56.502, 157.3),
        vec4(2696.082, 3472.123, 56.507, 157.3),
        vec4(2696.312, 3472.726, 56.499, 157.3),
        vec4(2695.616, 3472.318, 56.499, 157.3),
        vec4(2695.823, 3472.891, 56.502, 157.3),
        vec4(2697.475, 3475.492, 56.507, 157.3),
        vec4(2697.706, 3476.095, 56.499, 157.3),
        vec4(2697.009, 3475.687, 56.499, 157.3),
        vec4(2697.216, 3476.260, 56.502, 157.3),
        vec4(2690.478, 3474.491, 56.507, 157.3),
        vec4(2690.708, 3475.094, 56.499, 157.3),
        vec4(2690.012, 3474.686, 56.499, 157.3),
        vec4(2690.219, 3475.259, 56.502, 157.3),
        vec4(2691.893, 3477.777, 56.507, 157.3),
        vec4(2692.123, 3478.379, 56.499, 157.3),
        vec4(2691.427, 3477.971, 56.499, 157.3),
        vec4(2691.634, 3478.545, 56.502, 157.3),
      },
    },
    youtool_vespucci = {
      warehouse  = 'terminal',
      dockCenter = vec3(105.6, -1755.9, 29.1),           -- middle of the dock
      -- Truck arrival zone: the drive-in lane along the dock. Driving the loaded
      -- truck into it delivers the pallets (the server checks the same box).
      dockZone = { center = vec3(109.2, -1753.9, 29.9), size = vec3(3.5, 19.0, 4.0), rotation = 50.0 },
      -- 'self' mode truck spawn spots (the first free one is used).
      truckSpawns = {
        vec4(122.573, -1767.480, 29.570, 319.6),
        vec4(118.533, -1764.372, 29.571, 321.3),
      },
      -- Pallet spots on the dock: a front row of 10, a back row behind 4-10 and
      -- two on the lower level. The number of spots is the most pallets one order can bring.
      dockSpots  = {
        vec4(112.816, -1760.418, 29.084, 50.0),  -- front 1
        vec4(111.393, -1759.210, 29.084, 50.0),  -- front 2
        vec4(109.979, -1758.037, 29.090, 50.0),  -- front 3
        vec4(108.519, -1756.832, 29.084, 50.0),  -- front 4
        vec4(107.087, -1755.637, 29.084, 50.0),  -- front 5
        vec4(105.654, -1754.441, 29.084, 50.0),  -- front 6
        vec4(104.222, -1753.246, 29.084, 50.0),  -- front 7
        vec4(102.790, -1752.051, 29.084, 50.0),  -- front 8
        vec4(101.357, -1750.855, 29.084, 50.0),  -- front 9
        vec4(99.925,  -1749.660, 29.084, 50.0),  -- front 10
        vec4(107.142, -1758.538, 29.090, 50.0),  -- back 4
        vec4(105.710, -1757.343, 29.090, 50.0),  -- back 5
        vec4(104.277, -1756.147, 29.090, 50.0),  -- back 6
        vec4(102.845, -1754.952, 29.090, 50.0),  -- back 7
        vec4(101.413, -1753.757, 29.090, 50.0),  -- back 8
        vec4(99.980,  -1752.561, 29.090, 50.0),  -- back 9
        vec4(98.548,  -1751.366, 29.090, 50.0),  -- back 10
        vec4(98.197,  -1751.600, 28.387, 50.0),  -- lower level 1
        vec4(99.519,  -1750.023, 28.388, 50.0),  -- lower level 2
      },
      -- Storage drop points: each carried box goes to a random one and stays
      -- visible for Config.Delivery.dropBoxTtlMs. 6 piles of 4.
      storageDrops = {
        -- pile A
        vec4(92.890, -1761.993, 30.261, 320.0),
        vec4(92.491, -1762.500, 30.253, 320.0),
        vec4(93.277, -1762.317, 30.253, 320.0),
        vec4(92.909, -1762.803, 30.256, 320.0),
        -- pile B
        vec4(90.574, -1764.749, 30.256, 320.0),
        vec4(90.175, -1765.256, 30.248, 320.0),
        vec4(90.961, -1765.073, 30.248, 320.0),
        vec4(90.593, -1765.559, 30.251, 320.0),
        -- pile C
        vec4(97.776, -1765.716, 30.256, 320.0),
        vec4(97.377, -1766.223, 30.248, 320.0),
        vec4(98.163, -1766.040, 30.248, 320.0),
        vec4(97.795, -1766.526, 30.251, 320.0),
        -- pile D
        vec4(95.446, -1768.520, 30.256, 320.0),
        vec4(95.047, -1769.027, 30.248, 320.0),
        vec4(95.833, -1768.844, 30.248, 320.0),
        vec4(95.465, -1769.330, 30.251, 320.0),
        -- pile E
        vec4(102.425, -1769.640, 30.256, 320.0),
        vec4(102.026, -1770.147, 30.248, 320.0),
        vec4(102.812, -1769.964, 30.248, 320.0),
        vec4(102.444, -1770.450, 30.251, 320.0),
        -- pile F
        vec4(100.099, -1772.358, 30.256, 320.0),
        vec4(99.700, -1772.865, 30.248, 320.0),
        vec4(100.486, -1772.682, 30.248, 320.0),
        vec4(100.118, -1773.168, 30.251, 320.0),
      },
    },
  },
}
