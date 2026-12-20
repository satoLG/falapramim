"""Mão do ícone: indicador esticado apertando a linha, polegar por cima e
os outros dedos dobrados. Base: ícone "hand-finger-right" do Tabler Icons
(MIT, https://tabler.io/icons), com preenchimento, traço na espessura do
balãozinho e os risquinhos do toque.

Gera tool/icone/hand.json com os caminhos já em coordenadas 0..1024, só
com retas e curvas cúbicas (o importador do Rive não lê arcos).
"""
import json

from svgelements import Arc, Close, CubicBezier, Line, Matrix, Move, Path, QuadraticBezier

K = 18.0          # escala do desenho de 24 unidades
TX, TY = 80, 329  # ponta do dedo encostando na linha (x = 487)
STROKE = 1.15     # em unidades do desenho: ~21 px no ícone de 1024

# Silhueta (preenchimento branco) e traços, do Tabler.
FILL = ('M12 8H20.5A1.5 1.5 0 0 1 20.5 11H15.5A1.5 1.5 0 0 1 15.5 14H14.5'
        'A1.5 1.5 0 0 1 14.5 17H13.5A1.5 1.5 0 1 1 13.5 20H9A6 6 0 0 1 3 14V12'
        'v.208a6 6 0 0 1 2.7-5.012L6 7q.718-.468 5.728-3.286a1.5 1.5 0 0 1 2.022.536'
        'c.44.734.325 1.674-.28 2.28L12 8Z')
LINES = [
    'M12 8h8.5a1.5 1.5 0 0 1 0 3H13m.5 0h2a1.5 1.5 0 0 1 0 3H13m1.5 0a1.5 1.5 0 0 1 0 3H13',
    'M13.5 17a1.5 1.5 0 1 1 0 3H9a6 6 0 0 1-6-6v-2v.208a6 6 0 0 1 2.7-5.012L6 7'
    'q.718-.468 5.728-3.286a1.5 1.5 0 0 1 2.022.536c.44.734.325 1.674-.28 2.28L12 8',
]
# Risquinhos do toque, acima da ponta do dedo.
SPARKS = 'M17.6 6.2L16.7 4.9M19.7 5.7L19.6 4.1M21.6 6.2L22.1 4.8'


def cubic(d: str) -> str:
    p = Path(d) * Matrix(f'translate({TX},{TY}) scale({K})')
    p.reify()
    out = []
    for seg in p:
        if isinstance(seg, Move):
            out.append(f'M{seg.end.x:.1f} {seg.end.y:.1f}')
        elif isinstance(seg, Line):
            out.append(f'L{seg.end.x:.1f} {seg.end.y:.1f}')
        elif isinstance(seg, Close):
            out.append('Z')
        else:
            parts = list(seg.as_cubic_curves()) if isinstance(seg, Arc) else [seg]
            for c in parts:
                if isinstance(c, QuadraticBezier):
                    c1 = c.start + (c.control - c.start) * (2 / 3)
                    c2 = c.end + (c.control - c.end) * (2 / 3)
                else:
                    c1, c2 = c.control1, c.control2
                out.append(f'C{c1.x:.1f} {c1.y:.1f} {c2.x:.1f} {c2.y:.1f} {c.end.x:.1f} {c.end.y:.1f}')
    return ''.join(out)


old = json.load(open('tool/icone/hand.json'))
json.dump({
    'fill': cubic(FILL),
    'lines': [cubic(x) for x in LINES],
    'sparks': cubic(SPARKS),
    'stroke': round(STROKE * K, 1),
    'line': old['line'],
}, open('tool/icone/hand.json', 'w'), indent=1)
print('ok')
