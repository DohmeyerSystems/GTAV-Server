#!/usr/bin/env python3
"""Lasttest für ds_firmen (ohne FiveM): python3 tests/last.py [Anzahl Firmen, Standard 300]"""
import os, sys
from run import laden, HIER

anzahl = int(sys.argv[1]) if len(sys.argv) > 1 else 300
lua = laden(True)
lua.execute(f'ANZAHL = {anzahl}')
with open(os.path.join(HIER, 'last.lua'), encoding='utf-8') as f:
    n, firmen, vertraege, gruendung_ms, ergebnisse = lua.execute(f.read())
print(f'{firmen} von {n} Firmen gegründet ({gruendung_ms:.0f} ms), {vertraege} Lieferverträge, {firmen} Personen im Dienst')
print(f'{"Takt":36} {"DB-Aufrufe":>11} {"je Firma":>9} {"Lua ms":>8}')
for e in ergebnisse.values():
    fehler = f'  FEHLER: {e.fehler}' if e.fehler else ''
    print(f'{e.name:36} {e.db:>11} {e.db / firmen:>9.1f} {e.ms:>8.1f}{fehler}')
