"""Mão de perfil, desenhada à mão: o indicador esticado aperta a linha
(a ponta dobra de leve), os outros dedos ficam dobrados por baixo e o
polegar encosta neles. Coordenadas do ícone de 1024.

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
# Punho: costas da mão subindo até o nó do indicador, dedos dobrados na
# frente (médio, anelar, mínimo) e a palma voltando ao pulso.
FIST = ('M296 430 C244 418 190 436 150 462 C138 470 128 474 118 478 '
        'L132 616 C170 612 210 624 250 630 C282 634 304 622 306 604 '
        'C330 604 348 590 346 572 C368 568 386 548 380 524 '
        'C378 506 362 492 340 488 C330 470 318 444 296 430 Z')
INDEX = ('M288 430 C350 424 412 432 454 442 C476 447 486 460 482 473 '
         'C478 486 464 489 448 487 C404 483 360 487 330 490 '
         'C318 470 306 446 288 430 Z')
THUMB = ('M214 524 C256 506 318 504 354 512 C374 517 378 534 364 541 '
         'C344 550 290 550 236 562 Z')

FILLS = [CUFF, FIST, INDEX, THUMB]
# Traços: contornos + detalhes (unha, dobras dos dedos).
INK = [
    (CUFF, W * 0.9), (FIST, W), (INDEX, W), (THUMB, W * 0.95),
    ('M456 451 C466 455 472 463 470 471', W * 0.5),     # unha
    ('M386 444 C392 455 392 468 386 480', W * 0.42),    # dobra do indicador
    ('M346 572 C330 574 316 580 306 590', W * 0.55),    # anelar / médio
    ('M306 604 C290 606 276 610 266 616', W * 0.5),     # mínimo / anelar
    ('M344 528 C350 532 352 538 350 542', W * 0.4),     # unha do polegar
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
