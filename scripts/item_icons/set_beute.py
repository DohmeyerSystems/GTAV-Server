"""Item-Icons: Beute aus dem Juwelierraub (ds_krimi) – Diamant, Ring, Goldkette, Uhr."""
from nightline import M, p, r, c, e, svg

gd, gl, dk = M['gold'], M['glass'], M['dark']

ICONS = {}

# Diamant – Brillantschliff, helle Facette oben links
ICONS['diamond'] = svg(f'''
{p('M60 104 L92 64 H164 L196 104 L128 204Z', gl[1], gl[3])}
<path d="M60 104 H196" stroke="{gl[3]}" stroke-width="4"/>
<path d="M92 64 L110 104 L128 64 L146 104 L164 64" fill="none" stroke="{gl[2]}" stroke-width="4" stroke-linejoin="round"/>
<path d="M110 104 L128 204 L146 104" fill="none" stroke="{gl[2]}" stroke-width="4" stroke-linejoin="round"/>
<path d="M92 64 L110 104 H60Z" fill="{gl[0]}"/>
<path d="M146 104 H196 L128 204Z" fill="{gl[2]}" opacity=".55"/>''')

# Diamantring – Goldring mit Fassung und Stein
ICONS['diamond_ring'] = svg(f'''
{e(128, 160, 62, 54, 'none', gd[3], 26)}{e(128, 160, 62, 54, 'none', gd[1], 16)}
<path d="M80 136 A62 54 0 0 1 128 106" fill="none" stroke="{gd[0]}" stroke-width="5" stroke-linecap="round"/>
{r(110, 96, 36, 16, 5, gd[2], gd[3], 4)}
{p('M98 74 L112 54 H144 L158 74 L128 104Z', gl[1], gl[3])}
<path d="M98 74 H158 M112 54 L120 74 L128 54 L136 74 L144 54" fill="none" stroke="{gl[2]}" stroke-width="3" stroke-linejoin="round"/>
<path d="M112 54 L120 74 H98Z" fill="{gl[0]}"/>''')


# Goldkette – Glieder im Bogen mit Anhänger
def _kette():
    teile = []
    for i in range(11):
        t = i / 10
        x = 56 + 144 * t
        yv = 70 + 110 * (1 - (2 * t - 1) ** 2)
        w = -50 * (2 * t - 1)
        glied = f'cx="{x:.0f}" cy="{yv:.0f}" rx="13" ry="8" transform="rotate({w:.0f} {x:.0f} {yv:.0f})" fill="none"'
        teile.append(f'<ellipse {glied} stroke="{gd[3]}" stroke-width="11"/><ellipse {glied} stroke="{gd[1]}" stroke-width="5"/>')
    return ''.join(teile)


ICONS['goldchain'] = svg(_kette() + f'''
{c(128, 208, 20, gd[1], gd[3])}{c(122, 202, 7, gd[0])}''')

# Armbanduhr – Goldarmband, dunkles Zifferblatt
ICONS['rolex'] = svg(f'''
{r(104, 30, 48, 70, 12, gd[1], gd[3])}{r(104, 156, 48, 70, 12, gd[2], gd[3])}
<path d="M110 46 h36 M110 62 h36 M110 78 h36 M110 172 h36 M110 188 h36 M110 204 h36" stroke="{gd[3]}" stroke-opacity=".45" stroke-width="4"/>
{c(128, 128, 54, gd[1], gd[3])}{c(128, 128, 42, dk[1], dk[3], 4)}
<path d="M128 94 v8 M128 154 v8 M94 128 h8 M154 128 h8" stroke="{gd[0]}" stroke-width="4" stroke-linecap="round"/>
<path d="M128 128 V104 M128 128 L144 138" stroke="{gd[0]}" stroke-width="5" stroke-linecap="round"/>
{c(128, 128, 5, gd[0])}
{r(180, 120, 12, 16, 4, gd[2], gd[3], 4)}
<path d="M98 104 A42 42 0 0 1 122 88" fill="none" stroke="#fff" stroke-opacity=".25" stroke-width="6" stroke-linecap="round"/>''')
