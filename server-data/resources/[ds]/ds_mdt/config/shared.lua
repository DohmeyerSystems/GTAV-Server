Config = {}

-- Taste zum Öffnen (nur Polizei im Dienst). Zusätzlich: Laptop im Revier (ds_police).
Config.Key = 'F7'

Config.Title = 'LSPD · Mobile Data Terminal'

-- Ab welchem Rang (grade.level) darf man ...
Config.Permissions = {
    closeWarrant = 0,   -- Fahndung erledigen
    deleteNote = 2,     -- Notizen löschen
}

-- Haft nur verhängen, wenn die Person höchstens so weit entfernt ist (Meter)
Config.JailDistance = 10.0

-- Strafkatalog: config/strafkatalog.lua (erzeugt aus scripts/strafkatalog/gen.py, Übersicht: docs/STRAFKATALOG.md)
Config.PenalCode = Strafkatalog

-- Misdemeanors (ohne Felony) werden in der Zelle im Revier abgesessen (ds_zellen), höchstens so viele Minuten
Config.ZelleMax = 30
