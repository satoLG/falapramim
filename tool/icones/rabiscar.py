"""Ícones e símbolos do app no estilo desenhado à mão do logo.

Lê os originais do Lucide (tool/icones/lucide/{icons,symbols}, traço de 2
num quadro de 24) e grava em assets/ a versão "rabiscada": cada traço vira
um contorno de pincel (tool/icone/sketch.py), com espessura variando e
uma tremidinha de semente fixa; o que era preenchido continua preenchido.
O resultado é só preenchimento, então o AppIcon continua pintando com a
cor do tema.

Rode da raiz: python tool/icones/rabiscar.py
"""
import glob
import os
import sys
import zlib

from svgelements import SVG, Circle, Path, Shape

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'icone'))
from sketch import brush  # noqa: E402

W = 2.1  # espessura média do traço, no quadro de 24


def none(v):
    return v is None or str(v).lower() in ('none', 'transparent')


def convert(src: str, dst: str):
    seed = zlib.crc32(os.path.basename(src).encode())
    out = []
    for i, el in enumerate(SVG.parse(src).elements()):
        if not isinstance(el, Shape):
            continue
        p = Path(el)
        p.reify()
        d = p.d()
        if not d:
            continue
        stroke = el.values.get('stroke')
        fill = el.values.get('fill')
        if not none(fill):
            out.append(d)
        if none(stroke):
            continue
        for sub in Path(d).as_subpaths():
            sp = Path(sub)
            sd = sp.d()
            length = sp.length(error=1e-3)
            if length < 1.6:
                # pontinho (olho, ponto do "i"): bolinha
                c = sp.point(0.5)
                out.append(Path(Circle(c.x, c.y, W * 0.62)).d())
                continue
            out.append(brush(sd, W, seed=seed + i * 13, wobble=W * 0.16,
                             taper=0.18, step=0.5))
    paths = ''.join(f'<path d="{x}"/>' for x in out)
    open(dst, 'w').write(
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
        f'viewBox="0 0 24 24" fill="#000">{paths}</svg>\n')


for kind in ('icons', 'symbols'):
    for f in sorted(glob.glob(f'tool/icones/lucide/{kind}/*.svg')):
        convert(f, f'assets/{kind}/{os.path.basename(f)}')
print('ok')
