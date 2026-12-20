"""Fundo do app: rabiscos espalhados, como o papel de parede de conversa.

Monta um ladrilho quadrado que se repete sem emenda, com os símbolos já
desenhados à mão (assets/symbols) espalhados em tamanhos e giros variados.
Tudo preenchido em preto: o app pinta com a cor e a transparência do tema.

Saídas: assets/brand/fundo.svg (app) e web/icons/fundo.svg (abertura).
Rode da raiz: python tool/fundo/build_fundo.py
"""
import glob
import math
import os
import random
import re

T = 420         # lado do ladrilho
MIN_D = 56      # distância mínima entre rabiscos (no toro)
rnd = random.Random(7)

doodles = []
for f in sorted(glob.glob('assets/symbols/*.svg')):
    doodles.append(''.join(f'<path d="{d}"/>' for d in
                           re.findall(r'<path d="([^"]+)"', open(f).read())))

# Pontos espalhados (amostragem de Poisson simples no toro).
pts = []
for _ in range(6000):
    x, y = rnd.uniform(0, T), rnd.uniform(0, T)
    ok = True
    for px, py in pts:
        dx = min(abs(x - px), T - abs(x - px))
        dy = min(abs(y - py), T - abs(y - py))
        if math.hypot(dx, dy) < MIN_D:
            ok = False
            break
    if ok:
        pts.append((x, y))

order = list(range(len(doodles)))
rnd.shuffle(order)
items = []
for i, (x, y) in enumerate(pts):
    d = doodles[order[i % len(order)]]
    size = rnd.uniform(26, 34)
    rot = rnd.uniform(-28, 28)
    k = size / 24
    for ox in (-T, 0, T):
        for oy in (-T, 0, T):
            cx, cy = x + ox, y + oy
            if -30 < cx < T + 30 and -30 < cy < T + 30:
                items.append(
                    f'<g transform="translate({cx:.1f} {cy:.1f}) rotate({rot:.0f}) '
                    f'scale({k:.3f}) translate(-12 -12)">{d}</g>')

svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{T}" height="{T}" '
       f'viewBox="0 0 {T} {T}" fill="#000">{"".join(items)}</svg>\n')
for out in ('assets/brand/fundo.svg', 'web/icons/fundo.svg'):
    open(out, 'w').write(svg)
print(len(pts), 'rabiscos,', len(svg) // 1024, 'KB')
