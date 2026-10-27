#!/usr/bin/env python3
"""Testpunkte der Firmen-Phasen (Abschnitte O–W aus docs/TESTCHECKLISTE.md) für das Ingame-Protokoll erzeugen.

python3 scripts/testpunkte.py   → schreibt server-data/resources/[ds]/ds_firmen/config/testpunkte.lua
Nach jeder Änderung an der Checkliste erneut ausführen (die Lua-Datei nie von Hand bearbeiten).
"""
import os, re

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
QUELLE = os.path.join(WURZEL, 'docs', 'TESTCHECKLISTE.md')
ZIEL = os.path.join(WURZEL, 'server-data', 'resources', '[ds]', 'ds_firmen', 'config', 'testpunkte.lua')
ABSCHNITTE = 'OPQRSTUVW'


def lua(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'") + "'"


def sauber(t):
    t = t.replace('👥', '(2 Personen)').replace('**', '').replace('`', '')
    return re.sub(r'\s+', ' ', t).strip()


abschnitte, punkte, aktuell = [], [], None
with open(QUELLE, encoding='utf-8') as f:
    for zeile in f:
        m = re.match(r'^## ([A-Z]) (.+)$', zeile)
        if m:
            aktuell = m.group(1) if m.group(1) in ABSCHNITTE else None
            if aktuell:
                abschnitte.append((aktuell, sauber(m.group(2))))
            continue
        m = re.match(r'^- \[[ x]\] \*\*([A-Z]\d+)\*\* (.+)$', zeile)
        if aktuell and m and m.group(1)[0] == aktuell:
            punkte.append((m.group(1), aktuell, sauber(m.group(2))))

with open(ZIEL, 'w', encoding='utf-8') as f:
    f.write('-- Automatisch erzeugt aus docs/TESTCHECKLISTE.md (scripts/testpunkte.py) – nicht von Hand bearbeiten.\n')
    f.write('-- Ingame-Protokoll: /testprotokoll (Team)\n')
    f.write('Config.TestAbschnitte = {\n')
    for k, t in abschnitte:
        f.write(f'    {{ id = {lua(k)}, titel = {lua(t)} }},\n')
    f.write('}\nConfig.Testpunkte = {\n')
    for i, a, t in punkte:
        f.write(f'    {{ id = {lua(i)}, abschnitt = {lua(a)}, text = {lua(t)} }},\n')
    f.write('}\n')
print(f'{len(punkte)} Testpunkte in {len(abschnitte)} Abschnitten → {os.path.relpath(ZIEL, WURZEL)}')
