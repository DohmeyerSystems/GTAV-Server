"""Bausteine für Item-Icons im Design System „GTAV Server UI“ (Abschnitt Item-Icons).

256er-Canvas, Licht oben links, drei Töne je Material (hi/mid/lo) + Tonal-Kontur (line).
Die Farben entsprechen den icon-*-Tokens des Design Systems – keine freien Farben verwenden."""
import math

# Material: (hell, mittel, dunkel, kontur)
M = {
    'metal':  ('#eef1f6', '#b4bccb', '#7a8496', '#3d4452'),
    'dark':   ('#59617a', '#363c4c', '#22262f', '#0f1116'),
    'paper':  ('#ffffff', '#e9eef6', '#c4cddc', '#5d6677'),
    'red':    ('#ff8f80', '#ec4a3f', '#b02a24', '#5c1411'),
    'green':  ('#8fe39a', '#3fbf62', '#23853e', '#0f4220'),
    'yellow': ('#ffe680', '#f6c431', '#c08d0c', '#5e4405'),
    'blue':   ('#8cc2ff', '#3d7fe0', '#2556a8', '#10295a'),
    'teal':   ('#7fe3d6', '#22b3a3', '#147a70', '#073a35'),
    'brown':  ('#e7b98a', '#b77a45', '#82502a', '#3d230f'),
    'money':  ('#c9f0b5', '#7fc96a', '#4c8f3f', '#1f4419'),
    'gold':   ('#fff0b0', '#f2c94c', '#b8891e', '#5a410a'),
    'glass':  ('#e6f6ff', '#a9d8ef', '#6aa9c8', '#2a5a73'),
    'meat':   ('#ffb3a7', '#e5735f', '#b04a3a', '#5a1f16'),
    'orange': ('#ffc58a', '#ff8f3a', '#c9601a', '#5e2a08'),
    'purple': ('#d6b3ff', '#9b5de5', '#6a35b0', '#2f1458'),
}
K = 6  # Konturbreite (paint-order stroke → wirkt 3px nach außen)


def _st(line, w, extra='stroke-linejoin="round" stroke-linecap="round"'):
    if not line:
        return ''
    return f' stroke="{line}" stroke-width="{w}"' + (f' {extra}' if extra else '') + ' paint-order="stroke"'


def p(d, fill, line=None, w=K, extra=''):
    """Pfad mit optionaler Tonal-Kontur."""
    return f'<path d="{d}" fill="{fill}"{_st(line, w)}{extra}/>'


def r(x, y, w, h, rx, fill, line=None, wd=K):
    """Rechteck mit optionaler Kontur."""
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"{_st(line, wd, "stroke-linejoin=\"round\"")}/>'


def c(x, y, rad, fill, line=None, w=K):
    """Kreis mit optionaler Kontur."""
    return f'<circle cx="{x}" cy="{y}" r="{rad}" fill="{fill}"{_st(line, w, "")}/>'


def e(x, y, rx, ry, fill, line=None, w=K):
    """Ellipse mit optionaler Kontur."""
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}"{_st(line, w, "")}/>'


def stroke(d, color, w, opacity=1):
    """Offene Linie (Griffe, Kabel, Details)."""
    op = f' opacity="{opacity}"' if opacity != 1 else ''
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"{op}/>'


def handle(d, mat, w=16):
    """Griff/Bügel: Kontur + Füllung des Materials."""
    m = M[mat]
    return stroke(d, m[3], w) + stroke(d, m[1], w / 2)


def gloss(x, y, w, h):
    """Der eine Glanzstreifen oben links (weiß, 40 %)."""
    rx = min(w, h) / 2
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="#fff" opacity=".4"/>'


def svg(body, shadow=(128, 228, 84)):
    """Rahmen 256×256 mit Kontaktschatten (cx, cy, rx)."""
    cx, cy, rx = shadow
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="10" fill="#000" opacity=".28"/>
{body}
</svg>'''


def box(x, y, w, h, d, mat):
    """Quader: Oberseite (hi), Front (mid), rechte Seite (lo). (x, y) = obere linke Ecke der Front."""
    hi, mid, lo, ln = M[mat]
    dx, dy = d * .45, d * .55
    top = f'M{x} {y} L{x+dx} {y-dy} L{x+w+dx} {y-dy} L{x+w} {y}Z'
    side = f'M{x+w} {y} L{x+w+dx} {y-dy} L{x+w+dx} {y+h-dy} L{x+w} {y+h}Z'
    outline = f'M{x} {y} L{x+dx} {y-dy} L{x+w+dx} {y-dy} L{x+w+dx} {y+h-dy} L{x+w} {y+h} L{x} {y+h}Z'
    return p(outline, ln, ln, K * 2) + p(top, hi) + p(side, lo) + f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{mid}"/>'


def cylinder(cx, top, bottom, rx, mat, ry=None, lid=None):
    """Stehender Zylinder (Dose, Glas, Becher): Körper mid, rechte Schattenkante lo, Deckel hi/lid."""
    hi, mid, lo, ln = M[mat]
    ry = ry or rx * .28
    body = f'M{cx-rx} {top} v{bottom-top} a{rx} {ry} 0 0 0 {2*rx} 0 v{top-bottom}z'
    shade = f'M{cx+rx*.45} {top+ry*.95} L{cx+rx*.45} {bottom+ry*.95} a{rx} {ry} 0 0 0 {rx*.55} {-ry*.95} V{top}z'
    lm = M[lid] if lid else M[mat]
    return (p(body, mid, ln) + p(shade, lo)
            + e(cx, top, rx, ry, lm[0], lm[3] if lid else ln, 4))


def plate(cx=128, cy=176, rx=100, ry=34):
    """Teller (Papier/Porzellan), flach, leicht von oben. Speise darauf oberhalb von cy zeichnen."""
    pp = M['paper']
    return (e(cx, cy + 6, rx, ry, pp[2], pp[3]) + e(cx, cy, rx, ry, pp[1])
            + e(cx, cy, rx * .7, ry * .62, pp[0]))


CARD_EMBLEM = (180, 142)  # Mittelpunkt der Emblem-Plakette auf der Karte (vor Drehung)


def plaque(shape, cx, cy, rad, mat):
    """Emblem-Plakette mit eigener Silhouette: 'circle', 'shield', 'diamond' oder 'octagon'."""
    hi, mid, lo, ln = M[mat]
    if shape == 'circle':
        return c(cx, cy, rad, mid, ln)
    if shape == 'shield':
        w, t = rad * .88, rad * .92
        d = (f'M{cx-w} {cy-t} h{2*w} v{rad*.78} q0 {rad*.72} {-w} {rad*1.08} '
             f'q{-w} {-rad*.36} {-w} {-rad*1.08}z')
        return p(d, mid, ln)
    if shape == 'diamond':
        q = rad * 1.05
        return p(f'M{cx} {cy-q} L{cx+q} {cy} L{cx} {cy+q} L{cx-q} {cy}Z', mid, ln, K * 1.6)
    if shape == 'octagon':
        pts = ' '.join(f'{cx + rad * 1.04 * math.cos(math.pi / 8 + i * math.pi / 4):.1f},'
                       f'{cy + rad * 1.04 * math.sin(math.pi / 8 + i * math.pi / 4):.1f}' for i in range(8))
        return p('M' + ' L'.join(pts.split(' ')) + 'Z', mid, ln)
    raise ValueError(shape)


def card(main, emblem='', mat='paper', rot=-10, badge=None, rad=44):
    """Ausweis-Karte (Lizenzen): Kopfband in Material `main`, Foto, Zeilen.

    badge=None: klassisch mit Chip-Zeilen, `emblem` frei positioniert.
    badge='circle'|'shield'|'diamond'|'octagon': große Plakette in `main` rechts (Mittelpunkt
    CARD_EMBLEM, Radius `rad`), `emblem` zeichnet das Symbol darauf; Textzeilen werden kürzer."""
    pa, b, mt = M[mat], M[main], M['metal']
    if badge:
        ex, ey = CARD_EMBLEM
        lines = (f'{r(106, 116, 24, 10, 5, mt[2])}\n{r(106, 140, 18, 8, 4, pa[2])}\n'
                 f'{r(106, 160, 22, 8, 4, pa[2])}')
        emblem = plaque(badge, ex, ey, rad, main) + emblem
    else:
        lines = (f'{r(108, 116, 84, 10, 5, mt[2])}\n{r(108, 136, 104, 8, 4, pa[2])}\n'
                 f'{r(108, 152, 60, 8, 4, pa[2])}')
    return f'''<g transform="rotate({rot} 128 128)">
{r(28, 64, 200, 128, 16, pa[1], pa[3])}
<path d="M28 80 a16 16 0 0 1 16 -16 h168 a16 16 0 0 1 16 16 v14 h-200z" fill="{b[1]}"/>
<rect x="28" y="94" width="200" height="6" fill="{b[2]}"/>
{r(44, 112, 52, 64, 8, pa[2])}
{c(70, 134, 12, mt[2])}<path d="M50 176 q20 -30 40 0z" fill="{mt[2]}"/>
{lines}
{emblem}
<rect x="40" y="72" width="70" height="8" rx="4" fill="#fff" opacity=".45"/>
</g>'''


def bag(x, y, w, h, mat, fold=True):
    """Tüte/Beutel von vorn: Körper, umgeschlagener Rand oben, Schattenkante rechts."""
    hi, mid, lo, ln = M[mat]
    out = p(f'M{x} {y} h{w} l6 {h-10} a10 10 0 0 1 -10 10 h{-w+8} a10 10 0 0 1 -10 -10z', mid, ln)
    out += p(f'M{x+w*.78} {y} h{w*.22} l6 {h-10} a10 10 0 0 1 -10 10 h{-w*.2}z', lo)
    if fold:
        out += r(x - 4, y - 14, w + 8, 22, 6, hi, ln, 4)
    return out


def gear(cx, cy, rad, teeth, fill):
    """Zahnrad als Polygon."""
    pts = []
    for i in range(teeth * 2):
        a = i * math.pi / teeth
        rr = rad if i % 2 == 0 else rad * .8
        for d in (-.12, .12):
            pts.append(f'{cx + rr * math.cos(a + d):.1f},{cy + rr * math.sin(a + d):.1f}')
    return f'<polygon points="{" ".join(pts)}" fill="{fill}"/>'
