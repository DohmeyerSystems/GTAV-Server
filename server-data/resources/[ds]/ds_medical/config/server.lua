ServerConfig = {}

-- Diese Items gehen beim Krankenhaus-Respawn verloren ("illegale Items").
-- Bei Wiederbelebung durch den Rettungsdienst bleibt alles erhalten.
ServerConfig.IllegalItems = {
    'black_money', 'lockpick', 'advancedlockpick', 'jammer', 'gatecrack', 'cryptostick', 'trojan_usb',
    'security_card_01', 'security_card_02', 'drill', 'thermite', 'electronickit',
    'crack_baggy', 'cokebaggy', 'coke_brick', 'coke_small_brick', 'xtcbaggy', 'meth', 'oxy',
    'weed_ak47', 'weed_skunk', 'weed_amnesia', 'weed_brick', 'joint',
    'weed_ak47_seed', 'weed_skunk_seed', 'weed_amnesia_seed',
    'diamond', 'rolex', 'goldbar', 'goldchain', '10kgoldchain', 'diamond_ring', -- Diebesgut
    -- ds_krimi
    'cannabis_samen', 'cannabis_knospe', 'gras_tuete', 'koks_ziegel', 'koks_tuete', 'hackgeraet', 'darknet_stick',
}

-- Waffen und Munition gelten als illegal. Ausnahmen:
--   * Spieler mit Waffenschein: registrierte Waffen (legal gekauft) und Munition
--   * Spieler dieser Jobs (z. B. Polizei mit Dienstwaffe)
ServerConfig.WeaponsAreIllegal = true
ServerConfig.WeaponExemptJobs = { police = true }
