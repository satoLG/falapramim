"""Mão de perfil, desenhada à mão e simples: uma silhueta só, com o
indicador esticado apertando a linha e os outros dedos dobrados por
baixo. Coordenadas do ícone de 1024.

Gera tool/icone/hand.json: 'fills' (preenchimentos brancos, em ordem) e
'ink' (traços de pincel), mais a linha do meio.
"""
import json

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from sketch import brush  # noqa: E402

W = 19  # espessura média do traço

# Partes fechadas (preenchidas de branco), de trás para a frente.
CUFF = 'M118 478 C104 482 90 488 78 494 L92 626 C106 622 118 618 132 616 Z'
# Uma silhueta só: costas da mão subindo direto para o indicador
# esticado, a ponta encostando na linha, e os dedos dobrados por baixo.
FIST = ('M118 478 C150 462 190 440 240 432 C320 426 400 432 454 442 '
        'C476 447 486 460 482 473 C478 486 464 489 448 487 '
        'C410 484 370 486 340 490 C368 496 384 510 380 526 '
        'C378 546 364 564 346 572 C348 590 330 604 306 604 '
        'C304 622 282 634 250 630 C210 624 170 612 132 616 Z')

FILLS = [CUFF, FIST]
# Traços: contornos + unha e as dobras entre os dedos dobrados.
INK = [
    (CUFF, W * 0.9), (FIST, W),
    ('M456 451 C466 455 472 463 470 471', W * 0.5),     # unha
    ('M346 572 C330 574 316 580 306 590', W * 0.55),    # médio / anelar
    ('M306 604 C290 606 276 610 266 616', W * 0.5),     # anelar / mínimo
]
SPARKS = [('M444 404 L430 378', W * 0.8), ('M470 398 L472 368', W * 0.8),
          ('M416 414 L394 398', W * 0.8)]

old = json.load(open('tool/icone/hand.json'))
json.dump({
    'fills': FILLS,
    'ink': [brush(d, w, seed=i + 3) for i, (d, w) in enumerate(INK + SPARKS)],
    'line': old['line'],
}, open('tool/icone/hand.json', 'w'))
print('ok')
