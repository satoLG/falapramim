"""Partes desenhadas à mão (traço de pincel de sketch.py) que o ícone e os
balãozinhos em Rive usam. Gera tool/icone/parts.json.

O balãozinho fica em "unidades do balão" (o mesmo desenho de
tool/mascote/body.svg); a mão e a linha, em coordenadas do ícone de 1024.
Rode da raiz: python tool/icone/hand_sketch.py && python tool/icone/parts.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from sketch import brush  # noqa: E402

BODY = ('M -72 -75 C -72 -108 -40 -130 0 -130 C 40 -130 72 -108 72 -75 '
        'C 72 -42 40 -20 0 -20 C -12 -20 -24 -22 -34 -26 L -58 -6 L -47 -35 '
        'C -62 -45 -72 -59 -72 -75 Z')
SMILE = 'M -12 11 C -6 19 6 19 12 11'
NOTE = 'M 2 0 L 2 -22 C 6 -18 10 -17 11 -12'

hand = json.load(open('tool/icone/hand.json'))
lx0, ly0, lx1, ly1 = hand['line']
cx = (lx0 + lx1) / 2
json.dump({
    'handFills': hand['fills'],
    'handInk': hand['ink'],
    'line': brush(f'M{cx} {ly0 + 6} C{cx - 3} {ly0 + 150} {cx + 4} {ly1 - 170} {cx} {ly1 - 6}',
                  26, seed=41, wobble=3, taper=0.12),
    'bodyFill': BODY,
    'bodyInk': brush(BODY, 8.5, seed=11, wobble=1.2, step=2.5),
    'smile': brush(SMILE, 6, seed=21, wobble=0.6, taper=0.3, step=1.2),
    'note': brush(NOTE, 5, seed=31, wobble=0.4, taper=0.25, step=1.2),
}, open('tool/icone/parts.json', 'w'))
print('ok')

# SVGs que o importador do Rive lê (mesmo viewBox dos originais, porque o
# build do balãozinho compensa pela origem do viewBox).
P = json.load(open('tool/icone/parts.json'))
INK = '#1F1F1F'


def svg(path, view, body):
    open(path, 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}">{body}</svg>\n')


svg('tool/mascote/body.svg', '-80 -140 160 145',
    f'<path d="{BODY}" fill="#F7F6F2"/><path d="{P["bodyInk"]}" fill="{INK}"/>')
svg('tool/mascote/smile.svg', '-20 -10 40 20',
    f'<path d="{brush("M -12 -3 C -6 5 6 5 12 -3", 6, seed=21, wobble=0.6, taper=0.3, step=1.2)}" fill="{INK}"/>')
svg('tool/mascote/note.svg', '-12 -24 24 30',
    f'<path d="{P["note"]}" fill="{INK}"/>'
    f'<ellipse cx="-3" cy="1" rx="6.5" ry="5" transform="rotate(-20 -3 1)" fill="{INK}"/>')
svg('tool/icone/hand.svg', '0 0 1024 1024',
    ''.join(f'<path d="{x}" fill="#ffffff"/>' for x in P['handFills'])
    + ''.join(f'<path d="{x}" fill="{INK}"/>' for x in P['handInk']))
svg('tool/icone/line.svg', '0 0 1024 1024', f'<path d="{P["line"]}" fill="{INK}"/>')
print('svgs ok')
