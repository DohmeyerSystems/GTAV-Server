#!/usr/bin/env python3
"""Logik-Tests für ds_firmen (ohne FiveM): python3 tests/run.py  (braucht: pip install lupa)"""
import os, sys
from lupa import LuaRuntime

HIER = os.path.dirname(os.path.abspath(__file__))
WURZEL = os.path.dirname(HIER)
fehler = 0
# kein glob: der Pfad enthält „[ds]“ (Glob-Zeichen)
for datei in sorted(os.path.join(HIER, n) for n in os.listdir(HIER) if n.startswith('test_') and n.endswith('.lua')):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute('Config = {}')
    teile = ['config/rechte.lua', 'config/namen.lua', 'config/finanzen.lua', 'shared/validierung.lua', 'shared/rechte.lua', 'shared/status.lua']
    if 'server' in datei:
        # Server-Module mit Attrappen (tests/harness.lua) laden
        teile = ['tests/harness.lua', 'config.lua', 'config/rechte.lua', 'config/namen.lua', 'config/branchen.lua', 'config/finanzen.lua', 'config/betriebe.lua', 'config/wachstum.lua', 'shared/validierung.lua', 'shared/rechte.lua', 'shared/status.lua',
                 'server/framework.lua', 'server/audit.lua', 'server/db.lua', 'server/kern.lua', 'server/finanzen.lua', 'server/personal.lua',
                 'server/lager.lua', 'server/standorte.lua', 'server/einkauf.lua', 'server/produktion.lua', 'server/gruendung.lua', 'server/api.lua',
                 'server/kunden.lua', 'server/buchhaltung.lua', 'server/auftraege.lua', 'server/betrieb.lua', 'server/fuhrpark.lua', 'server/gastro.lua', 'server/logistik.lua', 'server/betriebe.lua', 'server/npc.lua', 'server/kredite.lua', 'server/anteile.lua', 'server/vertraege.lua', 'server/kette.lua', 'server/bewertungen.lua']
    for teil in teile:
        with open(os.path.join(WURZEL, teil), encoding='utf-8') as f:
            # FiveM-Lua kennt „?.“ (sichere Navigation), Standard-Lua nicht – für den Test genügt „.“
            lua.execute(f.read().replace('?.', '.'))
    with open(datei, encoding='utf-8') as f:
        code = f.read()
    ergebnis = lua.execute(code)
    ok, nicht, meldungen = ergebnis
    print(f'{os.path.basename(datei)}: {ok} ok, {nicht} fehlgeschlagen')
    for m in (meldungen.values() if meldungen else []):
        print('  ✗', m)
    fehler += nicht
sys.exit(1 if fehler else 0)
