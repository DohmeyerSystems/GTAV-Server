Config = {}

-- Öffnen per Taste (in den GTA-Einstellungen änderbar) oder /admintablet.
-- /admin, /noclip, /names, /blips gehören zu qbx_adminmenu und bleiben unberührt.
Config.Key = 'F10'
Config.Command = 'admintablet'

-- Rangstufen. Zuordnung über ACE in permissions.cfg:
--   add_ace group.support ds.admin.support allow
--   add_ace group.mod     ds.admin.mod allow
--   add_ace group.admin   ds.admin.admin allow
Config.Levels = {
    { level = 1, name = 'support', label = 'Support', ace = 'ds.admin.support' },
    { level = 2, name = 'mod', label = 'Moderator', ace = 'ds.admin.mod' },
    { level = 3, name = 'admin', label = 'Admin', ace = 'ds.admin.admin' },
}

-- Welche Stufe braucht welche Aktion? (1 = Support, 2 = Moderator, 3 = Admin)
Config.Actions = {
    -- Spieler
    teleportTo = 1, bring = 1, sendback = 1, revive = 1, heal = 1, uncuff = 1, message = 1, warn = 1,
    approveEntry = 1, whitelistAdd = 1,
    freeze = 2, spectate = 2, kick = 2, ban = 2, openInventory = 2, licence = 2, setDuty = 2,
    banPermanent = 3, setJob = 3, setGang = 3, money = 3, giveItem = 3, clearInventory = 3,
    characterKill = 3, giveVehicle = 3,
    noteAdd = 1, noteDelete = 1, ticket = 1,
    -- Offline-Charaktere
    offlineSearch = 1, offlineBan = 2, offlineMoney = 3,
    -- Fahrzeuge
    vehicleFix = 1, vehicleDelete = 1, vehicleFlip = 1, vehicleFuel = 1,
    vehicleSpawn = 2, vehicleCleanup = 2,
    -- Welt & Server
    announce = 2, weather = 3, time = 3, freezeTime = 3, blackout = 3,
    maintenance = 3, whitelistToggle = 3, entryApprovalToggle = 3, taxToggle = 3,
    -- Wirtschaft
    economyView = 2, taxCollect = 3, stateAccount = 3,
    -- Sanktionen
    bansView = 1, unban = 2, warningsView = 1, warningDelete = 3, whitelistView = 1, whitelistRemove = 2,
    -- Logs
    logsView = 1,
    -- Gangs (ds_gangs): ansehen, Anträge entscheiden, auflösen
    gangsView = 1, gangsManage = 2, gangDissolve = 3,
    -- Eigene Werkzeuge
    noclip = 1, names = 1, blips = 1, tpWaypoint = 1, coords = 1,
    godmode = 2, invisible = 2,
}

-- Rückkehr zur Position vor dem Holen/Teleportieren, max. so viele Einträge pro Spieler
Config.MaxBackPositions = 5

-- Wartungsmodus: Text für abgewiesene Spieler. Team mit dieser ACE kommt trotzdem rein.
Config.Maintenance = {
    bypassAce = 'ds.admin.support',
    message = 'Der Server ist gerade im Wartungsmodus. Bitte versuche es später erneut – Infos auf aurelia-life.de und im Discord: dsc.gg/aurelia-life',
}

-- Ban-Dauern im Auswahlfeld (Stunden, 0 = permanent)
Config.BanDurations = {
    { hours = 1, label = '1 Stunde' },
    { hours = 24, label = '1 Tag' },
    { hours = 72, label = '3 Tage' },
    { hours = 168, label = '1 Woche' },
    { hours = 720, label = '30 Tage' },
    { hours = 0, label = 'Permanent' },
}

-- Wetter-Auswahl (Renewed-Weathersync)
Config.WeatherTypes = {
    'EXTRASUNNY', 'CLEAR', 'CLOUDS', 'OVERCAST', 'SMOG', 'FOGGY', 'CLEARING',
    'RAIN', 'THUNDER', 'SNOWLIGHT', 'SNOW', 'BLIZZARD', 'XMAS', 'HALLOWEEN',
}

-- Schnellauswahl beim Fahrzeug-Spawn
Config.QuickVehicles = { 'police', 'police2', 'ambulance', 'sultan', 'adder', 'bati', 'sanchez', 'buzzard2' }

-- Aufräumen: nur leere Fahrzeuge in diesem Radius (Meter)
Config.CleanupRadius = { 50, 150, 500 }

-- "Fahrzeug schenken" stellt das Fahrzeug in diese Garage (qbx_garages)
Config.GiveVehicleGarage = 'motelgarage'
