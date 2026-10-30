Config = {}

-- Taste zum Öffnen (nur Polizei im Dienst). Zusätzlich: Laptop im Revier (ds_police).
Config.Key = 'F7'

-- Realistisch: der Computer ist im Streifenwagen eingebaut bzw. steht im Revier. false = überall mit F7
Config.NurFahrzeugOderRevier = true
Config.Fahrzeugklassen = { [18] = true } -- Einsatzfahrzeuge

Config.Title = 'LSPD · Mobile Data Terminal'

-- Ab welchem Rang (grade.level) darf man ...
Config.Permissions = {
    closeWarrant = 0,   -- Fahndung erledigen
    deleteNote = 2,     -- Notizen löschen
    kontoEinfrieren = 2, -- Bankkonto einfrieren/freigeben (ds_bank)
}

-- Haft nur verhängen, wenn die Person höchstens so weit entfernt ist (Meter)
Config.JailDistance = 10.0

-- Strafkatalog: config/strafkatalog.lua (erzeugt aus scripts/strafkatalog/gen.py, Übersicht: docs/STRAFKATALOG.md)
Config.PenalCode = Strafkatalog or {}
if not Strafkatalog then
    print('^1[ds_mdt] Strafkatalog fehlt – nach einem Update erst „refresh“, dann „restart ds_mdt“ (fxmanifest lädt config/strafkatalog.lua).^0')
end

-- Vergehen (ohne Verbrechen) werden in der Zelle im Revier abgesessen (ds_zellen), höchstens so viele Minuten
Config.ZelleMax = 30
