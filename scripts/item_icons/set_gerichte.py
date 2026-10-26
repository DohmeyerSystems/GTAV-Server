"""Item-Icons: Gerichte, Snacks & Rohware (Paket gerichte)."""
from nightline import M, K, p, r, c, e, svg, box, stroke, handle, gloss, plate

pa, br, y, rd = M['paper'], M['brown'], M['yellow'], M['red']
g, mt, dk, mi = M['green'], M['metal'], M['dark'], M['meat']
og, pu = M['orange'], M['purple']

ICONS = {}
PLATE_SH = (128, 224, 98)


def blob(shapes, fill, line, w=K):
    """Mehrere Kreise (x, y, r) zu einer Form mit gemeinsamer Kontur verschmelzen."""
    return (''.join(c(x, yy, rr, fill, line, w) for x, yy, rr in shapes)
            + ''.join(c(x, yy, rr, fill) for x, yy, rr in shapes))


def tray(x=28, ty=104, w=200, h=84):
    """Folienschale (weiß): Rand hell, Boden dunkler, Front-Wand."""
    wall = f'M{x} {ty+h-24} L{x+12} {ty+h+22} a8 8 0 0 0 8 6 H{x+w-20} a8 8 0 0 0 8 -6 L{x+w} {ty+h-24}Z'
    shade = f'M{x+w-34} {ty+h+28} H{x+w-20} a8 8 0 0 0 8 -6 L{x+w} {ty+h-24} L{x+w-20} {ty+h}Z'
    return (p(wall, pa[1], pa[3]) + p(shade, pa[2])
            + r(x, ty, w, h, 20, pa[0], pa[3]) + r(x + 14, ty + 12, w - 28, h - 24, 12, pa[2]))


def leaf(x, yy, ln, wd, rot, fill, line=None, wl=K):
    d = f'M{-ln/2} 0 Q0 {-wd} {ln/2} 0 Q0 {wd} {-ln/2} 0Z'
    return f'<g transform="translate({x} {yy}) rotate({rot})">{p(d, fill, line, wl)}</g>'


# ---------------------------------------------------------------- Tellergerichte

# Bratkartoffeln – Haufen orange-goldener Scheiben, Speckwürfel, Petersilie
def slice_(x, yy):
    return (e(x, yy + 7, 30, 17, og[2], og[3], 5) + e(x, yy, 30, 17, og[0], og[3], 4)
            + p(f'M{x-18} {yy+7} q18 12 38 -2 q-8 -12 -22 -10z', og[1]))
rows = [(170, (78, 128, 178)), (146, (100, 152)), (120, (126,))]
pile = ''.join(slice_(x, yy) for yy, xs in rows for x in xs)
bacon = ''.join(r(x, yy, 16, 14, 3, rd[1], rd[3], 4) for x, yy in [(64, 146), (176, 140), (118, 156), (148, 108)])
parsley = ''.join(r(x, yy, 12, 8, 3, g[1]) for x, yy in [(92, 166), (164, 172), (130, 132), (98, 126), (60, 176), (196, 166)])
ICONS['bratkartoffeln'] = svg(plate() + pile + bacon + parsley + gloss(104, 108, 24, 8), PLATE_SH)

# Rührei – fluffige gelbe Klumpen mit Schnittlauch
lumps = [(100, 134, 24), (138, 124, 26), (170, 138, 22), (82, 160, 26), (118, 154, 30), (156, 158, 28), (186, 166, 20)]
egg = blob(lumps, y[1], y[3])
egg += ''.join(stroke(f'M{x-rr*.7} {yy+rr*.55} q{rr*.7} {rr*.4} {rr*1.4} 0', y[2], 5) for x, yy, rr in lumps)
egg += ''.join(c(x - rr * .25, yy - rr * .3, rr * .45, y[0]) for x, yy, rr in lumps)
chives = ''.join(stroke(f'M{x} {yy} l{dx} {dy}', g[2], 8) for x, yy, dx, dy in
                 [(96, 146, 10, -6), (132, 140, 12, 4), (164, 146, -8, -8), (120, 176, 12, -2), (150, 118, 10, 6), (178, 172, 10, -4)])
ICONS['ruehrei'] = svg(plate() + egg + chives + gloss(90, 116, 24, 8), PLATE_SH)

# Pfannkuchen – hoher Stapel, Sirup läuft herunter, Butterwürfel
stack = ''
for i in range(4):
    ty = 168 - i * 18
    stack += p(f'M54 {ty} v14 a74 20 0 0 0 148 0 v-14z', br[1], br[3])
    stack += p(f'M168 {ty+18} a74 20 0 0 0 34 -4 v-14 a74 20 0 0 1 -34 18z', br[2])
    stack += e(128, ty, 74, 20, br[0], br[3], 4)
syrup = (r(74, 108, 16, 40, 8, og[1], og[3], 4) + r(158, 110, 16, 52, 8, og[1], og[3], 4)
         + r(112, 116, 16, 28, 8, og[1], og[3], 4)
         + e(128, 112, 56, 15, og[1], og[3], 4) + e(118, 108, 30, 7, og[0]))
ICONS['pfannkuchen'] = svg(plate() + stack + syrup + box(114, 96, 28, 16, 20, 'yellow')
                           + gloss(64, 158, 8, 18), PLATE_SH)

# Spaghetti Bolognese – Nudelnest, rote Soße, Gabel steckt drin
nest = 'M48 176 C46 124 88 104 128 104 C168 104 210 124 208 176 Q128 194 48 176Z'
strands = ''.join(stroke(d, y[2], 5) for d in
                  ['M58 170 q30 -40 70 -36 t70 30', 'M64 150 q40 -30 80 -18 t48 22', 'M70 178 q50 -26 110 -6', 'M150 112 q30 8 44 30'])
strands += ''.join(stroke(d, y[0], 4) for d in ['M60 158 q20 -30 50 -38', 'M84 176 q30 -20 70 -16'])
fork = (handle('M168 122 L214 42', 'metal', 18) + stroke('M172 116 L206 56', mt[0], 4)
        + e(166, 124, 18, 9, 'none', y[3], 12) + e(166, 124, 18, 9, 'none', y[1], 6))
sauce = (p('M80 130 C80 104 172 100 176 128 C178 148 150 152 128 150 C100 152 80 148 80 130Z', rd[1], rd[3])
         + p('M150 148 C170 146 178 138 176 128 C172 140 160 144 140 146z', rd[2])
         + ''.join(c(x, yy, 7, rd[2]) for x, yy in [(104, 132), (130, 138), (152, 126), (118, 118)])
         + leaf(140, 112, 34, 14, -20, g[1], g[3], 4) + stroke('M128 116 l22 -8', g[2], 3)
         + gloss(92, 112, 26, 8))
ICONS['spaghetti_bolognese'] = svg(plate() + p(nest, y[1], y[3]) + strands + fork + sauce, PLATE_SH)

# Steak gegrillt – braunes Steak mit dunklen Grillstreifen, Kräuterbutter, Tomaten
steak_d = 'M54 146 C50 112 96 100 140 104 C186 106 210 126 200 152 C192 174 150 180 112 176 C76 174 56 164 54 146Z'
grill = ''.join(stroke(f'M{x} 114 l-24 52', dk[2], 10) for x in (104, 136, 168)) + stroke('M194 132 l-12 26', dk[2], 10)
ICONS['steak_gegrillt'] = svg(plate()
    + f'<g transform="translate(0 12)">{p(steak_d, br[2], br[3])}</g>' + p(steak_d, br[1], br[3], 4)
    + grill + gloss(72, 118, 26, 8)
    + e(160, 120, 20, 10, y[0], y[3], 4) + c(154, 118, 4, g[2]) + c(166, 122, 4, g[2])
    + c(58, 180, 13, rd[1], rd[3], 4) + c(54, 176, 4, '#fff') + c(196, 184, 12, rd[1], rd[3], 4)
    + c(192, 180, 4, '#fff'), PLATE_SH)

# Verkohltes Essen – schwarzer Klumpen, Glutrisse, Rauchkringel
lump = 'M64 170 C56 140 84 118 108 122 C118 100 160 98 172 120 C198 118 208 150 194 172 Q128 190 64 170Z'
ICONS['verkohltes_essen'] = svg(plate()
    + handle('M106 108 C86 90 122 76 104 56 C94 46 104 36 112 34', 'metal', 16)
    + handle('M152 104 C170 86 138 72 156 52', 'metal', 14)
    + p(lump, dk[1], dk[3])
    + p('M194 172 Q128 190 64 170 C62 162 64 158 66 156 Q128 176 196 158 C198 164 196 168 194 172Z', dk[2])
    + p('M110 124 L130 112 L150 122 L130 132Z', dk[0]) + p('M80 146 L98 136 L110 148 L92 156Z', dk[0])
    + stroke('M124 150 l12 8 l-6 10', og[1], 5) + stroke('M168 136 l-10 10 l8 8', og[1], 5)
    + c(48, 182, 7, dk[1], dk[3], 4) + c(208, 178, 6, dk[1], dk[3], 4)
    + gloss(94, 116, 8, 8), PLATE_SH)

# Salat – grüner Blätterberg mit Tomaten- und Gurkenscheiben
leaves = [(92, 124, 70, 26, -60, g[1]), (128, 112, 74, 28, -90, g[0]), (164, 124, 70, 26, -120, g[1]),
          (66, 156, 70, 26, -20, g[0]), (190, 156, 70, 26, -160, g[0]), (108, 148, 72, 28, -45, g[1]),
          (150, 148, 72, 28, -135, g[1]), (128, 166, 80, 24, 0, g[0])]
salad = ''.join(leaf(x, yy, ln, wd, rot, fl, g[3]) for x, yy, ln, wd, rot, fl in leaves)
salad += ''.join(f'<g transform="translate({x} {yy}) rotate({rot})">{stroke(f"M{-ln*.38} 0 H{ln*.38}", g[2], 4)}</g>'
                 for x, yy, ln, wd, rot, fl in leaves)
salad += (c(104, 136, 16, rd[1], rd[3], 4) + c(104, 136, 9, rd[0])
          + c(160, 150, 16, rd[1], rd[3], 4) + c(160, 150, 9, rd[0])
          + c(132, 128, 14, g[0], g[3], 4) + c(132, 128, 8, pa[0])
          + c(86, 168, 13, g[0], g[3], 4) + c(86, 168, 7, pa[0])
          + gloss(110, 90, 8, 22))
ICONS['salat'] = svg(plate() + salad, PLATE_SH)

# Hähnchen mit Reis – weißer Reisberg links, gebratene Keule rechts, Erbsen
rice = (p('M44 178 C40 138 72 112 106 114 C140 118 154 146 152 180 Q98 194 44 178Z', pa[0], pa[3])
        + p('M126 120 C146 132 154 152 152 180 Q140 184 128 186 C138 160 136 138 126 120Z', pa[2])
        + ''.join(f'<rect x="{x}" y="{yy}" width="12" height="7" rx="3.5" fill="{pa[2]}" transform="rotate({rot} {x+6} {yy+3})"/>'
                  for x, yy, rot in [(70, 140, -20), (96, 128, 15), (84, 160, 30), (112, 150, -10), (60, 166, 10), (104, 172, -25)]))
leg = f'''<g transform="translate(-32 -24) scale(1.1) rotate(-32 168 140)">
{r(176, 128, 52, 16, 8, pa[1], pa[3])}{c(228, 128, 11, pa[0], pa[3], 5)}{c(228, 146, 11, pa[0], pa[3], 5)}
<path d="M120 138 C120 110 150 106 182 124 L182 150 C150 170 120 166 120 138Z" fill="{br[1]}" stroke="{br[3]}" stroke-width="{K}" stroke-linejoin="round" paint-order="stroke"/>
<path d="M126 152 C140 164 160 160 182 150 L182 140 C160 152 140 156 126 152Z" fill="{br[2]}"/>
<rect x="130" y="122" width="30" height="8" rx="4" fill="#fff" opacity=".4"/>
</g>'''
peas = ''.join(c(x, yy, 7, g[1], g[3], 3) for x, yy in [(150, 184), (166, 180), (182, 186), (170, 192)])
ICONS['haehnchen_reis'] = svg(plate() + rice + leg + peas + gloss(62, 140, 8, 20), PLATE_SH)

# ---------------------------------------------------------------- Rohware (Material meat)

# Hackfleisch – Folienschale mit rosa Hackhaufen, Wurm-Struktur
mince = p('M56 160 C50 118 90 88 128 88 C168 88 206 116 200 160 Q128 180 56 160Z', mi[1], mi[3])
mince += p('M170 98 C194 112 206 134 200 160 Q186 166 166 168 C186 140 184 116 170 98Z', mi[2])
worms = [(76, 140), (100, 124), (126, 110), (150, 120), (90, 152), (116, 140), (142, 146), (162, 134), (176, 154), (130, 160), (106, 104)]
mince += ''.join(stroke(f'M{x} {yy} q6 -7 12 0 t12 0', mi[2], 5) for x, yy in worms)
mince += ''.join(stroke(f'M{x} {yy} q6 -7 12 0', mi[0], 5) for x, yy in [(84, 118), (110, 98), (132, 128), (96, 134)])
ICONS['hackfleisch'] = svg(tray() + mince + gloss(36, 112, 40, 8), (128, 226, 96))

# Speck – drei gewellte Streifen mit Fettstreifen in Folienschale
def bacon_strip(sy):
    d = f'M40 {sy} q21 -12 42 0 t42 0 t42 0 t42 0 l6 30 q-21 12 -42 0 t-42 0 t-42 0 t-42 0z'
    return (p(d, mi[1], mi[3])
            + stroke(f'M46 {sy+10} q21 -12 42 0 t42 0 t42 0 t40 0', pa[0], 8)
            + stroke(f'M46 {sy+22} q21 -12 42 0 t42 0 t42 0 t42 0', mi[2], 5))
ICONS['speck'] = svg(tray() + bacon_strip(92) + bacon_strip(122) + bacon_strip(152) + gloss(52, 84, 30, 8), (128, 226, 96))

# Hähnchen (roh) – ganzes rosa Hähnchen in Metallschale, Keulen mit Knochenenden
def drum(x, yy, rot):
    return f'''<g transform="rotate({rot} {x} {yy})">
{r(x-6, yy-46, 12, 22, 6, pa[1], pa[3], 4)}{c(x-7, yy-50, 8, pa[0], pa[3], 4)}{c(x+7, yy-50, 8, pa[0], pa[3], 4)}
{e(x, yy, 22, 30, mi[0], mi[3])}{p(f'M{x+8} {yy-26} a22 30 0 0 1 0 54 a24 30 0 0 0 0 -54z', mi[1])}
</g>'''
bowl_body = 'M28 150 A100 28 0 0 0 228 150 C226 196 176 214 128 214 C80 214 30 196 28 150Z'
ICONS['haehnchen'] = svg(e(128, 150, 100, 28, mt[0], mt[3]) + e(128, 152, 84, 18, mt[2])
    + drum(84, 106, -30) + drum(172, 106, 30)
    + e(128, 134, 70, 44, mi[0], mi[3]) + p('M168 102 C196 116 204 146 186 166 C170 176 150 178 130 178 C170 164 186 130 168 102Z', mi[1])
    + stroke('M128 98 C116 118 116 150 128 170', mi[1], 5)
    + p(bowl_body, mt[1], mt[3]) + p('M196 172 C214 162 226 156 228 150 C226 196 176 214 150 213 C176 200 190 186 196 172Z', mt[2])
    + stroke('M30 152 A100 28 0 0 0 226 152', mt[0], 6)
    + gloss(82, 106, 30, 8), (128, 224, 96))

# Steak (roh) – auf Holzbrett, rot mit Fettrand und Marmorierung
st_d = 'M46 146 C42 110 92 94 132 98 C176 102 196 124 186 154 C176 180 120 188 92 182 C62 178 48 166 46 146Z'
board = (r(22, 116, 180, 92, 20, br[2], br[3]) + r(196, 140, 40, 28, 12, br[2], br[3])
         + r(22, 100, 180, 92, 20, br[1], br[3]) + r(190, 126, 46, 28, 12, br[1], br[3]) + c(222, 140, 6, br[3])
         + stroke('M40 120 H120 M60 176 H170 M150 112 H184', br[0], 4))
ICONS['steak'] = svg(board
    + f'<g transform="translate(0 10)">{p(st_d, mi[2], mi[3])}</g>' + p(st_d, mi[1], mi[3], 4)
    + stroke('M58 126 C80 104 140 96 176 118', pa[1], 12) + stroke('M58 126 C80 104 140 96 176 118', pa[3], 3)
    + stroke('M78 148 q18 -10 34 2 t30 -4', mi[0], 5) + stroke('M110 168 q20 -8 40 0', mi[0], 5)
    + stroke('M140 136 q12 -8 24 0', mi[0], 5)
    + gloss(64, 132, 8, 22), (124, 222, 102))

# ---------------------------------------------------------------- Snacks & Backwaren

# Brezel – dicker brauner Teigstrang mit Salzkörnern
pretzel = 'M88 182 L128 132 C140 112 132 68 98 62 C56 54 28 102 60 152 C82 192 174 192 196 152 C228 102 200 54 158 62 C124 68 116 112 128 132 L168 182'
salt = ''.join(r(x, yy, 9, 9, 2, pa[0]) for x, yy in [(56, 96), (90, 70), (160, 70), (196, 100), (100, 172), (148, 174), (74, 140), (180, 140)])
ICONS['brezel'] = svg(stroke(pretzel, br[3], 44) + stroke(pretzel, br[1], 32)
    + stroke('M168 182 L128 132', br[3], 44) + stroke('M168 182 L128 132', br[1], 32)
    + stroke('M66 150 C80 176 176 176 190 150', br[2], 8) + stroke('M54 110 C56 80 80 66 100 70', br[0], 8)
    + salt, (128, 214, 92))

# Brötchen – runder Laib mit hellem Schnitt längs
bun = 'M30 168 C30 108 76 72 128 72 C180 72 226 108 226 168 Q226 194 200 194 H56 Q30 194 30 168Z'
ICONS['broetchen'] = svg(p(bun, br[1], br[3])
    + p('M190 86 C214 104 226 132 226 168 Q226 194 200 194 H176 C200 160 204 120 190 86Z', br[2])
    + p('M30 168 Q30 194 56 194 H200 Q226 194 226 168 Q128 186 30 168Z', br[2])
    + p('M62 138 Q128 76 196 132 Q128 106 62 138Z', br[0], br[3], 4) + stroke('M92 118 Q128 98 166 114', y[0], 5)
    + gloss(62, 104, 30, 8), (128, 222, 96))

# Döner – Fladenbrot-Keil, oben Fleisch/Salat/Tomate/Soße, unten Papierwickel
ICONS['doener'] = svg(e(128, 94, 90, 24, br[1], br[3])
    + leaf(62, 82, 60, 24, -25, g[1], g[3], 4) + leaf(194, 82, 60, 24, 25, g[1], g[3], 4)
    + leaf(128, 58, 64, 26, -90, g[0], g[3], 4)
    + ''.join(r(x, yy, 40, 18, 9, br[2], br[3], 4) + r(x + 6, yy + 3, 22, 6, 3, br[1]) for x, yy in [(66, 76), (108, 66), (150, 76), (96, 88), (132, 90)])
    + c(90, 68, 14, rd[1], rd[3], 4) + c(90, 68, 7, rd[0]) + c(170, 66, 14, rd[1], rd[3], 4) + c(170, 66, 7, rd[0])
    + stroke('M74 96 q14 -12 28 0 t28 0 t28 0 t26 0', pa[3], 12) + stroke('M74 96 q14 -12 28 0 t28 0 t28 0 t26 0', pa[0], 7)
    + p('M38 98 Q128 124 218 98 L144 210 Q128 228 112 210Z', br[0], br[3])
    + p('M176 112 Q200 106 218 98 L144 210 Q136 220 128 222Z', br[1])
    + p('M90 170 Q128 180 166 170 L144 210 Q128 228 112 210Z', pa[1], pa[3])
    + p('M150 176 Q160 174 166 170 L144 210 Q136 220 128 222Z', pa[2])
    + gloss(62, 110, 30, 8), (128, 226, 60))

# Hotdog – Brötchen, rote Wurst, Senf-Zickzack
ICONS['hotdog'] = svg(f'''<g transform="rotate(-12 128 140)">
{r(32, 100, 192, 44, 22, br[0], br[3])}
{r(22, 112, 212, 38, 19, rd[1], rd[3])}{r(30, 136, 196, 10, 5, rd[2])}
{stroke('M48 124 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10', y[3], 13)}
{stroke('M48 124 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10 l14 10 l14 -10', y[1], 7)}
{r(30, 138, 196, 52, 26, br[1], br[3])}
<path d="M44 172 Q128 192 212 172 Q206 190 196 190 H60 Q50 190 44 172Z" fill="{br[2]}"/>
<rect x="34" y="118" width="46" height="8" rx="4" fill="#fff" opacity=".4"/>
</g>''', (128, 214, 96))

# Käse – gelber Keil mit Löchern
ICONS['kaese'] = svg(
    p('M30 138 L198 120 L228 82 L228 146 L198 186 L30 202Z', y[3], y[3], K * 2)
    + p('M30 138 L198 120 L228 82 L112 92Z', y[0])
    + p('M198 120 L228 82 L228 146 L198 186Z', y[2])
    + p('M30 138 L198 120 L198 186 L30 202Z', y[1])
    + e(150, 108, 12, 5, y[1]) + e(186, 100, 8, 4, y[1]) + e(118, 104, 9, 4, y[1])
    + c(72, 168, 12, y[2]) + c(124, 156, 15, y[2]) + c(170, 168, 9, y[2]) + c(100, 188, 8, y[2])
    + p('M30 160 a12 12 0 0 1 0 24z', y[2]) + c(214, 120, 8, y[3])
    + gloss(54, 140, 50, 8), (128, 220, 98))

# Käsetoast – Toastscheibe mit geschmolzener Käsescheibe, die herabläuft
toast = 'M54 214 V112 C32 104 34 54 80 52 H176 C222 54 224 104 202 112 V214Z'
ICONS['kaesetoast'] = svg(f'''<g transform="rotate(-8 128 132)">
<g transform="translate(8 8)">{p(toast, br[2], br[3])}</g>
{p(toast, br[1], br[3])}
<path d="M68 202 V104 C52 98 50 68 82 66 H174 C206 68 204 98 188 104 V202Z" fill="{br[0]}"/>
{p('M60 86 H196 V150 q-10 0 -10 12 v26 a9 9 0 0 1 -18 0 v-24 q0 -10 -12 -10 h-44 q-10 0 -10 10 v14 a9 9 0 0 1 -18 0 v-10 q0 -14 -14 -14 h-14z', y[1], y[3])}
<path d="M170 86 H196 V150 q-10 0 -10 12 v26 a9 9 0 0 1 -18 0 v-24z" fill="{y[2]}"/>
{c(102, 116, 9, y[2])}{c(146, 132, 7, y[2])}
<rect x="70" y="94" width="50" height="8" rx="4" fill="#fff" opacity=".45"/>
</g>''', (130, 228, 84))

# Pommes – rote Schale, goldene Stäbchen
fries = ''.join(r(x, yy, 18, 96, 6, y[1], y[3], 4)
                + f'<rect x="{x+4}" y="{yy+6}" width="5" height="60" rx="2.5" fill="{y[0]}"/>'
                for x, yy in [(64, 52), (88, 34), (112, 44), (136, 28), (160, 44), (178, 58), (76, 74), (124, 62), (150, 70)])
ICONS['pommes'] = svg(fries
    + p('M50 112 Q128 140 206 112 L184 214 Q182 220 176 220 H80 Q74 220 72 214Z', rd[1], rd[3])
    + p('M170 128 Q190 122 206 112 L184 214 Q182 220 176 220 H164Z', rd[2])
    + p('M50 112 Q128 140 206 112 L203 126 Q128 152 53 126Z', rd[0])
    + p('M74 160 Q128 180 190 158 L187 172 Q128 194 77 174Z', y[1])
    + gloss(66, 138, 8, 50), (128, 226, 72))

# Schokoriegel – lila Verpackung, vorne offen mit Schokostücken
crimp = 'M30 98 l-8 8 l8 8 l-8 8 l8 8 l-8 8 l8 8 l-8 8 l8 8'
ICONS['schokoriegel'] = svg(f'''<g transform="rotate(-18 128 128)">
{r(140, 98, 92, 64, 10, br[2], br[3])}
{''.join(r(146 + i * 28, 104, 22, 24, 4, br[1]) + r(146 + i * 28, 132, 22, 24, 4, br[1]) for i in range(3))}
{''.join(r(146 + i * 28, 104, 22, 8, 4, br[0]) for i in range(3))}
{p('M30 98 H150 L138 130 L150 162 H30z', pu[1], pu[3])}
{p(crimp + 'H38 V98z', pu[1], pu[3], 4)}
<path d="M30 146 H144 L150 162 H30z" fill="{pu[2]}"/>
{p('M150 98 L176 92 L162 128 L138 130z', pu[0], pu[3], 4)}
<path d="M48 136 q20 -18 40 0 t40 0" stroke="{y[1]}" stroke-width="10" fill="none" stroke-linecap="round"/>
<rect x="44" y="106" width="70" height="8" rx="4" fill="#fff" opacity=".4"/>
</g>''', (128, 206, 96))

# Sandwich – Dreieck mit Schichten (Brot, Salat, Tomate, Käse, Schinken)
ICONS['sandwich'] = svg(
    p('M28 126 L128 46 L228 126 V196 H28Z', br[3], br[3], K * 2)
    + p('M28 126 L128 46 L228 126Z', br[1]) + p('M48 120 L128 58 L208 120Z', br[0])
    + r(28, 126, 200, 18, 0, br[0]) + r(28, 126, 200, 5, 0, br[1])
    + p('M22 146 q12 10 24 0 t24 0 t24 0 t24 0 t24 0 t24 0 t24 0 t24 0 t24 0 v8 H22z', g[1], g[3], 4)
    + r(28, 156, 200, 12, 0, rd[1]) + r(28, 168, 200, 10, 0, y[1]) + p('M150 178 h20 v8 a10 10 0 0 1 -20 0z', y[1])
    + r(28, 178, 200, 4, 0, mi[0])
    + r(28, 182, 200, 14, 0, br[0]) + r(28, 191, 200, 5, 0, br[1])
    + gloss(70, 108, 50, 8), (128, 220, 104))

# Würstchen – zwei gebogene orange Würstchen mit Abbindestellen
def sausage(dy):
    d = f'M54 {150+dy} Q128 {96+dy} 202 {150+dy}'
    return (c(42, 160 + dy, 7, og[2], og[3], 4) + c(214, 160 + dy, 7, og[2], og[3], 4)
            + stroke(d, og[3], 50) + stroke(d, og[2], 38)
            + f'<g transform="translate(0 -5)">{stroke(d, og[1], 26)}</g>'
            + f'<g transform="translate(0 -12)">{stroke(f"M84 {136+dy} Q128 {108+dy} 150 {116+dy}", og[0], 8)}</g>')
ICONS['wuerstchen'] = svg(sausage(-34) + sausage(30), (128, 206, 90))
