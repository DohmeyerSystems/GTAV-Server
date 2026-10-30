"""Item-Icons: Medizin, Drogen-Labor, Kleidung & Rucksäcke, Dünger (Paket medizin)."""
from nightline import M, K, p, r, c, e, svg, box, stroke, handle, gloss, cylinder

pa, b = M['paper'], M['blue']
mt, dk = M['metal'], M['dark']
rd, y, g = M['red'], M['yellow'], M['green']
gl, br, og = M['glass'], M['brown'], M['orange']
t, pu = M['teal'], M['purple']

ICONS = {}


def kreuz(cx, cy, s, fill='#fff'):
    """Sanitätskreuz (Plus) aus zwei Balken."""
    a = s / 3
    return (f'<rect x="{cx-a/2}" y="{cy-s/2}" width="{a}" height="{s}" rx="3" fill="{fill}"/>'
            f'<rect x="{cx-s/2}" y="{cy-a/2}" width="{s}" height="{a}" rx="3" fill="{fill}"/>')


def leaf(cx, cy, ln, line_w=K, angles=(-70, -35, 0, 35, 70)):
    """Fünfteiliges Blatt (Fiederblättchen), Stiel unten bei (cx, cy)."""
    q = ln / 2
    out = ''
    for a in angles:
        d = f'M0 0 q{-q*.32:.1f} {-q:.1f} 0 {-ln} q{q*.32:.1f} {q:.1f} 0 {ln}z'
        out += f'<g transform="translate({cx} {cy}) rotate({a})">{p(d, g[1], g[3], line_w)}'
        out += f'<path d="M0 -6 V{-ln*.8:.1f}" stroke="{g[2]}" stroke-width="3" stroke-linecap="round"/></g>'
    return out


# ---------- Medizin ----------

# Brandsalbe – weiße Tube, Falz links, orange Kappe, oranges Etikett mit Flamme
ICONS['brandsalbe'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(24, 88, 28, 80, 4, mt[1], mt[3])}
<path d="M33 92 v72 M43 92 v72" stroke="{mt[2]}" stroke-width="4"/>
<path d="M50 84 h128 l20 20 v48 l-20 20 h-128z" fill="{pa[1]}" stroke="{pa[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M50 154 h136 l-8 18 h-128z" fill="{pa[2]}"/>
{r(196, 100, 36, 56, 6, og[1], og[3])}
<rect x="218" y="100" width="14" height="56" rx="6" fill="{og[2]}"/>
{r(70, 94, 96, 68, 10, og[1], og[3], 4)}
<path d="M118 102 q-26 26 -20 42 a20 20 0 0 0 40 0 q0 -14 -10 -22 q0 14 -9 16 q4 -18 -1 -36z" fill="#fff"/>
{gloss(57, 92, 10, 56)}
</g>''', (128, 212, 96))

# Gips – stehende Gipsbinden-Rolle, Wickellagen, loses Ende
ICONS['gips'] = svg(f'''
{cylinder(128, 56, 196, 74, 'paper', ry=26)}
{e(128, 56, 26, 9, pa[2], pa[3], 4)}{e(128, 56, 12, 4, mt[2])}
<path d="M56 108 q72 30 144 0 M56 146 q72 30 144 0" stroke="{pa[2]}" stroke-width="4" fill="none"/>
<path d="M150 176 q30 -6 50 -18 v34 q-16 16 -42 22z" fill="{pa[0]}" stroke="{pa[3]}" stroke-width="4" stroke-linejoin="round"/>
{gloss(66, 72, 10, 100)}''', (128, 222, 82))

# Infusion – Beutel mit Aufhänger, Etikett mit blauem Tropfen, Schlauch unten
ICONS['infusion'] = svg(f'''
{r(114, 20, 28, 22, 6, mt[1], mt[3], 4)}
<path d="M72 42 h112 a12 12 0 0 1 12 12 v104 q0 26 -26 30 h-84 q-26 -4 -26 -30 v-104 a12 12 0 0 1 12 -12z" fill="{gl[1]}" stroke="{gl[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M172 42 h12 a12 12 0 0 1 12 12 v104 q0 24 -24 30z" fill="{gl[2]}"/>
{r(84, 70, 84, 72, 10, pa[0], pa[3], 4)}
<path d="M126 82 q-18 24 -18 34 a18 18 0 0 0 36 0 q0 -10 -18 -34z" fill="{b[1]}" stroke="{b[3]}" stroke-width="3" stroke-linejoin="round"/>
{r(116, 186, 24, 20, 5, pa[1], pa[3], 4)}
<path d="M128 206 v8 q0 14 -18 14 h-44" stroke="{gl[3]}" stroke-width="10" fill="none" stroke-linecap="round"/>
<path d="M128 206 v8 q0 14 -18 14 h-44" stroke="{gl[0]}" stroke-width="4" fill="none" stroke-linecap="round"/>
{gloss(72, 56, 10, 96)}''', (128, 228, 70))

# Kühlpack – blaues Gelkissen mit Siegelrand, weiße Schneeflocke
flake = 'M128 96 v68 M98 113 l60 34 M98 147 l60 -34 M116 100 l12 10 12 -10 M116 160 l12 -10 12 10'
ICONS['kuehlpack'] = svg(f'''<g transform="rotate(-10 128 128)">
{r(36, 62, 184, 136, 26, b[0], b[3])}
{r(50, 76, 156, 108, 16, b[1])}
<path d="M182 76 h8 a16 16 0 0 1 16 16 v76 a16 16 0 0 1 -16 16 h-8z" fill="{b[2]}"/>
<path d="{flake}" stroke="{b[3]}" stroke-width="14" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<path d="{flake}" stroke="#fff" stroke-width="7" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
{gloss(60, 84, 54, 8)}
</g>''', (128, 214, 92))

# Nahtset – dunkles Etui, weißes Innenfeld mit gebogener Nadel und Faden, rotes Kreuz
ICONS['nahtset'] = svg(f'''<g transform="rotate(-10 128 128)">
{r(28, 58, 200, 144, 18, dk[1], dk[3])}
<path d="M206 58 a18 18 0 0 1 22 18 v108 a18 18 0 0 1 -18 18 h-4z" fill="{dk[2]}"/>
{r(46, 84, 156, 100, 12, pa[1], pa[3], 4)}
<path d="M168 150 q26 -6 18 -30 q-8 -20 -36 -14" stroke="{t[2]}" stroke-width="5" fill="none" stroke-linecap="round"/>
{handle('M78 160 a46 46 0 0 1 90 -10', 'metal', 10)}
<path d="M70 168 l2 -18 14 10z" fill="{mt[1]}" stroke="{mt[3]}" stroke-width="3" stroke-linejoin="round" paint-order="stroke"/>
{kreuz(70, 108, 26, rd[1])}
{gloss(40, 66, 60, 8)}
</g>''', (128, 214, 96))

# Notfallkit – orange Notfalltasche mit Tragegriff, Reißverschluss, Warndreieck
ICONS['notfallkit'] = svg(f'''
{handle('M94 78 v-24 a12 12 0 0 1 12 -12 h44 a12 12 0 0 1 12 12 v24', 'dark', 16)}
<path d="M36 100 a24 24 0 0 1 24 -24 h136 a24 24 0 0 1 24 24 v104 a16 16 0 0 1 -16 16 h-152 a16 16 0 0 1 -16 -16z" fill="{og[1]}" stroke="{og[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M190 77 a24 24 0 0 1 30 23 v104 a16 16 0 0 1 -16 16 h-14z" fill="{og[2]}"/>
<path d="M44 110 h168" stroke="{og[3]}" stroke-width="4" stroke-linecap="round"/>
{r(154, 104, 14, 24, 4, mt[1], mt[3], 3)}
<path d="M128 130 l42 72 h-84z" fill="{rd[1]}" stroke="{rd[3]}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"/>
<path d="M128 152 l22 38 h-44z" fill="#fff"/>
{gloss(50, 86, 60, 8)}''', (128, 222, 92))

# Pflaster – zwei gekreuzte Pflasterstreifen mit Wundauflage
def strip(rot, top=False):
    return f'''<g transform="rotate({rot} 128 128)">
{r(24, 100, 208, 56, 28, br[0], br[3])}
<path d="M40 146 h176" stroke="{br[1]}" stroke-width="6" stroke-linecap="round"/>
{r(98, 104, 60, 48, 6, pa[1], pa[3], 3)}
{c(52, 128, 4, br[1])}{c(72, 128, 4, br[1])}{c(184, 128, 4, br[1])}{c(204, 128, 4, br[1])}
{gloss(46, 106, 40, 7) if top else ''}
</g>'''
ICONS['pflaster'] = svg(strip(35) + strip(-35, True), (128, 222, 90))

# Schiene – orange Polsterschiene mit Rillen und zwei blauen Klettbändern
ICONS['schiene'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(22, 86, 212, 88, 20, og[1], og[3])}
<path d="M28 154 h200 v2 a18 18 0 0 1 -18 18 h-164 a18 18 0 0 1 -18 -18z" fill="{og[2]}"/>
<path d="M40 112 h176 M40 132 h176" stroke="{og[2]}" stroke-width="4" stroke-linecap="round"/>
{r(62, 76, 28, 108, 6, b[1], b[3], 4)}<rect x="62" y="154" width="28" height="30" rx="4" fill="{b[2]}"/>
{r(166, 76, 28, 108, 6, b[1], b[3], 4)}<rect x="166" y="154" width="28" height="30" rx="4" fill="{b[2]}"/>
{gloss(100, 94, 56, 8)}
</g>''', (128, 210, 96))

# Schmerzmittel – Blisterstreifen mit weißen Tabletten, eine Mulde leer
pills = ''
for i in range(6):
    x, yy = 84 + (i % 3) * 44, 104 + (i // 3) * 50
    if i == 5:
        pills += c(x, yy, 19, mt[2], mt[3], 4) + f'<path d="M{x-10} {yy-6} l8 6 -6 8 10 -2" stroke="{mt[0]}" stroke-width="3" fill="none" stroke-linejoin="round"/>'
    else:
        pills += c(x, yy, 19, pa[0], pa[3], 4) + f'<path d="M{x-12} {yy+5} l24 -10" stroke="{pa[2]}" stroke-width="4" stroke-linecap="round"/>'
ICONS['schmerzmittel'] = svg(f'''<g transform="rotate(-10 128 128)">
{r(40, 62, 176, 132, 16, mt[1], mt[3])}
<path d="M196 62 a16 16 0 0 1 20 16 v100 a16 16 0 0 1 -16 16 h-4z" fill="{mt[2]}"/>
<path d="M62 80 v96 M106 80 v96 M150 80 v96 M194 80 v96" stroke="{mt[0]}" stroke-width="3" opacity=".7"/>
{pills}
{gloss(50, 68, 70, 7)}
</g>''', (128, 214, 94))

# Verband – Mullbinde von vorn mit Wickellagen, loses Ende, rotes Kreuz-Abzeichen
ICONS['verband'] = svg(f'''
<path d="M140 184 q52 6 82 30 l-22 14 q-26 -20 -68 -24z" fill="{pa[0]}" stroke="{pa[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
{c(110, 124, 80, pa[1], pa[3])}
<path d="M168 70 a80 80 0 0 1 -50 133 a80 80 0 0 0 50 -133z" fill="{pa[2]}"/>
{c(110, 124, 64, 'none', pa[2], 3)}{c(110, 124, 48, 'none', pa[2], 3)}
{c(110, 124, 30, pa[2], pa[3], 4)}{c(110, 124, 16, mt[2])}
{c(186, 62, 24, rd[1], rd[3], 4)}{kreuz(186, 62, 28)}
<path d="M50 104 a64 64 0 0 1 36 -40" stroke="#fff" stroke-width="10" fill="none" stroke-linecap="round" opacity=".5"/>''', (122, 220, 92))

# ---------- Drogen-Labor ----------

# Feinwaage – dunkles Gehäuse, Metall-Wiegeplatte, Display mit Balken, zwei Tasten
ICONS['feinwaage'] = svg(f'''
{box(30, 126, 166, 88, 66, 'dark')}
<path d="M46 118 L66 94 L212 94 L192 118Z" fill="{mt[0]}" stroke="{mt[3]}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"/>
<path d="M46 118 h146 v6 h-146z" fill="{mt[2]}"/>
{r(44, 140, 100, 40, 6, dk[3])}
{r(54, 150, 22, 20, 3, t[1])}{r(82, 150, 22, 20, 3, t[1])}{r(110, 150, 22, 20, 3, t[1])}
{c(170, 148, 10, rd[1], rd[3], 3)}{c(170, 176, 10, mt[1], mt[3], 3)}
{gloss(74, 99, 60, 7)}''', (128, 222, 96))

# Cannabis-Knospe – Blatt dahinter, kompakte grüne Blüte davor
ICONS['cannabis_knospe'] = svg(f'''
{leaf(128, 150, 104)}
<path d="M128 214 v12" stroke="{br[3]}" stroke-width="12" stroke-linecap="round"/>
<path d="M128 214 v12" stroke="{br[1]}" stroke-width="6" stroke-linecap="round"/>
<path d="M128 104 q38 30 36 72 q-4 36 -36 40 q-32 -4 -36 -40 q-2 -42 36 -72z" fill="{g[0]}" stroke="{g[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M150 124 q16 26 14 52 q-4 36 -36 40 q24 -18 22 -92z" fill="{g[1]}"/>
{e(116, 150, 9, 7, g[1])}{e(134, 170, 9, 7, g[1])}{e(112, 188, 9, 7, g[1])}{e(130, 132, 7, 6, g[1])}
{gloss(110, 128, 8, 26)}''', (128, 226, 70))

# Cannabis-Samen – Papiertütchen mit Blatt-Symbol, Samen davor
seeds = ''.join(e(x, yy, 15, 10, br[1], br[3], 4) + e(x - 4, yy - 3, 6, 3, br[0]) for x, yy in ((150, 206), (186, 194), (196, 218)))
ICONS['cannabis_samen'] = svg(f'''<g transform="rotate(-10 128 128)">
{r(56, 50, 136, 168, 10, pa[1], pa[3])}
<path d="M172 50 h10 a10 10 0 0 1 10 10 v148 a10 10 0 0 1 -10 10 h-10z" fill="{pa[2]}"/>
{r(50, 40, 148, 28, 6, pa[0], pa[3], 4)}
{c(124, 138, 42, pa[0], pa[3], 3)}
{leaf(124, 166, 40, 3)}
{gloss(66, 78, 10, 70)}
</g>
{seeds}''', (134, 226, 86))


def zipbag(band, inner=''):
    """Druckverschlusstüte (Kunststoff = glass), farbiger Zip-Streifen, Inhalt unten."""
    bd = M[band]
    return f'''<g transform="rotate(-10 128 128)">
{r(58, 40, 140, 180, 12, gl[1], gl[3])}
<path d="M178 40 h8 a12 12 0 0 1 12 12 v156 a12 12 0 0 1 -12 12 h-8z" fill="{gl[2]}"/>
<path d="M58 66 v-14 a12 12 0 0 1 12 -12 h116 a12 12 0 0 1 12 12 v14z" fill="{bd[1]}" stroke="{bd[3]}" stroke-width="4" stroke-linejoin="round"/>
<path d="M64 78 h128" stroke="{gl[2]}" stroke-width="4" stroke-linecap="round"/>
{inner}
{gloss(70, 88, 10, 70)}
</g>'''


# Gras-Tüte – grüner Zip, grüne Blüten im Beutel
buds = ''.join(e(x, yy, rx, ry, g[1], g[3], 4) + e(x - rx * .35, yy - ry * .35, rx * .35, ry * .3, g[0])
               for x, yy, rx, ry in ((112, 164, 20, 16), (152, 166, 20, 16), (94, 194, 22, 17), (134, 196, 24, 18), (172, 192, 18, 15)))
ICONS['gras_tuete'] = svg(zipbag('green', buds), (128, 226, 80))

# Koks-Tüte – blauer Zip, weißes Pulver
powder = (p('M64 208 q20 -54 66 -58 q42 4 62 58 a10 10 0 0 1 -10 8 h-108 a10 10 0 0 1 -10 -8z', pa[0], pa[3], 4)
          + p('M150 158 q28 14 42 50 a10 10 0 0 1 -10 8 h-20 q8 -30 -12 -58z', pa[2]))
ICONS['koks_tuete'] = svg(zipbag('blue', powder), (128, 226, 80))

# Tütchen – leere Druckverschlusstüte mit rotem Zip, Knickfalte
ICONS['tuetchen'] = svg(zipbag('red', f'<path d="M100 214 q26 -50 84 -84" stroke="{gl[2]}" stroke-width="5" fill="none" stroke-linecap="round"/>'
                                        f'<path d="M120 212 q22 -38 66 -62" stroke="{gl[0]}" stroke-width="4" fill="none" stroke-linecap="round"/>'),
                        (128, 226, 80))

# Koks-Ziegel – in Folie gewickelter Block mit braunem Packband
z_x, z_y, z_w, z_h, z_d = 30, 132, 162, 72, 76
zdx, zdy = z_d * .45, z_d * .55
def tape(x0, w):
    return (f'<path d="M{x0} {z_y} L{x0+zdx} {z_y-zdy} L{x0+w+zdx} {z_y-zdy} L{x0+w} {z_y}Z" fill="{br[0]}"/>'
            f'<rect x="{x0}" y="{z_y}" width="{w}" height="{z_h}" fill="{br[1]}"/>')
ICONS['koks_ziegel'] = svg(f'''
{box(z_x, z_y, z_w, z_h, z_d, 'paper')}
{tape(64, 24)}{tape(136, 24)}
{gloss(42, 138, 16, 7)}
<path d="M{z_x+12} {z_y-6} L{z_x+zdx-4} {z_y-zdy+8}" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".6"/>''', (128, 210, 98))

# ---------- Kleidung & Rucksäcke ----------

# Kleidungsstück – lila T-Shirt mit Kragen und rundem Brust-Print
ICONS['kleidungsstueck'] = svg(f'''
<path d="M94 36 q34 24 68 0 l62 32 l-24 52 l-26 -12 v112 h-92 v-112 l-26 12 l-24 -52z" fill="{pu[1]}" stroke="{pu[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M154 108 h20 v112 h-20z" fill="{pu[2]}"/>
<path d="M174 108 l26 12 l7 -15 l-33 -17z" fill="{pu[2]}"/>
<path d="M100 39 q28 18 56 0 q-28 10 -56 0z" fill="{pu[2]}" stroke="{pu[3]}" stroke-width="3" stroke-linejoin="round"/>
<path d="M94 36 q34 24 68 0" stroke="{pu[0]}" stroke-width="5" fill="none" stroke-linecap="round"/>
<path d="M88 206 h80" stroke="{pu[2]}" stroke-width="4" stroke-linecap="round"/>
{c(126, 144, 20, t[1], t[3], 4)}{c(126, 144, 8, t[0])}
{gloss(92, 66, 40, 8)}''', (128, 224, 84))

# Rucksack klein – teal Daypack, rundlich, Fronttasche, gelber Zipper
ICONS['rucksack_klein'] = svg(f'''
{handle('M110 86 a18 18 0 0 1 36 0', 'teal', 14)}
<path d="M72 122 a40 40 0 0 1 40 -40 h32 a40 40 0 0 1 40 40 v82 a14 14 0 0 1 -14 14 h-84 a14 14 0 0 1 -14 -14z" fill="{t[1]}" stroke="{t[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M162 88 a40 40 0 0 1 22 34 v82 a14 14 0 0 1 -14 14 h-8z" fill="{t[2]}"/>
<path d="M82 132 a46 42 0 0 1 92 0" stroke="{t[3]}" stroke-width="4" fill="none" stroke-linecap="round"/>
{r(150, 120, 12, 20, 3, y[1], y[3], 3)}
{r(90, 158, 76, 50, 12, t[2], t[3], 4)}
<path d="M98 172 h60" stroke="{t[3]}" stroke-width="4" stroke-linecap="round"/>
{gloss(88, 96, 30, 7)}''', (128, 226, 62))

# Defibrillator (AED) – gelbgrünes Gehäuse, Griff, Display mit EKG-Zacke, roter Schockknopf, Pads-Kabel
ICONS['defibrillator'] = svg(f'''
{handle('M92 64 v-18 a12 12 0 0 1 12 -12 h48 a12 12 0 0 1 12 12 v18', 'dark', 14)}
{r(34, 62, 188, 150, 22, g[1], g[3])}
<path d="M200 63 a22 22 0 0 1 22 21 v106 a22 22 0 0 1 -22 22 h-6z" fill="{g[2]}"/>
{r(52, 82, 104, 66, 10, dk[1], dk[3], 4)}
<path d="M60 118 h22 l8 -20 12 38 10 -24 6 6 h30" stroke="#39e27a" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
{c(188, 110, 22, rd[1], rd[3], 4)}
<path d="M192 96 l-10 16 h10 l-6 14" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
{r(52, 162, 46, 32, 8, pa[1], pa[3], 4)}{r(110, 162, 46, 32, 8, pa[1], pa[3], 4)}
{kreuz(75, 178, 18, rd[1])}{kreuz(133, 178, 18, rd[1])}
{gloss(44, 70, 60, 8)}''', (128, 226, 92))

# Adrenalin – Ampulle mit Brechring und rotem Etikett
ICONS['adrenalin'] = svg(f'''<g transform="rotate(18 128 128)">
<path d="M112 30 a16 16 0 0 1 32 0 v30 q0 8 -6 12 v8 q22 8 22 30 v104 a14 14 0 0 1 -14 14 h-36 a14 14 0 0 1 -14 -14 v-104 q0 -22 22 -30 v-8 q-6 -4 -6 -12z" fill="{gl[1]}" stroke="{gl[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M118 76 h20" stroke="{rd[1]}" stroke-width="6" stroke-linecap="round"/>
{r(96, 130, 64, 64, 6, rd[1], rd[3], 4)}
<path d="M106 150 h44 M106 166 h30" stroke="#fff" stroke-width="6" stroke-linecap="round"/>
<path d="M98 200 h60 v14 a14 14 0 0 1 -14 14 h-32 a14 14 0 0 1 -14 -14z" fill="{og[1]}" opacity="0.55"/>
{gloss(104, 104, 8, 80)}
</g>''', (128, 230, 60))

# Leichensack – dunkelgrauer Sack, Reißverschluss mit Zipper, Tragegriffe
ICONS['leichensack'] = svg(f'''<g transform="rotate(-14 128 128)">
<path d="M22 112 q0 -36 40 -40 h132 q40 4 40 40 v32 q0 36 -40 40 h-132 q-40 -4 -40 -40z" fill="{dk[1]}" stroke="{dk[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M60 176 h134 q30 -4 36 -26 v-6 q0 30 -36 36 h-134 q-30 -4 -36 -28 q8 22 36 24z" fill="{dk[2]}"/>
<path d="M44 124 h170" stroke="{mt[2]}" stroke-width="6" stroke-dasharray="6 5"/>
{r(196, 112, 22, 24, 5, mt[1], mt[3], 3)}
{r(60, 66, 26, 14, 6, dk[2], dk[3], 3)}{r(170, 66, 26, 14, 6, dk[2], dk[3], 3)}
{r(60, 174, 26, 14, 6, dk[2], dk[3], 3)}{r(170, 174, 26, 14, 6, dk[2], dk[3], 3)}
{gloss(40, 90, 70, 8)}
</g>''', (128, 216, 100))

# Notfallrucksack – roter Rettungsrucksack, reflektierende Streifen, weißes Kreuz
ICONS['notfallrucksack'] = svg(f'''
{handle('M100 54 v-14 a10 10 0 0 1 10 -10 h36 a10 10 0 0 1 10 10 v14', 'dark', 12)}
<path d="M48 88 a34 34 0 0 1 34 -34 h92 a34 34 0 0 1 34 34 v118 a16 16 0 0 1 -16 16 h-128 a16 16 0 0 1 -16 -16z" fill="{rd[1]}" stroke="{rd[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M182 56 a34 34 0 0 1 26 32 v118 a16 16 0 0 1 -16 16 h-10z" fill="{rd[2]}"/>
<path d="M50 98 h156" stroke="{rd[3]}" stroke-width="4" stroke-linecap="round"/>
<rect x="48" y="186" width="160" height="12" fill="{mt[0]}"/><rect x="48" y="186" width="160" height="12" fill="none" stroke="{mt[2]}" stroke-width="3"/>
{c(128, 140, 30, '#fff', rd[3], 4)}
{kreuz(128, 140, 36, rd[1])}
{gloss(60, 70, 60, 8)}''', (128, 228, 90))

# Rollstuhl (gefaltet) – zusammengeklappter Rahmen, großes Rad, Sitzbespannung
ICONS['rollstuhl'] = svg(f'''
{c(132, 140, 76, dk[1], dk[3])}
{c(132, 140, 62, 'none', mt[2], 6)}
{c(132, 140, 14, mt[1], mt[3], 4)}
<path d="M132 78 v124 M70 140 h124 M88 96 l88 88 M176 96 l-88 88" stroke="{mt[2]}" stroke-width="3"/>
<path d="M82 34 v164 M110 34 v164" stroke="{mt[1]}" stroke-width="10" stroke-linecap="round"/>
<path d="M82 34 v164 M110 34 v164" stroke="{mt[3]}" stroke-width="3" stroke-linecap="round" opacity="0.5"/>
{r(76, 60, 40, 96, 6, b[1], b[3], 4)}
<path d="M70 30 h20 M102 30 h20" stroke="{dk[1]}" stroke-width="12" stroke-linecap="round"/>
{c(96, 214, 12, dk[1], dk[3], 4)}
{gloss(84, 70, 8, 70)}''', (128, 232, 84))


# Blutkonserve – roter Beutel mit Etikett (Blutgruppe), Schlauch
ICONS['blutkonserve'] = svg(f'''
{r(114, 18, 28, 20, 6, mt[1], mt[3], 4)}
<path d="M70 38 h116 a14 14 0 0 1 14 14 v110 q0 26 -26 30 h-92 q-26 -4 -26 -30 v-110 a14 14 0 0 1 14 -14z" fill="{rd[1]}" stroke="{rd[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M178 38 h8 a14 14 0 0 1 14 14 v110 q0 24 -22 30z" fill="{rd[2]}"/>
{r(84, 66, 88, 70, 10, pa[0], pa[3], 4)}
<path d="M96 84 h42 M96 100 h64 M96 116 h52" stroke="{dk[1]}" stroke-width="7" stroke-linecap="round"/>
{r(116, 190, 24, 18, 5, pa[1], pa[3], 4)}
<path d="M128 208 v6 q0 16 -20 16 h-46" stroke="{rd[3]}" stroke-width="10" fill="none" stroke-linecap="round"/>
<path d="M128 208 v6 q0 16 -20 16 h-46" stroke="{rd[1]}" stroke-width="4" fill="none" stroke-linecap="round"/>
{gloss(72, 54, 10, 100)}''', (128, 228, 70))

# Bedside-Test – weiße Testkarte mit vier Feldern (Anti-A, Anti-B, Anti-D, Kontrolle), Agglutination
ICONS['bedsidetest'] = svg(f'''<g transform="rotate(-10 128 128)">
{r(30, 64, 196, 128, 14, pa[1], pa[3])}
<path d="M30 160 h196 v18 a14 14 0 0 1 -14 14 h-168 a14 14 0 0 1 -14 -14z" fill="{pa[2]}"/>
{c(72, 112, 22, b[0], b[3], 4)}{c(120, 112, 22, y[0], y[3], 4)}{c(168, 112, 22, pa[0], mt[3], 4)}{c(206, 112, 14, pa[0], mt[3], 3)}
{c(66, 106, 5, rd[1])}{c(78, 116, 6, rd[1])}{c(70, 120, 4, rd[1])}
<path d="M110 112 h20 M158 112 h20" stroke="{rd[1]}" stroke-width="5" stroke-linecap="round" opacity="0.7"/>
<path d="M50 172 h80" stroke="{mt[2]}" stroke-width="5" stroke-linecap="round"/>
{gloss(42, 72, 70, 7)}
</g>''', (128, 214, 96))

# Narkosemittel – Durchstechflasche mit weißer Emulsion, gelbe Kappe, Spritze
ICONS['narkosemittel'] = svg(f'''
{r(88, 34, 64, 26, 6, y[1], y[3])}
<path d="M96 60 h48 v14 q30 8 30 38 v84 a16 16 0 0 1 -16 16 h-76 a16 16 0 0 1 -16 -16 v-84 q0 -30 30 -38z" fill="{pa[0]}" stroke="{gl[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M160 84 q14 10 14 28 v84 a16 16 0 0 1 -16 16 h-8z" fill="{pa[2]}"/>
{r(90, 120, 70, 56, 8, b[1], b[3], 4)}
<path d="M102 138 h46 M102 156 h30" stroke="#fff" stroke-width="6" stroke-linecap="round"/>
<g transform="rotate(35 196 150)">{r(186, 100, 20, 92, 5, gl[1], gl[3], 4)}<path d="M196 192 v26" stroke="{mt[3]}" stroke-width="4"/>{r(182, 92, 28, 10, 3, mt[1], mt[3], 3)}</g>
{gloss(92, 84, 9, 90)}''', (128, 226, 80))

# Ultraschallgerät (tragbar) – Tablet-Gerät mit Sektorbild und Schallkopf am Kabel
ICONS['ultraschallgeraet'] = svg(f'''
{r(30, 46, 168, 130, 16, dk[1], dk[3])}
{r(44, 60, 140, 92, 8, '#05070a', dk[3], 3)}
<path d="M114 66 l-46 74 a72 72 0 0 0 92 0z" fill="#3a3f47"/>
<path d="M90 110 q24 14 48 0" stroke="#8a9099" stroke-width="5" fill="none"/>
{c(150, 164, 5, g[1])}
<path d="M198 112 q36 0 30 50 q-4 30 -26 36" stroke="{dk[2]}" stroke-width="7" fill="none" stroke-linecap="round"/>
<g transform="rotate(-25 196 206)">{r(182, 186, 30, 52, 10, pa[1], pa[3], 4)}{r(178, 228, 38, 12, 5, dk[1], dk[3], 3)}</g>
{gloss(42, 54, 60, 7)}''', (128, 230, 92))

# Trage (zusammengeklappt) – gelber Rahmen, schwarze Liegefläche, Räder
ICONS['trage'] = svg(f'''<g transform="rotate(-12 128 128)">
{r(22, 92, 212, 46, 10, dk[1], dk[3])}
<path d="M30 102 h196" stroke="{dk[2]}" stroke-width="5" stroke-linecap="round"/>
<path d="M18 86 h220 M18 146 h220" stroke="{y[1]}" stroke-width="14" stroke-linecap="round"/>
<path d="M18 86 h220 M18 146 h220" stroke="{y[3]}" stroke-width="3" stroke-linecap="round" opacity="0.5"/>
<path d="M70 146 l30 40 M186 146 l-30 40" stroke="{mt[2]}" stroke-width="10" stroke-linecap="round"/>
{c(104, 192, 13, dk[1], dk[3], 4)}{c(152, 192, 13, dk[1], dk[3], 4)}
{gloss(40, 90, 80, 6)}
</g>''', (128, 214, 100))


# Rucksack groß – brauner Trekkingrucksack, Deckel, Schlafsackrolle oben, Riemen
ICONS['rucksack_gross'] = svg(f'''
<path d="M56 100 a32 32 0 0 1 32 -32 h80 a32 32 0 0 1 32 32 v110 a14 14 0 0 1 -14 14 h-116 a14 14 0 0 1 -14 -14z" fill="{br[1]}" stroke="{br[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M176 70 a32 32 0 0 1 24 30 v110 a14 14 0 0 1 -14 14 h-10z" fill="{br[2]}"/>
<path d="M62 104 a28 28 0 0 1 28 -26 h76 a28 28 0 0 1 28 26 v20 h-132z" fill="{br[0]}" stroke="{br[3]}" stroke-width="4" stroke-linejoin="round"/>
{r(92, 116, 14, 34, 4, dk[1], dk[3], 3)}{r(150, 116, 14, 34, 4, dk[1], dk[3], 3)}
{r(92, 140, 14, 10, 2, mt[1])}{r(150, 140, 14, 10, 2, mt[1])}
{r(78, 160, 100, 54, 12, br[2], br[3], 4)}
<path d="M86 174 h84" stroke="{br[3]}" stroke-width="4" stroke-linecap="round"/>
{r(44, 34, 168, 44, 22, g[2], g[3])}
<path d="M58 44 h140" stroke="{g[1]}" stroke-width="8" stroke-linecap="round"/>
{e(190, 56, 10, 18, g[1], g[3], 3)}
{r(78, 30, 12, 52, 4, dk[1], dk[3], 3)}{r(160, 30, 12, 52, 4, dk[1], dk[3], 3)}
{gloss(70, 92, 36, 7)}''', (128, 228, 82))

# ---------- Garten ----------

# Dünger – grüne Kunststoffflasche, weißer Deckel, Etikett mit Keimling
ICONS['duenger'] = svg(f'''
{r(102, 26, 52, 28, 7, pa[1], pa[3])}
<path d="M102 46 h52" stroke="{pa[2]}" stroke-width="4"/>
<path d="M96 54 h64 v18 q28 12 28 42 v94 a14 14 0 0 1 -14 14 h-92 a14 14 0 0 1 -14 -14 v-94 q0 -30 28 -42z" fill="{g[1]}" stroke="{g[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M164 76 q24 14 24 38 v94 a14 14 0 0 1 -14 14 h-12z" fill="{g[2]}"/>
{r(88, 120, 84, 80, 10, pa[0], pa[3], 4)}
<path d="M130 188 v-30" stroke="{g[2]}" stroke-width="5" stroke-linecap="round"/>
<path d="M130 164 q-30 0 -30 -26 q28 0 30 26z" fill="{g[1]}" stroke="{g[3]}" stroke-width="3" stroke-linejoin="round"/>
<path d="M130 154 q2 -28 30 -28 q0 26 -30 28z" fill="{g[1]}" stroke="{g[3]}" stroke-width="3" stroke-linejoin="round"/>
<path d="M108 190 h44" stroke="{br[1]}" stroke-width="6" stroke-linecap="round"/>
{gloss(76, 96, 9, 104)}''', (128, 224, 66))
