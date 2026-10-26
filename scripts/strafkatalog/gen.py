# Strafkatalog San Andreas (aus dem Repo-Hauptordner ausführen: python3 scripts/strafkatalog/gen.py) – erzeugt ds_mdt/config/strafkatalog.lua und docs/STRAFKATALOG.md
# Felder: id, klasse (I/M/F), label, fine, jail, fs (Führerschein einziehen), ws (Waffenschein einziehen), hinweis
K = []
def kat(name, liste):
    for e in liste:
        d = dict(zip(['id', 'klasse', 'label', 'fine', 'jail'], e[:5]))
        d.update(e[5] if len(e) > 5 else {})
        d['category'] = name
        K.append(d)

kat('Verkehr', [
    ('VC 22350a', 'I', 'Geschwindigkeit bis 20 km/h zu schnell', 150, 0),
    ('VC 22350b', 'I', 'Geschwindigkeit 21–40 km/h zu schnell', 400, 0),
    ('VC 22350c', 'I', 'Geschwindigkeit über 40 km/h zu schnell', 1000, 0),
    ('VC 21453', 'I', 'Rotlichtverstoß', 350, 0),
    ('VC 22500', 'I', 'Falschparken / Halteverbot', 100, 0),
    ('VC 23123', 'I', 'Handy am Steuer', 250, 0),
    ('VC 27315', 'I', 'Nicht angeschnallt', 100, 0),
    ('VC 4000', 'I', 'Fahrzeug nicht zugelassen', 500, 0),
    ('VC 16028', 'I', 'Fahren ohne Versicherung', 1000, 0),
    ('VC 24252', 'I', 'Fahrzeug nicht verkehrssicher / HU überzogen', 200, 0),
    ('VC 12500', 'M', 'Fahren ohne Führerschein (oder ohne nötige Klasse)', 1500, 5),
    ('VC 14601', 'M', 'Fahren trotz Führerscheinentzug', 3000, 15),
    ('VC 2800', 'M', 'Nicht anhalten trotz Aufforderung der Polizei', 2500, 10),
    ('VC 20002', 'M', 'Unfallflucht (nur Sachschaden)', 2000, 10),
    ('VC 23103', 'M', 'Rücksichtsloses Fahren', 2000, 10, {'fs': True}),
    ('VC 23109', 'M', 'Illegales Straßenrennen', 3000, 15, {'fs': True}),
    ('VC 23152', 'M', 'Fahren unter Alkohol oder Drogen (DUI)', 2500, 15, {'fs': True}),
    ('VC 2800.2', 'F', 'Flucht vor der Polizei mit Gefährdung anderer', 7500, 35, {'fs': True}),
    ('VC 20001', 'F', 'Unfallflucht mit Verletzten', 10000, 45, {'fs': True}),
])
kat('Öffentliche Ordnung', [
    ('PC 415', 'I', 'Ruhestörung / Störung der öffentlichen Ordnung', 300, 0),
    ('PC 647f', 'I', 'Öffentliche Trunkenheit', 250, 0),
    ('PC 602', 'M', 'Hausfriedensbruch / unbefugtes Betreten', 1000, 5),
    ('PC 594', 'M', 'Sachbeschädigung, Vandalismus, Graffiti', 1000, 5, {'hinweis': 'zusätzlich Schadensersatz per Rechnung'}),
    ('PC 422', 'M', 'Bedrohung', 2000, 10),
    ('PC 148', 'M', 'Widerstand gegen / Behinderung von Beamten', 2500, 15),
    ('PC 148.9', 'M', 'Falsche Angaben zur Identität gegenüber der Polizei', 1500, 10),
    ('PC 148.3', 'M', 'Missbrauch des Notrufs', 2000, 10),
    ('PC 166', 'M', 'Verstoß gegen eine gerichtliche Anordnung', 2000, 10),
])
kat('Gewalt', [
    ('PC 240', 'M', 'Tätlicher Angriff ohne Verletzung (Assault)', 1500, 10),
    ('PC 242', 'M', 'Körperverletzung (Battery)', 2500, 15),
    ('PC 236', 'M', 'Freiheitsberaubung', 3000, 20),
    ('PC 243b', 'F', 'Körperverletzung an Polizei oder Rettungskräften', 7500, 40),
    ('PC 245', 'F', 'Angriff mit tödlicher Waffe', 10000, 45),
    ('PC 207', 'F', 'Entführung', 15000, 60),
    ('PC 210.5', 'F', 'Geiselnahme', 20000, 75),
    ('PC 192', 'F', 'Totschlag', 20000, 75),
    ('PC 664/187', 'F', 'Versuchter Mord', 25000, 90),
    ('PC 187', 'F', 'Mord', 50000, 120),
])
kat('Eigentum', [
    ('PC 488', 'M', 'Diebstahl (Wert bis $950)', 1000, 5),
    ('PC 496', 'M', 'Hehlerei (Ankauf gestohlener Ware)', 2500, 15),
    ('PC 487', 'F', 'Schwerer Diebstahl (Wert über $950)', 5000, 30),
    ('VC 10851', 'F', 'Fahrzeugdiebstahl', 6000, 30),
    ('PC 470', 'F', 'Urkundenfälschung', 5000, 30),
    ('PC 503', 'F', 'Unterschlagung / Veruntreuung', 5000, 30),
    ('PC 459', 'F', 'Einbruch', 7500, 35),
    ('PC 211', 'F', 'Raub / Ladenüberfall', 10000, 45),
    ('PC 211a', 'F', 'Bewaffneter Raub auf Bank oder Juwelier', 25000, 75),
])
kat('Waffen', [
    ('PC 417', 'M', 'Ziehen oder Vorzeigen einer Waffe zur Einschüchterung', 2500, 15, {'ws': True}),
    ('PC 25400', 'M', 'Tragen einer Schusswaffe ohne Waffenschein', 3000, 15, {'hinweis': 'Waffe beschlagnahmen'}),
    ('PC 29800', 'F', 'Waffenbesitz trotz Verbot / illegale Waffe', 7500, 35, {'ws': True, 'hinweis': 'Waffe beschlagnahmen'}),
    ('PC 246', 'F', 'Schüsse auf bewohnte Gebäude oder Fahrzeuge', 10000, 45, {'ws': True}),
    ('PC 30605', 'F', 'Besitz einer Kriegswaffe (vollautomatisch)', 15000, 60, {'ws': True, 'hinweis': 'Waffe beschlagnahmen'}),
    ('PC 26500', 'F', 'Illegaler Waffenhandel', 15000, 60, {'ws': True}),
])
kat('Drogen', [
    ('HS 11357', 'I', 'Cannabis über der erlaubten Menge (Eigenbedarf)', 500, 0, {'hinweis': 'Cannabis beschlagnahmen'}),
    ('HS 11350', 'M', 'Besitz harter Drogen (Kokain u. a.)', 2500, 15, {'hinweis': 'Drogen beschlagnahmen'}),
    ('HS 11358', 'M', 'Illegaler Cannabis-Anbau', 4000, 20, {'hinweis': 'Pflanzen vernichten'}),
    ('HS 11359', 'M', 'Cannabis-Besitz zum Verkauf', 3000, 20, {'hinweis': 'Drogen beschlagnahmen'}),
    ('HS 11351', 'F', 'Besitz harter Drogen zum Verkauf', 10000, 45, {'hinweis': 'Drogen beschlagnahmen'}),
    ('HS 11352', 'F', 'Handel mit / Transport harter Drogen', 15000, 60, {'hinweis': 'Drogen beschlagnahmen'}),
    ('HS 11379.6', 'F', 'Herstellung von Drogen (Labor)', 20000, 75, {'hinweis': 'Labor räumen, Ware beschlagnahmen'}),
])
kat('Staat, Justiz und Geld', [
    ('PC 32', 'M', 'Begünstigung (Hilfe nach der Tat)', 2500, 15),
    ('PC 538d', 'M', 'Sich als Polizist ausgeben', 3000, 20),
    ('PC 67', 'F', 'Bestechung eines Beamten', 10000, 40),
    ('PC 4532', 'F', 'Flucht aus Haft oder Gewahrsam', 10000, 45),
    ('PC 186.10', 'F', 'Geldwäsche', 15000, 45, {'hinweis': 'Schwarzgeld beschlagnahmen'}),
    ('PC 186.22', 'F', 'Bandenkriminalität (Tat für eine Gang, zusätzlich)', 10000, 30),
])

KL = {'I': 'Ordnungswidrigkeit', 'M': 'Vergehen', 'F': 'Verbrechen'}
ids = [k['id'] for k in K]
assert len(ids) == len(set(ids))
for k in K:
    assert (k['klasse'] == 'I') == (k['jail'] == 0), k
    assert k['klasse'] != 'M' or k['jail'] <= 30, k

def lua_str(s): return "'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'"
out = ['-- Strafkatalog San Andreas (amerikanisch, angelehnt an das kalifornische Recht).',
       '-- Erzeugt aus scripts/strafkatalog/gen.py – dort ändern und neu erzeugen, dann stimmt auch docs/STRAFKATALOG.md.',
       '-- Wird geladen von ds_mdt (Strafen in der Akte) und ds_billing (Strafzettel = alle Ordnungswidrigkeiten).',
       '--',
       '-- klasse: I = Ordnungswidrigkeit/Infraction (nur Bußgeld), M = Vergehen/Misdemeanor (Haft in der Zelle im Revier, ds_zellen),',
       '--         F = Verbrechen/Felony (Haft im Staatsgefängnis, xt-prison). fine = $, jail = Minuten.',
       '-- fs/ws = Führerschein/Waffenschein einziehen (Hinweis im MDT), hinweis = Zusatz für den Beamten.',
       '',
       'Strafkatalog = {']
last = None
for k in K:
    if k['category'] != last:
        out.append(f"    -- {k['category']}")
        last = k['category']
    extra = ''
    if k.get('fs'): extra += ', fs = true'
    if k.get('ws'): extra += ', ws = true'
    if k.get('hinweis'): extra += ', hinweis = ' + lua_str(k['hinweis'])
    out.append(f"    {{ id = {lua_str(k['id'])}, klasse = '{k['klasse']}', category = {lua_str(k['category'])}, label = {lua_str(k['label'])}, fine = {k['fine']}, jail = {k['jail']}{extra} }},")
out.append('}')
out.append('')
out.append("StrafkatalogKlassen = { I = 'Ordnungswidrigkeit', M = 'Vergehen', F = 'Verbrechen' }")
open('server-data/resources/[ds]/ds_mdt/config/strafkatalog.lua', 'w').write('\n'.join(out) + '\n')

def geld(v): return '$' + f'{v:,}'.replace(',', '.')
md = ['# Strafkatalog San Andreas', '',
      'Gilt für die Polizei (MDT, Taste F7) und Strafzettel vor Ort. Angelehnt an das kalifornische Recht (San Andreas = Kalifornien). Die Codes bleiben amerikanisch: **VC** = Vehicle Code (Verkehr), **PC** = Penal Code (Strafrecht), **HS** = Health & Safety Code (Drogen).', '',
      '> Erzeugt aus `scripts/strafkatalog/gen.py`. Beträge und Zeiten nur dort ändern, dann neu erzeugen – sonst passen Spiel und diese Seite nicht mehr zusammen.', '',
      '## Klassen', '',
      '| Klasse | US-Recht | Folge |', '|---|---|---|',
      '| **Ordnungswidrigkeit** | Infraction | nur Bußgeld (Strafzettel vor Ort) |',
      '| **Vergehen** | Misdemeanor | Bußgeld + Haft in der **Zelle im Revier** (zusammen höchstens 30 Min.) |',
      '| **Verbrechen** | Felony | Bußgeld + Haft im **Staatsgefängnis** (Bolingbroke) |', '',
      '## Wie gerechnet wird', '',
      '1. Mehrere Delikte werden **addiert** (Bußgeld und Haft).',
      '2. Ist **mindestens ein Verbrechen** dabei, geht es ins Staatsgefängnis. Sonst wird die Haft in der Zelle im Revier abgesessen, höchstens 30 Minuten.',
      '3. Haft insgesamt höchstens **120 Minuten** (Spielzeit, läuft nur online).',
      '4. „Führerschein einziehen“ / „Waffenschein einziehen“: Lizenz per Ziel-Auge „Lizenz einziehen“ entziehen.',
      '5. Gegenstände aus der Tat (Waffen, Drogen, Schwarzgeld, Diebesgut) werden zusätzlich beschlagnahmt; Schäden können per Rechnung ersetzt werden.',
      '6. Strafmilderung (Geständnis, Kooperation) oder -verschärfung entscheidet der Beamte im Rahmen des Regelwerks – im MDT gilt der Katalogwert.', '']
last = None
for k in K:
    if k['category'] != last:
        md += ['', f"## {k['category']}", '', '| Code | Delikt | Klasse | Bußgeld | Haft | Zusatz |', '|---|---|---|---:|---:|---|']
        last = k['category']
    zus = ', '.join([x for x in ['Führerschein einziehen' if k.get('fs') else '', 'Waffenschein einziehen' if k.get('ws') else '', k.get('hinweis', '')] if x])
    md.append(f"| {k['id']} | {k['label']} | {KL[k['klasse']]} | {geld(k['fine'])} | {str(k['jail']) + ' Min.' if k['jail'] else '–'} | {zus} |")
open('docs/STRAFKATALOG.md', 'w').write('\n'.join(md) + '\n')
print(len(K), 'Delikte:', {c: sum(1 for k in K if k['klasse'] == c) for c in 'IMF'})
