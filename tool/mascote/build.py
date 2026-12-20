import json, copy
def frag(name): return json.load(open(f'bal/{name}.scene.json'))
def inline(fr, prefix, parent, ox, oy):
    out=[]
    for s in fr['shapes']:
        s=copy.deepcopy(s); s['id']=prefix+s['id']; s['parent']=parent
        s['x']=s['x']+ox; s['y']=s['y']+oy; out.append(s)
    return out
INK='#1F1F1F'
groups=[{"id":"bub","x":108,"y":222},
        {"id":"face","parent":"bub","x":0,"y":-78},
        {"id":"n1","x":194,"y":78},{"id":"n2","x":218,"y":100},
        {"id":"dots","x":178,"y":72}]
shapes=[]
shapes+=inline(frag('body'),'', 'bub', -80,-140)
shapes+=[{"id":"cheekL","type":"ellipse","parent":"face","x":-40,"y":10,"width":16,"height":9,"fill":{"color":"#F2B8B0"},"opacity":0.7},
         {"id":"cheekR","type":"ellipse","parent":"face","x":40,"y":10,"width":16,"height":9,"fill":{"color":"#F2B8B0"},"opacity":0.7},
         {"id":"eyeL","type":"ellipse","parent":"face","x":-22,"y":-6,"width":13,"height":18,"fill":{"color":INK}},
         {"id":"eyeR","type":"ellipse","parent":"face","x":22,"y":-6,"width":13,"height":18,"fill":{"color":INK}},
         {"id":"mouthOpen","type":"ellipse","parent":"face","x":0,"y":16,"width":16,"height":13,"fill":{"color":INK},"opacity":0}]
smile=inline(frag('smile'),'', 'face', -20,-10+14)
shapes+=smile
MID='#808080'
def recolor(sh):
    for x in sh:
        if 'stroke' in x: x['stroke']['color']=MID
        if 'fill' in x: x['fill']['color']=MID
    return sh
for g in ('n1','n2'): shapes+=recolor(inline(frag('note'), g+'_', g, -12,-24))
for i in range(3):
    shapes.append({"id":f"dot{i}","type":"ellipse","parent":"dots","x":i*12,"y":0,"width":9,"height":9,"fill":{"color":"#808080"},"opacity":0})
smile_ids=[s['id'] for s in smile]
def k(*pairs): return [{"frame":f,"value":v,**({"easing":e} if e else {})} for f,v,e in pairs]
def const(target,prop,val,end): return {"target":target,"property":prop,"keyframes":k((0,val,None),(end,val,'linear'))}
def base(end, mouth=0, smileOp=1, notes=0, dots=0, eyes=True, face=True, bub=True):
    t=[const('mouthOpen','opacity',mouth,end)]+[const(i,'opacity',smileOp,end) for i in smile_ids]
    t+=[const(g,'opacity',notes,end) for g in ('n1','n2')]
    t+=[const(f'dot{i}','opacity',dots,end) for i in range(3)]
    if eyes: t+=[const(e,'scaleY',1,end) for e in ('eyeL','eyeR')]
    if face: t+=[const('face','x',0,end),const('face','y',-78,end)]
    if bub: t+=[const('bub','y',222,end),const('bub','scaleX',1,end),const('bub','scaleY',1,end)]
    return t
E='ease-in-out'
# idle: respira e pisca
idle=base(180,eyes=False,bub=False)
idle+=[{"target":"bub","property":"scaleY","keyframes":k((0,1,None),(90,1.035,E),(180,1,E))},
       {"target":"bub","property":"scaleX","keyframes":k((0,1,None),(90,0.985,E),(180,1,E))},
       const('bub','y',222,180)]
for e in ('eyeL','eyeR'):
    idle.append({"target":e,"property":"scaleY","keyframes":k((0,1,None),(138,1,'linear'),(144,0.1,'ease-in'),(150,1,'ease-out'),(180,1,'linear'))})
# talk: boca abre/fecha, balança, notinhas sobem
talk=[t for t in base(48,bub=False) if not (t['target']=='mouthOpen' or t['target'] in smile_ids or t['target'] in ('n1','n2'))]
talk.append({"target":"mouthOpen","property":"opacity","keyframes":k((0,0,None),(5,1,'ease-out'),(18,1,'linear'),(23,0,'ease-in'),(29,1,'ease-out'),(40,1,'linear'),(45,0,'ease-in'),(48,0,'linear'))})
for i in smile_ids:
    talk.append({"target":i,"property":"opacity","keyframes":k((0,1,None),(5,0,'ease-out'),(18,0,'linear'),(23,1,'ease-in'),(29,0,'ease-out'),(40,0,'linear'),(45,1,'ease-in'),(48,1,'linear'))})
talk.append({"target":"mouthOpen","property":"scaleY","keyframes":k((0,0.7,None),(12,1.1,E),(24,0.7,E),(36,1,E),(48,0.7,E))})
talk+=[{"target":"bub","property":"y","keyframes":k((0,222,None),(12,218,E),(24,222,E),(36,218,E),(48,222,E))},
       {"target":"bub","property":"rotation","keyframes":k((0,0,None),(24,-2,E),(48,0,E))},
       const('bub','scaleX',1,48),const('bub','scaleY',1,48)]
talk+=[{"target":"n1","property":"y","keyframes":k((0,82,None),(48,40,'ease-out'))},
       {"target":"n1","property":"opacity","keyframes":k((0,0,None),(10,1,'ease-out'),(34,1,'linear'),(48,0,'ease-in'))},
       {"target":"n1","property":"rotation","keyframes":k((0,-10,None),(24,10,E),(48,-10,E))},
       {"target":"n2","property":"y","keyframes":k((0,86,None),(24,62,'ease-out'),(25,110,'linear'),(48,86,'linear'))},
       {"target":"n2","property":"opacity","keyframes":k((0,1,None),(24,0,'ease-in'),(25,0,'linear'),(36,1,'ease-out'),(48,1,'linear'))}]
# sync: olha para cima e reticências pulsando
sync=[t for t in base(96,face=False) if not t['target'].startswith('dot')]
sync+=[{"target":"face","property":"x","keyframes":k((0,0,None),(14,7,'ease-out'),(96,7,'linear'))},
       {"target":"face","property":"y","keyframes":k((0,-78,None),(14,-84,'ease-out'),(96,-84,'linear'))}]
for i in range(3):
    a=i*10
    sync.append({"target":f"dot{i}","property":"opacity","keyframes":k((0,0.25,None),(a+12,1,E),(a+30,0.25,E),(96,0.25,'linear'))})
    sync.append({"target":f"dot{i}","property":"y","keyframes":k((0,0,None),(a+12,-5,E),(a+30,0,E),(96,0,'linear'))})
# happy: pulinho com amassadinho
happy=[t for t in base(48,bub=False) if t['target']!='eyeL' and t['target']!='eyeR']
for i in smile_ids:
    happy.append({"target":i,"property":"scaleX","keyframes":k((0,1,None),(8,1.45,'ease-out'),(38,1.45,'linear'),(46,1,'ease-out'),(48,1,'linear'))})
    happy.append({"target":i,"property":"scaleY","keyframes":k((0,1,None),(8,1.5,'ease-out'),(38,1.5,'linear'),(46,1,'ease-out'),(48,1,'linear'))})
happy+=[{"target":"bub","property":"scaleY","keyframes":k((0,1,None),(6,0.86,'ease-out'),(14,1.1,'ease-out'),(30,1,E),(34,0.9,'ease-out'),(42,1,'elastic-out'),(48,1,'linear'))},
        {"target":"bub","property":"scaleX","keyframes":k((0,1,None),(6,1.1,'ease-out'),(14,0.94,'ease-out'),(30,1,E),(34,1.08,'ease-out'),(42,1,'elastic-out'),(48,1,'linear'))},
        {"target":"bub","property":"y","keyframes":k((0,222,None),(6,222,'linear'),(20,190,'emphasized-decel'),(33,222,'emphasized-accel'),(48,222,'linear'))}]
for e in ('eyeL','eyeR'):
    happy.append({"target":e,"property":"scaleY","keyframes":k((0,1,None),(8,0.45,'ease-out'),(38,0.45,'linear'),(46,1,'ease-out'),(48,1,'linear'))})
scene={"artboard":{"name":"Balao","width":240,"height":240},
 "groups":groups,"shapes":shapes,
 "animations":[{"name":"parado","fps":60,"duration":180,"loop":"loop","tracks":idle},
               {"name":"falando","fps":60,"duration":48,"loop":"loop","tracks":talk},
               {"name":"sincronizando","fps":60,"duration":96,"loop":"loop","tracks":sync},
               {"name":"comemorando","fps":60,"duration":48,"loop":"oneShot","tracks":happy}],
 "stateMachine":{"name":"Balao","inputs":[{"name":"falando","type":"bool"},{"name":"sincronizando","type":"bool"},{"name":"comemorar","type":"trigger"}],
   "states":[{"name":"parado","animation":"parado"},{"name":"falando","animation":"falando"},{"name":"sincronizando","animation":"sincronizando"},{"name":"comemorando","animation":"comemorando"}],
   "transitions":[{"from":"entry","to":"parado"},
     {"from":"parado","to":"falando","condition":{"input":"falando"}},
     {"from":"falando","to":"parado","condition":{"input":"falando","value":False}},
     {"from":"parado","to":"sincronizando","condition":{"input":"sincronizando"}},
     {"from":"sincronizando","to":"parado","condition":{"input":"sincronizando","value":False}},
     {"from":"sincronizando","to":"falando","condition":{"input":"falando"}},
     {"from":"parado","to":"comemorando","condition":{"input":"comemorar"}},
     {"from":"falando","to":"comemorando","condition":{"input":"comemorar"}},
     {"from":"sincronizando","to":"comemorando","condition":{"input":"comemorar"}},
     {"from":"comemorando","to":"parado","exitTimeMs":800}]}}
json.dump(scene,open('bal/balao.scene.json','w'))
json.dump([{"name":"riv_create","arguments":{"outPath":"bal/balao.riv","scene":scene,"previewTime":1.0},"out":"bal/create","max":2500}],open('req.json','w'))
print(len(shapes),'shapes')
