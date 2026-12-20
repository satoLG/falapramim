"""Ícone do Fala pra mim em Rive (icone.riv): mesma arte do logo.svg.

Animações: "abertura" (a mesma coreografia do logo-animado.svg, termina no
ícone parado) e "parado" (o balãozinho pisca e a notinha balança).
Máquina de estados "Icone": começa em "parado"; o gatilho "abrir" toca a
abertura e volta para "parado".
"""
import copy, json, sys
H = json.load(open(sys.argv[1]))           # tool/icone/hand.json
lx0, ly0, lx1, ly1 = H['line']
INK, BG = '#1F1F1F', '#F4F4F2'
S = 2.3
MX, MY = 722, 512 + 67 * S

def frag(name): return json.load(open(f'bal/{name}.scene.json'))
def inline(fr, prefix, parent, ox, oy, recolor=None, thick=None):
    out = []
    for s in fr['shapes']:
        s = copy.deepcopy(s); s['id'] = prefix + s['id']; s['parent'] = parent
        s['x'] += ox; s['y'] += oy
        if thick and 'stroke' in s: s['stroke']['thickness'] = thick
        out.append(s)
    return out

groups = [{"id": "hand", "x": 0, "y": 0},
          {"id": "m", "x": MX, "y": MY, "scaleX": S, "scaleY": S},
          {"id": "bub", "parent": "m", "x": 0, "y": 0},
          {"id": "face", "parent": "bub", "x": 0, "y": -78},
          {"id": "notePos", "parent": "m", "x": 70, "y": -128, "rotation": 12},
          {"id": "note", "parent": "notePos", "x": 0, "y": 0}]
shapes = [{"id": "bg", "type": "rect", "x": 512, "y": 512, "width": 1024, "height": 1024,
           "cornerRadius": 230, "fill": {"color": BG}}]
shapes += inline(frag('icon_hand'), '', 'hand', 0, 0)
shapes.append({"id": "line", "type": "rect", "x": (lx0 + lx1 + 1) / 2, "y": (ly0 + ly1 + 1) / 2,
               "width": lx1 - lx0 + 1, "height": ly1 - ly0 + 1, "cornerRadius": 13, "fill": {"color": INK}})
body = inline(frag('body'), '', 'bub', -80, -140, thick=8.5)
body[0]['fill'] = {"color": "#FAFAF7"}
shapes += body
shapes += [{"id": "cheekL", "type": "ellipse", "parent": "face", "x": -40, "y": 10, "width": 16, "height": 9, "fill": {"color": "#F2B8B0"}, "opacity": 0.75},
           {"id": "cheekR", "type": "ellipse", "parent": "face", "x": 40, "y": 10, "width": 16, "height": 9, "fill": {"color": "#F2B8B0"}, "opacity": 0.75},
           {"id": "eyeL", "type": "ellipse", "parent": "face", "x": -22, "y": -6, "width": 14, "height": 19, "fill": {"color": INK}},
           {"id": "eyeR", "type": "ellipse", "parent": "face", "x": 22, "y": -6, "width": 14, "height": 19, "fill": {"color": INK}},
           {"id": "mouth", "type": "ellipse", "parent": "face", "x": 0, "y": 16, "width": 16, "height": 13, "fill": {"color": INK}, "opacity": 0}]
smile = inline(frag('smile'), '', 'face', -20, -10 + 14, thick=5.5)
shapes += smile
note = inline(frag('note'), 'n_', 'note', -12, -24)
for s in note:
    if 'stroke' in s: s['stroke']['thickness'] = 4.5
shapes += note
SM_IDS = [s['id'] for s in smile]

def k(*p): return [{"frame": f, "value": v, **({"easing": e} if e else {})} for f, v, e in p]
def tr(t, prop, *p): return {"target": t, "property": prop, "keyframes": k(*p)}
D = 'emphasized-decel'; IO = 'ease-in-out'

ab = [tr('hand', 'x', (0, -120, None), (6, -120, 'linear'), (39, 14, D), (51, -4, IO), (72, 0, IO), (162, 0, 'linear')),
      tr('hand', 'opacity', (0, 0, None), (6, 0, 'linear'), (30, 1, 'ease-out'), (162, 1, 'linear')),
      tr('line', 'scaleY', (0, 0.2, None), (12, 0.2, 'linear'), (42, 1, 'ease-out'), (162, 1, 'linear')),
      tr('line', 'opacity', (0, 0, None), (12, 0, 'linear'), (42, 1, 'ease-out'), (162, 1, 'linear')),
      tr('bub', 'scaleX', (0, 0.3, None), (54, 0.3, 'linear'), (76, 1.08, D), (96, 0.96, IO), (102, 1, IO), (162, 1, 'linear')),
      tr('bub', 'scaleY', (0, 0.3, None), (54, 0.3, 'linear'), (76, 0.92, D), (96, 1.05, IO), (102, 1, IO), (162, 1, 'linear')),
      tr('bub', 'opacity', (0, 0, None), (54, 0, 'linear'), (70, 1, 'ease-out'), (162, 1, 'linear')),
      tr('mouth', 'opacity', (0, 0, None), (90, 0, 'linear'), (91, 1, 'linear'), (103, 1, 'linear'), (104, 0, 'linear'), (117, 0, 'linear'), (118, 1, 'linear'), (130, 1, 'linear'), (131, 0, 'linear'), (162, 0, 'linear')),
      tr('note', 'y', (0, 30, None), (108, 30, 'linear'), (137, -6, D), (156, 0, IO), (162, 0, 'linear')),
      tr('note', 'scaleX', (0, 0.5, None), (108, 0.5, 'linear'), (137, 1.05, D), (156, 1, IO), (162, 1, 'linear')),
      tr('note', 'scaleY', (0, 0.5, None), (108, 0.5, 'linear'), (137, 1.05, D), (156, 1, IO), (162, 1, 'linear')),
      tr('note', 'opacity', (0, 0, None), (108, 0, 'linear'), (126, 1, 'ease-out'), (162, 1, 'linear'))]
for i in SM_IDS:
    ab.append(tr(i, 'opacity', (0, 1, None), (90, 1, 'linear'), (91, 0, 'linear'), (103, 0, 'linear'), (104, 1, 'linear'), (117, 1, 'linear'), (118, 0, 'linear'), (130, 0, 'linear'), (131, 1, 'linear'), (162, 1, 'linear')))
for e in ('eyeL', 'eyeR'):
    ab.append(tr(e, 'scaleY', (0, 1, None), (144, 1, 'linear'), (151, 0.1, 'ease-in'), (158, 1, 'ease-out'), (162, 1, 'linear')))

idle = [tr('hand', 'x', (0, 0, None), (240, 0, 'linear')), tr('hand', 'opacity', (0, 1, None), (240, 1, 'linear')),
        tr('line', 'scaleY', (0, 1, None), (240, 1, 'linear')), tr('line', 'opacity', (0, 1, None), (240, 1, 'linear')),
        tr('bub', 'scaleX', (0, 1, None), (120, 0.99, IO), (240, 1, IO)),
        tr('bub', 'scaleY', (0, 1, None), (120, 1.025, IO), (240, 1, IO)),
        tr('bub', 'opacity', (0, 1, None), (240, 1, 'linear')),
        tr('mouth', 'opacity', (0, 0, None), (240, 0, 'linear')),
        tr('note', 'y', (0, 0, None), (120, -6, IO), (240, 0, IO)),
        tr('note', 'rotation', (0, 0, None), (120, 8, IO), (240, 0, IO)),
        tr('note', 'scaleX', (0, 1, None), (240, 1, 'linear')), tr('note', 'scaleY', (0, 1, None), (240, 1, 'linear')),
        tr('note', 'opacity', (0, 1, None), (240, 1, 'linear'))]
for i in SM_IDS: idle.append(tr(i, 'opacity', (0, 1, None), (240, 1, 'linear')))
for e in ('eyeL', 'eyeR'):
    idle.append(tr(e, 'scaleY', (0, 1, None), (196, 1, 'linear'), (202, 0.1, 'ease-in'), (208, 1, 'ease-out'), (240, 1, 'linear')))

scene = {"artboard": {"name": "Icone", "width": 1024, "height": 1024},
         "groups": groups, "shapes": shapes,
         "animations": [{"name": "parado", "fps": 60, "duration": 240, "loop": "loop", "tracks": idle},
                        {"name": "abertura", "fps": 60, "duration": 162, "loop": "oneShot", "tracks": ab}],
         "stateMachine": {"name": "Icone", "inputs": [{"name": "abrir", "type": "trigger"}],
                          "states": [{"name": "parado", "animation": "parado"}, {"name": "abertura", "animation": "abertura"}],
                          "transitions": [{"from": "entry", "to": "parado"},
                                          {"from": "parado", "to": "abertura", "condition": {"input": "abrir"}},
                                          {"from": "abertura", "to": "parado", "exitTimeMs": 2700}]}}
json.dump([{"name": "riv_create", "arguments": {"outPath": "bal/icone.riv", "scene": scene, "previewTime": 0.5}, "out": "bal/icone", "max": 400},
           {"name": "riv_critique", "arguments": {"path": "bal/icone.riv", "animation": "abertura", "frames": 6, "width": 160}, "out": "bal/crit_icone", "max": 200}],
          open('req.json', 'w'))
