#!/usr/bin/env python3
"""Wirtschafts-Simulation für ds_firmen (Phase 10): Woche einer Firma je Branche aus den echten Config-Werten.

python3 tests/wirtschaft.py [--stunden 10] [--kunden 20,60] [--mitarbeiter 1] [--auftrag-min 15] [--setze "Lua-Zuweisung"]

Annahmen (alle per Parameter änderbar, Ergebnis hängt stark davon ab):
- geöffnet `stunden` je Woche, verteilt auf 5 Abende; je geöffnete Stunde `mitarbeiter` Personen mit dem Lohn
  der Rolle „Mitarbeiter/in“ der Rollenvorlage (Inhaber/in arbeitet unbezahlt mit und lebt vom Gewinn)
- Spielerkunden kaufen `kunden` Artikel je Stunde (gemischt aus allen Produkten mit Richtpreis)
- Richtpreis = günstigster Preis im NPC-Laden (overrides/[ox]/ox_inventory/data/shops.lua), brutto; 10 % USt gehen ab
- Wareneinsatz = Großhandel je Stück + 5 % Liefergebühr, Eigenproduktion = Zutaten laut Rezept
- Kundenaufträge (NPC): ein Auftrag dauert `auftrag-min` Minuten (Fahrt + Arbeit), Ruf 50, Tagesgrenzen aus Config.NPC
"""
import argparse, os, re, sys
from run import laden, WURZEL

ap = argparse.ArgumentParser()
ap.add_argument('--stunden', type=float, default=10)
ap.add_argument('--kunden', default='20,60')
ap.add_argument('--mitarbeiter', type=int, default=1)
ap.add_argument('--auftrag-min', type=float, default=15)
ap.add_argument('--setze', action='append', default=[], help='Lua-Zuweisung zum Ausprobieren, z. B. "Config.NPC.arten.ware.preis = 500"')
arg = ap.parse_args()
KUNDEN = [float(x) for x in arg.kunden.split(',')]
TAGE = 5

lua = laden(True)
for z in arg.setze: lua.execute(z)
C = lua.globals().Config
def lt(t): return dict(t.items()) if t is not None else {}
def ll(t): return [t[i] for i in range(1, len(t) + 1)] if t is not None else []

# Richtpreise aus den NPC-Läden
shops = os.path.join(WURZEL, '..', '..', '..', '..', 'overrides', '[ox]', 'ox_inventory', 'data', 'shops.lua')
richt = {}
with open(os.path.normpath(shops), encoding='utf-8') as f:
    for item, preis in re.findall(r"name = '([a-z_0-9]+)', price = ([0-9.]+)", f.read()):
        richt[item] = min(float(preis), richt.get(item, 1e9))
# Handyladen (ds_handy): Smartphone, Ladekabel, Powerbank
with open(os.path.join(WURZEL, '..', 'ds_handy', 'config.lua'), encoding='utf-8') as f:
    m = re.search(r'preise = \{([^}]*)\}', f.read())
    for item, preis in re.findall(r'([a-z_]+) = ([0-9.]+)', m.group(1) if m else ''):
        richt.setdefault(item, float(preis))

# Wareneinsatz je Stück
gh = {'*': {}}
for typ, liste in lt(C.Grosshandel).items():
    for g in ll(liste):
        st = g.preis / g.menge * (1 + C.LieferungAufschlag)
        gh.setdefault(typ, {})[g.item] = st
        gh.setdefault('*', {})[g.item] = min(st, gh['*'].get(g.item, 1e9))
rezepte = {typ: ll(r) for typ, r in lt(C.Rezepte).items()}
def kosten(item, typ, tiefe=0):
    if item in gh.get(typ, {}): return gh[typ][item]
    for r in rezepte.get(typ, []):
        if r.item == item and tiefe < 3:
            return sum(kosten(z, typ, tiefe + 1) * n for z, n in lt(r.zutaten).items()) / r.menge
    if item in gh['*']: return gh['*'][item]
    for t, rs in rezepte.items():
        for r in rs:
            if r.item == item and tiefe < 3:
                return sum(kosten(z, t, tiefe + 1) * n for z, n in lt(r.zutaten).items()) / r.menge
    return None

N = C.NPC
ruf = 0.85 + 50 / 100 * 0.35
def npc_auftrag(art, branche, produkte):
    """Mittlere Bezahlung und Wareneinsatz eines Auftrags dieser Art"""
    a = N.arten[art]
    if art == 'dienst':
        j = a.je[branche] or a.je.dienstleister
        return j.preis * ruf, 0
    if art == 'fracht':
        return (a.preis + 2.5 * a.proKm) * ruf, 0   # Annahme: 2,5 km Strecke
    if art == 'panne':
        teile = ll(a.teile)
        wert = sum(t.wert for t in teile) / len(teile)
        return (a.preis + wert * a.aufschlag) * ruf, wert * 0.55
    menge = (a.menge[1] + a.menge[2]) / 2 * (a.positionen[1] + a.positionen[2]) / 2
    if not produkte: return 0, 0
    if art == 'catering':
        preis = sum(min(richt.get(p, 0), N.preisDeckel.cateringStueck) for p in produkte) / len(produkte)
    else:
        preis = sum(min(richt.get(p, 0), lua.eval('Npc.hoechstpreis')(p)) for p in produkte) / len(produkte)
    kost = sum(kosten(p, None) or 0 for p in produkte) / len(produkte)
    return (preis * menge * a.aufschlag + a.preis) * ruf, kost * menge

def arten_fuer(b):
    module = ll(b.module) if b.module else []
    l = []
    for key, a in lt(N.arten).items():
        passt = a.modul is not None and a.modul in module
        if a.branchen and b.key in ll(a.branchen): passt = True
        if passt: l.append(key)
    return sorted(l)

print(f'Annahmen: {arg.stunden:.0f} h/Woche geöffnet ({TAGE} Abende), {arg.mitarbeiter} Mitarbeiter/in je Stunde, Kundenauftrag {arg.auftrag_min:.0f} Min., Ruf 50')
print(f'Kunden: {" bzw. ".join(f"{k:.0f}" for k in KUNDEN)} Artikel/h. Alle Beträge pro Woche in $.\n')
kopf = f'{"Branche":24} {"Pacht":>6} {"Lohn":>7} {"DB/Art.":>8} ' + ' '.join(f'{"Kunden"+str(int(k)):>9}' for k in KUNDEN) + f' {"Aufträge":>9} ' + ' '.join(f'{"Erg."+str(int(k)):>9}' for k in KUNDEN) + f' {"je Std.":>8} {"Amort.":>7}'
print(kopf)
print('-' * len(kopf))
zeilen = []
for b in ll(lua.eval('(function() local l = {} for _, b in pairs(Config.Branchen) do l[#l + 1] = b end table.sort(l, function(x, y) return x.key < y.key end) return l end)()')):
    typ = b.standortTyp
    t = C.Typen[typ] if typ else None
    if t is None: continue
    vorlage = ll(C.RollenVorlagen[b.rollen or 'standard'])
    # Lohn einer normalen Fachkraft: „Mitarbeiter/in“, sonst Rang 2 (Werkstatt: Mechaniker/in)
    mitarbeiterLohn = next((r.lohn for r in vorlage if r.name == 'Mitarbeiter/in'), next((r.lohn for r in vorlage if r.rang == 2), vorlage[0].lohn))
    lohn = arg.stunden * arg.mitarbeiter * mitarbeiterLohn * 60 / C.Lohn.intervallMin
    # Produkte: eigene Herstellung (Rezepte) und verkaufsfertige Großhandelsware (mit Richtpreis, keine reinen Zutaten)
    rk = t.rezepte
    zutaten = {z for r in rezepte.get(rk, []) for z in lt(r.zutaten)}
    produkte = sorted({r.item for r in rezepte.get(rk, [])} | {i for i in gh.get(t.katalog or typ, {}) if i in richt and i not in zutaten})
    db = []
    for p in produkte:
        k = kosten(p, rk or t.katalog or typ)
        if p in richt and k is not None: db.append(richt[p] / (1 + C.Umsatzsteuer) - k)
    # Median statt Mittel: ein teures Einzelstück (Smartphone) soll den typischen Artikel nicht verzerren
    db.sort()
    db_artikel = (db[len(db) // 2] if len(db) % 2 else (db[len(db) // 2 - 1] + db[len(db) // 2]) / 2) if db else 0
    kunden = [db_artikel * k * arg.stunden for k in KUNDEN]
    # Kundenaufträge: so viele, wie die Zeit und die Tagesgrenzen erlauben
    arten = arten_fuer(b)
    npc = 0
    if arten:
        werte = [npc_auftrag(a, b.key, [p for p in produkte if p in richt]) for a in arten]
        bezahlt = sum(w[0] for w in werte) / len(werte)
        ware = sum(w[1] for w in werte) / len(werte)
        # so viele Aufträge, wie Zeit, Tagesanzahl und Tagesbetrag erlauben (darüber nimmt die Firma keine mehr an)
        je_tag = min(N.proFirmaTag.anzahl, arg.stunden / TAGE * 60 / arg.auftrag_min, N.proFirmaTag.betrag / bezahlt if bezahlt > 0 else 0)
        bezahlt_tag = je_tag * bezahlt
        npc = TAGE * (bezahlt_tag / (1 + C.Umsatzsteuer) - je_tag * ware)
    erg = [k + npc - lohn - t.pacht for k in kunden]
    je_std = erg[-1] / arg.stunden
    amort = t.preis / erg[-1] if erg[-1] > 0 else float('inf')
    zeilen.append((b.key, erg))
    print(f'{b.label[:24]:24} {t.pacht:>6.0f} {lohn:>7.0f} {db_artikel:>8.2f} ' + ' '.join(f'{k:>9.0f}' for k in kunden) + f' {npc:>9.0f} '
          + ' '.join(f'{e:>9.0f}' for e in erg) + f' {je_std:>8.0f} ' + (f'{amort:>6.1f}W' if amort != float("inf") else f'{"nie":>7}'))
print('\nDB/Art. = typischer (Median) Deckungsbeitrag je verkauftem Artikel (netto Richtpreis − Wareneinsatz). Erg. = Kunden + Aufträge − Lohn − Pacht.')
print('je Std. = Ergebnis je geöffneter Stunde beim höheren Kundenwert (Gewinn der Inhaberin/des Inhabers). Amort. = Wochen bis der Kaufpreis drin ist.')
