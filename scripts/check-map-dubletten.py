#!/usr/bin/env python3
"""Findet Stream-Dateien (ymap/ytyp/ybn/ydr/...), die mehrere Ressourcen gleichzeitig liefern.

Gruppiert nach Ressourcen-Paar und markiert, ob die Ressourcen laut server.cfg gestartet werden:
  AKTIV    = alle beteiligten Ressourcen laufen -> echte Kollision, eine Datei gewinnt zufaellig
  LATENT   = nur eine laeuft -> erst ein Problem, wenn die andere gestartet wird
  RUHEND   = keine laeuft

Aufruf (auf dem Server):  python3 -I scripts/check-map-dubletten.py [--alle]
  --alle  zeigt alle Dateinamen statt nur 5 Beispiele pro Gruppe
"""
import os
import re
import sys
from collections import defaultdict

BASIS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'server-data')
RES = os.path.join(BASIS, 'resources')
ENDUNGEN = ('.ymap', '.ytyp', '.ybn', '.ydr', '.ytd', '.ydd', '.yft')
IGNORIERT = {'assets', 'optional', 'node_modules', '.git'}
# secrets.cfg wird bewusst nie gelesen
CFG_SPERRE = {'secrets.cfg'}


def ressourcen():
    """Name -> Pfad aller Ressourcen (Ordner mit fxmanifest.lua / __resource.lua)."""
    gefunden = {}
    kategorien = defaultdict(list)
    for wurzel, ordner, dateien in os.walk(RES):
        ordner[:] = [o for o in ordner if o not in IGNORIERT]
        if 'fxmanifest.lua' in dateien or '__resource.lua' in dateien:
            name = os.path.basename(wurzel)
            gefunden[name] = wurzel
            rel = os.path.relpath(wurzel, RES).split(os.sep)
            for teil in rel[:-1]:
                if teil.startswith('['):
                    kategorien[teil].append(name)
            ordner[:] = []  # keine verschachtelten Ressourcen
    return gefunden, kategorien


def gestartet(kategorien):
    aktiv = set()
    gesehen = set()

    def lies(datei):
        if datei in gesehen or os.path.basename(datei) in CFG_SPERRE or not os.path.isfile(datei):
            return
        gesehen.add(datei)
        with open(datei, encoding='utf-8', errors='replace') as f:
            for zeile in f:
                zeile = zeile.split('#', 1)[0].strip()
                m = re.match(r'^(ensure|start|stop|exec)\s+(\S+)', zeile)
                if not m:
                    continue
                befehl, ziel = m.groups()
                if befehl == 'exec':
                    lies(os.path.join(BASIS, ziel))
                    continue
                namen = kategorien.get(ziel, [ziel]) if ziel.startswith('[') else [ziel]
                for n in namen:
                    if befehl == 'stop':
                        aktiv.discard(n)
                    else:
                        aktiv.add(n)

    lies(os.path.join(BASIS, 'server.cfg'))
    return aktiv


def main():
    alle = '--alle' in sys.argv
    gefunden, kategorien = ressourcen()
    aktiv = gestartet(kategorien)

    datei_zu_res = defaultdict(set)
    for name, pfad in gefunden.items():
        for wurzel, ordner, dateien in os.walk(pfad):
            ordner[:] = [o for o in ordner if o not in IGNORIERT]
            for d in dateien:
                if d.lower().endswith(ENDUNGEN):
                    datei_zu_res[d.lower()].add(name)

    gruppen = defaultdict(list)
    for datei, res in datei_zu_res.items():
        if len(res) > 1:
            gruppen[tuple(sorted(res))].append(datei)

    if not gruppen:
        print('Keine Dubletten zwischen Ressourcen gefunden.')
        return

    def status(res):
        n = sum(1 for r in res if r in aktiv)
        return 'AKTIV' if n > 1 else ('LATENT' if n == 1 else 'RUHEND')

    ordnung = {'AKTIV': 0, 'LATENT': 1, 'RUHEND': 2}
    for res, dateien in sorted(gruppen.items(), key=lambda g: (ordnung[status(g[0])], -len(g[1]))):
        markiert = ', '.join(r + ('*' if r in aktiv else '') for r in res)
        print(f'[{status(res)}] {len(dateien):3d} Dateien  {markiert}')
        zeigen = sorted(dateien) if alle else sorted(dateien)[:5]
        print('      ' + ', '.join(zeigen) + ('' if alle or len(dateien) <= 5 else ', ...'))
    print('\n* = laut server.cfg gestartet. Ordner assets/ und optional/ sind ausgenommen.')


if __name__ == '__main__':
    main()
