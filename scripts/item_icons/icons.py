#!/usr/bin/env python3
"""Erzeugt die Item-Icons (SVG) im Stil des Design Systems „GTAV Server UI“ (Abschnitt Item-Icons).
Bausteine: nightline.py · Icons: set_*.py (je ein Dict ICONS).
Danach: node scripts/item_icons/render.js  (rendert nur FEHLENDE PNGs nach ox_inventory/web/images;
vorhandene werden nicht überschrieben – erzwingen mit --alle)."""
import glob
import importlib
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HIER, 'svg')
sys.path.insert(0, HIER)

alle = {}
for datei in sorted(glob.glob(os.path.join(HIER, 'set_*.py'))):
    modul = importlib.import_module(os.path.basename(datei)[:-3])
    doppelt = set(alle) & set(modul.ICONS)
    if doppelt:
        sys.exit(f'{os.path.basename(datei)}: doppelt definiert: {", ".join(sorted(doppelt))}')
    alle.update(modul.ICONS)

os.makedirs(OUT, exist_ok=True)
for name, inhalt in sorted(alle.items()):
    with open(os.path.join(OUT, name + '.svg'), 'w', encoding='utf-8') as f:
        f.write(inhalt)
print(f'{len(alle)} Icons geschrieben.')
