-- BANNERS — exterior banners IPL with a synced on/off toggle. (OPEN config)
-- The banners are the `prompt_mrpd_exterior_banners` ymap (an IPL) shipped in the prompt_mrpd map.
-- State is server-authoritative (GlobalState) so it's identical for everyone, incl. players who
-- join AFTER a toggle, and (optionally) survives restarts via KVP.
Config.Banners = {
    ipl     = 'prompt_mrpd_exterior_banners',   -- the toggleable IPL (ymap name, no extension)
    default = true,                             -- initial state on first run / when nothing saved
    persist = true,                             -- KVP-persist the toggle across server restarts

    -- Toggle interaction point (ox_target / qb-target sphere via the Target bridge).
    point = {
        coords = vec3(443.18765258789, -990.26953125, 28.914165496826),
        radius = 1.2,
    },

    -- Who may toggle (ANY of these passes):
    --   • police access  — Config.access (job/grade, or mrpd.access ACE on standalone) via Framework.HasAccess
    --   • adminAce        — a dedicated admin ACE (grant to group.admin in server.cfg)
    --   • instructorAce   — reuse the training instructor ACE
    adminAce      = 'mrpd.banners',
    instructorAce = 'mrpd.training.instructor',
}
