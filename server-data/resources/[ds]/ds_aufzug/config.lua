Config = {}

-- Team-Recht für /aufzug (Aufzüge und Etagen anlegen)
Config.Recht = 'group.admin'

Config.Reichweite = 1.6      -- Meter: ab hier erscheint „[E] Aufzug“ an einem Haltepunkt
Config.MaxEtagen = 30

-- Kabine: fährt wirklich von Etage zu Etage, wer drin ist, fährt mit
Config.ProEtage = 2.2        -- Sekunden Fahrt je Etage
Config.TuerSchliessen = 1.2  -- Sekunden vom Schließen der Türen bis zur Abfahrt
Config.TuerOffen = 7         -- Sekunden, die die Türen offen bleiben (jeder Einstieg verlängert auf mind. 3 s)
Config.MaxPersonen = 8       -- je Kabine
Config.OhneZiel = 40         -- Sekunden: wer so lange ohne gewählte Etage in der stehenden Kabine bleibt, steigt aus
Config.Schacht = 40.0        -- Meter unter der untersten Etage: hier warten Fahrgäste unsichtbar (hören sich gegenseitig)
Config.DingRadius = 14.0     -- Gong und Türgeräusch für Umstehende

-- Schlüsselkarte (Item): Etagen mit Karte öffnen nur mit passender Karte (Metadaten code)
Config.KartenItem = 'aufzugkarte'
Config.KartenProEtage = 25   -- höchstens so viele Karten auf einmal ausstellen (je Ausstellung)

-- Inhaber einer Firmen-Etage: dieses Recht in ds_firmen darf Zugang, Karten und Personen verwalten
Config.FirmenRecht = 'firma.profil'
