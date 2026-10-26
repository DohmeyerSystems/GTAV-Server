#!/usr/bin/env python3
"""Erzeugt die Item-Icons (SVG) für eigene Items im einheitlichen Glass-&-Motion-Stil.
Danach: node scripts/item_icons/render.js  (rendert nur FEHLENDE PNGs nach ox_inventory/web/images;
vorhandene, z. B. neu gestaltete Icons, werden nicht überschrieben – erzwingen mit --alle)."""
import os

OUT = os.path.join(os.path.dirname(__file__), 'svg')

def svg(body, defs=''):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
<defs>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="6"/></filter>
<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
{defs}
</defs>
<ellipse cx="128" cy="226" rx="80" ry="11" fill="#000" opacity=".35" filter="url(#sh)"/>
{body}
</svg>'''

def lg(id, a, b, x2='0', y2='1'):
    return f'<linearGradient id="{id}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'

def rg(id, a, b):
    return f'<radialGradient id="{id}" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient>'

FONT = "font-family=\"'Outfit','Segoe UI',Arial,sans-serif\""

# ---------- Ausweise ----------
def karte(farbe, farbe2, titel, emblem, koerper=('#f7f9ff', '#dfe6f5')):
    defs = lg('k', *koerper) + lg('h', farbe, farbe2, '1', '0') + lg('chip', '#ffe9a3', '#c9a13c', '1', '1')
    body = f'''<g transform="rotate(-8 128 128)">
<rect x="26" y="58" width="204" height="134" rx="16" fill="url(#k)" stroke="#fff" stroke-opacity=".7" stroke-width="2"/>
<path d="M26 74 a16 16 0 0 1 16 -16 h172 a16 16 0 0 1 16 16 v14 h-204z" fill="url(#h)"/>
<text x="40" y="82" {FONT} font-size="15" font-weight="800" fill="#fff" letter-spacing="1.5">{titel}</text>
<rect x="40" y="100" width="54" height="66" rx="7" fill="#c9d3ea"/>
<circle cx="67" cy="124" r="13" fill="#8b98b8"/><path d="M45 166 q22 -30 44 0z" fill="#8b98b8"/>
<rect x="106" y="104" width="86" height="8" rx="4" fill="#9aa6c2"/>
<rect x="106" y="120" width="104" height="7" rx="3.5" fill="#c3cbe0"/>
<rect x="106" y="134" width="70" height="7" rx="3.5" fill="#c3cbe0"/>
<rect x="106" y="152" width="30" height="22" rx="4" fill="url(#chip)"/>
<path d="M114 152v22M128 152v22M106 163h30" stroke="#a9852b" stroke-width="1.5"/>
{emblem}
<rect x="26" y="58" width="204" height="60" rx="16" fill="url(#gloss)" opacity=".35"/>
</g>'''
    return svg(body, defs)

ICONS = {}
ICONS['id_card'] = karte('#2563eb', '#22d3ee', 'PERSONALAUSWEIS',
    '<circle cx="200" cy="160" r="15" fill="#2563eb" opacity=".18"/><path d="M193 152 l7 -5 7 5 v8 a7 7 0 0 1 -14 0z" fill="#2563eb" opacity=".7"/>')
ICONS['driver_license'] = karte('#d9568f', '#ff9ac2', 'FÜHRERSCHEIN',
    '<circle cx="200" cy="160" r="16" fill="#1e3a8a"/><text x="200" y="166" text-anchor="middle" ' + FONT + ' font-size="16" font-weight="800" fill="#fff">D</text>'
    + ''.join(f'<circle cx="{200+12*__import__("math").cos(i*0.5236)}" cy="{160+12*__import__("math").sin(i*0.5236)}" r="1.3" fill="#facc15"/>' for i in range(12)),
    ('#fff2f8', '#f3d4e3'))
ICONS['weaponlicense'] = karte('#15803d', '#3ee08f', 'WAFFENSCHEIN',
    '<circle cx="200" cy="160" r="13" fill="none" stroke="#15803d" stroke-width="3"/><path d="M200 141v38M181 160h38" stroke="#15803d" stroke-width="3"/><circle cx="200" cy="160" r="3" fill="#15803d"/>',
    ('#f2fff6', '#d3ecdc'))
ICONS['lawyerpass'] = karte('#1e293b', '#7c5cff', 'ANWALTSAUSWEIS',
    '<path d="M200 144v30M188 174h24M184 150h32" stroke="#1e293b" stroke-width="3" stroke-linecap="round"/><path d="M184 150 l-7 13 h14z M216 150 l-7 13 h14z" fill="#7c5cff"/>')

# ---------- Fahrzeug & Werkstatt ----------
ICONS['fahrzeugschluessel'] = svg('''
<circle cx="70" cy="66" r="22" fill="none" stroke="url(#ring)" stroke-width="8"/>
<path d="M118 132 l70 70 l12 -4 l4 -12 l-8 -8 l8 -8 l-10 -10 l8 -8 l-12 -12 l-34 -34z" fill="url(#blade)"/>
<path d="M140 150 l50 50" stroke="#6b7280" stroke-width="3"/>
<g transform="rotate(-45 104 112)"><rect x="66" y="62" width="76" height="104" rx="34" fill="url(#fob)"/>
<rect x="66" y="62" width="76" height="50" rx="30" fill="url(#gloss)" opacity=".25"/>
<circle cx="104" cy="94" r="11" fill="#2a2f45"/><path d="M98 96 l6 -7 6 7" stroke="#22d3ee" stroke-width="3" fill="none"/>
<circle cx="104" cy="124" r="11" fill="#2a2f45"/><path d="M98 122 l6 7 6 -7" stroke="#22d3ee" stroke-width="3" fill="none"/>
<circle cx="104" cy="150" r="8" fill="#ff5c8a"/></g>
<circle cx="83" cy="84" r="7" fill="#9ca3af"/>''',
    lg('fob', '#3b3f58', '#14151f') + lg('blade', '#f1f5f9', '#94a3b8', '1', '1') + lg('ring', '#e5e7eb', '#6b7280', '1', '1'))

ICONS['diagnosegeraet'] = svg('''
<path d="M150 190 q40 20 60 -10 q12 -20 -6 -40" stroke="#1f2937" stroke-width="8" fill="none" stroke-linecap="round"/>
<rect x="190" y="118" width="36" height="28" rx="6" fill="url(#plug)"/><rect x="196" y="112" width="24" height="8" rx="2" fill="#6b7280"/>
<rect x="44" y="34" width="116" height="180" rx="22" fill="url(#body)"/>
<rect x="44" y="34" width="116" height="180" rx="22" fill="none" stroke="#7c5cff" stroke-opacity=".6" stroke-width="3"/>
<rect x="58" y="52" width="88" height="70" rx="10" fill="#0b1020"/>
<polyline points="64,104 78,96 90,104 102,78 114,92 128,70 140,84" fill="none" stroke="#22d3ee" stroke-width="4" stroke-linejoin="round"/>
<text x="64" y="68" font-family="Arial" font-size="11" font-weight="700" fill="#3ee08f">OBD OK</text>
<circle cx="102" cy="158" r="20" fill="#232742"/><circle cx="102" cy="158" r="8" fill="#7c5cff"/>
<rect x="62" y="186" width="24" height="12" rx="6" fill="#3ee08f"/><rect x="118" y="186" width="24" height="12" rx="6" fill="#ff5c8a"/>
<rect x="44" y="34" width="116" height="70" rx="22" fill="url(#gloss)" opacity=".18"/>''',
    lg('body', '#2c2f48', '#11121c') + lg('plug', '#4b5563', '#1f2937'))

ICONS['werkzeugkasten'] = svg('''
<path d="M92 84 v-24 a12 12 0 0 1 12 -12 h48 a12 12 0 0 1 12 12 v24" fill="none" stroke="#9ca3af" stroke-width="12" stroke-linecap="round"/>
<rect x="34" y="80" width="188" height="128" rx="16" fill="url(#box)"/>
<rect x="34" y="80" width="188" height="44" rx="16" fill="url(#lid)"/>
<rect x="34" y="118" width="188" height="8" fill="#7f1d1d" opacity=".5"/>
<rect x="64" y="112" width="26" height="22" rx="4" fill="#d1d5db"/><rect x="166" y="112" width="26" height="22" rx="4" fill="#d1d5db"/>
<rect x="34" y="80" width="188" height="40" rx="16" fill="url(#gloss)" opacity=".3"/>''',
    lg('box', '#ef4444', '#991b1b') + lg('lid', '#f87171', '#dc2626'))

ICONS['motoroel'] = svg('''
<rect x="62" y="64" width="132" height="150" rx="18" fill="url(#can)"/>
<path d="M150 64 v-18 h34 v18" fill="#111827"/><rect x="146" y="36" width="42" height="14" rx="4" fill="#facc15"/>
<path d="M78 64 v-14 a14 14 0 0 1 14 -14 h28" stroke="#111827" stroke-width="10" fill="none" stroke-linecap="round"/>
<rect x="76" y="104" width="104" height="78" rx="10" fill="#111827"/>
<path d="M128 116 q-16 22 -16 32 a16 16 0 0 0 32 0 q0 -10 -16 -32z" fill="url(#drop)"/>
<text x="128" y="178" text-anchor="middle" font-family="Arial" font-size="13" font-weight="800" fill="#facc15">5W-30 · 5L</text>
<rect x="62" y="64" width="132" height="50" rx="18" fill="url(#gloss)" opacity=".35"/>''',
    lg('can', '#fde047', '#ca8a04') + lg('drop', '#fbbf24', '#b45309'))

ICONS['kuehlerteile'] = svg('''
<rect x="30" y="70" width="150" height="120" rx="10" fill="url(#frame)"/>
<rect x="42" y="82" width="126" height="96" rx="4" fill="#1f2937"/>
''' + ''.join(f'<rect x="{46+i*10}" y="86" width="5" height="88" fill="#9ca3af"/>' for i in range(12)) + '''
<rect x="164" y="104" width="22" height="16" rx="5" fill="#6b7280"/>
<rect x="160" y="118" width="62" height="92" rx="14" fill="url(#bottle)"/>
<rect x="178" y="104" width="26" height="18" rx="4" fill="#7c5cff"/>
<rect x="170" y="150" width="42" height="34" rx="6" fill="#fff" opacity=".85"/>
<path d="M191 154 l0 26 M180 167 l22 0 M183 158 l16 18 M199 158 l-16 18" stroke="#22d3ee" stroke-width="3"/>
<rect x="160" y="118" width="62" height="40" rx="14" fill="url(#gloss)" opacity=".35"/>''',
    lg('frame', '#9ca3af', '#4b5563') + lg('bottle', '#ff8ad8', '#c2318f'))

ICONS['bremsbelaege'] = svg('''
<circle cx="118" cy="126" r="86" fill="url(#disc)"/>
<circle cx="118" cy="126" r="86" fill="none" stroke="#6b7280" stroke-width="3"/>
''' + ''.join(f'<circle cx="{118+64*__import__("math").cos(i*0.785)}" cy="{126+64*__import__("math").sin(i*0.785)}" r="5" fill="#374151"/>' for i in range(8)) + '''
<circle cx="118" cy="126" r="38" fill="url(#hub)"/>
''' + ''.join(f'<circle cx="{118+20*__import__("math").cos(i*1.2566)}" cy="{126+20*__import__("math").sin(i*1.2566)}" r="5" fill="#1f2937"/>' for i in range(5)) + '''
<path d="M170 46 a90 90 0 0 1 40 66 l-30 6 a60 60 0 0 0 -26 -44z" fill="url(#cal)"/>
<text x="186" y="88" font-family="Arial" font-size="12" font-weight="800" fill="#fff" transform="rotate(55 186 88)">DS</text>''',
    rg('disc', '#e5e7eb', '#6b7280') + rg('hub', '#9ca3af', '#374151') + lg('cal', '#ff5c8a', '#b91c1c', '1', '1'))

ICONS['reifen'] = svg('''
<circle cx="128" cy="124" r="96" fill="#111318"/>
''' + ''.join(f'<rect x="124" y="26" width="8" height="18" rx="2" fill="#2a2d36" transform="rotate({i*15} 128 124)"/>' for i in range(24)) + '''
<circle cx="128" cy="124" r="76" fill="#1c1f27"/>
<circle cx="128" cy="124" r="56" fill="url(#rim)"/>
''' + ''.join(f'<path d="M128 124 L{128+50*__import__("math").cos(i*1.2566-0.2)} {124+50*__import__("math").sin(i*1.2566-0.2)} L{128+50*__import__("math").cos(i*1.2566+0.2)} {124+50*__import__("math").sin(i*1.2566+0.2)}z" fill="#475569"/>' for i in range(5)) + '''
<circle cx="128" cy="124" r="16" fill="#7c5cff"/><circle cx="128" cy="124" r="6" fill="#e5e7eb"/>
<path d="M60 70 a90 90 0 0 1 60 -36" stroke="#fff" stroke-opacity=".18" stroke-width="8" fill="none" stroke-linecap="round"/>''',
    rg('rim', '#f1f5f9', '#64748b'))

def zahnrad(cx, cy, r, z, fill):
    import math
    pts = []
    for i in range(z * 2):
        a = i * math.pi / z
        rr = r if i % 2 == 0 else r * 0.8
        for d in (-0.12, 0.12):
            pts.append(f'{cx + rr * math.cos(a + d):.1f},{cy + rr * math.sin(a + d):.1f}')
    return f'<polygon points="{" ".join(pts)}" fill="{fill}"/>'

ICONS['getriebeteile'] = svg(zahnrad(96, 112, 70, 12, 'url(#g1)') + '<circle cx="96" cy="112" r="24" fill="#1f2937"/><circle cx="96" cy="112" r="10" fill="#9ca3af"/>'
    + zahnrad(180, 172, 44, 9, 'url(#g2)') + '<circle cx="180" cy="172" r="14" fill="#1f2937"/>',
    lg('g1', '#e5e7eb', '#6b7280', '1', '1') + lg('g2', '#a78bfa', '#5b3fd6', '1', '1'))

ICONS['motorteile'] = svg('''
<rect x="56" y="40" width="96" height="78" rx="12" fill="url(#pis)"/>
<rect x="56" y="58" width="96" height="6" fill="#6b7280"/><rect x="56" y="72" width="96" height="6" fill="#6b7280"/>
<rect x="56" y="40" width="96" height="30" rx="12" fill="url(#gloss)" opacity=".4"/>
<path d="M90 118 l-10 70 h48 l-10 -70z" fill="url(#rod)"/>
<circle cx="104" cy="196" r="20" fill="none" stroke="#6b7280" stroke-width="10"/>
<g transform="rotate(25 186 120)"><rect x="176" y="40" width="20" height="30" rx="4" fill="#e5e7eb"/>
<rect x="170" y="70" width="32" height="54" rx="6" fill="#f8fafc"/><rect x="172" y="124" width="28" height="22" rx="3" fill="url(#hex)"/>
<rect x="180" y="146" width="12" height="30" fill="#9ca3af"/><path d="M186 176 v12 h10" stroke="#9ca3af" stroke-width="4" fill="none"/></g>''',
    lg('pis', '#e5e7eb', '#9ca3af') + lg('rod', '#9ca3af', '#4b5563') + lg('hex', '#cbd5e1', '#64748b'))

ICONS['karosserieteile'] = svg('''
<path d="M30 160 q8 -70 70 -84 h70 q36 6 56 44 v58 a12 12 0 0 1 -12 12 h-172 a12 12 0 0 1 -12 -12z" fill="url(#door)"/>
<path d="M66 128 q6 -34 40 -40 h54 q22 4 36 32z" fill="#0b1020" opacity=".85"/>
<path d="M66 128 q6 -34 40 -40 h54 q22 4 36 32z" fill="url(#glass)" opacity=".5"/>
<rect x="168" y="146" width="34" height="9" rx="4.5" fill="#e5e7eb"/>
<path d="M30 160 q8 -70 70 -84 h70 q36 6 56 44" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="4"/>''',
    lg('door', '#a78bfa', '#5b3fd6', '1', '1') + lg('glass', '#22d3ee', '#0b1020', '1', '1'))

ICONS['notfallkit'] = svg('''
<rect x="40" y="96" width="176" height="112" rx="18" fill="url(#bag)"/>
<rect x="96" y="76" width="64" height="24" rx="10" fill="none" stroke="#7c2d12" stroke-width="9"/>
<rect x="40" y="96" width="176" height="40" rx="18" fill="url(#gloss)" opacity=".3"/>
<path d="M128 116 l40 70 h-80z" fill="#fff"/><path d="M128 130 l28 48 h-56z" fill="#ef4444"/><path d="M128 142 l17 29 h-34z" fill="#fff"/>
<rect x="56" y="186" width="30" height="8" rx="4" fill="#fde68a"/>''',
    lg('bag', '#fb923c', '#c2410c'))

ICONS['repairkit'] = svg('''
<rect x="30" y="86" width="196" height="122" rx="18" fill="url(#case)"/>
<rect x="96" y="66" width="64" height="26" rx="10" fill="none" stroke="#1e1b4b" stroke-width="9"/>
<rect x="30" y="86" width="196" height="40" rx="18" fill="url(#gloss)" opacity=".3"/>
<rect x="30" y="140" width="196" height="6" fill="#1e1b4b" opacity=".45"/>
<g transform="rotate(-40 128 150)"><rect x="120" y="96" width="16" height="96" rx="6" fill="url(#steel)"/>
<path d="M112 96 a18 18 0 1 1 32 0 l-8 -2 v-14 h-16 v14z" fill="url(#steel)"/></g>
<g transform="rotate(40 128 150)"><rect x="122" y="104" width="12" height="54" rx="3" fill="#e5e7eb"/><rect x="116" y="150" width="24" height="48" rx="8" fill="#22d3ee"/></g>
<circle cx="200" cy="108" r="14" fill="#3ee08f"/><path d="M193 108 l5 5 9 -10" stroke="#fff" stroke-width="4" fill="none" stroke-linecap="round"/>''',
    lg('case', '#7c5cff', '#3b2a9b') + lg('steel', '#f1f5f9', '#94a3b8', '1', '1'))

ICONS['autoscheibe'] = svg('''
<path d="M36 176 L74 82 Q128 70 182 82 L220 176 Q128 188 36 176z" fill="url(#glas)" stroke="#1f2937" stroke-width="8" stroke-linejoin="round"/>
<path d="M72 150 q16 -54 56 -66" stroke="#fff" stroke-opacity=".7" stroke-width="8" fill="none" stroke-linecap="round"/>
<path d="M100 160 q10 -26 30 -36" stroke="#fff" stroke-opacity=".4" stroke-width="6" fill="none" stroke-linecap="round"/>
''', lg('glas', '#a5f3fc', '#0e7490', '1', '1'))

ICONS['autoshampoo'] = svg('''
<path d="M60 96 h96 l-8 112 a10 10 0 0 1 -10 9 h-60 a10 10 0 0 1 -10 -9z" fill="url(#eimer)"/>
<path d="M58 96 q50 -56 100 0" stroke="#94a3b8" stroke-width="6" fill="none"/>
<ellipse cx="108" cy="96" rx="48" ry="10" fill="#e0f2fe"/>
''' + ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity=".9"/>' for x, y, r in [(90, 86, 12), (108, 80, 15), (128, 86, 11), (118, 70, 8)]) + '''
<rect x="150" y="128" width="70" height="48" rx="16" fill="url(#schwamm)"/>
''' + ''.join(f'<circle cx="{160+i*14}" cy="{142+(i%2)*14}" r="3" fill="#a16207" opacity=".5"/>' for i in range(4)) + '''
<path d="M63 140 h90 l-2 24 h-86z" fill="#22d3ee" opacity=".55"/>''', lg('eimer', '#7c5cff', '#3b2a9b') + lg('schwamm', '#fde047', '#eab308'))

ICONS['autobatterie'] = svg('''
<rect x="40" y="78" width="176" height="130" rx="14" fill="url(#bat)"/>
<rect x="40" y="78" width="176" height="30" rx="14" fill="#111827"/>
<rect x="64" y="58" width="32" height="24" rx="5" fill="#ef4444"/><rect x="160" y="58" width="32" height="24" rx="5" fill="#9ca3af"/>
<path d="M72 70 h16 M80 62 v16" stroke="#fff" stroke-width="4"/><path d="M168 70 h16" stroke="#111827" stroke-width="4"/>
<path d="M134 124 l-26 40 h20 l-8 32 l30 -44 h-20 l10 -28z" fill="#facc15"/>
<rect x="40" y="108" width="176" height="30" fill="url(#gloss)" opacity=".18"/>''', lg('bat', '#374151', '#111827'))

ICONS['starthilfekabel'] = svg('''
<path d="M70 70 C 20 150, 120 200, 128 130 S 230 110, 190 190" stroke="#ef4444" stroke-width="10" fill="none" stroke-linecap="round"/>
<path d="M92 60 C 50 140, 150 210, 150 140 S 240 140, 200 210" stroke="#1f2937" stroke-width="10" fill="none" stroke-linecap="round"/>
<g transform="rotate(-30 70 62)"><rect x="52" y="40" width="36" height="22" rx="6" fill="#ef4444"/><path d="M56 40 l-6 -14 h12 l4 14 M84 40 l6 -14 h-12 l-4 14" fill="#9ca3af"/></g>
<g transform="rotate(-20 94 52)"><rect x="76" y="32" width="36" height="22" rx="6" fill="#1f2937"/><path d="M80 32 l-6 -14 h12 l4 14 M108 32 l6 -14 h-12 l-4 14" fill="#9ca3af"/></g>''')

# ---------- Medizin ----------
def kreuz(cx, cy, s, fill='#fff'):
    return f'<rect x="{cx-s/6}" y="{cy-s/2}" width="{s/3}" height="{s}" rx="3" fill="{fill}"/><rect x="{cx-s/2}" y="{cy-s/6}" width="{s}" height="{s/3}" rx="3" fill="{fill}"/>'

ICONS['firstaid'] = svg('<rect x="96" y="56" width="64" height="26" rx="10" fill="none" stroke="#14532d" stroke-width="9"/>'
    '<rect x="36" y="76" width="184" height="132" rx="20" fill="url(#b)"/>' + kreuz(128, 142, 64)
    + '<rect x="36" y="76" width="184" height="48" rx="20" fill="url(#gloss)" opacity=".3"/>', lg('b', '#22c55e', '#15803d'))
ICONS['pflaster'] = svg('<g transform="rotate(-35 128 128)"><rect x="24" y="100" width="208" height="56" rx="28" fill="url(#p)"/>'
    '<rect x="98" y="104" width="60" height="48" rx="6" fill="#f5d0b0"/>'
    + ''.join(f'<circle cx="{40+i*14}" cy="{116+(i%2)*24}" r="2" fill="#c08457" opacity=".6"/>' for i in range(4))
    + ''.join(f'<circle cx="{172+i*14}" cy="{116+(i%2)*24}" r="2" fill="#c08457" opacity=".6"/>' for i in range(4))
    + '</g><g transform="rotate(35 128 128)"><rect x="24" y="100" width="208" height="56" rx="28" fill="url(#p)"/><rect x="98" y="104" width="60" height="48" rx="6" fill="#f5d0b0"/></g>',
    lg('p', '#f8c9a0', '#d99a6c'))
ICONS['verband'] = svg('<path d="M150 170 q60 10 80 40 l-20 8 q-30 -24 -66 -30z" fill="#f1f5f9"/>'
    '<ellipse cx="110" cy="128" rx="74" ry="74" fill="url(#r)"/>'
    '<ellipse cx="110" cy="128" rx="28" ry="28" fill="#cbd5e1"/><ellipse cx="110" cy="128" rx="14" ry="14" fill="#94a3b8"/>'
    + ''.join(f'<circle cx="110" cy="128" r="{36+i*9}" fill="none" stroke="#e2e8f0" stroke-width="1.5"/>' for i in range(4))
    + kreuz(170, 70, 30, '#ef4444'), rg('r', '#ffffff', '#cbd5e1'))
ICONS['kuehlpack'] = svg('<rect x="44" y="60" width="168" height="140" rx="26" fill="url(#k)"/>'
    '<rect x="44" y="60" width="168" height="50" rx="26" fill="url(#gloss)" opacity=".45"/>'
    '<g stroke="#fff" stroke-width="7" stroke-linecap="round"><path d="M128 92v76M95 111l66 38M95 149l66 -38"/>'
    '<path d="M118 98l10 10 10 -10M118 162l10 -10 10 10"/></g>', lg('k', '#7dd3fc', '#2563eb', '1', '1'))
ICONS['brandsalbe'] = svg('<g transform="rotate(-30 128 128)"><rect x="56" y="88" width="150" height="70" rx="14" fill="url(#t)"/>'
    '<path d="M56 96 l-26 8 v38 l26 8z" fill="#e5e7eb"/><rect x="206" y="104" width="22" height="38" rx="4" fill="#7c5cff"/>'
    '<path d="M122 102 q-16 18 -6 32 q4 -12 12 -14 q2 12 12 14 q8 -16 -18 -32z" fill="#fb923c"/>'
    '<text x="160" y="132" font-family="Arial" font-size="14" font-weight="800" fill="#1e3a8a">SALBE</text>'
    '<rect x="56" y="88" width="150" height="26" rx="14" fill="url(#gloss)" opacity=".4"/></g>', lg('t', '#f8fafc', '#cbd5e1'))
ICONS['schmerzmittel'] = svg('<rect x="40" y="56" width="176" height="150" rx="18" fill="url(#bl)"/>'
    + ''.join(f'<ellipse cx="{82+(i%3)*46}" cy="{100+(i//3)*58}" rx="17" ry="17" fill="url(#pill)"/><ellipse cx="{82+(i%3)*46}" cy="{100+(i//3)*58}" rx="17" ry="17" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="2"/>' for i in range(6))
    + '<rect x="40" y="56" width="176" height="50" rx="18" fill="url(#gloss)" opacity=".35"/>',
    lg('bl', '#e2e8f0', '#94a3b8', '1', '1') + rg('pill', '#ffffff', '#ff8fb1'))
ICONS['schiene'] = svg('<g transform="rotate(-28 128 128)"><rect x="34" y="96" width="188" height="64" rx="14" fill="url(#s)"/>'
    + ''.join(f'<rect x="{50+i*34}" y="96" width="4" height="64" fill="#9a3412" opacity=".35"/>' for i in range(5))
    + '<rect x="34" y="96" width="188" height="22" rx="14" fill="url(#gloss)" opacity=".4"/>'
    '<rect x="70" y="86" width="24" height="84" rx="4" fill="#1e3a8a" opacity=".85"/><rect x="164" y="86" width="24" height="84" rx="4" fill="#1e3a8a" opacity=".85"/></g>',
    lg('s', '#fdba74', '#ea580c'))
ICONS['infusion'] = svg('<rect x="118" y="20" width="20" height="16" rx="4" fill="#94a3b8"/>'
    '<path d="M78 40 h100 a10 10 0 0 1 10 10 v96 q0 30 -30 34 h-60 q-30 -4 -30 -34 v-96 a10 10 0 0 1 10 -10z" fill="url(#bag)" stroke="#fff" stroke-opacity=".7" stroke-width="3"/>'
    '<rect x="80" y="60" width="96" height="40" rx="8" fill="#fff" opacity=".85"/>'
    '<text x="128" y="86" text-anchor="middle" font-family="Arial" font-size="15" font-weight="800" fill="#2563eb">NaCl 0,9%</text>'
    '<path d="M128 180 v26 q0 18 -24 22" stroke="#cbd5e1" stroke-width="5" fill="none"/><rect x="120" y="186" width="16" height="22" rx="4" fill="#e2e8f0"/>',
    lg('bag', '#e0f2fe', '#7dd3fc'))
ICONS['nahtset'] = svg('<rect x="34" y="64" width="188" height="140" rx="18" fill="url(#c)"/>'
    '<rect x="34" y="64" width="188" height="44" rx="18" fill="url(#gloss)" opacity=".3"/>'
    '<path d="M70 168 a58 58 0 0 1 116 0" stroke="#e5e7eb" stroke-width="7" fill="none" stroke-linecap="round"/>'
    '<path d="M186 168 q20 -40 -10 -70 q-30 -30 -70 -10" stroke="#22d3ee" stroke-width="3" fill="none" stroke-dasharray="8 6"/>'
    + kreuz(72, 96, 26, '#ef4444'), lg('c', '#334155', '#0f172a'))
ICONS['gips'] = svg('<ellipse cx="128" cy="180" rx="70" ry="26" fill="#d6d3d1"/>'
    '<rect x="58" y="80" width="140" height="100" fill="url(#g)"/>'
    '<ellipse cx="128" cy="80" rx="70" ry="26" fill="#fafaf9"/><ellipse cx="128" cy="80" rx="20" ry="8" fill="#a8a29e"/>'
    + ''.join(f'<path d="M58 {96+i*18} q70 26 140 0" stroke="#d6d3d1" stroke-width="2" fill="none"/>' for i in range(5)),
    lg('g', '#fafaf9', '#d6d3d1', '1', '0'))
ICONS['kleidungsstueck'] = svg('<path d="M96 46 q32 22 64 0 l56 28 l-20 46 l-24 -10 v94 h-88 v-94 l-24 10 l-20 -46z" fill="url(#t)"/>'
    '<path d="M96 46 q32 22 64 0" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="4"/>'
    '<path d="M96 46 l56 28" stroke="none"/><rect x="84" y="110" width="88" height="40" fill="url(#gloss)" opacity=".15"/>'
    '<circle cx="128" cy="140" r="16" fill="#22d3ee" opacity=".85"/>', lg('t', '#a78bfa', '#5b3fd6', '1', '1'))
ICONS['handcuffs'] = svg('<g fill="none" stroke-width="16"><circle cx="82" cy="140" r="44" stroke="url(#m)"/><circle cx="174" cy="140" r="44" stroke="url(#m)"/></g>'
    '<path d="M118 108 q10 -18 20 0" stroke="#9ca3af" stroke-width="9" fill="none"/>'
    '<rect x="54" y="88" width="26" height="22" rx="4" fill="#4b5563"/><rect x="176" y="88" width="26" height="22" rx="4" fill="#4b5563"/>',
    lg('m', '#f1f5f9', '#64748b', '1', '1'))

# ---------- Essen & Trinken ----------
def flasche(glas, glas2, label, etikett_text, hals_farbe='#1f2937', breit=56):
    x = 128 - breit / 2
    return svg(f'''<rect x="114" y="22" width="28" height="16" rx="4" fill="{hals_farbe}"/>
<path d="M116 38 h24 v34 q{breit/2-12} 14 {breit/2-12} 40 v100 a12 12 0 0 1 -12 12 h-{breit-24} a12 12 0 0 1 -12 -12 v-100 q0 -26 {breit/2-12} -40z" fill="url(#gl)"/>
<rect x="{x+4}" y="128" width="{breit-8}" height="56" rx="4" fill="{label}"/>
<text x="128" y="162" text-anchor="middle" font-family="Arial" font-size="13" font-weight="800" fill="#fff">{etikett_text}</text>
<path d="M{x+10} 120 v80" stroke="#fff" stroke-opacity=".35" stroke-width="6" stroke-linecap="round"/>''', lg('gl', glas, glas2, '1', '0'))

ICONS['beer'] = flasche('#a16207', '#422006', '#facc15', 'PILS', '#d4a017', 76)
ICONS['wine'] = flasche('#4c0519', '#1c0209', '#f5f5f4', '', '#7f1d1d', 76).replace('font-size="13" font-weight="800" fill="#fff">', 'font-size="13" font-weight="800" fill="#7f1d1d">ROSSO')
ICONS['vodka'] = flasche('#e0f2fe', '#7dd3fc', '#1e3a8a', 'VODKA', '#cbd5e1', 80)
ICONS['whiskey'] = svg('''<rect x="114" y="26" width="28" height="18" rx="4" fill="#111827"/><rect x="118" y="42" width="20" height="22" fill="url(#gl)"/>
<rect x="72" y="62" width="112" height="148" rx="14" fill="url(#gl)"/><rect x="82" y="112" width="92" height="56" rx="4" fill="#111827"/>
<text x="128" y="146" text-anchor="middle" font-family="Georgia,serif" font-size="16" font-weight="700" fill="#fbbf24">WHISKEY</text>
<path d="M86 76 v120" stroke="#fff" stroke-opacity=".35" stroke-width="6" stroke-linecap="round"/>''', lg('gl', '#f59e0b', '#78350f', '1', '0'))

def dose(c1, c2, text, deko=''):
    return svg(f'''<ellipse cx="128" cy="44" rx="46" ry="12" fill="#cbd5e1"/>
<rect x="82" y="44" width="92" height="160" fill="url(#d)"/><ellipse cx="128" cy="204" rx="46" ry="12" fill="url(#d)"/>
<ellipse cx="128" cy="44" rx="40" ry="9" fill="#e5e7eb"/><rect x="118" y="38" width="20" height="8" rx="4" fill="#9ca3af"/>
<text x="128" y="140" text-anchor="middle" font-family="Arial" font-size="20" font-weight="900" fill="#fff" transform="rotate(-8 128 132)">{text}</text>{deko}
<rect x="92" y="50" width="10" height="148" fill="#fff" opacity=".28"/>''', lg('d', c1, c2, '1', '0'))

ICONS['ecola'] = dose('#ef4444', '#7f1d1d', 'eCola', '<path d="M86 170 q42 -22 84 0" stroke="#fff" stroke-width="5" fill="none"/>')
ICONS['energydrink'] = dose('#7c5cff', '#1e1b4b', 'VOLT', '<path d="M136 72 l-26 40 h18 l-10 34 l30 -46 h-18z" fill="#22d3ee"/>').replace('y="140"', 'y="176"')

def karton(c1, c2, text, deko):
    return svg(f'''<path d="M84 64 l22 -28 h44 l22 28z" fill="{c2}"/><rect x="138" y="22" width="18" height="18" rx="3" fill="#f8fafc"/>
<rect x="84" y="64" width="88" height="146" rx="6" fill="url(#k)"/>{deko}
<text x="128" y="188" text-anchor="middle" font-family="Arial" font-size="15" font-weight="900" fill="#fff">{text}</text>
<rect x="84" y="64" width="22" height="146" fill="#fff" opacity=".18"/>''', lg('k', c1, c2, '1', '0'))

ICONS['orangensaft'] = karton('#fb923c', '#c2410c', 'O-SAFT', '<circle cx="128" cy="122" r="28" fill="#fdba74"/><circle cx="128" cy="122" r="22" fill="#f97316"/>'
    + ''.join(f'<path d="M128 122 L{128+20*__import__("math").cos(i*0.785)} {122+20*__import__("math").sin(i*0.785)}" stroke="#fed7aa" stroke-width="2"/>' for i in range(8)) + '<path d="M128 94 q10 -12 22 -6 q-8 10 -22 6z" fill="#22c55e"/>')
ICONS['grapejuice'] = karton('#8b5cf6', '#4c1d95', 'TRAUBE', ''.join(f'<circle cx="{110+(i%3)*14 + (i//3)*7}" cy="{108+(i//3)*13}" r="8" fill="#c4b5fd"/>' for i in range(8)) + '<path d="M128 98 q6 -14 18 -10" stroke="#22c55e" stroke-width="4" fill="none"/>')

ICONS['coffee'] = svg('''<path d="M70 70 h116 l-14 140 a10 10 0 0 1 -10 9 h-68 a10 10 0 0 1 -10 -9z" fill="url(#c)"/>
<rect x="62" y="54" width="132" height="22" rx="8" fill="#f5f5f4"/><rect x="74" y="44" width="108" height="14" rx="6" fill="#e7e5e4"/>
<rect x="76" y="112" width="104" height="52" fill="#78350f"/><text x="128" y="145" text-anchor="middle" font-family="Arial" font-size="15" font-weight="800" fill="#fef3c7">KAFFEE</text>
<path d="M112 34 q-8 -12 2 -22 M136 34 q-8 -12 2 -22" stroke="#e5e7eb" stroke-width="4" fill="none" stroke-linecap="round" opacity=".7"/>''', lg('c', '#fafaf9', '#d6d3d1', '1', '0'))

ICONS['brezel'] = svg('''<path d="M128 150 C 60 210, 20 120, 70 80 C 110 50, 140 110, 128 150 C 116 110, 146 50, 186 80 C 236 120, 196 210, 128 150 M 82 170 L 174 170"
fill="none" stroke="url(#b)" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"/>
''' + ''.join(f'<circle cx="{x}" cy="{y}" r="3" fill="#fff"/>' for x, y in [(70, 92), (96, 76), (160, 76), (190, 98), (100, 168), (150, 168), (128, 140), (60, 130), (198, 130)]),
    lg('b', '#b45309', '#78350f', '1', '1'))

ICONS['kaesetoast'] = svg('''<path d="M40 190 l88 -150 l88 150z" fill="#d97706"/><path d="M52 180 l76 -128 l76 128z" fill="url(#t)"/>
<path d="M58 172 l70 -110 l70 110 l-10 18 q-8 -12 -14 0 q-10 -14 -18 2 q-12 -12 -20 2 q-12 -12 -20 0 q-14 -10 -20 2 q-8 -8 -18 -6z" fill="url(#k)"/>
<circle cx="112" cy="128" r="7" fill="#d97706" opacity=".5"/><circle cx="146" cy="150" r="6" fill="#d97706" opacity=".5"/>''',
    lg('t', '#fde68a', '#f59e0b') + lg('k', '#fde047', '#facc15'))

ICONS['hotdog'] = svg('''<g transform="rotate(-18 128 128)"><rect x="30" y="112" width="196" height="56" rx="28" fill="url(#b)"/>
<rect x="22" y="104" width="212" height="34" rx="17" fill="url(#w)"/>
<path d="M44 114 q16 -10 30 0 t30 0 t30 0 t30 0 t30 0 t22 0" stroke="#facc15" stroke-width="7" fill="none" stroke-linecap="round"/>
<rect x="30" y="128" width="196" height="40" rx="20" fill="url(#b)"/></g>''',
    lg('b', '#fcd34d', '#d97706') + lg('w', '#ef4444', '#991b1b'))

ICONS['doener'] = svg('''<path d="M62 40 l132 0 l-60 176z" fill="url(#p)"/>
<path d="M76 54 h104 l-14 42 h-76z" fill="#16a34a"/><path d="M84 70 h88" stroke="#ef4444" stroke-width="10" stroke-linecap="round"/>
<path d="M80 60 q48 30 96 0" stroke="#92400e" stroke-width="16" fill="none" stroke-linecap="round"/>
<path d="M84 46 h88" stroke="#fef3c7" stroke-width="8" stroke-linecap="round"/>
<path d="M62 40 l72 176" stroke="#e7cba0" stroke-width="5"/>''', lg('p', '#f5deb3', '#d4a76a', '1', '1'))

ICONS['pommes'] = svg(''.join(f'<rect x="{70+i*15}" y="{44+(i%3)*10}" width="13" height="100" rx="4" fill="url(#f)" transform="rotate({(i-4)*5} {76+i*15} 140)"/>' for i in range(9)) + '''
<path d="M56 112 h144 l-16 104 h-112z" fill="url(#box)"/><path d="M56 112 q72 30 144 0" fill="#b91c1c"/>
<text x="128" y="180" text-anchor="middle" font-family="Arial" font-size="18" font-weight="900" fill="#facc15">POMMES</text>''',
    lg('f', '#fde047', '#eab308') + lg('box', '#ef4444', '#991b1b'))

ICONS['schokoriegel'] = svg('''<g transform="rotate(-24 128 128)"><rect x="24" y="96" width="208" height="64" rx="10" fill="url(#w)"/>
<path d="M24 96 l14 32 l-14 32z M232 96 l-14 32 l14 32z" fill="#3b0764"/>
<rect x="150" y="96" width="82" height="64" fill="#5b2a0e"/>''' + ''.join(f'<rect x="{156+i*24}" y="102" width="20" height="24" rx="3" fill="#7c3f16"/><rect x="{156+i*24}" y="130" width="20" height="24" rx="3" fill="#7c3f16"/>' for i in range(3)) + '''
<text x="88" y="136" text-anchor="middle" font-family="Arial" font-size="20" font-weight="900" fill="#fff">CHOCO</text></g>''',
    lg('w', '#7c5cff', '#4c1d95'))

ICONS['sandwich'] = svg('''<path d="M36 176 l92 -120 l92 120z" fill="#d97706"/><path d="M44 172 l84 -108 l84 108z" fill="#fde68a"/>
<path d="M44 168 h168 l-6 12 h-156z" fill="#16a34a"/><path d="M48 158 h160 v8 h-160z" fill="#f87171"/><path d="M52 150 h152 v8 h-152z" fill="#facc15"/>
<path d="M36 196 l92 -120 l92 120z" fill="#d97706" opacity=".0"/><rect x="44" y="180" width="168" height="16" rx="6" fill="#d97706"/>''')

# ---------- Rucksäcke (ds_rucksack) ----------
def rucksack(a, b, s, liter):
    """s = Größe 0.75 … 1.0, Rucksack mit Fronttasche, Trägern und Literangabe"""
    w, h = 150 * s, 168 * s
    x, y = 128 - w / 2, 214 - h
    return svg(f'''
<path d="M{128 - w*0.22} {y+10} q0 -{26*s} {w*0.22} -{26*s} q{w*0.22} 0 {w*0.22} {26*s}" fill="none" stroke="#1f2937" stroke-width="{9*s}" stroke-linecap="round"/>
<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{38*s}" fill="url(#rk)"/>
<path d="M{x+6} {y+h*0.34} q{w/2-6} {-h*0.2} {w-12} 0" fill="none" stroke="#000" stroke-opacity=".25" stroke-width="{5*s}"/>
<rect x="{x+w*0.16}" y="{y+h*0.46}" width="{w*0.68}" height="{h*0.44}" rx="{20*s}" fill="url(#rt)"/>
<path d="M{x+w*0.22} {y+h*0.55} h{w*0.56}" stroke="#e5e7eb" stroke-width="{4*s}" stroke-linecap="round" stroke-dasharray="{6*s} {5*s}"/>
<rect x="{x+w*0.44}" y="{y+h*0.5}" width="{w*0.12}" height="{h*0.1}" rx="3" fill="#e5e7eb"/>
<rect x="{x}" y="{y}" width="{w}" height="{h*0.4}" rx="{38*s}" fill="url(#gloss)" opacity=".3"/>
<text x="128" y="{y+h*0.82}" text-anchor="middle" {FONT} font-size="{22*s}" font-weight="800" fill="#fff">{liter} L</text>''', lg('rk', a, b) + lg('rt', b, a))

ICONS['rucksack_klein'] = rucksack('#22d3ee', '#0e7490', 0.74, 20)
ICONS['rucksack_mittel'] = rucksack('#7c5cff', '#4c1d95', 0.87, 35)
ICONS['rucksack_gross'] = rucksack('#f97316', '#9a3412', 1.0, 65)

# ---------- Zutaten (ds_firmen) ----------
def sack(a, b, text, symbol=''):
    return svg(f"""<path d="M70 70 q58 -26 116 0 l14 120 q-72 26 -144 0z" fill="url(#sk)"/>
<path d="M78 66 q50 -18 100 0 l-6 -18 q-44 -14 -88 0z" fill="{b}"/>
<rect x="84" y="108" width="88" height="54" rx="8" fill="#fff" opacity=".85"/>
<text x="128" y="143" text-anchor="middle" {FONT} font-size="22" font-weight="800" fill="{b}">{text}</text>{symbol}
<path d="M70 70 q58 -26 116 0 l4 40 q-62 -20 -124 0z" fill="url(#gloss)" opacity=".25"/>""", lg('sk', a, b))

def flasche_gross(a, b, text):
    return svg(f"""<rect x="104" y="30" width="48" height="22" rx="6" fill="{b}"/>
<path d="M96 52 h64 v20 q24 12 24 40 v92 q0 14 -14 14 h-84 q-14 0 -14 -14 v-92 q0 -28 24 -40z" fill="url(#fl)"/>
<rect x="80" y="120" width="96" height="56" rx="8" fill="#fff" opacity=".85"/>
<text x="128" y="156" text-anchor="middle" {FONT} font-size="22" font-weight="800" fill="{b}">{text}</text>
<rect x="90" y="70" width="18" height="120" rx="9" fill="#fff" opacity=".25"/>""", lg('fl', a, b))

ICONS['broetchen'] = svg('<ellipse cx="128" cy="140" rx="86" ry="56" fill="url(#br)"/><path d="M70 130 q58 -40 116 0" stroke="#7c2d12" stroke-width="6" fill="none" opacity=".5"/>'
    '<ellipse cx="110" cy="112" rx="40" ry="16" fill="#fff" opacity=".18"/>', rg('br', '#fbbf24', '#b45309'))
ICONS['hackfleisch'] = svg('<rect x="40" y="96" width="176" height="96" rx="20" fill="#e5e7eb"/><ellipse cx="128" cy="140" rx="70" ry="34" fill="url(#hk)"/>'
    + ''.join(f'<circle cx="{88+i*16}" cy="{130+(i%3)*8}" r="4" fill="#fecaca" opacity=".7"/>' for i in range(6)), rg('hk', '#f87171', '#991b1b'))
ICONS['salat'] = svg('<circle cx="128" cy="140" r="74" fill="url(#sa)"/>' + ''.join(f'<path d="M128 140 q{40*__import__("math").cos(i)} {40*__import__("math").sin(i)} {70*__import__("math").cos(i)} {70*__import__("math").sin(i)}" stroke="#bbf7d0" stroke-width="5" fill="none"/>' for i in range(8)), rg('sa', '#86efac', '#15803d'))
ICONS['tomate'] = svg('<circle cx="128" cy="144" r="72" fill="url(#to)"/><path d="M100 80 l28 14 l28 -14 l-10 22 h-36z" fill="#16a34a"/><ellipse cx="102" cy="118" rx="18" ry="10" fill="#fff" opacity=".35"/>', rg('to', '#f87171', '#b91c1c'))
ICONS['kaese'] = svg('<path d="M40 170 l176 -60 v70 l-176 20z" fill="url(#ka)"/><path d="M40 170 l176 -60 l-40 -30 l-136 70z" fill="#fde68a"/>'
    '<circle cx="110" cy="166" r="10" fill="#d97706" opacity=".5"/><circle cx="170" cy="152" r="7" fill="#d97706" opacity=".5"/>', lg('ka', '#fcd34d', '#d97706'))
ICONS['kartoffeln'] = svg('<ellipse cx="96" cy="150" rx="54" ry="40" fill="url(#ko)"/><ellipse cx="160" cy="136" rx="50" ry="38" fill="url(#ko)"/>'
    '<circle cx="84" cy="140" r="3" fill="#78350f"/><circle cx="170" cy="128" r="3" fill="#78350f"/><circle cx="150" cy="150" r="3" fill="#78350f"/>', rg('ko', '#e7c48a', '#a16207'))
ICONS['frittieroel'] = flasche_gross('#fde047', '#a16207', 'ÖL')
ICONS['wuerstchen'] = svg('<g transform="rotate(-20 128 128)"><rect x="40" y="100" width="176" height="40" rx="20" fill="url(#wu)"/><rect x="40" y="140" width="176" height="40" rx="20" fill="url(#wu)"/></g>', lg('wu', '#f59e0b', '#b45309'))
ICONS['kaffeebohnen'] = sack('#a16207', '#451a03', 'KAFFEE', ''.join(f'<ellipse cx="{100+i*28}" cy="190" rx="12" ry="8" fill="#451a03"/>' for i in range(3)))
ICONS['milch'] = svg('<path d="M86 60 h84 l14 24 v120 h-112 v-120z" fill="#f8fafc"/><path d="M86 60 l42 -20 l42 20z" fill="#cbd5e1"/>'
    '<rect x="72" y="120" width="112" height="44" fill="#38bdf8"/><text x="128" y="150" text-anchor="middle" ' + FONT + ' font-size="20" font-weight="800" fill="#fff">MILCH</text>')
ICONS['mehl'] = sack('#f5f5f4', '#78716c', 'MEHL')
ICONS['zucker'] = sack('#e0f2fe', '#0369a1', 'ZUCKER')
ICONS['hopfen'] = svg('<path d="M128 40 v30" stroke="#166534" stroke-width="6"/>' + ''.join(f'<ellipse cx="128" cy="{86+i*24}" rx="{46-i*6}" ry="18" fill="url(#ho)"/>' for i in range(5)), lg('ho', '#a3e635', '#15803d'))
ICONS['malz'] = sack('#fde68a', '#92400e', 'MALZ')
ICONS['trauben'] = svg('<path d="M128 40 q10 20 0 34" stroke="#166534" stroke-width="6" fill="none"/><path d="M134 50 q30 -14 46 6 q-26 10 -46 -6z" fill="#22c55e"/>'
    + ''.join(f'<circle cx="{96+c*22+r*11}" cy="{92+r*24}" r="14" fill="url(#tr)"/>' for r in range(5) for c in range(4-r)), rg('tr', '#c084fc', '#6b21a8'))
ICONS['bierfass'] = svg('<path d="M62 56 q66 -16 132 0 q14 72 0 144 q-66 16 -132 0 q-14 -72 0 -144z" fill="url(#bf)"/>'
    '<path d="M54 92 q74 -12 148 0 M50 128 q78 -10 156 0 M54 164 q74 12 148 0" stroke="#78350f" stroke-width="10" fill="none"/>'
    '<rect x="112" y="40" width="32" height="16" rx="4" fill="#9ca3af"/>', lg('bf', '#d6a76c', '#92400e', '1', '0'))

# ---------- Handy (ds_handy) ----------
ICONS['phone'] = svg('''<g transform="rotate(-10 128 128)">
<rect x="70" y="22" width="116" height="214" rx="26" fill="url(#rahmen)"/>
<rect x="76" y="28" width="104" height="202" rx="21" fill="#0b0b10"/>
<rect x="80" y="32" width="96" height="194" rx="18" fill="url(#disp)"/>
<rect x="110" y="40" width="36" height="10" rx="5" fill="#000"/>
<text x="128" y="96" text-anchor="middle" ''' + FONT + ''' font-size="30" font-weight="600" fill="#fff">21:07</text>
<rect x="92" y="176" width="16" height="16" rx="4" fill="#30d158"/><rect x="113" y="176" width="16" height="16" rx="4" fill="#30d158"/><rect x="134" y="176" width="16" height="16" rx="4" fill="#d1d5db"/><rect x="155" y="176" width="16" height="16" rx="4" fill="#8e8e93"/>
<rect x="104" y="214" width="48" height="4" rx="2" fill="#fff" opacity=".8"/>
<rect x="80" y="32" width="96" height="70" rx="18" fill="url(#gloss)" opacity=".35"/>
</g>''', lg('rahmen', '#c9c6bf', '#7d7a74', '1', '1') + '<radialGradient id="disp" cx=".2" cy=".1" r="1.1"><stop offset="0" stop-color="#7c5cff"/><stop offset=".55" stop-color="#1b1640"/><stop offset=".8" stop-color="#22d3ee"/><stop offset="1" stop-color="#ff5c8a"/></radialGradient>')

ICONS['simkarte'] = svg('''<g transform="rotate(-12 128 128)">
<path d="M70 40 h86 l30 30 v136 a10 10 0 0 1 -10 10 h-106 a10 10 0 0 1 -10 -10 v-156 a10 10 0 0 1 10 -10z" fill="url(#simk)"/>
<rect x="88" y="104" width="80" height="64" rx="10" fill="url(#chip)"/>
<path d="M88 126 h80 M88 146 h80 M114 104 v64 M142 104 v64" stroke="#8a6a1f" stroke-width="3"/>
<text x="128" y="200" text-anchor="middle" ''' + FONT + ''' font-size="17" font-weight="800" fill="#fff">LS MOBILE</text>
<path d="M70 40 h86 l30 30 v20 h-126 v-40 a10 10 0 0 1 10 -10z" fill="url(#gloss)" opacity=".5"/>
</g>''', lg('simk', '#7c5cff', '#22d3ee', '1', '1') + lg('chip', '#ffe9a3', '#c9a13c', '1', '1'))

ICONS['ladekabel'] = svg('''
<path d="M88 70 C 30 120, 60 200, 128 170 S 220 120, 176 200" stroke="#f1f5f9" stroke-width="11" fill="none" stroke-linecap="round"/>
<g transform="rotate(-25 92 60)"><rect x="70" y="30" width="40" height="52" rx="8" fill="url(#st)"/><rect x="80" y="14" width="20" height="18" rx="3" fill="#9ca3af"/></g>
<g transform="rotate(20 176 204)"><rect x="160" y="190" width="32" height="44" rx="8" fill="url(#st)"/><rect x="168" y="232" width="16" height="12" rx="3" fill="#9ca3af"/></g>''', lg('st', '#ffffff', '#cbd5e1'))

ICONS['powerbank'] = svg('''<g transform="rotate(-8 128 128)">
<rect x="56" y="54" width="144" height="160" rx="24" fill="url(#pb)"/>
<rect x="56" y="54" width="144" height="60" rx="24" fill="url(#gloss)" opacity=".35"/>
<path d="M136 94 l-30 46 h22 l-8 40 l32 -50 h-22z" fill="#fff"/>
<circle cx="100" cy="196" r="5" fill="#22d3ee"/><circle cx="116" cy="196" r="5" fill="#22d3ee"/><circle cx="132" cy="196" r="5" fill="#22d3ee"/><circle cx="148" cy="196" r="5" fill="#22d3ee" opacity=".3"/>
<rect x="110" y="44" width="36" height="12" rx="4" fill="#1f2937"/>
</g>''', lg('pb', '#3b3b46', '#111118', '1', '1'))

# ---------- Kochen (ds_alltag) ----------
def teller(inhalt, defs=''):
    return svg('<ellipse cx="128" cy="150" rx="104" ry="58" fill="url(#tl)"/><ellipse cx="128" cy="146" rx="78" ry="40" fill="#e2e8f0"/>'
        '<ellipse cx="128" cy="146" rx="78" ry="40" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="2"/>' + inhalt
        + '<path d="M40 136 q88 -56 176 0" stroke="#fff" stroke-opacity=".35" stroke-width="4" fill="none"/>',
        lg('tl', '#ffffff', '#94a3b8') + defs)

def packung(a, b, text, fenster=''):
    return svg(f"""<g transform="rotate(-6 128 128)"><rect x="58" y="44" width="140" height="170" rx="14" fill="url(#pk)"/>
<rect x="74" y="70" width="108" height="34" rx="8" fill="#fff" opacity=".9"/>
<text x="128" y="94" text-anchor="middle" {FONT} font-size="20" font-weight="800" fill="{b}">{text}</text>{fenster}
<rect x="58" y="44" width="140" height="56" rx="14" fill="url(#gloss)" opacity=".3"/></g>""", lg('pk', a, b))

ICONS['ei'] = svg('<ellipse cx="128" cy="140" rx="56" ry="74" fill="url(#ei)"/><ellipse cx="108" cy="104" rx="16" ry="24" fill="#fff" opacity=".5"/>', rg('ei', '#fff7ed', '#d6a77a'))
ICONS['nudeln'] = packung('#fde68a', '#b45309', 'SPAGHETTI', ''.join(f'<rect x="{86+i*10}" y="118" width="4" height="80" rx="2" fill="#f59e0b"/>' for i in range(9)))
ICONS['reis'] = packung('#e0f2fe', '#0f766e', 'REIS', ''.join(f'<ellipse cx="{90+(i%6)*15}" cy="{130+(i//6)*18}" rx="5" ry="3" fill="#f8fafc" stroke="#94a3b8"/>' for i in range(24)))
ICONS['haehnchen'] = svg('<rect x="40" y="100" width="176" height="92" rx="20" fill="#e5e7eb"/><path d="M70 150 q20 -46 90 -36 q36 8 30 36 q-6 30 -60 30 q-56 0 -60 -30z" fill="url(#hh)"/>'
    '<ellipse cx="120" cy="134" rx="34" ry="10" fill="#fff" opacity=".35"/>', rg('hh', '#fecdd3', '#e88f8f'))
ICONS['zwiebel'] = svg('<path d="M128 46 q-10 20 -6 34 q-62 18 -62 72 q0 56 68 58 q68 -2 68 -58 q0 -54 -62 -72 q4 -14 -6 -34z" fill="url(#zw)"/>'
    '<path d="M128 84 q-36 40 0 124 M128 84 q36 40 0 124" stroke="#92400e" stroke-opacity=".45" stroke-width="3" fill="none"/>', rg('zw', '#fcd9a8', '#b45309'))
ICONS['paprika'] = svg('<path d="M128 70 q-70 -10 -70 60 q0 70 40 78 q20 4 30 -10 q10 14 30 10 q40 -8 40 -78 q0 -70 -70 -60z" fill="url(#pa)"/>'
    '<path d="M128 70 q0 -20 18 -30" stroke="#15803d" stroke-width="10" stroke-linecap="round" fill="none"/><ellipse cx="96" cy="112" rx="12" ry="24" fill="#fff" opacity=".35"/>', rg('pa', '#f87171', '#991b1b'))
ICONS['speck'] = svg('<g transform="rotate(-12 128 128)">' + ''.join(f'<path d="M40 {92+i*34} q44 -16 88 0 t88 0 v22 q-44 -16 -88 0 t-88 0z" fill="url(#sp)"/><path d="M40 {100+i*34} q44 -16 88 0 t88 0" stroke="#fde2e4" stroke-width="5" fill="none"/>' for i in range(3)) + '</g>',
    lg('sp', '#f87171', '#b91c1c'))
ICONS['butter'] = svg('<path d="M48 150 l80 -40 l80 40 l-80 40z" fill="#fef3c7"/><path d="M48 150 v28 l80 40 v-28z" fill="url(#bu1)"/><path d="M208 150 v28 l-80 40 v-28z" fill="url(#bu2)"/>'
    '<text x="128" y="158" text-anchor="middle" ' + FONT + ' font-size="20" font-weight="800" fill="#b45309">BUTTER</text>', lg('bu1', '#fde68a', '#f59e0b') + lg('bu2', '#fcd34d', '#d97706'))
ICONS['steak'] = svg('<rect x="40" y="100" width="176" height="92" rx="20" fill="#e5e7eb"/><path d="M66 146 q10 -42 78 -38 q52 4 46 40 q-6 34 -64 32 q-66 -2 -60 -34z" fill="url(#st)"/>'
    '<path d="M86 140 q40 -20 84 4" stroke="#fde2e4" stroke-width="7" fill="none"/>', rg('st', '#f87171', '#7f1d1d'))

ICONS['ruehrei'] = teller('<path d="M74 146 q14 -30 44 -22 q20 -16 42 0 q30 -4 30 22 q-4 22 -58 22 q-52 0 -58 -22z" fill="url(#re)"/>'
    + ''.join(f'<circle cx="{90+i*18}" cy="{140+(i%2)*8}" r="3" fill="#15803d"/>' for i in range(5)), rg('re', '#fef08a', '#eab308'))
ICONS['pfannkuchen'] = teller(''.join(f'<ellipse cx="128" cy="{150-i*9}" rx="62" ry="20" fill="url(#pf)" stroke="#b45309" stroke-opacity=".4"/>' for i in range(4))
    + '<path d="M90 118 q38 18 76 0 q-6 20 -38 22 q-32 -2 -38 -22z" fill="#7c2d12" opacity=".8"/>', lg('pf', '#fde68a', '#d97706'))
ICONS['spaghetti_bolognese'] = teller(''.join(f'<path d="M70 {146+i*3} q30 {-22+i*4} 58 0 t58 0" stroke="#fcd34d" stroke-width="5" fill="none"/>' for i in range(6))
    + '<ellipse cx="128" cy="136" rx="36" ry="16" fill="url(#bo)"/>' + ''.join(f'<circle cx="{112+i*12}" cy="{132+(i%2)*6}" r="4" fill="#7f1d1d"/>' for i in range(3)), rg('bo', '#ef4444', '#7f1d1d'))
ICONS['bratkartoffeln'] = teller(''.join(f'<ellipse cx="{82+(i%5)*23}" cy="{132+(i//5)*16}" rx="15" ry="10" fill="url(#bk)" stroke="#92400e" stroke-opacity=".5"/>' for i in range(10))
    + ''.join(f'<rect x="{94+i*26}" y="{140-(i%2)*10}" width="12" height="6" rx="2" fill="#b91c1c"/>' for i in range(3)), rg('bk', '#fde68a', '#c2410c'))
ICONS['haehnchen_reis'] = teller('<ellipse cx="104" cy="148" rx="40" ry="20" fill="#f8fafc" stroke="#cbd5e1"/>'
    '<path d="M126 140 q10 -30 50 -22 q22 8 14 28 q-10 18 -40 16 q-28 -2 -24 -22z" fill="url(#hr)"/>'
    '<rect x="96" y="128" width="10" height="6" rx="2" fill="#ef4444"/><rect x="112" y="150" width="10" height="6" rx="2" fill="#22c55e"/>', rg('hr', '#fbbf24', '#b45309'))
ICONS['steak_gegrillt'] = teller('<path d="M74 146 q8 -34 66 -32 q44 2 40 32 q-4 26 -54 26 q-56 0 -52 -26z" fill="url(#sg)"/>'
    + ''.join(f'<path d="M{92+i*20} 124 l-18 40" stroke="#1c0a00" stroke-width="5" stroke-linecap="round" opacity=".7"/>' for i in range(4))
    + '<ellipse cx="176" cy="150" rx="18" ry="12" fill="#fde68a"/>', rg('sg', '#b45309', '#451a03'))
ICONS['verkohltes_essen'] = teller('<path d="M80 148 q10 -30 50 -26 q40 -6 50 22 q0 22 -50 24 q-50 -2 -50 -20z" fill="url(#vk)"/>'
    '<path d="M110 110 q-10 -20 6 -36 M140 108 q10 -22 -4 -40" stroke="#6b7280" stroke-width="7" stroke-linecap="round" fill="none" opacity=".6"/>', rg('vk', '#44403c', '#0c0a09'))

# ---------- Kriminalität (ds_krimi) ----------
ICONS['black_money'] = svg('<g transform="rotate(-10 128 128)">' + ''.join(f'<rect x="{46+i*6}" y="{78-i*8}" width="164" height="92" rx="10" fill="url(#bm)" stroke="#14532d" stroke-width="2"/>' for i in range(3))
    + '<circle cx="140" cy="108" r="22" fill="none" stroke="#14532d" stroke-width="4" opacity=".6"/><text x="140" y="117" text-anchor="middle" ' + FONT + ' font-size="26" font-weight="800" fill="#14532d" opacity=".7">$</text>'
    + '<rect x="58" y="62" width="164" height="92" rx="10" fill="#ef4444" opacity=".18"/><path d="M80 70 l40 80 M150 64 l30 60" stroke="#991b1b" stroke-width="5" opacity=".55"/></g>', lg('bm', '#86efac', '#16a34a'))
ICONS['cannabis_samen'] = svg('<path d="M74 70 h108 l-12 140 h-84z" fill="url(#ts)" opacity=".9"/><rect x="70" y="56" width="116" height="20" rx="6" fill="#16a34a"/>'
    + ''.join(f'<ellipse cx="{96+(i%4)*22}" cy="{120+(i//4)*26}" rx="8" ry="5" fill="#78350f"/>' for i in range(12)), lg('ts', '#f0fdf4', '#bbf7d0'))
def blatt(cx, cy, s, rot):
    return f'<g transform="translate({cx} {cy}) rotate({rot}) scale({s})">' + ''.join(f'<path d="M0 0 q-10 -40 0 -80 q10 40 0 80z" fill="url(#bl)" transform="rotate({a})"/>' for a in (-70, -35, 0, 35, 70)) + '</g>'
ICONS['cannabis_knospe'] = svg(blatt(128, 170, 1.3, 0) + '<ellipse cx="128" cy="170" rx="30" ry="20" fill="#65a30d"/>' + ''.join(f'<circle cx="{110+i*9}" cy="{165+(i%2)*6}" r="4" fill="#facc15" opacity=".7"/>' for i in range(5)), lg('bl', '#4ade80', '#15803d'))
ICONS['tuetchen'] = svg('<rect x="70" y="60" width="116" height="150" rx="8" fill="#e0f2fe" opacity=".75" stroke="#93c5fd" stroke-width="3"/><rect x="70" y="60" width="116" height="16" fill="#ef4444" opacity=".8"/>'
    '<rect x="84" y="90" width="30" height="110" rx="6" fill="#fff" opacity=".35"/>')
ICONS['gras_tuete'] = svg('<rect x="70" y="60" width="116" height="150" rx="8" fill="#e0f2fe" opacity=".7" stroke="#93c5fd" stroke-width="3"/><rect x="70" y="60" width="116" height="16" fill="#22c55e" opacity=".85"/>'
    + ''.join(f'<ellipse cx="{98+(i%3)*30}" cy="{140+(i//3)*28}" rx="16" ry="12" fill="url(#gt)"/>' for i in range(6)), rg('gt', '#a3e635', '#3f6212'))
ICONS['koks_tuete'] = svg('<rect x="70" y="60" width="116" height="150" rx="8" fill="#e0f2fe" opacity=".7" stroke="#93c5fd" stroke-width="3"/><rect x="70" y="60" width="116" height="16" fill="#3b82f6" opacity=".85"/>'
    '<path d="M80 200 q48 -70 96 0z" fill="#f8fafc"/><path d="M96 196 q32 -40 64 0" fill="#e2e8f0"/>')
ICONS['koks_ziegel'] = svg('<path d="M40 150 l88 -44 l88 44 l-88 44z" fill="#f1f5f9"/><path d="M40 150 v26 l88 44 v-26z" fill="url(#kz1)"/><path d="M216 150 v26 l-88 44 v-26z" fill="url(#kz2)"/>'
    '<path d="M70 150 l58 -29 l58 29" stroke="#a16207" stroke-width="6" fill="none" opacity=".6"/><text x="128" y="160" text-anchor="middle" ' + FONT + ' font-size="20" font-weight="800" fill="#475569">1 KG</text>',
    lg('kz1', '#e2e8f0', '#94a3b8') + lg('kz2', '#cbd5e1', '#64748b'))
ICONS['backpulver'] = svg(f"""<rect x="72" y="50" width="112" height="160" rx="10" fill="url(#bp)"/><rect x="72" y="50" width="112" height="40" rx="10" fill="#fff" opacity=".85"/>
<text x="128" y="78" text-anchor="middle" {FONT} font-size="14" font-weight="800" fill="#c2410c">BACKPULVER</text><circle cx="128" cy="150" r="30" fill="#fff" opacity=".8"/>""", lg('bp', '#fb923c', '#c2410c'))
ICONS['feinwaage'] = svg(f"""<rect x="48" y="96" width="160" height="100" rx="16" fill="url(#fw)"/><rect x="64" y="110" width="128" height="40" rx="6" fill="#0b1020"/>
<text x="180" y="140" text-anchor="end" font-family="monospace" font-size="26" font-weight="700" fill="#22d3ee">0.00g</text><circle cx="88" cy="174" r="8" fill="#ef4444"/><circle cx="116" cy="174" r="8" fill="#9ca3af"/>
<rect x="60" y="80" width="136" height="20" rx="6" fill="#e5e7eb"/>""", lg('fw', '#4b5563', '#1f2937'))
ICONS['duenger'] = flasche_gross('#86efac', '#166534', 'DÜNGER')
ICONS['bohrer'] = svg('<rect x="70" y="80" width="110" height="56" rx="16" fill="url(#bo1)"/><rect x="180" y="96" width="44" height="22" rx="4" fill="#9ca3af"/><path d="M224 104 h20 M224 110 h20" stroke="#6b7280" stroke-width="4"/>'
    '<path d="M96 136 l-14 70 h44 l10 -70z" fill="url(#bo1)"/><rect x="74" y="196" width="60" height="22" rx="6" fill="#1f2937"/><circle cx="104" cy="108" r="10" fill="#1f2937" opacity=".4"/>', lg('bo1', '#facc15', '#ca8a04'))
ICONS['hackgeraet'] = svg('<g transform="rotate(-6 128 128)"><rect x="46" y="62" width="164" height="104" rx="10" fill="#111827" stroke="#374151" stroke-width="4"/><rect x="56" y="72" width="144" height="84" rx="4" fill="#020617"/>'
    + ''.join(f'<rect x="{64+(i%5)*26}" y="{82+(i//5)*14}" width="{8+(i*7)%14}" height="6" rx="2" fill="#22c55e" opacity="{0.4+(i%3)*0.25}"/>' for i in range(25))
    + '<path d="M30 172 h196 l-14 22 h-168z" fill="#374151"/></g>')
# [ds_gangs] Graffiti
ICONS['spraydose'] = svg('''<g transform="rotate(12 128 128)">
<rect x="92" y="76" width="72" height="140" rx="14" fill="url(#sd1)"/>
<rect x="92" y="112" width="72" height="56" fill="url(#sd2)"/>
<path d="M100 76 q28 -26 56 0z" fill="#9ca3af"/><rect x="118" y="38" width="20" height="26" rx="5" fill="#e5e7eb"/><rect x="138" y="44" width="10" height="8" rx="2" fill="#6b7280"/>
<rect x="100" y="84" width="10" height="120" rx="5" fill="url(#gloss)" opacity=".7"/>
</g>
<circle cx="196" cy="58" r="6" fill="#e84fa6" opacity=".8"/><circle cx="212" cy="74" r="4" fill="#e84fa6" opacity=".6"/><circle cx="204" cy="40" r="3.5" fill="#e84fa6" opacity=".55"/><circle cx="222" cy="52" r="3" fill="#e84fa6" opacity=".45"/>''',
    lg('sd1', '#d1d5db', '#6b7280', '1', '0') + lg('sd2', '#f472b6', '#9d174d', '1', '0'))
ICONS['graffiti_entferner'] = svg('''<rect x="80" y="92" width="96" height="126" rx="18" fill="url(#ge1)"/>
<path d="M104 92 v-22 h40 l26 -14 v14 l-14 8 v14z" fill="#1f2937"/><rect x="112" y="48" width="20" height="24" rx="4" fill="#374151"/>
<rect x="92" y="126" width="72" height="54" rx="8" fill="#fff" opacity=".92"/>
<text x="128" y="152" text-anchor="middle" ''' + FONT + ''' font-size="15" font-weight="800" fill="#0f766e">GRAFFITI</text>
<text x="128" y="170" text-anchor="middle" ''' + FONT + ''' font-size="12" font-weight="700" fill="#334155">ENTFERNER</text>
<rect x="88" y="100" width="10" height="110" rx="5" fill="url(#gloss)" opacity=".6"/>''',
    lg('ge1', '#2dd4bf', '#0f766e', '1', '0'))

# [ds_krimi] Juwelierraub (Qbox-Items mit eigenem Icon)
ICONS['diamond'] = svg('''<g transform="translate(128 132)">
<path d="M-62 -26 L-34 -58 H34 L62 -26 L0 62 Z" fill="url(#dm1)" stroke="#e0f2fe" stroke-width="3" stroke-linejoin="round"/>
<path d="M-62 -26 H62 M-34 -58 L-16 -26 L0 -58 L16 -26 L34 -58 M-16 -26 L0 62 L16 -26" fill="none" stroke="#e0f2fe" stroke-opacity=".75" stroke-width="2.5" stroke-linejoin="round"/>
<path d="M-34 -58 L-16 -26 L-62 -26 Z" fill="#fff" opacity=".35"/>
</g><circle cx="196" cy="60" r="5" fill="#fff"/><path d="M196 48 v24 M184 60 h24" stroke="#fff" stroke-width="2.5" stroke-linecap="round"/>''',
    lg('dm1', '#bae6fd', '#38bdf8', '1', '1'))
ICONS['diamond_ring'] = svg('''<ellipse cx="128" cy="150" rx="62" ry="54" fill="none" stroke="url(#rg1)" stroke-width="16"/>
<ellipse cx="128" cy="150" rx="62" ry="54" fill="none" stroke="#fff7d6" stroke-opacity=".5" stroke-width="3" transform="translate(-3 -4)"/>
<path d="M104 96 L114 80 H142 L152 96 L128 120 Z" fill="url(#rg2)" stroke="#e0f2fe" stroke-width="2.5" stroke-linejoin="round"/>
<path d="M104 96 H152 M114 80 L122 96 L128 80 L134 96 L142 80" fill="none" stroke="#e0f2fe" stroke-width="1.8"/>''',
    lg('rg1', '#fde68a', '#b45309', '1', '1') + lg('rg2', '#e0f2fe', '#38bdf8', '1', '1'))
def _kette():
    teile = []
    for i in range(13):
        x = 56 + i * 12
        y = 62 + (36 - (i - 6) ** 2) * 3.2
        w = -(i - 6) * 11
        teile.append(f'<ellipse cx="{x}" cy="{y:.0f}" rx="9" ry="6" transform="rotate({w} {x} {y:.0f})" fill="none" stroke="url(#gc1)" stroke-width="5"/>')
    return ''.join(teile)
ICONS['goldchain'] = svg(_kette() + '<path d="M128 184 v8" stroke="url(#gc1)" stroke-width="4"/><circle cx="128" cy="204" r="14" fill="url(#gc1)"/><circle cx="124" cy="200" r="4.5" fill="#fff7d6" opacity=".7"/>',
    lg('gc1', '#fde68a', '#b45309', '1', '1'))
ICONS['rolex'] = svg('''<rect x="104" y="30" width="48" height="66" rx="10" fill="url(#rx1)"/><rect x="104" y="160" width="48" height="66" rx="10" fill="url(#rx1)"/>
<path d="M112 44 h32 M112 58 h32 M112 72 h32 M112 174 h32 M112 188 h32 M112 202 h32" stroke="#92400e" stroke-opacity=".45" stroke-width="3"/>
<circle cx="128" cy="128" r="50" fill="url(#rx1)"/><circle cx="128" cy="128" r="40" fill="#0f172a"/>
<circle cx="128" cy="128" r="40" fill="none" stroke="#fde68a" stroke-width="2" stroke-dasharray="2 8.5"/>
<path d="M128 128 V100 M128 128 L146 138" stroke="#fde68a" stroke-width="4" stroke-linecap="round"/><circle cx="128" cy="128" r="4" fill="#fde68a"/>
<rect x="176" y="122" width="10" height="12" rx="3" fill="#b45309"/>''',
    lg('rx1', '#fde68a', '#b45309', '1', '1'))

def main():
    os.makedirs(OUT, exist_ok=True)
    for name, data in ICONS.items():
        with open(os.path.join(OUT, name + '.svg'), 'w', encoding='utf-8') as f:
            f.write(data)
    print(f'{len(ICONS)} Icons geschrieben nach {OUT}')

if __name__ == '__main__':
    main()
