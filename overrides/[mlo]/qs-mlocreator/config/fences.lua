--[[
    Fences for the YMAP Creator's fence tool.

    A family is a look: the panels that make up a straight run and the gates that fit it. You draw
    a line on the ground and the tool fills every stretch with the family's panels — the longest
    that fit first, then shorter ones, and a last one overlapping the previous panel so a run never
    ends in a gap. How long a panel is, which way it runs and where its bottom is are all read
    from the model itself, so a family only has to name the models.

      label    what the dock shows
      panels   straight pieces, any order (the tool sorts them by length)
      gates    gates offered for this family. A string is one leaf; { 'left', 'right' } is a
               double gate placed side by side.
      post     optional: a post stood at every corner of the line

    Every name below is a vanilla model. A family whose models are all missing on a client is
    hidden there; add-on fences work the same way once their .ytyp is streamed.
]]

Config.YmapFences = {
    -- Fences are seen from further away than most props; a run that pops in at 100 m reads as a
    -- missing wall.
    lodDist = 150.0,
    -- Panels on a slope tilt with it up to this angle; steeper ground steps instead.
    maxSlope = 35.0,

    families = {
        {
            id = 'chainlink_tall',
            label = 'Maschendraht · 2,5 m',
            panels = { 'prop_fnclink_02a', 'prop_fnclink_02g' },
            gates = { 'prop_fnclink_02gate5', 'prop_fnclink_02gate1', 'prop_fnclink_02gate7', { 'prop_fnclink_02gate6_l', 'prop_fnclink_02gate6_r' } },
        },
        {
            id = 'chainlink_mid',
            label = 'Maschendraht · 1,6 m',
            panels = { 'prop_fnclink_07d', 'prop_fnclink_07c' },
            gates = { 'prop_fnclink_07gate1', 'prop_fnclink_07gate3', 'prop_fnclink_07gate2' },
        },
        {
            id = 'chainlink_low',
            label = 'Maschendraht · 1,1 m',
            panels = { 'prop_fnclink_01d', 'prop_fnclink_01c', 'prop_fnclink_01h' },
            gates = { 'prop_fnclink_01gate1' },
        },
        {
            id = 'chainlink_security',
            label = 'Sicherheits-Maschendraht · 3 m',
            panels = { 'prop_fnclink_06d', 'prop_fnclink_06b' },
            gates = { 'prop_fnclink_06gate3', 'prop_fnclink_06gate2' },
        },
        {
            id = 'chainlink_barbed',
            label = 'Maschendraht, Stacheldraht · 3,3 m',
            panels = { 'prop_fnclink_03c', 'prop_fnclink_03b', 'prop_fnclink_03d' },
            gates = { 'prop_fnclink_03gate1', 'prop_fnclink_03gate5' },
        },
        {
            id = 'chainlink_razor',
            label = 'Maschendraht, NATO-Draht · 3,8 m',
            panels = { 'prop_fnclink_03h', 'prop_fnclink_03g', 'prop_fnclink_03i' },
            gates = { 'prop_fnclink_03gate2' },
        },
        {
            id = 'chainlink_heavy',
            label = 'Schwerer Maschendraht · 3 m',
            panels = { 'prop_fnclink_04d', 'prop_fnclink_04c', 'prop_fnclink_04h' },
            gates = { 'prop_fnclink_04gate1' },
        },
        {
            id = 'industrial_mesh',
            label = 'Industriegitter · 4 m',
            panels = { 'prop_fnclink_09d', 'prop_fnclink_09b' },
            gates = { 'prop_fnclink_09gate1' },
        },
        {
            id = 'security_panel',
            label = 'Sicherheitspaneele · 2 m',
            panels = { 'prop_fncsec_01b', 'prop_fncsec_01a' },
            gates = { 'prop_fncsec_01gate' },
            post = 'prop_fncsec_01pole',
        },
        {
            id = 'wood_fence',
            label = 'Holzzaun · 1,7 m',
            panels = { 'prop_fncwood_08c', 'prop_fncwood_08a' },
            gates = { 'prop_fncwood_01gate', 'prop_fncwood_07gate1' },
        },
        {
            id = 'wood_boards',
            label = 'Holzbretter · 1,6 m',
            panels = { 'prop_fncwood_09d', 'prop_fncwood_09c', 'prop_fncwood_09a' },
            gates = { 'prop_fncwood_01gate' },
        },
        {
            id = 'wood_rail',
            label = 'Holzgeländer · 1,6 m',
            panels = { 'prop_fncwood_15b', 'prop_fncwood_15a' },
            gates = { 'prop_fncwood_07gate1' },
        },
        {
            id = 'iron_railing',
            label = 'Eisengeländer · 2,4 m',
            panels = { 'prop_fncres_06a' },
            gates = { { 'prop_fncres_06gatel', 'prop_fncres_06gater' }, 'prop_fncres_06gatel' },
        },
        {
            id = 'garden_railing',
            label = 'Gartengeländer · 2,5 m',
            panels = { 'prop_fncres_09a' },
            gates = { 'prop_fncres_09gate' },
        },
        {
            id = 'garden_low',
            label = 'Niedriger Gartenzaun · 1,2 m',
            panels = { 'prop_fncres_02b', 'prop_fncres_02a' },
            gates = { 'prop_fncres_02_gate1' },
        },
        {
            id = 'picket',
            label = 'Lattenzaun · 1 m',
            panels = { 'prop_fncres_03a' },
            gates = { 'prop_fncres_03gate1' },
        },
        {
            id = 'plywood',
            label = 'Sperrholz-Bauzaun · 2,3 m',
            panels = { 'prop_fncply_01b', 'prop_fncply_01a' },
            gates = { 'prop_fncply_01gate' },
            post = 'prop_fncply_01post',
        },
        {
            id = 'construction',
            label = 'Baustellengitter · 3 m',
            panels = { 'prop_fncconstruc_01d' },
            gates = {},
        },
        {
            id = 'farm',
            label = 'Weidezaun · 2 m',
            panels = { 'prop_fnc_farm_01d', 'prop_fnc_farm_01b' },
            gates = { 'prop_gate_farm_03' },
            post = 'prop_fnc_farm_01a',
        },
        {
            id = 'mesh_low',
            label = 'Niedriges Gitter · 1,3 m',
            panels = { 'prop_fnc_omesh_03a', 'prop_fnc_omesh_02a', 'prop_fnc_omesh_01a' },
            gates = {},
        },
        {
            id = 'corrugated',
            label = 'Wellblech · 2,4 m',
            panels = { 'prop_fnccorgm_04a' },
            gates = {},
        },
        {
            id = 'beach',
            label = 'Strandzaun · 1,7 m',
            panels = { 'prop_fncbeach_01a' },
            gates = {},
        },
    },

    -- Offered with every family, after its own: the wide ones a car drives through.
    gates = {
        'prop_facgate_08',
        'prop_lrggate_02',
        'prop_facgate_07b',
        'prop_gate_prison_01',
        'prop_gate_military_01',
        { 'prop_lrggate_01c_l', 'prop_lrggate_01c_r' },
        { 'prop_facgate_03_l', 'prop_facgate_03_r' },
        { 'prop_facgate_04_l', 'prop_facgate_04_r' },
        'prop_gate_farm_03',
    },
}
