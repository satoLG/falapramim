# Gera as camadas da abertura (web/icons/splash-*.png) a partir do ícone.
# Uso: python tool/splash_layers.py assets/brand/icon-1024.png web/icons
# Precisa do Pillow (pip install pillow).
import sys, os
from collections import deque
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGBA'); w, h = im.size; px = im.load()
BG = (244, 244, 242)
def diff(p): return (BG[0]-p[0] + BG[1]-p[1] + BG[2]-p[2]) / 3
def ink(p): return p[3] == 255 and diff(p) > 40
def faint(p): return p[3] == 255 and abs(diff(p)) > 2  # inclui o miolo branco

# Componentes fortes, classificados pela posição (medidas na imagem de 1024).
label = {}
comps = []
for y in range(h):
    for x in range(w):
        if (x, y) in label or not ink(px[x, y]): continue
        cid = len(comps); q = [(x, y)]; label[(x, y)] = cid; pts = []
        while q:
            a, b = q.pop(); pts.append((a, b))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (a+dx, b+dy)
                    if 0 <= n[0] < w and 0 <= n[1] < h and n not in label and ink(px[n]):
                        label[n] = cid; q.append(n)
        xs = [p[0] for p in pts]; comps.append((min(xs), max(xs), len(pts)))

def group(c):
    x0, x1, n = c
    if x0 >= 640 and x1 <= 780: return 'note'
    if x0 >= 560: return 'bubble'
    if x0 >= 480: return 'line'
    return 'hand'   # mão e faíscas
groups = [group(c) for c in comps]

# Bordas suavizadas: cada pixel fraco vai para a parte mais próxima (BFS).
owner = {p: groups[c] for p, c in label.items()}
q = deque(owner.keys())
while q:
    a, b = q.popleft(); g = owner[(a, b)]
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
        n = (a+dx, b+dy)
        if 0 <= n[0] < w and 0 <= n[1] < h and n not in owner and faint(px[n]):
            owner[n] = g; q.append(n)

layers = {g: Image.new('RGBA', (w, h), (0, 0, 0, 0)) for g in ('hand', 'bubble', 'note')}
base = im.copy(); bp = base.load()
for (x, y), g in owner.items():
    if g == 'line': continue
    p = px[x, y]
    layers[g].putpixel((x, y), p)
    # A ponta do dedo encosta na linha: ali a base guarda o pixel original,
    # para a linha continuar inteira quando a mão se afasta.
    bp[x, y] = BG + (255,)

# Onde a ponta do dedo cobria a linha, refaz a linha na base copiando as
# fileiras logo acima e logo abaixo do trecho coberto.
X0, X1 = 476, 526
rows = sorted({y for (x, y), g in owner.items() if g == 'hand' and x >= X0})
if rows:
    top, bottom = rows[0] - 1, rows[-1] + 1
    for y in rows:
        ref = top if y - top <= bottom - y else bottom
        for x in range(X0, X1):
            bp[x, y] = px[x, ref]
            # O miolo do dedo fica por cima da linha, como no desenho.
            if diff(px[x, y]) < 40 and diff(bp[x, y]) >= 40:
                layers['hand'].putpixel((x, y), px[x, y])

def save(img, name):
    img = img.convert('RGBa').resize((512, 512), Image.LANCZOS).convert('RGBA')
    img.save(os.path.join(out, name), optimize=True)
base = base.convert('RGBa').resize((512, 512), Image.LANCZOS).convert('RGBA')
# Cantos arredondados iguais aos do ícone do app.
base.putalpha(Image.open(os.path.join(out, 'Icon-512.png')).convert('RGBA').getchannel('A'))
base.save(os.path.join(out, 'splash-base.png'), optimize=True)
for g, img in layers.items(): save(img, f'splash-{g}.png')
print(comps, groups)
