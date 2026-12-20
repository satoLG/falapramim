"""Gera o ícone novo do Fala pra mim: mão + linha + balãozinho.

A mão vem de tool/icone/hand.py (rode antes).

Saídas:
- web/icons/logo.svg            ícone estático (cantos arredondados)
- web/icons/logo-animado.svg    mesma arte com animação CSS; termina
                                exatamente no quadro do logo.svg
- tool/icone/icone-quadrado.svg arte de ponta a ponta, para os PNGs do app
Rode da raiz do projeto: python tool/icone/build_icon.py
"""
import json
import re

d = json.load(open('tool/icone/hand.json'))
lx0, ly0, lx1, ly1 = d['line']
BG = '#F4F4F2'
INK = '#1F1F1F'
S = 2.3  # escala do balãozinho (desenhado em tool/mascote/body.svg)
MX, MY = 722, 512 + 67 * S

BODY = ('M -72 -75 C -72 -108 -40 -130 0 -130 C 40 -130 72 -108 72 -75 '
        'C 72 -42 40 -20 0 -20 C -12 -20 -24 -22 -34 -26 L -58 -6 L -47 -35 '
        'C -62 -45 -72 -59 -72 -75 Z')


def art(rounded: bool) -> str:
    bg = (f'<rect width="1024" height="1024" rx="230" fill="{BG}"/>' if rounded
          else f'<rect width="1024" height="1024" fill="{BG}"/>')
    return f'''{bg}
<g id="hand"><path d="{d['fill']}" fill="#fff"/><g fill="none" stroke="{INK}" stroke-width="{d['stroke']}" stroke-linecap="round" stroke-linejoin="round">{''.join(f'<path d="{x}"/>' for x in d['lines'])}<path d="{d['sparks']}"/></g></g>
<rect id="line" x="{lx0}" y="{ly0}" width="{lx1 - lx0 + 1}" height="{ly1 - ly0 + 1}" rx="13" fill="{INK}"/>
<g transform="translate({MX:.1f} {MY:.1f}) scale({S})">
 <g id="bub">
  <path d="{BODY}" fill="#FAFAF7" stroke="{INK}" stroke-width="8.5" stroke-linejoin="round"/>
  <g id="face" transform="translate(0 -78)">
   <ellipse cx="-40" cy="10" rx="8" ry="4.5" fill="#F2B8B0" opacity=".75"/>
   <ellipse cx="40" cy="10" rx="8" ry="4.5" fill="#F2B8B0" opacity=".75"/>
   <ellipse class="eye" cx="-22" cy="-6" rx="7" ry="9.5" fill="{INK}"/>
   <ellipse class="eye" cx="22" cy="-6" rx="7" ry="9.5" fill="{INK}"/>
   <path id="smile" d="M -12 11 C -6 19 6 19 12 11" fill="none" stroke="{INK}" stroke-width="5.5" stroke-linecap="round"/>
   <ellipse id="mouth" cx="0" cy="16" rx="8" ry="6.5" fill="{INK}" opacity="0"/>
  </g>
 </g>
 <g transform="translate(70 -128) rotate(12)"><g id="note">
  <path d="M 2 -22 L 2 0 M 2 -22 C 6 -18 10 -17 11 -12" fill="none" stroke="{INK}" stroke-width="4.5" stroke-linecap="round"/>
  <ellipse cx="-3" cy="1" rx="6.5" ry="5" transform="rotate(-20 -3 1)" fill="{INK}"/>
 </g></g>
</g>'''


# Coreografia (2,6 s): a mão entra e toca a linha; o balão surge com um
# amassadinho, "fala" duas vezes e a notinha sobe e para no lugar.
CSS = '''<style>
@media (prefers-reduced-motion: no-preference) {
 #hand, #line, #bub, #note, #smile, #mouth, .eye { transform-box: fill-box; }
 #hand { animation: hand 1.1s cubic-bezier(.2,.8,.2,1) .1s both; }
 #line { transform-origin: 50% 50%; animation: line .5s ease-out .2s both; }
 #bub { transform-origin: 50% 100%; animation: bub .8s cubic-bezier(.2,.8,.2,1) .9s both; }
 #mouth { animation: talk .9s steps(1,end) 1.5s both; }
 #smile { animation: smile .9s steps(1,end) 1.5s both; }
 #note { transform-origin: 50% 100%; animation: note .8s cubic-bezier(.2,.8,.2,1) 1.8s both; }
 .eye { transform-origin: 50% 50%; animation: blink .24s ease-in-out 2.4s both; }
}
@keyframes hand { 0% { opacity: 0; transform: translateX(-120px); } 55% { opacity: 1; transform: translateX(14px); } 75% { transform: translateX(-4px); } 100% { opacity: 1; transform: none; } }
@keyframes line { 0% { opacity: 0; transform: scaleY(.2); } 100% { opacity: 1; transform: none; } }
@keyframes bub { 0% { opacity: 0; transform: scale(.3); } 45% { opacity: 1; transform: scale(1.08, .92); } 70% { transform: scale(.96, 1.05); } 100% { opacity: 1; transform: none; } }
@keyframes talk { 0% { opacity: 1; } 25% { opacity: 0; } 50% { opacity: 1; } 75%, 100% { opacity: 0; } }
@keyframes smile { 0% { opacity: 0; } 25% { opacity: 1; } 50% { opacity: 0; } 75%, 100% { opacity: 1; } }
@keyframes note { 0% { opacity: 0; transform: translateY(30px) scale(.5); } 60% { opacity: 1; transform: translateY(-6px) scale(1.05); } 100% { opacity: 1; transform: none; } }
@keyframes blink { 0%, 100% { transform: none; } 50% { transform: scaleY(.1); } }
</style>'''

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
open('web/icons/logo.svg', 'w', encoding='utf-8').write(f'{HEAD}\n{art(True)}\n</svg>\n')
open('web/icons/logo-animado.svg', 'w', encoding='utf-8').write(f'{HEAD}\n{CSS}\n{art(True)}\n</svg>\n')
open('tool/icone/icone-quadrado.svg', 'w', encoding='utf-8').write(f'{HEAD}\n{art(False)}\n</svg>\n')
print('ok')

# Ícone "maskable" (Android recorta em círculo): fundo de ponta a ponta e a
# arte reduzida para caber na zona segura (80%).
inner = art(False).split('\n', 1)[1]
open('tool/icone/icone-maskable.svg', 'w', encoding='utf-8').write(
    f'{HEAD}\n<rect width="1024" height="1024" fill="{BG}"/>\n'
    f'<g transform="translate(102.4 102.4) scale(.8)">{inner}</g>\n</svg>\n')

# Favicon: só o balãozinho, que lê melhor em 16-32 px.
fav = art(True).split('<g transform="translate(', 1)[1]
fav = '<g transform="translate(' + fav
fav = fav.replace(f'translate({MX:.1f} {MY:.1f}) scale({S})', 'translate(476 790) scale(4.3)', 1)
open('tool/icone/favicon.svg', 'w', encoding='utf-8').write(
    f'{HEAD}\n<rect width="1024" height="1024" rx="230" fill="{BG}"/>\n{fav}\n</svg>\n')

# Abertura do app (web/index.html): o SVG animado entra direto na página,
# com ids prefixados, para a página saber quando a animação termina.
def prefixed(svg: str, pre: str = 'lg-') -> str:
    for name in ('hand', 'line', 'bub', 'face', 'note', 'smile', 'mouth'):
        svg = svg.replace(f'id="{name}"', f'id="{pre}{name}"')
        svg = re.sub(rf'#{name}\b', f'#{pre}{name}', svg)
    return svg.replace('class="eye"', f'class="{pre}eye"').replace('.eye', f'.{pre}eye')


inline = prefixed(f'{HEAD}\n{CSS}\n{art(True)}\n</svg>').replace(
    '<svg ', '<svg width="120" height="120" ', 1)
page = open('web/index.html', encoding='utf-8').read()
a = page.index('<!--logo-->') + len('<!--logo-->')
b = page.index('<!--/logo-->')
open('web/index.html', 'w', encoding='utf-8', newline='\n').write(
    page[:a] + '\n' + inline + '\n' + page[b:])
