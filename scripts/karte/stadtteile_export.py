#!/usr/bin/env python3
"""Exportiert die Stadtteile (GTA-Zonen) aus dem Kartenscan für die Website (aurelia-life.de).

Quelle:  server-data/resources/[ds]/ds_karte/data/karte.json  (Raster 50 m: Zone + Höhe je Zelle)
         server-data/resources/[ds]/ds_karte/data/plz.json    (Zone -> Stadtteil, PLZ, Ort)
         server-data/resources/[ds]/ds_gangs/config.lua       (welche Zonen Gang-Gebiete sein können)
Ziel:    website/karte/
           karte.png            Hintergrundkarte (Land/Wasser mit Schummerung, dunkles Design)
           stadtteile.svg       fertige Karte: Hintergrund + ein Pfad je Stadtteil (id="zone-DAVIS" …)
           stadtteile.json      dieselben Pfade als Daten (für eigene Darstellung, z. B. React)
           stadtteile.geojson   Umrisse in GTA-Weltkoordinaten (x/y in Metern)

Aufruf:  python3 scripts/karte/stadtteile_export.py      (braucht python3 + numpy + Pillow)
"""
import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

REPO = Path(__file__).resolve().parents[2]
KARTE = REPO / 'server-data/resources/[ds]/ds_karte/data'
GANGS = REPO / 'server-data/resources/[ds]/ds_gangs/config.lua'
ZIEL = REPO / 'website/karte'

SKALA = 8           # Pixel je Rasterzelle (50 m) in karte.png / SVG
MIN_ZELLEN = 6      # kleinere Inseln eines Stadtteils weglassen (Rauschen)
TOLERANZ = 0.45     # Vereinfachung der Umrisse in Zellen (Douglas-Peucker)

# Farben wie die Ingame-Karte im dunklen Modus (ds_karte/html/karte.js)
LAND, BERG, WASSER = (33, 35, 41), (40, 46, 42), (15, 43, 72)


def laden():
    d = json.loads((KARTE / 'karte.json').read_text(encoding='utf-8'))
    plz = json.loads((KARTE / 'plz.json').read_text(encoding='utf-8'))
    cfg = GANGS.read_text(encoding='utf-8')
    gebiete = set(re.findall(r"'([A-Z_]+)'", cfg[cfg.index('Config.Gebiete = {'):cfg.index('Config.Einfluss')]))
    return d, plz, gebiete


def wasser(h):
    return (h == -9999) | (h <= 0)


# ---------------------------------------------------------------------------
# Umrisse: Kanten der gefüllten Zellen verfolgen (Ringe in Rastereck-Koordinaten)
# ---------------------------------------------------------------------------

def ringe(maske):
    ny, nx = maske.shape
    kanten = {}  # start -> [ende, ...]  (gerichtet, Fläche links)

    def kante(a, b):
        kanten.setdefault(a, []).append(b)

    for j, i in zip(*np.nonzero(maske)):
        i, j = int(i), int(j)
        if j == 0 or not maske[j - 1, i]:
            kante((i, j), (i + 1, j))              # unten
        if i == nx - 1 or not maske[j, i + 1]:
            kante((i + 1, j), (i + 1, j + 1))      # rechts
        if j == ny - 1 or not maske[j + 1, i]:
            kante((i + 1, j + 1), (i, j + 1))      # oben
        if i == 0 or not maske[j, i - 1]:
            kante((i, j + 1), (i, j))              # links
    ergebnis = []
    while kanten:
        start = next(iter(kanten))
        ring, p, richtung = [start], start, None
        while True:
            ziele = kanten[p]
            if len(ziele) > 1 and richtung:
                # an Berührungspunkten möglichst links abbiegen (Ringe bleiben einfach)
                def wert(z):
                    d = (z[0] - p[0], z[1] - p[1])
                    return -(richtung[0] * d[1] - richtung[1] * d[0])
                ziele.sort(key=wert)
            q = ziele.pop(0)
            if not ziele:
                del kanten[p]
            richtung = (q[0] - p[0], q[1] - p[1])
            p = q
            if p == start:
                break
            ring.append(p)
        ergebnis.append(ring)
    return ergebnis


def flaeche(r):
    return sum(r[k][0] * r[k - 1][1] - r[k - 1][0] * r[k][1] for k in range(len(r))) / -2.0


def gerade_weg(r):
    out = []
    n = len(r)
    for k in range(n):
        a, b, c = r[k - 1], r[k], r[(k + 1) % n]
        if (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) != 0:
            out.append(b)
    return out


def dp(punkte, tol):
    if len(punkte) < 3:
        return punkte
    a, b = np.array(punkte[0], float), np.array(punkte[-1], float)
    ab = b - a
    lang = np.hypot(*ab) or 1.0
    abst = [abs(ab[0] * (p[1] - a[1]) - ab[1] * (p[0] - a[0])) / lang for p in punkte[1:-1]]
    k = int(np.argmax(abst)) + 1
    if abst[k - 1] > tol:
        return dp(punkte[:k + 1], tol)[:-1] + dp(punkte[k:], tol)
    return [punkte[0], punkte[-1]]


def vereinfachen(r):
    r = gerade_weg(r)
    if len(r) < 4:
        return r
    # an zwei weit auseinanderliegenden Punkten teilen und beide Hälften vereinfachen
    k = len(r) // 2
    teil = dp(r[:k + 1], TOLERANZ)[:-1] + dp(r[k:] + [r[0]], TOLERANZ)[:-1]
    return teil if len(teil) >= 3 else r


def innen(p, ring):
    x, y = p
    drin = False
    for k in range(len(ring)):
        x1, y1 = ring[k - 1]
        x2, y2 = ring[k]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            drin = not drin
    return drin


# ---------------------------------------------------------------------------

def main():
    d, plz, gebiete = laden()
    r, b = d['raster'], d['bereich']
    nx, ny, s = r['nx'], r['ny'], r['schritt']
    zone = np.array(r['zone'], dtype=np.int32).reshape(ny, nx)
    hoehe = np.array(r['hoehe'], dtype=np.int32).reshape(ny, nx)
    namen = r['zonen']                       # zone-Werte sind 1-basiert (Lua)
    land = ~wasser(hoehe)
    # Küste glätten: einzelne Land-/Wasserzellen (Felsen, Messrauschen) per Mehrheitsfilter 3×3 entfernen
    for _ in range(2):
        p = np.pad(land.astype(np.int8), 1)
        nachbarn = sum(p[1 + dj:ny + 1 + dj, 1 + di:nx + 1 + di] for dj in (-1, 0, 1) for di in (-1, 0, 1))
        land = nachbarn >= 5
    ZIEL.mkdir(parents=True, exist_ok=True)

    # Rastereck (i, j) -> Weltkoordinate bzw. Pixel (y nach unten, Norden oben)
    welt = lambda p: (round(b['x0'] + (p[0] - 0.5) * s, 1), round(b['y0'] + (p[1] - 0.5) * s, 1))
    pixel = lambda p: (round(p[0] * SKALA, 1), round((ny - p[1]) * SKALA, 1))
    breite, hoehe_px = nx * SKALA, ny * SKALA

    # Hintergrundkarte
    h = np.where(land, hoehe, 0).astype(float)
    dx = np.gradient(h, axis=1)
    dyy = np.gradient(h, axis=0)
    licht = np.clip((-dx + dyy) / (4 * s) * 0.5, -0.1, 0.1)
    t = np.clip((h - 60) / 700, 0, 1) * 0.8
    rgb = np.zeros((ny, nx, 3))
    for k in range(3):
        rgb[..., k] = (LAND[k] + (BERG[k] - LAND[k]) * t) * (1 + licht)
    rgb[~land] = WASSER
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)[::-1], 'RGB')
    img = img.resize((breite, hoehe_px), Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.2))
    img.save(ZIEL / 'karte.png', optimize=True)

    eintraege, features = [], []
    for zi, code in enumerate(namen, start=1):
        info = plz.get(code)
        if not info:
            continue
        maske = (zone == zi) & land
        if maske.sum() < MIN_ZELLEN:
            continue
        alle = [rg for rg in ringe(maske) if abs(flaeche(rg)) >= MIN_ZELLEN or flaeche(rg) < 0]
        alle = [vereinfachen(rg) for rg in alle]
        alle = [rg for rg in alle if len(rg) >= 3]
        aussen = [rg for rg in alle if flaeche(rg) > 0]
        loecher = [rg for rg in alle if flaeche(rg) < 0]
        if not aussen:
            continue
        # Pfad (SVG, Pixel) – Füllregel nonzero: Außenringe gegen, Löcher im Uhrzeigersinn
        pfad = ' '.join('M' + ' L'.join(f'{x:g},{y:g}' for x, y in map(pixel, rg)) + ' Z' for rg in aussen + loecher)
        # Mittelpunkt: größte Teilfläche, Schwerpunkt der Zellen darin
        js, is_ = np.nonzero(maske)
        cx, cy = float(is_.mean()), float(js.mean())
        haupt = max(aussen, key=flaeche)
        if not innen((cx + 0.5, cy + 0.5), haupt):
            # Schwerpunkt liegt außerhalb (z. B. C-Form): nächste Zelle der Zone nehmen
            k = int(np.argmin((is_ - cx) ** 2 + (js - cy) ** 2))
            cx, cy = float(is_[k]), float(js[k])
        mitte_px = pixel((cx + 0.5, cy + 0.5))
        mitte_welt = welt((cx + 0.5, cy + 0.5))
        eintrag = {
            'zone': code, 'stadtteil': info.get('teil', code), 'ort': info.get('ort'), 'plz': info.get('plz'),
            'gangGebiet': code in gebiete, 'flaecheKm2': round(float(maske.sum()) * s * s / 1e6, 2),
            'mitte': mitte_px, 'mitteWelt': mitte_welt, 'pfad': pfad,
        }
        eintraege.append(eintrag)
        # GeoJSON: Außenringe mit ihren Löchern
        polys = []
        for a in aussen:
            ls = [rg for rg in loecher if innen(rg[0], a)]
            polys.append([[list(welt(p)) for p in a + [a[0]]]] + [[list(welt(p)) for p in l + [l[0]]] for l in ls])
        features.append({'type': 'Feature', 'properties': {k: v for k, v in eintrag.items() if k not in ('pfad', 'mitte')},
                         'geometry': {'type': 'MultiPolygon', 'coordinates': polys}})

    eintraege.sort(key=lambda e: e['stadtteil'])
    meta = {
        'quelle': 'Aurelia-Life Kartenscan (ds_karte), Raster %d m' % s,
        'bild': 'karte.png', 'breite': breite, 'hoehe': hoehe_px,
        # Umrechnung Weltkoordinate (x, y) -> Pixel: px = (x - x0) / m, py = (y1 - y) / m
        'welt': {'x0': b['x0'] - s / 2, 'y1': b['y0'] + (ny - 0.5) * s, 'meterJePixel': s / SKALA},
    }
    (ZIEL / 'stadtteile.json').write_text(json.dumps({**meta, 'stadtteile': eintraege}, ensure_ascii=False, indent=1), encoding='utf-8')
    (ZIEL / 'stadtteile.geojson').write_text(json.dumps({'type': 'FeatureCollection',
        'crs_hinweis': 'GTA-V-Weltkoordinaten in Metern (x nach Osten, y nach Norden), keine Längen/Breitengrade',
        'features': features}, ensure_ascii=False), encoding='utf-8')

    # Fertiges SVG: Hintergrund + Stadtteile (Gang-Gebiete bekommen class="gebiet") + Beschriftung
    teile = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {breite} {hoehe_px}" width="{breite}" height="{hoehe_px}">',
             '<style>.zone{fill:transparent;stroke:rgba(255,255,255,.18);stroke-width:2;fill-rule:nonzero;transition:fill .2s}'
             '.zone.gebiet{stroke:rgba(255,255,255,.32)}.zone:hover{fill:rgba(255,255,255,.08)}'
             '.name{font:600 15px Outfit,Arial,sans-serif;fill:rgba(255,255,255,.55);text-anchor:middle;pointer-events:none}</style>',
             f'<image href="karte.png" x="0" y="0" width="{breite}" height="{hoehe_px}"/>', '<g id="stadtteile">']
    for e in eintraege:
        cls = 'zone gebiet' if e['gangGebiet'] else 'zone'
        teile.append(f'<path id="zone-{e["zone"]}" class="{cls}" data-zone="{e["zone"]}" data-name="{e["stadtteil"]}" d="{e["pfad"]}"><title>{e["stadtteil"]}</title></path>')
    teile.append('</g><g id="namen">')
    for e in eintraege:
        if e['gangGebiet'] or e['flaecheKm2'] >= 6:
            teile.append(f'<text class="name" x="{e["mitte"][0]}" y="{e["mitte"][1]}">{e["stadtteil"]}</text>')
    teile.append('</g></svg>')
    (ZIEL / 'stadtteile.svg').write_text('\n'.join(teile), encoding='utf-8')
    print(f'{len(eintraege)} Stadtteile ({sum(e["gangGebiet"] for e in eintraege)} Gang-Gebiete) -> {ZIEL.relative_to(REPO)}')


if __name__ == '__main__':
    main()
