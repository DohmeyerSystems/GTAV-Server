Config = {}

-- Zellen anlegen/bearbeiten (/zellen)
Config.Recht = 'group.admin'

-- Längste Zellenstrafe vor Ort. Längere Haft: „Inhaftieren“ (Staatsgefängnis, xt-prison).
Config.MaxMinuten = 30

-- So nah muss der Beamte an der Zelle stehen, um jemanden einzusperren (Meter)
Config.Einweisung = 10.0

-- Standard-Größe einer neuen Zelle: so weit darf man sich vom Platz entfernen (Meter), sonst „Ausbruch“
Config.Radius = 2.0

-- Asservatenfach für Beschlagnahmtes: Fachnummer = FachBasis + Nummer der Einweisung
-- (öffnen an der Asservatenkammer im Revier, ox_inventory „policeevidence“)
Config.FachBasis = 5000

-- Illegales kommt beim Einsperren in die Asservatenkammer und bleibt dort (alles andere: Effekten, zurück bei Entlassung)
Config.Illegal = {
    items = {
        black_money = true, hackgeraet = true, lockpick = true, advancedlockpick = true,
        cannabis_samen = true, gras = true, gras_tuete = true, koks = true, koks_tuete = true, koks_ziegel = true,
    },
    muster = { '^WEAPON_', '^ammo%-' }, -- Waffen und Munition
}

-- Diese Items behält der Häftling (z. B. getragene Kleidungsstücke, falls nötig)
Config.Behalten = {}

-- Polizei = Jobs mit diesem Typ (wie ds_police)
Config.JobType = 'leo'
