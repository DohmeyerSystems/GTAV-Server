-- English (en) — prompt_mrpd_scripts
-- Flat keys. %s / %d are string.format args filled by loc('key', ...).
-- Copy this file to <lang>.lua and translate the values to add a language.
return {
    -- ── Shared ──
    no_access   = "You don't have access to this.",

    -- ── Debug / test commands (player-facing bits only) ──
    test_notify = 'Test notification — the notify bridge works.',
    test_target = 'Test target — the target bridge works.',

    -- ── Elevator ──
    elevator_moving       = 'The elevator is moving',
    elevator_select_floor = 'Select Floor',
    elevator_title        = 'Elevator Control',
    elevator_call         = 'Call Elevator',
    elevator_go_to        = 'Go to %s',
    elevator_floor_1      = 'Garage',
    elevator_floor_2      = 'Lobby',
    elevator_floor_3      = 'Bureau',
    elevator_floor_4      = 'Rooftop',
    elevator2_floor_1     = 'Floor 1',
    elevator2_floor_2     = 'Floor 2',
    elevator_error        = 'ERROR',   -- screen text while broken down
    shower_use            = 'Take a shower',
    shower_in_use         = 'Someone is already using this shower',
    shower_stop           = 'Stop showering',
    elevator_floor_restricted = 'Access to %s is restricted.',

    -- ── Gym ──

    -- ── Anims (job-gated animated props) ──
    anims_prop_not_found = 'Prop not found',
    anims_in_use         = 'Already in use',
    anims_no_access      = "You don't have access",
    anims_failed         = 'Failed to start animation',
    anims_cancel_keybind = 'Cancel MRPD animation',
    anims_sip_keybind    = 'Sip drink (MRPD)',
    anims_coffee_hint    = 'Coffee in hand — [G] sip, [X] drop',
    -- Prop labels: resolved via loc(spot.label). English works by fallback even without these;
    -- translators add entries keyed by the English label below.
    ['Gun Locker']          = 'Gun Locker',
    ['Change Locker']       = 'Change Locker',
    ['Evidence Locker']     = 'Evidence Locker',
    ['Evidence Plan Table'] = 'Evidence Plan Table',
    ['Evidence Shelf']      = 'Evidence Shelf',
    ['Body Cam Shelf']      = 'Body Cam Shelf',
    ['Tech Desk']           = 'Tech Desk',
    ['Drone Wall']          = 'Drone Wall',
    ['Get Coffee']          = 'Get Coffee',
    ['Interrogate']         = 'Interrogate',
    -- anims: duo scenes (interrogation)
    anims_duo_nobody    = 'No player within %s meters',
    anims_duo_pick      = 'Choose partner',
    anims_duo_busy      = 'Busy — finish the current interaction first',
    anims_duo_started   = 'E — actions, X — stop',
    anims_duo_menu      = 'Interrogation',
    anims_duo_stop      = 'Stop scene',
    anims_duo_beat      = 'Assault %s',
    anims_duo_menu_key  = 'Duo scene: actions menu',
    anims_duo_stopped   = 'Scene stopped',
    anims_duo_no_exit   = 'You cannot leave while being questioned',
    anims_duo_locked    = 'You are being questioned',
    ['Convoy']            = 'Convoy',
    anims_convoy_started  = 'X — release',
    anims_convoy_stopped  = 'Convoy released',
    anims_convoy_busy     = 'Busy — finish the current interaction first',
    anims_convoy_denied   = 'You cannot convoy this person',
    anims_convoy_no_exit = 'You cannot free yourself',
    anims_convoy_held    = 'You are being escorted',
    ['Seat inmate']       = 'Seat inmate',
    ['Pick up inmate']    = 'Pick up inmate',
    anims_bench_parked    = 'Inmate seated — any officer can collect them',

    -- ── Custody (mugshot, briefing room/TV, memorial) ──
    custody_pay_respect   = '[F] Pay Respect',
    custody_toggle_layout = 'Toggle Room Layout',
    custody_brief_tv      = 'Briefing TV',
    custody_no_access     = 'No access',
    custody_use_laptop    = 'Use Laptop',
    custody_set_url       = 'Set TV URL',
    custody_url_hint      = 'Discord CDN image or video URL',
    custody_add_text      = 'Add Text',
    custody_edit_text     = 'Edit Text',
    custody_add_image     = 'Add Image',
    custody_image_hint    = "Discord CDN — uses image's natural size",
    custody_f_url         = 'URL',
    custody_f_text        = 'Text',
    custody_f_size        = 'Size',
    custody_f_image_url   = 'Image URL',
    custody_url_rejected  = 'URL rejected — must be a Discord CDN image or video',
    custody_wb_full       = 'Whiteboard full — clear it first',
    custody_img_rejected  = 'Image URL rejected — must be on the whitelist',

    -- ── Training (range / killhouse) ──
    -- Notify titles
    range_title_training       = 'Training',
    range_title_killhouse      = 'Killhouse',
    range_title_range          = 'Range',
    range_title_shooting_range = 'Shooting Range',
    -- Team colors (passed as %s arg to joined/left)
    range_team_red  = 'Red',
    range_team_blue = 'Blue',
    -- Server notify keys
    range_no_instructor        = 'No instructor access',
    range_weapon_inv_full      = 'Inventory full — the training weapon could not be added',
    range_cannot_join_active   = 'Cannot join during active game',
    range_team_full            = 'Team is full',
    range_joined_team          = 'Joined %s team',
    range_left_team            = 'Left %s team',
    range_cannot_config_active = 'Cannot change config during active game',
    range_cannot_config_kh     = 'Cannot change config — players in killhouse',
    range_start_team_only      = 'Start is only available in team mode',
    range_cannot_switch_active = 'Cannot switch — team game is active',
    range_cannot_switch_kh     = 'Cannot switch — players in killhouse',
    range_switched_kh          = 'Switched to killhouse mode',
    -- Killhouse client notify
    range_kh_shoot_to_begin    = 'Shoot a target to begin',
    range_kh_disqualified      = 'Disqualified — %d/%d targets hit',
    range_kh_all_hit           = 'All targets hit — exit the area!',
    range_kh_lap_ranked        = '#%d — %.2fs',
    range_kh_lap_unranked      = '%.2fs — not on the board',
    -- HUD (combat training)
    range_hud_round            = 'ROUND %d',
    range_hud_go               = 'GO!',
    range_hud_round_over       = 'ROUND OVER',
    range_hud_match_over       = 'MATCH OVER',
    range_hud_draw             = 'DRAW',
    range_hud_team_wins        = '%s WINS',
    range_hud_score            = 'Red %d  —  %d Blue',
    range_hud_exit_now         = 'EXIT NOW',
    range_hud_shoot_to_begin   = 'SHOOT TARGET TO BEGIN',
    -- ox_target labels
    range_target_instructor_panel = 'Instructor Panel',
    range_target_switch_to        = 'Switch to %s',
    range_target_officer_lookup   = 'Officer Lookup',
    range_target_train_with       = 'Train with %s',
    -- Shooting range client notify
    range_lookup_not_ready     = 'Lookup not ready',
    range_not_calibrated       = 'Monitor screen not calibrated',
    range_selected             = 'Selected: %s',
    range_no_targets           = 'No targets available',
    range_shoot_to_start       = 'Shoot a target to start the timer',
    range_drill_complete       = 'Complete -- %.2fs | %d%% accuracy',
    range_drill_time_expired   = 'Time expired -- %d/%d hits',
    range_drill_cancelled      = 'Drill cancelled',
    range_stall_occupied       = 'Stall occupied',
    range_lap_ranked           = '#%d -- %.2fs (%d%% accuracy)',
    range_lap_unranked         = '%.2fs (%d%% accuracy)',
    -- Weapon labels (for future translators; use-sites pass sel.label directly for now)
    range_weapon_combat_pistol = 'Combat Pistol',
    range_weapon_smg           = 'SMG',
    range_weapon_carbine_rifle = 'Carbine Rifle',
    range_weapon_pump_shotgun  = 'Pump Shotgun',
    range_weapon_sniper_rifle  = 'Sniper Rifle',

    -- ── Banners (exterior IPL toggle) ──
    banners_target   = 'Toggle Banners',
    banners_enabled  = 'Banners enabled',
    banners_disabled = 'Banners disabled',
}
