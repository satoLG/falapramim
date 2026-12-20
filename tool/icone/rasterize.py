"""Gera os PNGs do ícone a partir dos SVGs (resvg + Pillow).

Rode da raiz do projeto depois de build_icon.py.
"""
import glob
import io

import resvg_py

from PIL import Image



def render(svg: str) -> Image.Image:
    png = resvg_py.svg_to_bytes(svg_path=svg, width=1024, height=1024)
    return Image.open(io.BytesIO(bytes(png))).convert('RGBA')


rounded = render('web/icons/logo.svg')
square = render('tool/icone/icone-quadrado.svg').convert('RGB')
mask = render('tool/icone/icone-maskable.svg').convert('RGB')


def save(img, size, path):
    img.resize((size, size), Image.LANCZOS).save(path)
    print(path, size)


save(square, 1024, 'assets/brand/icon-1024.png')
save(rounded, 512, 'assets/brand/icon.png')
save(rounded, 512, 'web/icons/Icon-512.png')
save(rounded, 192, 'web/icons/Icon-192.png')
save(render('tool/icone/favicon.svg'), 32, 'web/favicon.png')
save(mask, 512, 'web/icons/Icon-maskable-512.png')
save(mask, 192, 'web/icons/Icon-maskable-192.png')

# Android (ícone antigo, arredondado) e iOS (quadrado, sem transparência).
for folder, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144,
                     'xxxhdpi': 192}.items():
    for f in glob.glob(f'android/app/src/main/res/mipmap-{folder}/*.png'):
        save(rounded, size, f)
ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for f in glob.glob(f'{ios}/*.png'):
    save(square, Image.open(f).size[0], f)
