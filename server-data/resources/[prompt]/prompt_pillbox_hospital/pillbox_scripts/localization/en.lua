-- English (en) — prompt_pillbox_hospital
-- Flat keys. %s / %d are string.format args filled by loc('key', ...).
-- Copy this file to <lang>.lua and translate the values to add a language.
return {
    -- ── Shared ──
    no_access   = "You don't have access to this.",

    -- ── Debug / test commands (player-facing bits only) ──
    test_notify = 'Test notification — the notify bridge works.',
    test_target = 'Test target — the target bridge works.',

    -- ── MRI ──
    mri_title           = 'MRI Scanner',
    mri_target_lie      = 'Lie on the MRI bed',
    mri_target_controls = 'MRI controls',
    mri_move_in         = 'Slide bed into the scanner',
    mri_move_out        = 'Slide bed out',
    mri_start_scan      = 'Start scan',
    mri_release         = 'Release patient',
    mri_scanning        = 'Scanning…',
    mri_scan_complete   = 'MRI scan complete',
    mri_bed_moving      = 'The bed is moving…',
    mri_in_use          = 'The MRI is in use',
    mri_no_patient      = 'No patient on the bed',
    mri_get_up_hint     = 'Press [BACKSPACE] to get up',
    mri_spawn_failed    = 'The MRI bed could not be prepared — try again',

    -- ── Elevator ──
    elevator_target     = 'Use elevator',
    elevator_title      = 'PILLBOX HILL',
    elevator_subtitle   = 'MEDICAL CENTER',
    elevator_current    = 'Current floor',
    elevator_here       = 'You are here',
    elevator_go         = 'Select',
    elevator_close      = 'Close',
    elevator_denied     = 'You cannot travel to that floor',
    elevator_floor_b2   = 'Lower Level 2',
    elevator_floor_b1   = 'Lower Level 1',
    elevator_floor_main = 'Main Floor',
    elevator_floor_roof = 'Rooftop',
}
