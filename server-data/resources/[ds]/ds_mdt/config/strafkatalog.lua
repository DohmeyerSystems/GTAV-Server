-- Strafkatalog San Andreas (amerikanisch, angelehnt an das kalifornische Recht).
-- Erzeugt aus scripts/strafkatalog/gen.py – dort ändern und neu erzeugen, dann stimmt auch docs/STRAFKATALOG.md.
-- Wird geladen von ds_mdt (Strafen in der Akte) und ds_billing (Strafzettel = alle Infractions).
--
-- klasse: I = Infraction (nur Bußgeld), M = Misdemeanor (Haft in der Zelle im Revier, ds_zellen),
--         F = Felony (Haft im Staatsgefängnis, xt-prison). fine = $, jail = Minuten.
-- fs/ws = Führerschein/Waffenschein einziehen (Hinweis im MDT), hinweis = Zusatz für den Beamten.

Strafkatalog = {
    -- Verkehr (Vehicle Code)
    { id = 'VC 22350a', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Geschwindigkeit bis 20 km/h zu schnell', fine = 150, jail = 0 },
    { id = 'VC 22350b', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Geschwindigkeit 21–40 km/h zu schnell', fine = 400, jail = 0 },
    { id = 'VC 22350c', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Geschwindigkeit über 40 km/h zu schnell', fine = 1000, jail = 0 },
    { id = 'VC 21453', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Rotlichtverstoß', fine = 350, jail = 0 },
    { id = 'VC 22500', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Falschparken / Halteverbot', fine = 100, jail = 0 },
    { id = 'VC 23123', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Handy am Steuer', fine = 250, jail = 0 },
    { id = 'VC 27315', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Nicht angeschnallt', fine = 100, jail = 0 },
    { id = 'VC 4000', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Fahrzeug nicht zugelassen', fine = 500, jail = 0 },
    { id = 'VC 16028', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Fahren ohne Versicherung', fine = 1000, jail = 0 },
    { id = 'VC 24252', klasse = 'I', category = 'Verkehr (Vehicle Code)', label = 'Fahrzeug nicht verkehrssicher / HU überzogen', fine = 200, jail = 0 },
    { id = 'VC 12500', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Fahren ohne Führerschein (oder ohne nötige Klasse)', fine = 1500, jail = 5 },
    { id = 'VC 14601', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Fahren trotz Führerscheinentzug', fine = 3000, jail = 15 },
    { id = 'VC 2800', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Nicht anhalten trotz Aufforderung der Polizei', fine = 2500, jail = 10 },
    { id = 'VC 20002', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Unfallflucht (nur Sachschaden)', fine = 2000, jail = 10 },
    { id = 'VC 23103', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Rücksichtsloses Fahren', fine = 2000, jail = 10, fs = true },
    { id = 'VC 23109', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Illegales Straßenrennen', fine = 3000, jail = 15, fs = true },
    { id = 'VC 23152', klasse = 'M', category = 'Verkehr (Vehicle Code)', label = 'Fahren unter Alkohol oder Drogen (DUI)', fine = 2500, jail = 15, fs = true },
    { id = 'VC 2800.2', klasse = 'F', category = 'Verkehr (Vehicle Code)', label = 'Flucht vor der Polizei mit Gefährdung anderer', fine = 7500, jail = 35, fs = true },
    { id = 'VC 20001', klasse = 'F', category = 'Verkehr (Vehicle Code)', label = 'Unfallflucht mit Verletzten', fine = 10000, jail = 45, fs = true },
    -- Öffentliche Ordnung
    { id = 'PC 415', klasse = 'I', category = 'Öffentliche Ordnung', label = 'Ruhestörung / Störung der öffentlichen Ordnung', fine = 300, jail = 0 },
    { id = 'PC 647f', klasse = 'I', category = 'Öffentliche Ordnung', label = 'Öffentliche Trunkenheit', fine = 250, jail = 0 },
    { id = 'PC 602', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Hausfriedensbruch / unbefugtes Betreten', fine = 1000, jail = 5 },
    { id = 'PC 594', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Sachbeschädigung, Vandalismus, Graffiti', fine = 1000, jail = 5, hinweis = 'zusätzlich Schadensersatz per Rechnung' },
    { id = 'PC 422', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Bedrohung', fine = 2000, jail = 10 },
    { id = 'PC 148', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Widerstand gegen / Behinderung von Beamten', fine = 2500, jail = 15 },
    { id = 'PC 148.9', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Falsche Angaben zur Identität gegenüber der Polizei', fine = 1500, jail = 10 },
    { id = 'PC 148.3', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Missbrauch des Notrufs', fine = 2000, jail = 10 },
    { id = 'PC 166', klasse = 'M', category = 'Öffentliche Ordnung', label = 'Verstoß gegen eine gerichtliche Anordnung', fine = 2000, jail = 10 },
    -- Gewalt
    { id = 'PC 240', klasse = 'M', category = 'Gewalt', label = 'Tätlicher Angriff ohne Verletzung (Assault)', fine = 1500, jail = 10 },
    { id = 'PC 242', klasse = 'M', category = 'Gewalt', label = 'Körperverletzung (Battery)', fine = 2500, jail = 15 },
    { id = 'PC 236', klasse = 'M', category = 'Gewalt', label = 'Freiheitsberaubung', fine = 3000, jail = 20 },
    { id = 'PC 243b', klasse = 'F', category = 'Gewalt', label = 'Körperverletzung an Polizei oder Rettungskräften', fine = 7500, jail = 40 },
    { id = 'PC 245', klasse = 'F', category = 'Gewalt', label = 'Angriff mit tödlicher Waffe', fine = 10000, jail = 45 },
    { id = 'PC 207', klasse = 'F', category = 'Gewalt', label = 'Entführung', fine = 15000, jail = 60 },
    { id = 'PC 210.5', klasse = 'F', category = 'Gewalt', label = 'Geiselnahme', fine = 20000, jail = 75 },
    { id = 'PC 192', klasse = 'F', category = 'Gewalt', label = 'Totschlag', fine = 20000, jail = 75 },
    { id = 'PC 664/187', klasse = 'F', category = 'Gewalt', label = 'Versuchter Mord', fine = 25000, jail = 90 },
    { id = 'PC 187', klasse = 'F', category = 'Gewalt', label = 'Mord', fine = 50000, jail = 120 },
    -- Eigentum
    { id = 'PC 488', klasse = 'M', category = 'Eigentum', label = 'Diebstahl (Wert bis $950)', fine = 1000, jail = 5 },
    { id = 'PC 496', klasse = 'M', category = 'Eigentum', label = 'Hehlerei (Ankauf gestohlener Ware)', fine = 2500, jail = 15 },
    { id = 'PC 487', klasse = 'F', category = 'Eigentum', label = 'Schwerer Diebstahl (Wert über $950)', fine = 5000, jail = 30 },
    { id = 'VC 10851', klasse = 'F', category = 'Eigentum', label = 'Fahrzeugdiebstahl', fine = 6000, jail = 30 },
    { id = 'PC 470', klasse = 'F', category = 'Eigentum', label = 'Urkundenfälschung', fine = 5000, jail = 30 },
    { id = 'PC 503', klasse = 'F', category = 'Eigentum', label = 'Unterschlagung / Veruntreuung', fine = 5000, jail = 30 },
    { id = 'PC 459', klasse = 'F', category = 'Eigentum', label = 'Einbruch', fine = 7500, jail = 35 },
    { id = 'PC 211', klasse = 'F', category = 'Eigentum', label = 'Raub / Ladenüberfall', fine = 10000, jail = 45 },
    { id = 'PC 211a', klasse = 'F', category = 'Eigentum', label = 'Bewaffneter Raub auf Bank oder Juwelier', fine = 25000, jail = 75 },
    -- Waffen
    { id = 'PC 417', klasse = 'M', category = 'Waffen', label = 'Ziehen oder Vorzeigen einer Waffe zur Einschüchterung', fine = 2500, jail = 15, ws = true },
    { id = 'PC 25400', klasse = 'M', category = 'Waffen', label = 'Tragen einer Schusswaffe ohne Waffenschein', fine = 3000, jail = 15, hinweis = 'Waffe beschlagnahmen' },
    { id = 'PC 29800', klasse = 'F', category = 'Waffen', label = 'Waffenbesitz trotz Verbot / illegale Waffe', fine = 7500, jail = 35, ws = true, hinweis = 'Waffe beschlagnahmen' },
    { id = 'PC 246', klasse = 'F', category = 'Waffen', label = 'Schüsse auf bewohnte Gebäude oder Fahrzeuge', fine = 10000, jail = 45, ws = true },
    { id = 'PC 30605', klasse = 'F', category = 'Waffen', label = 'Besitz einer Kriegswaffe (vollautomatisch)', fine = 15000, jail = 60, ws = true, hinweis = 'Waffe beschlagnahmen' },
    { id = 'PC 26500', klasse = 'F', category = 'Waffen', label = 'Illegaler Waffenhandel', fine = 15000, jail = 60, ws = true },
    -- Drogen (Health & Safety Code)
    { id = 'HS 11357', klasse = 'I', category = 'Drogen (Health & Safety Code)', label = 'Cannabis über der erlaubten Menge (Eigenbedarf)', fine = 500, jail = 0, hinweis = 'Cannabis beschlagnahmen' },
    { id = 'HS 11350', klasse = 'M', category = 'Drogen (Health & Safety Code)', label = 'Besitz harter Drogen (Kokain u. a.)', fine = 2500, jail = 15, hinweis = 'Drogen beschlagnahmen' },
    { id = 'HS 11358', klasse = 'M', category = 'Drogen (Health & Safety Code)', label = 'Illegaler Cannabis-Anbau', fine = 4000, jail = 20, hinweis = 'Pflanzen vernichten' },
    { id = 'HS 11359', klasse = 'M', category = 'Drogen (Health & Safety Code)', label = 'Cannabis-Besitz zum Verkauf', fine = 3000, jail = 20, hinweis = 'Drogen beschlagnahmen' },
    { id = 'HS 11351', klasse = 'F', category = 'Drogen (Health & Safety Code)', label = 'Besitz harter Drogen zum Verkauf', fine = 10000, jail = 45, hinweis = 'Drogen beschlagnahmen' },
    { id = 'HS 11352', klasse = 'F', category = 'Drogen (Health & Safety Code)', label = 'Handel mit / Transport harter Drogen', fine = 15000, jail = 60, hinweis = 'Drogen beschlagnahmen' },
    { id = 'HS 11379.6', klasse = 'F', category = 'Drogen (Health & Safety Code)', label = 'Herstellung von Drogen (Labor)', fine = 20000, jail = 75, hinweis = 'Labor räumen, Ware beschlagnahmen' },
    -- Staat, Justiz und Geld
    { id = 'PC 32', klasse = 'M', category = 'Staat, Justiz und Geld', label = 'Begünstigung (Hilfe nach der Tat)', fine = 2500, jail = 15 },
    { id = 'PC 538d', klasse = 'M', category = 'Staat, Justiz und Geld', label = 'Sich als Polizist ausgeben', fine = 3000, jail = 20 },
    { id = 'PC 67', klasse = 'F', category = 'Staat, Justiz und Geld', label = 'Bestechung eines Beamten', fine = 10000, jail = 40 },
    { id = 'PC 4532', klasse = 'F', category = 'Staat, Justiz und Geld', label = 'Flucht aus Haft oder Gewahrsam', fine = 10000, jail = 45 },
    { id = 'PC 186.10', klasse = 'F', category = 'Staat, Justiz und Geld', label = 'Geldwäsche', fine = 15000, jail = 45, hinweis = 'Schwarzgeld beschlagnahmen' },
    { id = 'PC 186.22', klasse = 'F', category = 'Staat, Justiz und Geld', label = 'Bandenkriminalität (Tat für eine Gang, zusätzlich)', fine = 10000, jail = 30 },
}

StrafkatalogKlassen = { I = 'Infraction', M = 'Misdemeanor', F = 'Felony' }
