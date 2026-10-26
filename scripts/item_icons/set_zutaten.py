"""Item-Icons: Getränke & Zutaten (Brauerei, Küche, Gemüse/Obst)."""
import math
from nightline import M, K, p, r, c, e, svg, box, bag, gloss, stroke, handle

pa, mt, dk = M['paper'], M['metal'], M['dark']
rd, gr, ye = M['red'], M['green'], M['yellow']
br, go, gl = M['brown'], M['gold'], M['glass']
pu, og, bl = M['purple'], M['orange'], M['blue']

ICONS = {}


# ---------- Hilfen ----------
def bottle(cx, top, nw, nb, sh, bot, w, mat, rr=14):
    """Flasche von vorn: Hals (nw breit, bis nb), Schulter bis sh, Körper bis bot. Schattenkante rechts."""
    hi, mid, lo, ln = M[mat]
    L, R, nl, nr, m = cx - w / 2, cx + w / 2, cx - nw / 2, cx + nw / 2, (nb + sh) / 2
    d = (f'M{nl} {top} V{nb} C{nl} {m} {L} {m} {L} {sh} V{bot-rr} a{rr} {rr} 0 0 0 {rr} {rr} '
         f'H{R-rr} a{rr} {rr} 0 0 0 {rr} {-rr} V{sh} C{R} {m} {nr} {m} {nr} {nb} V{top}Z')
    x0, xn = cx + w * .2, cx + nw * .18
    sd = (f'M{xn} {top} H{nr} V{nb} C{nr} {m} {R} {m} {R} {sh} V{bot-rr} a{rr} {rr} 0 0 1 {-rr} {rr} '
          f'H{x0} V{sh} L{xn} {nb}Z')
    return p(d, mid, ln) + p(sd, lo)


def drop(cx, top, s, fill, line=None, w=4):
    return p(f'M{cx} {top} q{-s} {s*1.4} {-s} {s*2} a{s} {s} 0 0 0 {2*s} 0 q0 {-s*.6} {-s} {-s*2}z', fill, line, w)


def ear(cx, cy, fill, line, s=1.0):
    """Getreideähre: Halm + Körnerpaare + Spitzenkorn."""
    out = stroke(f'M{cx} {cy+44*s} V{cy-30*s}', line, 6 * s)
    for i in range(4):
        y = cy + (22 - i * 17) * s
        for sx, a in ((-1, -32), (1, 32)):
            x = cx + sx * 9 * s
            out += (f'<ellipse cx="{x}" cy="{y}" rx="{7*s}" ry="{12*s}" fill="{fill}" stroke="{line}" '
                    f'stroke-width="4" paint-order="stroke" transform="rotate({a} {x} {y})"/>')
    out += e(cx, cy - 46 * s, 7 * s, 12 * s, fill, line, 4)
    return out


def grapes(cx, cy, rad, mat='purple', n_rows=(3, 2, 1)):
    """Traubenrispe als Symbol: Reihen von Beeren."""
    hi, mid, lo, ln = M[mat]
    pts = []
    for row, n in enumerate(n_rows):
        for i in range(n):
            pts.append((cx + (i - (n - 1) / 2) * rad * 1.8, cy + row * rad * 1.6))
    out = ''.join(c(x, y, rad, ln, ln, 6) for x, y in pts)
    out += ''.join(c(x, y, rad, mid) + c(x - rad * .35, y - rad * .35, rad * .38, hi) for x, y in pts)
    return out


def carton(mat, deco):
    """Getränkekarton mit Giebel: Front (mid), Seite (lo), Dachschräge (hi), Siegelkante."""
    hi, mid, lo, ln = M[mat]
    dx, dy = 27, 33
    x0, x1, yt, yb, ridge = 64, 164, 98, 222, 62
    xm = (x0 + x1) / 2
    front = f'M{x0} {yb} V{yt} L{xm} {ridge} L{x1} {yt} V{yb}Z'
    side = f'M{x1} {yt} L{x1+dx} {yt-dy} V{yb-dy} L{x1} {yb}Z'
    roof = f'M{xm} {ridge} L{x1} {yt} L{x1+dx} {yt-dy} L{xm+dx} {ridge-dy}Z'
    outline = (f'M{x0} {yb} V{yt} L{xm} {ridge} L{xm+dx} {ridge-dy} L{x1+dx} {yt-dy} '
               f'V{yb-dy} L{x1} {yb}Z')
    fin = f'M{xm-2} {ridge-2} L{xm+dx-2} {ridge-dy-2}'
    return (stroke(fin, ln, 18) + stroke(fin, hi, 8)
            + p(outline, ln, ln, K * 2) + p(roof, hi) + p(side, lo) + p(front, mid)
            + stroke(f'M{x0+3} {yt} L{x1-3} {yt}', lo, 4)
            + deco + gloss(x0 + 8, yt + 12, 8, 60))


def egg_d(cx, cy, s):
    return (f'M{cx} {cy-1.25*s} C{cx+.6*s} {cy-1.25*s} {cx+s} {cy-.5*s} {cx+s} {cy+.15*s} '
            f'C{cx+s} {cy+.65*s} {cx+.55*s} {cy+s} {cx} {cy+s} C{cx-.55*s} {cy+s} {cx-s} {cy+.65*s} {cx-s} {cy+.15*s} '
            f'C{cx-s} {cy-.5*s} {cx-.6*s} {cy-1.25*s} {cx} {cy-1.25*s}Z')


def shaded(d, mat, cid, shade, line=True):
    """Form mit Kontur + Schattenpartie (shade = SVG-Element in lo, auf die Form geclippt)."""
    hi, mid, lo, ln = M[mat]
    return (f'<clipPath id="{cid}"><path d="{d}"/></clipPath>'
            + p(d, mid, ln if line else None)
            + f'<g clip-path="url(#{cid})">{shade}</g>')


# ---------- Getränke ----------
# Bier – braune Flasche, langer Hals, goldener Kronkorken, gelbes Etikett mit Ähre
ICONS['beer'] = svg(f'''
{bottle(128, 34, 34, 80, 124, 226, 92, 'brown')}
{r(108, 20, 40, 18, 5, go[1], go[3], 5)}
<rect x="111" y="90" width="34" height="16" fill="{go[1]}"/><rect x="134" y="90" width="11" height="16" fill="{go[2]}"/>
<rect x="82" y="144" width="92" height="60" fill="{ye[1]}"/><rect x="146" y="144" width="28" height="60" fill="{ye[2]}"/>
<path d="M82 144 h92 M82 204 h92" stroke="{ye[3]}" stroke-width="4"/>
{ear(124, 176, go[0], br[3], .52)}
{gloss(92, 130, 9, 72)}''', (128, 228, 54))

# Wein – hohe dunkle Bordeaux-Flasche, rote Kapsel, helles Etikett mit Traube
ICONS['wine'] = svg(f'''
{bottle(128, 30, 30, 90, 124, 226, 86, 'purple')}
{p('M111 22 h34 v52 h-34z', rd[1], rd[3])}<rect x="133" y="22" width="12" height="52" fill="{rd[2]}"/>
<rect x="85" y="146" width="86" height="58" fill="{pa[1]}"/><rect x="146" y="146" width="25" height="58" fill="{pa[2]}"/>
{grapes(124, 160, 8, 'purple', (3, 2, 1))}
{gloss(94, 130, 9, 74)}''', (128, 228, 52))

# Wodka – klare Glasflasche, Metallkappe, blaues Etikett mit Schneestern
star = ''.join(f'M{128+20*math.cos(a*math.pi/3):.1f} {160+20*math.sin(a*math.pi/3):.1f} L{128-20*math.cos(a*math.pi/3):.1f} {160-20*math.sin(a*math.pi/3):.1f} ' for a in range(3))
ICONS['vodka'] = svg(f'''
{bottle(128, 42, 38, 64, 98, 226, 104, 'glass')}
{r(106, 20, 44, 26, 6, mt[1], mt[3], 5)}<rect x="138" y="20" width="12" height="26" rx="4" fill="{mt[2]}"/>
<rect x="76" y="126" width="104" height="66" fill="{bl[1]}"/><rect x="154" y="126" width="26" height="66" fill="{bl[2]}"/>
<path d="M76 126 h104 M76 192 h104" stroke="{bl[3]}" stroke-width="4"/>
{stroke(star, '#fff', 6)}
{gloss(86, 104, 9, 90)}''', (128, 228, 62))

# Whiskey – eckige Flasche mit Bernstein-Inhalt, Korken, dunkles Etikett mit Goldrahmen
ICONS['whiskey'] = svg(f'''
{r(106, 50, 28, 40, 4, gl[1], gl[3])}<rect x="124" y="50" width="10" height="40" fill="{gl[2]}"/>
{r(102, 22, 36, 32, 6, br[1], br[3], 5)}<rect x="126" y="22" width="12" height="32" rx="4" fill="{br[2]}"/>
{box(52, 100, 116, 124, 40, 'glass')}
<rect x="60" y="120" width="100" height="96" fill="{og[1]}"/>
<path d="M168 120 L178 108 V202 L168 214z" fill="{og[2]}"/>
<rect x="60" y="120" width="100" height="8" fill="{og[0]}"/>
{r(72, 142, 76, 52, 6, dk[1], dk[3], 4)}
{r(82, 152, 56, 32, 4, 'none', go[1], 4)}
{p('M110 158 l10 10 -10 10 -10 -10z', go[1])}
{gloss(62, 108, 8, 60)}''', (124, 228, 76))

# Energydrink – schlanke violette Dose mit gelbem Blitz
ICONS['energydrink'] = svg(f'''
<path d="M92 58 L100 40 a28 8 0 0 1 56 0 L164 58 V206 a36 11 0 0 1 -72 0z" fill="{pu[1]}" stroke="{pu[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M146 58 H164 V206 a36 11 0 0 1 -18 9.5z" fill="{pu[2]}"/>
<path d="M92 58 H164" stroke="{pu[3]}" stroke-width="4"/>
<path d="M92 196 H164" stroke="{pu[0]}" stroke-width="5"/>
<path d="M136 74 L104 136 H126 L114 184 L154 116 H132 L146 74z" fill="{go[1]}" stroke="{go[3]}" stroke-width="5" stroke-linejoin="round" paint-order="stroke"/>
<ellipse cx="128" cy="40" rx="28" ry="8" fill="{mt[1]}" stroke="{mt[3]}" stroke-width="4"/>
<ellipse cx="128" cy="40" rx="18" ry="5" fill="{mt[0]}"/>
<rect x="100" y="70" width="8" height="100" rx="4" fill="#fff" opacity=".4"/>''', (128, 226, 44))

# Milch – weißer Giebelkarton, blaues Feld mit Tropfen
ICONS['milch'] = svg(carton('paper', f'''
<rect x="64" y="132" width="100" height="62" fill="{bl[1]}"/>
<path d="M164 132 L191 99 V161 L164 194z" fill="{bl[2]}"/>
{drop(114, 140, 16, '#fff', bl[3])}'''), (130, 228, 76))

# Orangensaft – oranger Giebelkarton mit Orangenscheibe
seg = ''.join(f'M114 {160} L{114+22*math.cos(i*math.pi/3):.1f} {160+22*math.sin(i*math.pi/3):.1f} ' for i in range(6))
ICONS['orangensaft'] = svg(carton('orange', f'''
{c(114, 160, 32, og[0], og[3], 5)}{c(114, 160, 24, ye[1])}
{stroke(seg, og[0], 5)}{c(114, 160, 5, og[0])}
{p('M120 120 q16 -18 34 -8 q-14 18 -34 8z', gr[1], gr[3], 4)}'''), (130, 228, 76))

# Traubensaft – violetter Giebelkarton mit Traube und Blatt
ICONS['grapejuice'] = svg(carton('purple', f'''
{c(114, 158, 36, pa[1], pu[3], 4)}
{grapes(112, 146, 9, 'green', (3, 2, 1))}
{p('M116 128 q12 -16 28 -10 q-10 16 -28 10z', gr[1], gr[3], 4)}'''), (130, 228, 76))

# Bierfass – Holzfass mit Metallreifen und Zapfhahn
fass = 'M58 62 C38 110 38 170 58 212 A70 18 0 0 0 198 212 C218 170 218 110 198 62Z'
staves = ''.join(stroke(f'M{128+o} 70 C{128+o*1.22} 120 {128+o*1.22} 170 {128+o} 226', br[2], 4) for o in (-46, -22, 0, 24, 48))
hoop = lambda yy, bow: (stroke(f'M30 {yy} Q128 {yy+bow} 226 {yy}', dk[3], 16) + stroke(f'M30 {yy} Q128 {yy+bow} 226 {yy}', mt[1], 9))
ICONS['bierfass'] = svg(f'''
<clipPath id="zt_fass"><path d="{fass}"/></clipPath>
{p(fass, br[1], br[3])}
<g clip-path="url(#zt_fass)">
<path d="M166 40 C200 110 200 170 170 240 H240 V40z" fill="{br[2]}"/>
{staves}{hoop(84, 30)}{hoop(194, 30)}
</g>
{e(128, 62, 70, 18, br[0], br[3], 5)}{e(128, 62, 56, 12, br[1])}
{c(128, 62, 8, br[2])}
{r(112, 132, 32, 24, 6, mt[1], mt[3], 5)}
{p('M120 154 h16 v20 a8 8 0 0 1 -16 0z', mt[1], mt[3], 5)}
{handle('M128 132 V104', 'dark', 14)}
{gloss(60, 106, 8, 56)}''', (128, 228, 82))

# Hopfen – grüne Dolde aus Schuppen, Stiel, Blatt
cone = 'M128 52 C196 58 198 156 128 224 C58 156 60 58 128 52Z'
def bract(x, y, w=50, h=58):
    col = gr[0] if x < 112 else (gr[2] if x > 146 else gr[1])
    return p(f'M{x-w/2} {y} Q{x-w/2} {y+h*.75} {x} {y+h} Q{x+w/2} {y+h*.75} {x+w/2} {y}Z', col, gr[3], 4)
rows = [(52, (128,)), (76, (102, 154)), (100, (78, 128, 178)), (126, (102, 154)), (150, (80, 128, 176)), (174, (104, 152)), (194, (128,))][::-1]
ICONS['hopfen'] = svg(f'''
{handle('M128 56 Q124 36 140 22', 'green', 14)}
{p('M150 46 q40 -26 66 4 q-34 30 -66 -4z', gr[1], gr[3])}
{stroke('M154 44 Q182 34 206 46', gr[3], 4)}
<clipPath id="zt_hop"><path d="{cone}"/></clipPath>
{p(cone, gr[1], gr[3])}
<g clip-path="url(#zt_hop)">{''.join(bract(x, yy) for yy, xs in rows for x in xs)}</g>
{p(cone, 'none', gr[3], 5)}
{gloss(88, 92, 8, 46)}''', (128, 230, 54))

# ---------- Sack- und Tütenware ----------
# Mehl – weiße Tüte mit goldener Ähre
ICONS['mehl'] = svg(f'''<g transform="rotate(-6 128 128)">
{bag(58, 46, 134, 174, 'paper')}
{ear(124, 134, go[1], go[3], 1.0)}
{gloss(68, 58, 8, 70)}
</g>''', (128, 228, 82))

# Malz – braune Tüte mit drei gerösteten Gerstenkörnern
kern = lambda x, y, a: (f'<g transform="rotate({a} {x} {y})">{e(x, y, 16, 26, go[1], go[3], 5)}'
                         + stroke(f'M{x} {y-16} V{y+16}', go[2], 4) + '</g>')
ICONS['malz'] = svg(f'''<g transform="rotate(-6 128 128)">
{bag(58, 46, 134, 174, 'brown')}
{kern(98, 126, -24)}{kern(150, 126, 24)}{kern(124, 166, 0)}
{gloss(68, 58, 8, 70)}
</g>''', (128, 228, 82))

# Zucker – blaue Tüte mit zwei weißen Würfeln
ICONS['zucker'] = svg(f'''<g transform="rotate(-6 128 128)">
{bag(58, 46, 134, 174, 'blue')}
{box(80, 132, 44, 44, 30, 'paper')}{box(122, 158, 40, 40, 26, 'paper')}
{gloss(68, 58, 8, 70)}
</g>''', (128, 228, 82))

# Reis – rote Tüte mit weißen Reiskörnern
grains = ''.join(f'<g transform="rotate({a} {x} {y})">{e(x, y, 9, 18, pa[0], pa[3], 4)}</g>'
                 for x, y, a in ((96, 132, -30), (126, 118, 10), (154, 140, 40), (110, 168, -60), (144, 176, 20)))
ICONS['reis'] = svg(f'''<g transform="rotate(-6 128 128)">
{bag(58, 46, 134, 174, 'red')}
{grains}
{gloss(68, 58, 8, 70)}
</g>''', (128, 228, 82))

# Backpulver – kleines oranges Tütchen, Blasen steigen auf
ICONS['backpulver'] = svg(f'''<g transform="rotate(-10 128 128)">
{bag(66, 58, 118, 160, 'orange')}
{c(110, 176, 20, '#fff', og[3], 4)}{c(146, 152, 15, '#fff', og[3], 4)}{c(116, 128, 11, '#fff', og[3], 4)}{c(142, 104, 8, '#fff', og[3], 4)}
{gloss(76, 70, 8, 64)}
</g>''', (126, 228, 76))

# ---------- Küche ----------
# Kaffeebohnen – drei große Bohnen mit Mittelfurche
def bean(x, y, a, s=1.0):
    rx, ry = 44 * s, 60 * s
    return (f'<g transform="rotate({a} {x} {y})">{e(x, y, rx, ry, br[1], br[3])}'
            f'<path d="M{x+rx*.45} {y-ry*.7} A{rx} {ry} 0 0 1 {x+rx*.95} {y} A{rx} {ry} 0 0 1 {x+rx*.45} {y+ry*.7} '
            f'Q{x+rx*.75} {y} {x+rx*.45} {y-ry*.7}Z" fill="{br[2]}"/>'
            + stroke(f'M{x+4*s} {y-52*s} C{x-22*s} {y-20*s} {x+22*s} {y+20*s} {x-4*s} {y+52*s}', br[3], 7 * s)
            + '</g>')
ICONS['kaffeebohnen'] = svg(f'''
{bean(82, 98, -30, .9)}{bean(176, 104, 28, .9)}{bean(126, 158, 70, 1.0)}
<rect x="80" y="118" width="8" height="34" rx="4" fill="#fff" opacity=".4" transform="rotate(70 126 158)"/>''', (128, 226, 92))

# Butter – gelber Block, rechte Hälfte in Papier eingeschlagen
bx, by, bw, bh, bd = 22, 138, 164, 84, 92
bdx, bdy = bd * .45, bd * .55
xs = 96
ICONS['butter'] = svg(f'''
{box(bx, by, bw, bh, bd, 'yellow')}
<path d="M{xs} {by} L{xs+bdx} {by-bdy} L{bx+bw+bdx} {by-bdy} L{bx+bw} {by}Z" fill="{pa[0]}"/>
<path d="M{bx+bw} {by} L{bx+bw+bdx} {by-bdy} V{by+bh-bdy} L{bx+bw} {by+bh}Z" fill="{pa[2]}"/>
<rect x="{xs}" y="{by}" width="{bx+bw-xs}" height="{bh}" fill="{pa[1]}"/>
<path d="M{xs} {by} L{xs+bdx} {by-bdy} M{xs} {by} V{by+bh}" stroke="{pa[3]}" stroke-width="5" stroke-linecap="round"/>
<path d="M{xs+30} {by} L{xs+30+bdx} {by-bdy}" stroke="{pa[2]}" stroke-width="4"/>
{p(f'M{bx+bw} {by} L{bx+bw+bdx} {by-bdy} V{by+bh-bdy} L{bx+bw} {by+bh} H{bx} V{by} L{bx+bdx} {by-bdy} H{bx+bw+bdx}', 'none', M['yellow'][3], 5)}
{gloss(bx+8, by+10, 8, 40)}''', (122, 230, 106))

# Ei – weißes Ei vorn, braunes Ei dahinter
ICONS['ei'] = svg(f'''
{shaded(egg_d(166, 110, 62), 'brown', 'zt_ei2', e(206, 140, 44, 88, br[2]))}
{shaded(egg_d(100, 142, 74), 'paper', 'zt_ei1', e(148, 176, 50, 106, pa[2]))}
{gloss(64, 82, 10, 50)}''', (128, 220, 104))

# Nudeln – Spaghetti-Bündel mit blauer Banderole
sticks = ''
for i in range(8):
    a = (i - 3.5) * 1.6
    col = go[0] if i < 3 else (go[1] if i < 6 else go[2])
    sticks += f'<rect x="{98 + i*8}" y="18" width="8" height="220" rx="4" fill="{col}" stroke="{go[3]}" stroke-width="3" paint-order="stroke" transform="rotate({a} 128 128)"/>'
ICONS['nudeln'] = svg(f'''<g transform="rotate(-40 128 128)">
{p('M92 24 h72 v208 h-72z', go[3], go[3], K)}
{sticks}
{r(88, 106, 80, 46, 6, bl[1], bl[3], 5)}<rect x="146" y="106" width="22" height="46" rx="4" fill="{bl[2]}"/>
{stroke('M98 129 h40', bl[0], 6)}
</g>
<rect x="56" y="88" width="8" height="40" rx="4" fill="#fff" opacity=".4" transform="rotate(-40 60 108)"/>''', (128, 224, 88))

# Frittieröl – große goldene Flasche, grüner Deckel, Etikett mit Tropfen
ICONS['frittieroel'] = svg(f'''
{bottle(128, 44, 42, 66, 108, 226, 104, 'gold', 18)}
{r(102, 22, 52, 28, 6, gr[1], gr[3], 5)}<rect x="140" y="22" width="14" height="28" rx="4" fill="{gr[2]}"/>
<path d="M76 136 h104 v58 h-104z" fill="{pa[1]}"/><rect x="152" y="136" width="28" height="58" fill="{pa[2]}"/>
<path d="M76 136 h104 M76 194 h104" stroke="{go[3]}" stroke-width="4"/>
{drop(120, 142, 15, go[1], go[3])}
{gloss(86, 116, 9, 80)}''', (128, 228, 62))

# ---------- Gemüse & Obst ----------
# Kartoffeln – zwei unregelmäßige Knollen mit Augen
k1 = 'M120 70 C164 50 214 60 222 100 C230 140 196 160 160 156 C124 152 100 140 98 110 C96 90 104 78 120 70Z'
k2 = 'M58 128 C78 102 140 104 170 122 C204 142 196 202 150 212 C110 220 58 214 42 186 C32 166 42 146 58 128Z'
eyes = lambda pts: ''.join(stroke(f'M{x-6} {y} q6 -6 12 0', br[3], 5) for x, y in pts)
ICONS['kartoffeln'] = svg(f'''
{shaded(k1, 'brown', 'zt_k1', e(210, 130, 46, 40, br[2]))}
{eyes(((150, 92), (194, 110)))}
{shaded(k2, 'brown', 'zt_k2', e(176, 206, 60, 46, br[2]))}
{eyes(((88, 150), (130, 176), (78, 192)))}
{gloss(70, 132, 46, 9)}''', (128, 222, 96))

# Paprika – orange Schote, gelappt, grüner Stiel
pap = ('M128 70 C68 56 42 92 50 142 C56 190 76 222 100 220 C114 219 122 212 128 206 '
       'C134 212 142 219 156 220 C180 222 200 190 206 142 C214 92 188 56 128 70Z')
ICONS['paprika'] = svg(f'''
{shaded(pap, 'orange', 'zt_pa', e(206, 150, 40, 90, og[2]))}
{stroke('M98 96 C86 130 88 178 100 214', og[2], 5)}{stroke('M156 96 C168 130 166 178 156 214', og[2], 5)}
{p('M92 76 C104 58 152 58 164 76 C150 86 106 86 92 76Z', gr[1], gr[3])}
{handle('M128 70 Q126 44 150 28', 'green', 18)}
{gloss(66, 108, 9, 50)}''', (128, 226, 82))

# Tomate – rund, rot, grüner Sternkelch
calyx = 'M128 62 ' + ' '.join(
    f'L{128+40*math.cos(a):.1f} {66+16*math.sin(a):.1f} L{128+12*math.cos(a+.63):.1f} {66+6*math.sin(a+.63):.1f}'
    for a in [i * 2 * math.pi / 5 - math.pi / 2 + .3 for i in range(5)]) + 'Z'
tom = 'M128 62 C196 50 226 96 224 138 C222 190 180 224 128 224 C76 224 34 190 32 138 C30 96 60 50 128 62Z'
ICONS['tomate'] = svg(f'''
{shaded(tom, 'red', 'zt_to', e(214, 160, 56, 96, rd[2]))}
{stroke('M128 72 C112 110 112 180 128 220', rd[2], 4, .7)}
{p(calyx, gr[1], gr[3], 5)}
{handle('M128 64 Q128 44 140 34', 'green', 14)}
{gloss(62, 100, 9, 50)}''', (128, 228, 90))

# Zwiebel – goldene Knolle, spitzer Kopf, Streifen, Wurzeln
zw = 'M128 40 C134 70 150 82 178 96 C214 116 222 170 192 200 C170 222 86 222 64 200 C34 170 42 116 78 96 C106 82 122 70 128 40Z'
ICONS['zwiebel'] = svg(f'''
{stroke('M112 214 l-8 14 M128 216 v14 M144 214 l8 14', pa[3], 6)}
{shaded(zw, 'gold', 'zt_zw', e(214, 160, 56, 90, go[2]))}
{stroke('M128 48 C96 90 88 160 112 214', go[2], 4)}{stroke('M128 48 C160 90 168 160 146 214', go[2], 4)}
{stroke('M120 60 C70 104 62 170 84 206', go[2], 4)}
{handle('M128 44 Q126 30 136 20', 'brown', 12)}
{gloss(64, 124, 9, 44)}''', (128, 226, 88))

# Trauben – violette Rispe, brauner Stiel, grünes Blatt
pts = []
for row, n in enumerate((4, 3, 3, 2, 1)):
    for i in range(n):
        pts.append((128 + (i - (n - 1) / 2) * 38, 76 + row * 34))
ICONS['trauben'] = svg(f'''
{handle('M128 64 Q126 40 112 24', 'brown', 14)}
{p('M128 50 q44 -38 84 -14 q-26 40 -84 14z', gr[1], gr[3])}{stroke('M134 48 Q170 34 200 38', gr[3], 4)}
{''.join(c(x, y, 22, pu[3], pu[3], K) for x, y in pts)}
{''.join(c(x, y, 22, pu[1]) + p(f'M{x+22} {y} a22 22 0 0 1 -22 22 a26 26 0 0 0 22 -22z', pu[2]) + c(x-8, y-8, 7, pu[0]) for x, y in pts)}
''', (128, 228, 60))
