-- MRI SCANNER — sliding bed + scan. (OPEN config)
-- The bed is a static interior entity of the MLO. While a patient uses it the
-- static bed is hidden and a networked copy (owned by the patient's client) slides
-- into the bore, so every player sees the same smooth movement.
Config.MRI = {
    bedModel = 'prompt_pill_s_hsp_prop_mri_machine_bed',   -- MLO bed archetype (hidden + re-spawned)

    -- Bed positions. outside = where the static bed rests, inside = fully in the bore.
    bedOutsideCoords = vec3(326.203, -601.827, 43.172),
    bedInsideCoords  = vec3(327.222, -602.198, 43.172),
    bedHeading       = 250.0,                              -- Z rotation -110 in the ytyp

    -- Interaction zones (Target bridge box zones; [E] prompt fallback without a target resource).
    patientZone = {                                        -- "Lie on the MRI bed"
        coords   = vec3(326.203, -601.827, 43.172),
        size     = vec3(1.4, 2.6, 2.0),
        rotation = 250.0,
        promptDistance = 1.8,   -- no target resource: the [E] prompt shows within this radius of the bed
    },
    operatorZone = {                                       -- "MRI controls" — the control room console
        coords = vec3(326.639, -597.786, 43.139),
        radius = 1.2,
    },

    -- Who may operate the controls: false = anyone (default); true = medical staff only
    -- (Config.access: EMS jobs on a framework, the pillbox.access ACE on standalone).
    -- The owner hook  mri.controls.canOperate  (hooks/) is AND-ed on top either way.
    operatorAccess = false,

    slideDuration = 3000,    -- ms, bed in/out
    scanDuration  = 10000,   -- ms, scan length (progress circle on the patient)

    -- Pulsing light inside the bore while scanning (drawn by every nearby client).
    scanLight = {
        coords    = vec3(328.901, -602.819, 43.372),
        color     = { r = 50, g = 140, b = 255 },
        range     = 3.0,
        intensity = 5.0,
        flashHz   = 3.0,
    },

    -- Patient on the bed: attached to the bed entity + this clip.
    patientAnim     = { dict = 'anim@gangops@morgue@table@', name = 'body_search' },
    patientOffset   = vec3(0.0, 0.8, 0.95),   -- x/y/z relative to the bed (tune with /pillbox_mri_offset)
    patientRotation = vec3(0.0, 0.0, 180.0),
}
