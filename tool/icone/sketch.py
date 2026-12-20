"""Traço de pincel "desenhado à mão" para SVG e Rive.

Cada traço (um caminho SVG) vira um contorno preenchido: a espessura varia
ao longo da linha, as pontas afinam e o caminho treme de leve, sempre com a
mesma semente, para o resultado ser o mesmo a cada execução. Só usa retas e
curvas cúbicas, que o Rive importa.
"""
import math
import random

from svgelements import Path


def _noise(seed: int, n: int, smooth: int):
    """Ruído suave em [-1, 1] com n amostras."""
    rnd = random.Random(seed)
    knots = [rnd.uniform(-1, 1) for _ in range(n // smooth + 3)]
    out = []
    for i in range(n):
        x = i / smooth
        k = int(x)
        f = x - k
        f = f * f * (3 - 2 * f)
        out.append(knots[k] * (1 - f) + knots[k + 1] * f)
    return out


def _smooth_closed(pts):
    """Catmull-Rom fechado -> caminho cúbico."""
    n = len(pts)
    d = [f'M{pts[0][0]:.1f} {pts[0][1]:.1f}']
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d.append(f'C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {p2[0]:.1f} {p2[1]:.1f}')
    return ''.join(d) + 'Z'


def brush(d: str, width: float, seed: int = 1, wobble: float = None,
          closed: bool = None, taper: float = 0.35, step: float = None):
    """Contorno preenchido de um traço de pincel ao longo do caminho d."""
    path = Path(d)
    if closed is None:
        closed = d.strip().upper().endswith('Z')
    length = path.length(error=1e-3)
    step = step or max(width * 0.45, 1.0)
    n = max(int(length / step), 8)
    wobble = width * 0.18 if wobble is None else wobble
    # Caminho fechado vira traço aberto que passa um pouco do começo, como
    # quem fecha um desenho à mão (e evita furos no Rive).
    over = 0.07 if closed else 0
    pts = [path.point(((i / n) * (1 + over)) % 1.0000001) for i in range(n + 1)]
    pts = [(p.x, p.y) for p in pts]
    closed = False
    m = len(pts)
    wn = _noise(seed, m, 9)
    jn = _noise(seed + 7, m, 14)
    left, right = [], []
    for i in range(m):
        a = pts[(i - 1) % m] if (closed or i > 0) else pts[i]
        b = pts[(i + 1) % m] if (closed or i < m - 1) else pts[i]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        t = i / (m - 1)
        w = width * (1 + 0.28 * wn[i])
        if not closed:
            # pontas afinadas, como pincel que encosta e levanta
            w *= max(min(t / taper, (1 - t) / taper, 1), 0.18) ** 0.6
        cx = pts[i][0] + nx * jn[i] * wobble
        cy = pts[i][1] + ny * jn[i] * wobble
        left.append((cx + nx * w / 2, cy + ny * w / 2))
        right.append((cx - nx * w / 2, cy - ny * w / 2))
    return _smooth_closed(left + right[::-1])
