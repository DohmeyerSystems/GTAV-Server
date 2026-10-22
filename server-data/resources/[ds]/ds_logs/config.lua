Config = {}

-- Die Webhook-URL steht NICHT hier, sondern in server-data/secrets.cfg:
--   set ds_logs:webhook "https://discord.com/api/webhooks/..."
-- Ohne Webhook wird nur in die Server-Konsole geloggt.
Config.WebhookConvar = 'ds_logs:webhook'

Config.Username = 'Server-Logs'

-- Bündeln: alle X ms bis zu 10 Einträge in einer Discord-Nachricht senden
Config.FlushInterval = 2000

-- Kategorien: Anzeigename + Farbe (Dezimalwert) im Discord-Embed.
-- Unbekannte Kategorien werden grau angezeigt.
Config.Categories = {
    charakter = { label = 'Charakter', color = 3447003 },   -- blau
    whitelist = { label = 'Whitelist', color = 10181046 },  -- lila
    einreise  = { label = 'Einreise', color = 1752220 },    -- türkis
    medizin   = { label = 'Medizin', color = 15158332 },    -- rot
    rechnung  = { label = 'Rechnung', color = 15844367 },   -- gelb
    support   = { label = 'Support', color = 3066993 },     -- grün
    team      = { label = 'Team-Aktion', color = 15105570 },-- orange
    fahrzeug  = { label = 'Fahrzeug', color = 9936031 },    -- graublau
    admin     = { label = 'Admin', color = 15548997 },      -- kräftig rot
    arbeit    = { label = 'Arbeit', color = 3066993 },       -- grün
    wirtschaft = { label = 'Wirtschaft', color = 15844367 }, -- gelb (Haushalt, Budgets, Startkapital)
}

-- Diese Kategorien werden NICHT nach Discord geschickt (nur Konsole), z. B. bei viel Spam
Config.ConsoleOnly = {
    -- charakter = true,
}
