"""Item-Icons: Werkstatt, Fahrzeugteile, Elektronik, Graffiti, Lizenzen (Paket „werkstatt“)."""
from nightline import M, K, p, r, c, e, svg, box, stroke, handle, gloss, cylinder, card, gear, CARD_EMBLEM

pa = M['paper']
mt, dk = M['metal'], M['dark']
rd, y, g, b = M['red'], M['yellow'], M['green'], M['blue']
t, pu, gd, gl = M['teal'], M['purple'], M['gold'], M['glass']

ICONS = {}


def _ol(shape, line, w=K):
    """Tonal-Kontur an ein fertiges Element (z. B. gear()) anhängen."""
    return shape.replace('/>', f' stroke="{line}" stroke-width="{w}" stroke-linejoin="round" paint-order="stroke"/>', 1)


# Autobatterie – dunkler Block, Pole rot/metall, gelber Blitz
ICONS['autobatterie'] = svg(f'''
{box(30, 106, 172, 104, 44, 'dark')}
<rect x="30" y="126" width="172" height="6" fill="{dk[2]}"/>
{cylinder(74, 74, 94, 16, 'red')}{cylinder(160, 74, 94, 16, 'metal')}
<path d="M126 136 l-28 40 h22 l-8 30 l34 -44 h-22 l10 -26z" fill="{y[1]}" stroke="{y[3]}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"/>
{gloss(40, 112, 56, 7)}''', (124, 222, 98))

# Autoscheibe – Windschutzscheibe mit Gummirahmen und Innenspiegel
ICONS['autoscheibe'] = svg(f'''
{p('M26 190 L70 72 Q128 58 186 72 L230 190 Q128 208 26 190Z', dk[1], dk[3])}
{p('M44 181 L82 84 Q128 72 174 84 L212 181 Q128 196 44 181Z', gl[1])}
{p('M150 77 Q164 80 174 84 L212 181 Q198 184 182 186Z', gl[2])}
{p('M44 181 L82 84 Q100 79 112 77 L70 184Z', gl[0])}
{r(122, 76, 12, 18, 3, dk[1])}
{r(98, 90, 60, 18, 8, dk[1], dk[3], 4)}
{stroke('M92 164 L128 112', '#fff', 10, .4)}''', (128, 216, 100))

# Autoshampoo – blauer Eimer mit Schaum, gelber Schwamm
foam = [(76, 94, 22), (108, 82, 28), (142, 92, 22), (124, 62, 16)]
ICONS['autoshampoo'] = svg(f'''
{handle('M46 110 Q108 18 170 110', 'metal', 12)}
{p('M38 108 h140 l-12 100 a12 12 0 0 1 -12 10 h-92 a12 12 0 0 1 -12 -10z', b[1], b[3])}
{p('M148 108 h30 l-12 100 a12 12 0 0 1 -12 10 h-10z', b[2])}
<rect x="44" y="132" width="128" height="8" fill="{b[2]}"/>
{''.join(c(x, yy, rr + 4, pa[3]) for x, yy, rr in foam)}
{''.join(c(x, yy, rr, pa[1]) for x, yy, rr in foam)}
{''.join(c(x - 4, yy - 4, rr - 6, pa[0]) for x, yy, rr in foam)}
{gloss(52, 146, 8, 52)}
{box(150, 172, 64, 40, 24, 'yellow')}
{c(166, 186, 5, y[2])}{c(186, 198, 5, y[2])}{c(200, 182, 5, y[2])}''', (128, 226, 98))

# Akkubohrer – gelber Körper, Metallfutter, Bit, dunkler Akku
ICONS['bohrer'] = svg(f'''
{r(128, 120, 16, 30, 7, dk[1], dk[3], 4)}
{p('M74 116 h56 l-12 74 h-56z', y[1], y[3])}
{p('M114 116 h16 l-12 74 h-16z', y[2])}
{r(30, 56, 144, 66, 30, y[1], y[3])}
<path d="M60 108 h104 a14 14 0 0 1 -12 12 h-92z" fill="{y[2]}"/>
{r(40, 74, 22, 30, 8, dk[1])}
{p('M170 66 h30 l14 14 v22 l-14 14 h-30z', mt[1], mt[3])}
<path d="M182 68 v46 M194 68 v46" stroke="{mt[2]}" stroke-width="4"/>
{r(212, 84, 18, 14, 3, mt[0], mt[3], 4)}
{box(44, 188, 104, 26, 22, 'dark')}
{c(68, 201, 5, g[1])}
{gloss(48, 64, 70, 8)}''', (124, 224, 92))

# Bremsbeläge – gelochte Bremsscheibe mit rotem Bremssattel
import math
holes = ''.join(c(116 + 74 * math.cos(i * math.pi / 6 + .26), 134 + 74 * math.sin(i * math.pi / 6 + .26), 5, mt[2]) for i in range(12))
lugs = ''.join(c(116 + 20 * math.cos(i * 1.2566 - 1.57), 134 + 20 * math.sin(i * 1.2566 - 1.57), 5, mt[3]) for i in range(5))


def _arc_pt(rad, deg, cx=116, cy=134):
    a = math.radians(deg)
    return f'{cx + rad * math.cos(a):.1f} {cy + rad * math.sin(a):.1f}'


cal = (f'M{_arc_pt(104, -100)} A104 104 0 0 1 {_arc_pt(104, -18)} '
       f'L{_arc_pt(60, -18)} A60 60 0 0 0 {_arc_pt(60, -100)}Z')
cal_hi = (f'M{_arc_pt(104, -100)} A104 104 0 0 1 {_arc_pt(104, -18)} '
          f'L{_arc_pt(92, -18)} A92 92 0 0 0 {_arc_pt(92, -100)}Z')
ICONS['bremsbelaege'] = svg(f'''
{c(116, 134, 88, mt[1], mt[3])}
{c(116, 134, 62, 'none', mt[2], 4)}
{holes}
{c(116, 134, 42, mt[2], mt[3], 5)}{c(112, 130, 32, mt[0])}
{lugs}{c(116, 134, 9, dk[1])}
{p(cal, rd[1], rd[3])}
{p(cal_hi, rd[0])}
{c(*map(float, _arc_pt(78, -78).split()), 7, mt[1], mt[3], 4)}{c(*map(float, _arc_pt(78, -38).split()), 7, mt[1], mt[3], 4)}
{stroke('M44 116 A74 74 0 0 1 80 70', '#fff', 10, .35)}''', (116, 230, 86))

# Diagnosegerät – Handgerät mit Kurven-Display, Kabel zum OBD-Stecker
ICONS['diagnosegeraet'] = svg(f'''
{handle('M120 196 C 150 228, 204 216, 198 172', 'dark', 14)}
{r(186, 160, 24, 16, 4, dk[2], dk[3], 4)}
{p('M172 126 h52 l-6 36 h-40z', dk[1], dk[3])}
{r(176, 116, 44, 14, 4, mt[1], mt[3], 4)}
{r(34, 24, 122, 190, 24, dk[1], dk[3])}
{r(136, 40, 12, 158, 6, dk[2])}
{r(48, 42, 94, 76, 10, dk[3])}
{stroke('M60 100 l14 -12 12 8 12 -28 12 18 12 -24 12 14', t[0], 5)}
{c(96, 152, 22, dk[2], dk[3], 4)}{c(96, 152, 9, t[1])}
{r(54, 184, 28, 14, 7, g[1])}{r(110, 184, 28, 14, 7, rd[1])}
{gloss(46, 29, 54, 7)}''', (128, 226, 96))

# Getriebeteile – großes Stahlzahnrad, kleines Messingzahnrad
def _gear(cx, cy, rad, teeth, mat):
    m = M[mat]
    return (_ol(gear(cx, cy, rad, teeth, m[1]), m[3])
            + c(cx, cy, rad * .6, m[0])
            + c(cx, cy, rad * .32, m[2], m[3], 4)
            + c(cx, cy, rad * .14, dk[2]))


ICONS['getriebeteile'] = svg(f'''
{_gear(180, 176, 46, 9, 'gold')}
{_gear(98, 106, 78, 12, 'metal')}
{stroke('M64 94 A36 36 0 0 1 86 72', '#fff', 8, .45)}''', (126, 230, 98))

# Hackgerät – Laptop mit grünem Code und offenem Schloss
code = [(72, 54, 44), (124, 54, 20), (72, 70, 24), (104, 70, 36), (72, 86, 52), (72, 102, 30), (110, 102, 18)]
keys = (''.join(r(64 + i * 17, 154, 13, 8, 3, dk[2]) for i in range(8))
        + ''.join(r(56 + i * 17, 168, 13, 8, 3, dk[2]) for i in range(9)))
ICONS['hackgeraet'] = svg(f'''
{r(48, 26, 160, 120, 14, dk[1], dk[3])}
{r(60, 38, 136, 96, 6, dk[3])}
{''.join(r(x, yy, w, 8, 4, g[1]) for x, yy, w in code)}
{r(72, 118, 14, 10, 2, g[0])}
{stroke('M158 92 v-12 a11 11 0 0 1 22 0 v-6', rd[1], 6)}
{r(150, 92, 34, 28, 6, rd[1], rd[3], 4)}
{p('M48 146 h160 l22 50 h-204z', dk[0], dk[3])}
{p('M26 196 h204 v6 a8 8 0 0 1 -8 8 h-188 a8 8 0 0 1 -8 -8z', dk[2], dk[3])}
{keys}{r(96, 182, 64, 8, 4, dk[2])}
{gloss(51, 40, 6, 84)}''', (128, 222, 106))

# Karosserieteile – Autotür in Lackblau mit Fenster und Griff
ICONS['karosserieteile'] = svg(f'''
{p('M40 114 L92 50 H206 A16 16 0 0 1 222 66 V196 A12 12 0 0 1 210 208 H44 A12 12 0 0 1 32 196 V124Z', b[1], b[3])}
{p('M32 180 H222 V196 A12 12 0 0 1 210 208 H44 A12 12 0 0 1 32 196Z', b[2])}
{p('M206 50 A16 16 0 0 1 222 66 V180 H206Z', b[2])}
{p('M64 114 L102 66 H190 A8 8 0 0 1 198 74 V114Z', gl[1], b[3], 4)}
{p('M150 66 H190 A8 8 0 0 1 198 74 V114 H124Z', gl[2])}
{stroke('M38 162 H218', b[3], 4)}
{r(150, 128, 40, 12, 6, mt[1], mt[3], 4)}
{gloss(44, 136, 72, 7)}''', (128, 222, 100))

# Kühlerteile – Kühlernetz mit Lamellen, Kühlmittelflasche mit Schneeflocke
fins = ''.join(r(48 + i * 17, 100, 8, 80, 2, mt[2]) for i in range(7))
ICONS['kuehlerteile'] = svg(f'''
{box(24, 86, 150, 110, 26, 'metal')}
{r(36, 98, 126, 86, 4, dk[2])}
{fins}
{gloss(32, 89, 52, 6)}
{r(172, 92, 36, 24, 6, dk[1], dk[3])}
{r(156, 112, 72, 104, 16, t[1], t[3])}
{r(206, 120, 14, 88, 7, t[2])}
{stroke('M192 142 v38 M175 151 l34 20 M175 171 l34 -20', '#fff', 5)}
{gloss(164, 124, 8, 46)}''', (126, 226, 102))

# Ladekabel – weißes Kabel mit USB-A- und USB-C-Stecker
def _plug(x, yy, ang, tip):
    return f'''<g transform="translate({x} {yy}) rotate({ang})">
{r(-8, -10, 16, 14, 4, pa[2], pa[3], 4)}
{tip}
{r(-18, -56, 36, 48, 9, pa[1], pa[3])}
{r(6, -50, 8, 36, 4, pa[2])}
</g>'''


usb_a = r(-12, -80, 24, 28, 3, mt[1], mt[3], 4) + r(-6, -72, 12, 8, 2, mt[3])
usb_c = r(-10, -74, 20, 22, 8, mt[1], mt[3], 4)
ICONS['ladekabel'] = svg(f'''
{handle('M82 96 C 104 136, 34 150, 52 190 C 70 228, 150 214, 136 170 C 128 146, 150 142, 168 166', 'paper', 22)}
{_plug(80, 92, -26, usb_a)}
{_plug(168, 166, 136, usb_c)}
{gloss(52, 42, 8, 34).replace('<rect', '<rect transform="rotate(-26 80 92)"')}''', (128, 226, 92))

# Motorteile – Kolben mit Pleuel, Zündkerze
ICONS['motorteile'] = svg(f'''
{p('M90 104 h20 l10 72 h-40z', mt[1], mt[3])}
{r(96, 120, 8, 40, 4, mt[2])}
{c(100, 192, 28, mt[1], mt[3])}{c(100, 192, 13, dk[2])}
{cylinder(100, 34, 112, 62, 'metal', 14)}
{stroke('M38 56 a62 14 0 0 0 124 0 M38 72 a62 14 0 0 0 124 0', mt[3], 5)}
{c(100, 100, 12, mt[2], mt[3], 4)}
{gloss(46, 80, 8, 34)}
<g transform="rotate(20 192 110)">
{r(184, 24, 16, 18, 4, mt[1], mt[3], 4)}
{r(176, 40, 32, 62, 12, pa[1], pa[3])}
{r(194, 46, 8, 50, 4, pa[2])}
{r(170, 100, 44, 26, 5, mt[2], mt[3])}
{r(180, 126, 24, 38, 3, mt[1], mt[3], 4)}
<path d="M180 136 h24 M180 148 h24" stroke="{mt[2]}" stroke-width="4"/>
{stroke('M192 166 v12 h12', mt[3], 6)}
</g>''', (124, 228, 92))

# Powerbank – blauer Akkublock, weißer Blitz, Ladestand-LEDs
ICONS['powerbank'] = svg(f'''<g transform="rotate(-8 128 128)">
{r(106, 20, 44, 16, 4, dk[1], dk[3], 4)}
{r(60, 30, 136, 194, 26, b[1], b[3])}
{r(168, 40, 18, 174, 9, b[2])}
{p('M140 66 l-38 58 h28 l-10 50 l40 -62 h-28 l12 -46z', '#fff', b[3], 4)}
{c(92, 198, 6, t[0])}{c(112, 198, 6, t[0])}{c(132, 198, 6, t[0])}{c(152, 198, 6, b[3])}
{gloss(72, 44, 8, 70)}
</g>''', (130, 230, 80))

# Reparaturset – lila Koffer mit Schraubenschlüssel + Schraubendreher
ICONS['repairkit'] = svg(f'''
{handle('M98 84 v-18 a10 10 0 0 1 10 -10 h40 a10 10 0 0 1 10 10 v18', 'dark', 16)}
{box(30, 100, 172, 108, 40, 'purple')}
<rect x="30" y="120" width="172" height="7" fill="{pu[2]}"/>
{stroke('M90 196 L134 152', mt[3], 18)}{stroke('M90 196 L134 152', mt[0], 9)}
{c(142, 144, 17, mt[0], mt[3], 5)}
<rect x="-7" y="-22" width="14" height="20" fill="{pu[1]}" transform="translate(142 144) rotate(45)"/>
{stroke('M128 168 L98 140', mt[3], 12)}{stroke('M128 168 L98 140', mt[0], 5)}
{stroke('M150 190 L128 168', y[3], 24)}{stroke('M150 190 L128 168', y[1], 15)}
{gloss(40, 106, 60, 7)}''', (124, 226, 98))

# SIM-Karte – Karte mit abgeschrägter Ecke, Goldchip
ICONS['simkarte'] = svg(f'''<g transform="rotate(-12 128 128)">
{p('M70 30 h82 l38 38 v144 a12 12 0 0 1 -12 12 h-108 a12 12 0 0 1 -12 -12 v-170 a12 12 0 0 1 12 -12z', t[1], t[3])}
{p('M168 46 l22 22 v144 a12 12 0 0 1 -12 12 h-10z', t[2])}
{r(78, 100, 84, 74, 12, gd[1], gd[3], 5)}
<path d="M78 124 h84 M78 150 h84 M108 100 v24 M132 100 v24 M108 150 v24 M132 150 v24" stroke="{gd[2]}" stroke-width="4"/>
{gloss(72, 42, 60, 8)}
</g>''', (124, 230, 82))

# Spraydose – Graffiti-Dose, lila Banderole, Farbnebel
ICONS['spraydose'] = svg(f'''<g transform="rotate(12 128 128)">
{r(112, 28, 32, 24, 6, dk[1], dk[3], 4)}
{r(176, 34, 12, 10, 3, dk[2])}
{r(144, 34, 34, 10, 3, dk[1])}
{p('M92 80 Q128 40 164 80z', mt[1], mt[3])}
{r(88, 76, 80, 146, 14, mt[1], mt[3])}
{r(88, 104, 80, 84, 0, pu[1])}
{r(146, 80, 16, 138, 8, mt[2])}
{r(146, 104, 16, 84, 0, pu[2])}
{c(122, 146, 18, pu[0])}
{gloss(96, 84, 8, 116)}
</g>
{c(206, 48, 8, pu[1])}{c(224, 70, 6, pu[0])}{c(220, 30, 5, pu[1])}{c(232, 48, 4, pu[0])}''', (132, 228, 62))

# Graffiti-Entferner – türkise Sprühflasche, weißes Etikett mit Glanzstern
ICONS['graffiti_entferner'] = svg(f'''
{r(108, 72, 40, 22, 4, dk[1], dk[3])}
{p('M150 64 h14 l-6 38 a6 6 0 0 1 -10 -2z', dk[2], dk[3], 4)}
{p('M98 74 v-28 a14 14 0 0 1 14 -14 h56 l30 8 v20 h-28 l-8 14z', dk[1], dk[3])}
{r(194, 36, 14, 20, 4, t[1], t[3], 4)}
{p('M80 106 a14 14 0 0 1 14 -14 h68 a14 14 0 0 1 14 14 v104 a12 12 0 0 1 -12 12 h-84 a12 12 0 0 1 -12 -12z', t[1], t[3])}
{p('M154 92 h8 a14 14 0 0 1 14 14 v104 a12 12 0 0 1 -12 12 h-10z', t[2])}
{r(96, 124, 66, 74, 10, pa[0], pa[3], 4)}
{p('M129 134 Q133 157 154 161 Q133 165 129 188 Q125 165 104 161 Q125 157 129 134z', t[1])}
{gloss(88, 100, 8, 96)}
{c(222, 34, 5, '#fff')}{c(230, 52, 4, '#fff')}{c(218, 58, 4, '#fff')}''', (128, 230, 60))

# Starthilfekabel – rotes und schwarzes Kabel mit Polzangen
def _clamp(x, yy, ang, mat):
    m = M[mat]
    return f'''<g transform="translate({x} {yy}) rotate({ang})">
{p('M-16 2 L-14 -40 L-2 -32 L-4 2Z', mt[1], mt[3], 4)}
{p('M16 2 L14 -40 L2 -32 L4 2Z', mt[2], mt[3], 4)}
{p('M-18 0 h36 l-4 46 a8 8 0 0 1 -8 7 h-12 a8 8 0 0 1 -8 -7z', m[1], m[3])}
{r(4, 6, 8, 38, 4, m[2])}
</g>'''


ICONS['starthilfekabel'] = svg(f'''
{handle('M118 152 C 126 210, 214 214, 214 160 C 214 116, 160 112, 150 146', 'dark', 18)}
{handle('M72 150 C 60 216, 190 230, 200 180 C 208 140, 160 124, 140 156', 'red', 18)}
{_clamp(72, 98, -16, 'red')}
{_clamp(118, 100, 14, 'dark')}
{gloss(60, 104, 7, 36).replace('<rect', '<rect transform="rotate(-16 72 98)"')}''', (134, 228, 96))

# Lizenzen – Karte aus nightline.card() mit großer Plakette (Silhouette je Ausweis verschieden)
_ex, _ey = CARD_EMBLEM

# Führerschein – runde rote Plakette mit Lenkrad (Kranz, drei Speichen, Nabe)
ICONS['driver_license'] = svg(card('red', f'''
{c(_ex, _ey, 27, 'none', '#fff', 10)}
<path d="M{_ex-27} {_ey-2} h54 M{_ex} {_ey} v27" stroke="#fff" stroke-width="10" stroke-linecap="round"/>
{c(_ex, _ey, 12, '#fff')}{c(_ex, _ey, 5, rd[2])}''', badge='circle'))

# Waffenschein – grüne Raute mit Zielscheibe/Fadenkreuz
ICONS['weaponlicense'] = svg(card('green', f'''
{c(_ex, _ey, 24, '#fff')}{c(_ex, _ey, 15, g[2])}{c(_ex, _ey, 7, '#fff')}
<path d="M{_ex} {_ey-40} v12 M{_ex} {_ey+28} v12 M{_ex-40} {_ey} h12 M{_ex+28} {_ey} h12" stroke="#fff" stroke-width="8" stroke-linecap="round"/>''', badge='diamond'))

# Anwaltsausweis – dunkles Achteck mit goldener Waage
ICONS['lawyerpass'] = svg(card('dark', f'''
<path d="M{_ex} {_ey-24} v42 M{_ex-16} {_ey+20} h32 M{_ex-26} {_ey-16} h52" stroke="{gd[1]}" stroke-width="8" stroke-linecap="round"/>
<path d="M{_ex-26} {_ey-16} l-11 20 M{_ex-26} {_ey-16} l11 20 M{_ex+26} {_ey-16} l-11 20 M{_ex+26} {_ey-16} l11 20" stroke="{gd[1]}" stroke-width="4" stroke-linecap="round"/>
{p(f'M{_ex-40} {_ey+4} h28 a14 11 0 0 1 -28 0z', gd[1])}
{p(f'M{_ex+12} {_ey+4} h28 a14 11 0 0 1 -28 0z', gd[1])}
{c(_ex, _ey-24, 6, gd[1])}''', badge='octagon'))


# Schlüsselkarte (Aufzug/Hotel) – dunkle Karte, Akzentband, Aufzugpfeile, kontaktlos-Wellen
_dk, _ak, _mt = M['dark'], ('#ffb08f', '#ff7a45', '#c4501f', '#5a2108'), M['metal']
ICONS['aufzugkarte'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(40, 60, 176, 116, 16, _dk[1], _dk[3])}
<path d="M40 76 a16 16 0 0 1 16 -16 h144 a16 16 0 0 1 16 16 v14 h-176z" fill="{_ak[1]}"/>
<rect x="40" y="88" width="176" height="6" fill="{_ak[2]}"/>
{r(60, 112, 46, 46, 10, _dk[2], _dk[0], 4)}
<path d="M83 120 l10 12 h-20z M83 150 l10 -12 h-20z" fill="{_mt[0]}"/>
<path d="M150 118 a22 22 0 0 1 0 34 M164 108 a36 36 0 0 1 0 54 M178 98 a50 50 0 0 1 0 74" fill="none" stroke="{_mt[1]}" stroke-width="7" stroke-linecap="round"/>
{gloss(52, 66, 70, 7)}
</g>''', (124, 222, 92))

# Bankkarte (Fleeca) – grüne Karte mit Streifen, Goldchip, Kartennummer
_gr = ('#5fe39a', '#22994f', '#136b37', '#0a3d20')
ICONS['bankkarte'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(30, 62, 196, 128, 16, _gr[1], _gr[3])}
<path d="M30 160 h196 v14 a16 16 0 0 1 -16 16 h-164 a16 16 0 0 1 -16 -16z" fill="{_gr[2]}"/>
<path d="M120 62 l60 128 M150 62 l60 128 M180 62 l46 98" stroke="#fff" stroke-opacity="0.1" stroke-width="5"/>
<text x="48" y="96" font-family="Arial Black, Arial" font-style="italic" font-weight="900" font-size="26" fill="#fff">FLEECA</text>
{r(50, 110, 38, 28, 6, '#f1d58a', '#9a7a2c', 3)}
<path d="M50 124 h38 M69 110 v28" stroke="#c9a24c" stroke-width="2"/>
<path d="M50 160 h26 M86 160 h26 M122 160 h26 M158 160 h26" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity="0.85"/>
{gloss(42, 70, 70, 7)}
</g>''', (126, 214, 96))

# PIN-Brief – Umschlag mit gelbem Zettel und PIN-Punkten
ICONS['bankbrief'] = svg(f'''
{r(30, 84, 196, 128, 12, '#f2f3f5', '#7c818c')}
<path d="M30 96 l98 62 l98 -62" fill="none" stroke="#7c818c" stroke-width="6" stroke-linejoin="round"/>
<g transform="rotate(-8 128 70)">{r(70, 30, 116, 86, 6, '#ffe35a', '#b8981c', 4)}
<path d="M86 56 h60" stroke="#2a2a3f" stroke-width="5" stroke-linecap="round"/>
<circle cx="92" cy="86" r="7" fill="#2a2a3f"/><circle cx="114" cy="86" r="7" fill="#2a2a3f"/><circle cx="136" cy="86" r="7" fill="#2a2a3f"/><circle cx="158" cy="86" r="7" fill="#2a2a3f"/></g>
<rect x="150" y="170" width="62" height="26" rx="4" fill="#22994f"/>
<text x="157" y="189" font-family="Arial Black, Arial" font-style="italic" font-weight="900" font-size="14" fill="#fff">FLEECA</text>''', (128, 226, 92))
