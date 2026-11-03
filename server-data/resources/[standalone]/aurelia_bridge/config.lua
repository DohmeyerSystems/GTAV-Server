Config = {}

-- MUSS identisch mit FIVEM_BRIDGE_TOKEN in der .env des Bots sein!
-- Lang und zufällig wählen (mind. 32 Zeichen). Gehört eigentlich nicht ins Repo –
-- alternativ in secrets.cfg setzen: set aurelia_bridge_token "..." (hat Vorrang).
Config.Token = '0ab5484c60f9dddfaafe52c15d0713a1c1dc8a3b87aa46c531ac4c63cd52a0ad'

-- Nur Anfragen von diesen IPs annehmen (leer = alle).
-- Läuft der Bot auf demselben Server: { '127.0.0.1' }
Config.AllowedIPs = { '127.0.0.1' }

-- Ankündigungen: dasselbe Banner wie im Admin-Tablet (ds_admin).
-- Fällt auf den Chat zurück, wenn ds_admin nicht läuft.
Config.AnnounceEvent = 'ds_admin:client:announce'
Config.AnnounceChatPrefix = '[ANKÜNDIGUNG]'

-- Kategorie in ds_logs (landet im selben Discord-Log wie das Admin-Tablet)
Config.LogCategory = 'admin'
