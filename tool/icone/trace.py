"""Vetoriza a mão e a linha do ícone antigo (assets/brand/icon-1024.png).

Usa a camada da mão da abertura (web/icons/splash-hand.png) como máscara.
Saída: tool/icone/hand.json com os caminhos SVG em coordenadas 0..1024.

Já rodado: as camadas antigas (splash-*.png) saíram do projeto e estão no
histórico do git. Hoje a fonte da mão é o hand.json.
"""
import json
import numpy as np
import potrace
from PIL import Image

icon = Image.open('assets/brand/icon-1024.png').convert('RGBA')
hand = Image.open('web/icons/splash-hand.png').resize((1024, 1024), Image.LANCZOS)
base = Image.open('web/icons/splash-base.png').resize((1024, 1024), Image.LANCZOS)
rgb = np.asarray(icon.convert('L'), dtype=np.float32)
hand_a = np.asarray(hand.split()[-1], dtype=np.float32) / 255
ink = rgb < 110


def trace(mask, turd=8, alphamax=1.0, tol=0.4):
    # potracer contorna as regiões falsas: passa a máscara invertida.
    bmp = potrace.Bitmap(~mask)
    plist = bmp.trace(turdsize=turd, alphamax=alphamax, opticurve=True,
                      opttolerance=tol)
    out = []
    for curve in plist:
        sp = curve.start_point
        d = [f'M{sp.x:.1f} {sp.y:.1f}']
        for seg in curve.segments:
            if seg.is_corner:
                d.append(f'L{seg.c.x:.1f} {seg.c.y:.1f}L{seg.end_point.x:.1f} {seg.end_point.y:.1f}')
            else:
                d.append(f'C{seg.c1.x:.1f} {seg.c1.y:.1f} {seg.c2.x:.1f} {seg.c2.y:.1f} {seg.end_point.x:.1f} {seg.end_point.y:.1f}')
        d.append('Z')
        out.append(''.join(d))
    return ' '.join(out)


hand_ink = ink & (hand_a > 0.5)
hand_fill = hand_a > 0.5
base_ink = ink & (hand_a < 0.5) & (np.asarray(base.split()[-1]) > 128)
# Linha do meio: só a faixa central (o resto da base é fundo).
cols = np.where(base_ink.any(axis=0))[0]
rows = np.where(base_ink.any(axis=1))[0]
print('line bbox', cols.min(), cols.max(), rows.min(), rows.max())
json.dump({
    'handInk': trace(hand_ink),
    'handFill': trace(hand_fill, turd=40, alphamax=1.2, tol=0.8),
    'line': [int(cols.min()), int(rows.min()), int(cols.max()), int(rows.max())],
}, open('tool/icone/hand.json', 'w'))
