"""Item-Icons: Ausweise, Fahrzeug & Werkstatt, Erste Hilfe, Alltag (Basis-Set)."""
import math
from nightline import M, K, p, r, c, svg, box, card, gloss, CARD_EMBLEM

pa, b = M['paper'], M['blue']
mt, dk = M['metal'], M['dark']
rd, y, g = M['red'], M['yellow'], M['green']

ICONS = {}

# Personalausweis – Karte leicht gekippt, blauer Kopf, Foto, Chip, keine Schrift
_ex, _ey = CARD_EMBLEM
ICONS['id_card'] = svg(card('blue', f'''
<path d="M{_ex} {_ey-26} l7.6 15.5 l17 2.5 l-12.3 12 l2.9 17 l-15.2 -8 l-15.2 8 l2.9 -17 l-12.3 -12 l17 -2.5z" fill="#fff" stroke="#fff" stroke-width="4" stroke-linejoin="round"/>''', badge='shield'))

# Fahrzeugschlüssel – Funk-Fob + Bart + Ring
ICONS['fahrzeugschluessel'] = svg(f'''
{c(74, 70, 26, 'none', mt[3], 14)}{c(74, 70, 26, 'none', mt[1], 8)}
<path d="M124 132 L196 204 L210 198 L214 184 L206 176 L214 168 L204 158 L212 150 L200 138 L170 108Z" fill="{mt[1]}" stroke="{mt[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M140 150 L198 208" stroke="{mt[2]}" stroke-width="5"/>
<g transform="rotate(-45 108 116)">
{r(68, 62, 80, 112, 36, dk[1], dk[3])}
<rect x="78" y="70" width="10" height="64" rx="5" fill="{dk[0]}"/>
{c(108, 100, 13, dk[2])}<path d="M101 103 l7 -8 7 8" stroke="{M['teal'][0]}" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
{c(108, 134, 13, dk[2])}<path d="M101 131 l7 8 7 -8" stroke="{M['teal'][0]}" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
{c(108, 160, 8, M['red'][1])}
</g>
{c(86, 88, 9, mt[2], mt[3], 4)}''')

# Werkzeugkasten – Quader rot mit Griff und Schlössern
ICONS['werkzeugkasten'] = svg(f'''
<path d="M96 76 v-20 a12 12 0 0 1 12 -12 h40 a12 12 0 0 1 12 12 v20" fill="none" stroke="{mt[3]}" stroke-width="18" stroke-linecap="round"/>
<path d="M96 76 v-20 a12 12 0 0 1 12 -12 h40 a12 12 0 0 1 12 12 v20" fill="none" stroke="{mt[1]}" stroke-width="9" stroke-linecap="round"/>
{box(36, 96, 168, 112, 40, 'red')}
<rect x="36" y="128" width="168" height="8" fill="{rd[2]}"/>
{r(62, 120, 26, 24, 5, mt[1], mt[3], 4)}{r(152, 120, 26, 24, 5, mt[1], mt[3], 4)}
<rect x="44" y="104" width="60" height="7" rx="3.5" fill="#fff" opacity=".35"/>''')

# Motoröl – gelber Kanister, schwarzes Etikett mit Tropfen
ICONS['motoroel'] = svg(f'''
{r(150, 30, 40, 20, 5, dk[1], dk[3])}{r(156, 46, 28, 18, 3, dk[2])}
<path d="M58 90 a22 22 0 0 1 22 -22 h104 a14 14 0 0 1 14 14 v126 a10 10 0 0 1 -10 10 h-120 a10 10 0 0 1 -10 -10z" fill="{y[1]}" stroke="{y[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M188 72 a14 14 0 0 1 10 10 v126 a10 10 0 0 1 -10 10 h-12 v-146z" fill="{y[2]}"/>
<path d="M76 68 v-8 a16 16 0 0 1 16 -16 h30" fill="none" stroke="{y[3]}" stroke-width="14" stroke-linecap="round"/>
<path d="M76 68 v-8 a16 16 0 0 1 16 -16 h30" fill="none" stroke="{y[2]}" stroke-width="7" stroke-linecap="round"/>
{r(76, 112, 92, 82, 10, dk[1])}
<path d="M122 124 q-20 28 -20 40 a20 20 0 0 0 40 0 q0 -12 -20 -40z" fill="{y[1]}"/>
<path d="M112 162 a10 10 0 0 0 8 10" stroke="#fff" stroke-width="4" fill="none" stroke-linecap="round" opacity=".7"/>
<rect x="70" y="80" width="60" height="8" rx="4" fill="#fff" opacity=".45"/>''')

# Reifen – Gummi mit Profil, Felge mit 5 Speichen
ti = M['dark']
spokes = ''.join(
    f'<path d="M128 124 L{128+52*math.cos(i*1.2566-0.22):.1f} {124+52*math.sin(i*1.2566-0.22):.1f} A52 52 0 0 1 {128+52*math.cos(i*1.2566+0.22):.1f} {124+52*math.sin(i*1.2566+0.22):.1f}Z" fill="{mt[2]}"/>'
    for i in range(5))
tread = ''.join(f'<rect x="122" y="22" width="12" height="16" rx="3" fill="{ti[2]}" transform="rotate({i*15} 128 124)"/>' for i in range(24))
ICONS['reifen'] = svg(f'''
{c(128, 124, 100, ti[1], ti[3])}{tread}
{c(128, 124, 78, ti[2])}
{c(128, 124, 60, mt[0], mt[3], 5)}{c(128, 124, 52, mt[1])}{spokes}
{c(128, 124, 18, mt[0], mt[3], 4)}{c(128, 124, 6, mt[3])}
<path d="M62 76 a84 84 0 0 1 52 -34" stroke="#fff" stroke-opacity=".22" stroke-width="10" fill="none" stroke-linecap="round"/>''')

# Erste-Hilfe-Kasten – grün, weißes Kreuz
ICONS['firstaid'] = svg(f'''
<path d="M100 86 v-18 a10 10 0 0 1 10 -10 h36 a10 10 0 0 1 10 10 v18" fill="none" stroke="{g[3]}" stroke-width="16" stroke-linecap="round"/>
<path d="M100 86 v-18 a10 10 0 0 1 10 -10 h36 a10 10 0 0 1 10 10 v18" fill="none" stroke="{g[2]}" stroke-width="8" stroke-linecap="round"/>
{box(36, 104, 168, 104, 40, 'green')}
<path d="M106 126 h28 v20 h20 v28 h-20 v20 h-28 v-20 h-20 v-28 h20z" fill="#fff" stroke="{g[3]}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"/>
<rect x="44" y="112" width="60" height="7" rx="3.5" fill="#fff" opacity=".35"/>''')

# Handy – dunkles Gerät, Bildschirm mit App-Raster
apps = [M['teal'][1], M['yellow'][1], M['red'][1], M['blue'][1], M['green'][1], '#ff9a5c', M['blue'][0], M['metal'][1], M['gold'][1]]
grid = ''.join(r(96 + (i % 3) * 22, 72 + (i // 3) * 24, 16, 16, 5, col) for i, col in enumerate(apps))
ICONS['phone'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(80, 28, 96, 196, 22, dk[1], dk[3])}
{r(88, 40, 80, 172, 14, '#152033')}
<rect x="112" y="46" width="32" height="8" rx="4" fill="{dk[3]}"/>
{grid}
{r(96, 176, 64, 22, 8, '#22314a')}
{c(108, 187, 5, M['green'][1])}{c(128, 187, 5, M['blue'][1])}{c(148, 187, 5, M['teal'][1])}
<path d="M90 60 v120" stroke="#fff" stroke-opacity=".12" stroke-width="6" stroke-linecap="round"/>
</g>''')

# Kaffee to go – Becher, Deckel, Banderole
br, pp = M['brown'], M['paper']
ICONS['coffee'] = svg(f'''
<path d="M70 82 L86 216 a8 8 0 0 0 8 7 h68 a8 8 0 0 0 8 -7 L186 82z" fill="{pp[1]}" stroke="{pp[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M160 82 L186 82 L170 216 a8 8 0 0 1 -8 7 h-12z" fill="{pp[2]}"/>
<path d="M78 122 L178 122 L172 176 L84 176z" fill="{br[1]}" stroke="{br[3]}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"/>
<path d="M150 122 L178 122 L172 176 L146 176z" fill="{br[2]}"/>
{r(60, 60, 136, 26, 10, dk[1], dk[3])}
{r(74, 46, 108, 20, 8, dk[0], dk[3])}
{r(140, 48, 22, 8, 4, dk[3])}
<path d="M110 30 q-8 -10 0 -20 M128 32 q-8 -10 0 -20" stroke="{pp[2]}" stroke-width="5" fill="none" stroke-linecap="round" opacity=".8"/>
<rect x="92" y="96" width="8" height="70" rx="4" fill="#fff" opacity=".6"/>''')

# eCola – rote Dose, weiße Welle
ICONS['ecola'] = svg(f'''
<path d="M78 56 a50 14 0 0 1 100 0 v150 a50 14 0 0 1 -100 0z" fill="{rd[1]}" stroke="{rd[3]}" stroke-width="{K}" paint-order="stroke"/>
<path d="M150 46 a50 14 0 0 1 28 10 v150 a50 14 0 0 1 -28 12z" fill="{rd[2]}"/>
<path d="M78 128 q26 -26 50 0 t50 -10 v26 q-24 14 -50 0 t-50 10z" fill="#fff"/>
<ellipse cx="128" cy="56" rx="50" ry="14" fill="{mt[1]}" stroke="{mt[3]}" stroke-width="4"/>
<ellipse cx="128" cy="56" rx="38" ry="9" fill="{mt[0]}"/>
{r(116, 48, 26, 10, 5, mt[2])}
<rect x="90" y="76" width="10" height="110" rx="5" fill="#fff" opacity=".35"/>''')

# Schwarzgeld – Banknotenbündel mit roter Banderole
mo = M['money']
def bundle(x, y):
    w, h, d = 150, 30, 70
    dx, dy = d * .45, d * .55
    return (box(x, y, w, h, d, 'money')
        + f'<path d="M{x+60} {y} L{x+60+dx} {y-dy} L{x+84+dx} {y-dy} L{x+84} {y}Z" fill="{rd[0]}"/>'
        + f'<rect x="{x+60}" y="{y}" width="24" height="{h}" fill="{rd[1]}"/>'
        + f'<ellipse cx="{x+30+dx/2}" cy="{y-dy/2}" rx="12" ry="6" fill="{mo[1]}"/>'
        + f'<ellipse cx="{x+118+dx/2}" cy="{y-dy/2}" rx="12" ry="6" fill="{mo[1]}"/>')
ICONS['black_money'] = svg(bundle(40, 190) + bundle(40, 154) + bundle(50, 118), (128, 226, 90))

# Handschellen – zwei Ringe, Kette
def cuff(cx, cy, rot):
    return f'''<g transform="rotate({rot} {cx} {cy})">
{c(cx, cy, 46, 'none', mt[3], 30)}{c(cx, cy, 46, 'none', mt[1], 20)}
<path d="M{cx-46} {cy} a46 46 0 0 1 46 -46" stroke="{mt[0]}" stroke-width="6" fill="none" stroke-linecap="round"/>
{r(cx+28, cy-14, 34, 28, 6, mt[2], mt[3], 5)}
</g>'''
ICONS['handcuffs'] = svg(f'''
{cuff(74, 140, -20)}{cuff(182, 140, 200)}
<path d="M112 104 q16 -20 32 0" stroke="{mt[3]}" stroke-width="12" fill="none"/>
{c(116, 102, 8, mt[1], mt[3], 4)}{c(128, 94, 8, mt[1], mt[3], 4)}{c(140, 102, 8, mt[1], mt[3], 4)}''', (128, 222, 96))

# Rucksack (mittel) – Front, Deckeltasche, Riemen
t = M['teal']
ICONS['rucksack_mittel'] = svg(f'''
<path d="M104 52 a24 24 0 0 1 48 0" fill="none" stroke="{t[3]}" stroke-width="16" stroke-linecap="round"/>
<path d="M104 52 a24 24 0 0 1 48 0" fill="none" stroke="{t[2]}" stroke-width="8" stroke-linecap="round"/>
<path d="M58 106 a46 46 0 0 1 46 -46 h48 a46 46 0 0 1 46 46 v98 a16 16 0 0 1 -16 16 h-108 a16 16 0 0 1 -16 -16z" fill="{t[1]}" stroke="{t[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M170 66 a46 46 0 0 1 28 40 v98 a16 16 0 0 1 -16 16 h-12z" fill="{t[2]}"/>
<path d="M66 108 a40 40 0 0 1 40 -38 h44 a40 40 0 0 1 40 38 v12 h-124z" fill="{t[0]}" stroke="{t[3]}" stroke-width="4" stroke-linejoin="round"/>
{r(82, 146, 92, 56, 12, t[2], t[3], 4)}
<path d="M90 160 h76" stroke="{t[3]}" stroke-width="4" stroke-linecap="round"/>
{r(120, 112, 16, 22, 4, M['yellow'][1], M['yellow'][3], 3)}
<rect x="78" y="78" width="40" height="7" rx="3.5" fill="#fff" opacity=".4"/>''', (128, 230, 80))

# Crew-Tablet (ds_gangs) – Tablet quer, leicht gekippt, dunkler Rahmen, Bildschirm mit Schild und Einfluss-Balken
ICONS['crew_tablet'] = svg(f'''
<g transform="rotate(-8 128 128)">
{r(28, 58, 200, 140, 20, dk[1], dk[3])}
{r(42, 72, 172, 112, 10, dk[3])}
{p('M78 92 l22 -8 22 8 v18 c0 14 -10 24 -22 28 c-12 -4 -22 -14 -22 -28z', g[1], g[3], 4)}
{r(136, 94, 62, 9, 4.5, dk[2])}{r(136, 94, 44, 9, 4.5, g[1])}
{r(136, 114, 62, 9, 4.5, dk[2])}{r(136, 114, 26, 9, 4.5, M['orange'][1])}
{r(136, 134, 62, 9, 4.5, dk[2])}{r(136, 134, 52, 9, 4.5, g[0])}
{r(62, 158, 132, 12, 6, dk[2])}
{c(221, 128, 4, dk[2])}
{gloss(48, 64, 70, 6)}
</g>''', (128, 222, 100))

# Frachtkiste (ds_firmen Logistik) – Holzkiste mit Latten, rotes Siegelband und Plombe
def frachtkiste():
    x, y, w, h, d = 44, 112, 150, 96, 64
    dx, dy = d * .45, d * .55
    br = M['brown']
    latten = ''.join(f'<rect x="{x}" y="{yy}" width="{w}" height="6" fill="{br[2]}"/>' for yy in (y + 30, y + 62))
    band = (f'<rect x="{x+62}" y="{y}" width="20" height="{h}" fill="{rd[1]}"/>'
            f'<path d="M{x+62} {y} L{x+62+dx} {y-dy} L{x+82+dx} {y-dy} L{x+82} {y}Z" fill="{rd[0]}"/>')
    plombe = c(x + 72, y + 48, 13, M['yellow'][1], M['yellow'][3], 4) + c(x + 72, y + 48, 5, M['yellow'][3])
    return box(x, y, w, h, d, 'brown') + latten + band + plombe + gloss(x + 8, y + 8, 40, 6)
ICONS['frachtkiste'] = svg(frachtkiste(), (128, 222, 96))
