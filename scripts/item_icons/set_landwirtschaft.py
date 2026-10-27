"""Item-Icons: Lieferkette Hof/Mühle (ds_firmen Phase 8) – Getreide, Saatgut, Tierfutter."""
from nightline import M, p, r, c, e, svg, bag, gloss, stroke
from set_zutaten import ear

go, gr, br, pa = M['gold'], M['green'], M['brown'], M['paper']
ICONS = {}

# Getreide – drei goldene Ähren, mit braunem Band gebündelt
ICONS['getreide'] = svg(f'''
<g transform="rotate(-18 128 150)">{ear(104, 128, go[1], go[3], 1.05)}</g>
<g transform="rotate(16 128 150)">{ear(152, 128, go[1], go[3], 1.05)}</g>
{ear(128, 120, go[0], go[3], 1.12)}
{r(104, 168, 48, 18, 6, br[1], br[3], 4)}
''', (128, 226, 70))

# Saatgut – grüne Tüte mit Keimling und Saatkörnern
keim = (stroke('M128 168 V126', gr[3], 7)
        + p('M128 136 q-34 -6 -40 -34 q32 -2 40 34z', gr[0], gr[3], 4)
        + p('M128 128 q30 -10 36 -38 q-30 0 -36 38z', gr[1], gr[3], 4))
korn = lambda x, y, a: f'<g transform="rotate({a} {x} {y})">{e(x, y, 8, 12, go[1], go[3], 4)}</g>'
ICONS['saatgut'] = svg(f'''<g transform="rotate(-6 128 128)">
{bag(58, 46, 134, 174, 'green')}
{r(78, 96, 94, 92, 14, pa[1], pa[3], 4)}
{keim}
{korn(102, 174, -20)}{korn(126, 178, 10)}{korn(150, 172, 30)}
{gloss(68, 58, 8, 70)}
</g>''', (128, 228, 82))

# Tierfutter – großer Jutesack, zugebunden, mit Körnern davor
sack = 'M70 92 Q60 150 66 204 Q70 222 92 222 H164 Q186 222 190 204 Q196 150 186 92 Q160 80 128 80 Q96 80 70 92z'
ICONS['tierfutter'] = svg(f'''
{p(sack, br[1], br[3])}
{p('M150 84 Q186 92 190 204 Q186 222 164 222 H150z', br[2])}
{p('M98 84 Q128 60 158 84 L150 96 Q128 86 106 96z', br[0], br[3], 4)}
{stroke('M104 92 Q128 84 152 92', br[3], 8)}
{r(92, 132, 72, 50, 8, pa[1], pa[3], 4)}
{c(116, 157, 8, go[1], go[3], 3)}{c(134, 152, 8, go[1], go[3], 3)}{c(140, 168, 8, go[1], go[3], 3)}
{''.join(c(x, y, 7, go[1], go[3], 3) for x, y in ((92, 232), (112, 236), (176, 234)))}
{gloss(80, 108, 8, 60)}
''', (128, 236, 90))
