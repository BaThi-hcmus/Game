import json, struct, math, os
OUT='assets/models'; os.makedirs(OUT,exist_ok=True)

class N:
    def __init__(s,name,pos=(0,0,0),parent=None):
        s.name=name;s.pos=pos;s.boxes=[];s.kids=[]
        if parent: parent.kids.append(s)
    def box(s,c,sz,col,yaw=0,roll=0):
        s.boxes.append((c,sz,col,yaw,roll));return s

def verts(b):
    (c,sz,col,yaw,roll)=b
    hx,hy,hz=[v/2 for v in sz]
    faces=[((1,0,0),[(1,-1,1),(1,-1,-1),(1,1,-1),(1,1,1)]),((-1,0,0),[(-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)]),
           ((0,1,0),[(-1,1,1),(1,1,1),(1,1,-1),(-1,1,-1)]),((0,-1,0),[(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1)]),
           ((0,0,1),[(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]),((0,0,-1),[(1,-1,-1),(-1,-1,-1),(-1,1,-1),(1,1,-1)])]
    def rot(p):
        x,y,z=p
        a=math.radians(roll); x,y=x*math.cos(a)-y*math.sin(a), x*math.sin(a)+y*math.cos(a)
        a=math.radians(yaw); x,z=x*math.cos(a)+z*math.sin(a), -x*math.sin(a)+z*math.cos(a)
        return (x,y,z)
    for n,q in faces:
        yield rot(n),[tuple(a+b for a,b in zip(rot((u*hx,v*hy,w*hz)),c)) for u,v,w in q]

def lin(h):
    return [((int(h[i:i+2],16)/255)/12.92 if int(h[i:i+2],16)/255<=0.04045 else (((int(h[i:i+2],16)/255)+0.055)/1.055)**2.4) for i in (0,2,4)]+[1.0]

def quat(e):
    x,y,z=[math.radians(a)/2 for a in e]
    cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    return [sx*cy*cz+cx*sy*sz, cx*sy*cz-sx*cy*sz, cx*cy*sz+sx*sy*cz, cx*cy*cz-sx*sy*sz]

def export(fname,root,anims=None):
    g={"asset":{"version":"2.0","generator":"voxel-script"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],
       "materials":[{"name":"vertex_color","pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0,"roughnessFactor":0.9}}],
       "accessors":[],"bufferViews":[]}
    buf=bytearray()
    def acc(data,typ,comp=5126,target=None,mm=False):
        n={"SCALAR":1,"VEC3":3,"VEC4":4}[typ]
        while len(buf)%4: buf.append(0)
        off=len(buf); flat=[v for d in data for v in (d if n>1 else [d])]
        buf.extend(struct.pack('<%d%s'%(len(flat),'f' if comp==5126 else 'H'),*flat))
        bv={"buffer":0,"byteOffset":off,"byteLength":len(buf)-off}
        if target: bv["target"]=target
        g["bufferViews"].append(bv)
        a={"bufferView":len(g["bufferViews"])-1,"componentType":comp,"count":len(data),"type":typ}
        if mm:
            r=struct.unpack('<%df'%len(flat),buf[off:])
            a["min"]=[min(r[i::n]) for i in range(n)];a["max"]=[max(r[i::n]) for i in range(n)]
        g["accessors"].append(a);return len(g["accessors"])-1
    ids={}
    def add(node):
        i=len(g["nodes"]);d={"name":node.name};g["nodes"].append(d);ids[node.name]=(i,node)
        if any(node.pos): d["translation"]=list(node.pos)
        if node.boxes:
            P,Nm,C,I=[],[],[],[]
            for b in node.boxes:
                col=lin(b[2])
                for n,q in verts(b):
                    k=len(P);P+=q;Nm+=[n]*4;C+=[col]*4;I+=[k,k+1,k+2,k,k+2,k+3]
            g["meshes"].append({"name":node.name,"primitives":[{"attributes":{"POSITION":acc(P,"VEC3",target=34962,mm=True),
                "NORMAL":acc(Nm,"VEC3",target=34962),"COLOR_0":acc(C,"VEC4",target=34962)},"indices":acc(I,"SCALAR",5123,34963),"material":0}]})
            d["mesh"]=len(g["meshes"])-1
        if node.kids: d["children"]=[add(k) for k in node.kids]
        return i
    add(root)
    if anims:
        g["animations"]=[]
        for an,tracks in anims.items():
            a={"name":an,"samplers":[],"channels":[]}
            for (nn,path),keys in tracks.items():
                if nn not in ids: raise KeyError(nn)
                i,node=ids[nn]
                t=acc([k[0] for k in keys],"SCALAR",mm=True)
                if path=='rot': o=acc([quat(k[1]) for k in keys],"VEC4");p="rotation"
                else: o=acc([[b+v for b,v in zip(node.pos,k[1])] for k in keys],"VEC3");p="translation"
                a["samplers"].append({"input":t,"output":o,"interpolation":"LINEAR"})
                a["channels"].append({"sampler":len(a["samplers"])-1,"target":{"node":i,"path":p}})
            g["animations"].append(a)
    while len(buf)%4: buf.append(0)
    g["buffers"]=[{"byteLength":len(buf)}]
    j=json.dumps(g,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    with open(f'{OUT}/{fname}.glb','wb') as f:
        f.write(struct.pack('<III',0x46546C67,2,28+len(j)+len(buf))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(buf),0x004E4942)+buf)
    MODELS[fname]=root
MODELS={}

X=lambda a:(a,0,0)
def K(*pairs): return [(t,v if isinstance(v,tuple) else X(v)) for t,v in pairs]

def humanoid(name,skin,tunic,pants,armor,boot='3b2a1e'):
    root=N(name);body=N('body',parent=root)
    torso=N('torso',(0,0.7,0),body)
    torso.box((0,0.3,0),(0.46,0.6,0.28),tunic).box((0,0.38,0),(0.50,0.36,0.32),armor).box((0,0.04,0),(0.48,0.08,0.30),boot)
    head=N('head',(0,0.6,0),torso)
    head.box((0,0.2,0),(0.38,0.38,0.36),skin)
    for s in(-1,1): head.box((0.08*s,0.22,-0.185),(0.06,0.06,0.02),'1a1a1a')
    arms={}
    for side,s in(('l',-1),('r',1)):
        a=N('arm_'+side,(0.30*s,0.52,0),torso);arms[side]=a
        a.box((0,-0.14,0),(0.15,0.34,0.17),tunic).box((0,-0.40,0),(0.13,0.22,0.15),skin).box((0,0.02,0),(0.19,0.14,0.21),armor)
        l=N('leg_'+side,(0.13*s,0.7,0),body)
        l.box((0,-0.25,0),(0.19,0.50,0.21),pants).box((0,-0.59,-0.03),(0.21,0.22,0.29),boot)
    return root,torso,head,arms['l'],arms['r']

def sword(a,L=0.62,blade='d9dee3',hilt='c9a227'):
    a.box((0,-0.48,-0.05),(0.06,0.07,0.18),'5a3a1e').box((0,-0.48,-0.15),(0.24,0.07,0.05),hilt).box((0,-0.48,-0.18-L/2),(0.04,0.10,L),blade)
def bow(a,col='7a4a22'):
    y=-0.48
    a.box((0,y,0),(0.05,0.08,0.20),col)
    for s in(-1,1):
        a.box((0,y+0.04,0.22*s),(0.05,0.07,0.26),col).box((0,y+0.11,0.38*s),(0.05,0.07,0.12),col)
    a.box((0,y+0.14,0),(0.012,0.012,0.82),'eeeeee')

def anims_human(kind,dur,walk=0.7,amp=35):
    A={}
    A['idle-loop']={('torso','pos'):K((0,(0,0,0)),(0.8,(0,0.02,0)),(1.6,(0,0,0))),('arm_l','rot'):K((0,0),(0.8,4),(1.6,0)),('arm_r','rot'):K((0,0),(0.8,4),(1.6,0))}
    q=[0,walk/4,walk/2,walk*3/4,walk]
    sw=lambda s:K(*zip(q,[0,amp*s,0,-amp*s,0]))
    A['walk-loop']={('leg_l','rot'):sw(1),('leg_r','rot'):sw(-1),('arm_l','rot'):sw(-0.7),('arm_r','rot'):sw(0.7)}
    if kind=='swing':
        A['attack']={('arm_r','rot'):K((0,0),(0.08,140),(0.18,35),(dur,0)),('torso','rot'):K((0,0),(0.08,8),(0.18,-14),(dur,0))}
    else:
        A['attack']={('arm_l','rot'):K((0,0),(0.12,90),(dur*0.75,90),(dur,0)),
          ('arm_r','rot'):K((0,0),(0.12,90),(0.2,55),(dur*0.75,70),(dur,0)),('torso','rot'):K((0,0),(0.12,3),(dur,0))}
    A['down']={('body','rot'):K((0,0),(0.15,15),(0.5,90)),('body','pos'):K((0,(0,0,0)),(0.15,(0,0,0)),(0.5,(0,0.18,0)))}
    return A

# GENERAL
r,t,h,al,ar=humanoid('general','e8b88a','1f4fbf','2b2f45','e0b23c')
h.box((0,0.42,0),(0.44,0.14,0.42),'e0b23c').box((0,0.56,0.02),(0.08,0.16,0.34),'d62828').box((0,0.24,0.18),(0.42,0.26,0.06),'e0b23c')
t.box((0,0.14,0.20),(0.52,0.84,0.05),'c1121f')
sword(ar,0.78,'f4f7fa','e0b23c')
export('general',r,anims_human('swing',0.45))
# INFANTRY
r,t,h,al,ar=humanoid('soldier_infantry','e8b88a','2f6fd6','30415f','9aa5b1')
h.box((0,0.40,0),(0.43,0.14,0.41),'9aa5b1').box((0,0.24,-0.20),(0.06,0.20,0.04),'9aa5b1')
al.box((-0.12,-0.36,-0.04),(0.07,0.56,0.46),'2f6fd6').box((-0.165,-0.36,-0.04),(0.03,0.16,0.14),'e9ecef')
sword(ar)
export('soldier_infantry',r,anims_human('swing',0.5))
# ARCHER
r,t,h,al,ar=humanoid('soldier_archer','e8b88a','3a86c8','34495e','8a5a33')
h.box((0,0.41,0.02),(0.44,0.12,0.43),'2a9d8f').box((0,0.20,0.20),(0.42,0.40,0.07),'2a9d8f')
for s in(-1,1): h.box((0.21*s,0.22,0.03),(0.05,0.34,0.34),'2a9d8f')
t.box((0.12,0.38,0.23),(0.18,0.55,0.13),'6b4226',roll=18)
for d in(-0.05,0,0.05): t.box((0.02+d,0.72,0.23),(0.03,0.16,0.03),'f1f1f1')
bow(al)
export('soldier_archer',r,anims_human('bow',0.7))

# CAVALRY
def mounted(name,coat,mane,tunic,armor,skin):
    r=N(name);body=N('body',parent=r)
    horse=N('horse',(0,0.82,0),body)
    horse.box((0,0,0.02),(0.46,0.44,1.10),coat).box((0,0.24,0.02),(0.50,0.05,0.52),tunic).box((0,0.02,0.63),(0.12,0.46,0.12),mane)
    neck=N('neck',(0,0.12,-0.50),horse)
    neck.box((0,0.24,-0.08),(0.24,0.52,0.28),coat).box((0,0.50,-0.26),(0.26,0.26,0.46),coat).box((0,0.30,0.08),(0.08,0.52,0.08),mane)
    for s in(-1,1):
        neck.box((0.08*s,0.68,-0.10),(0.06,0.14,0.08),coat).box((0.135*s,0.55,-0.32),(0.02,0.06,0.06),'111111')
    for nm,x,z in(('leg_fl',-0.16,-0.40),('leg_fr',0.16,-0.40),('leg_bl',-0.16,0.44),('leg_br',0.16,0.44)):
        l=N(nm,(x,0.68,z),body);l.box((0,-0.28,0),(0.14,0.56,0.16),coat).box((0,-0.62,0),(0.16,0.12,0.18),'222222')
    torso=N('torso',(0,0.27,0.05),horse)
    torso.box((0,0.28,0),(0.42,0.54,0.26),tunic).box((0,0.34,0),(0.46,0.34,0.30),armor)
    head=N('head',(0,0.55,0),torso)
    head.box((0,0.19,0),(0.34,0.34,0.32),skin).box((0,0.38,0),(0.39,0.13,0.37),armor).box((0,0.52,0.02),(0.07,0.18,0.20),tunic)
    for s in(-1,1):
        head.box((0.07*s,0.20,-0.165),(0.05,0.05,0.02),'1a1a1a')
        torso.box((0.29*s,0.0,-0.04),(0.14,0.20,0.40),'30415f').box((0.31*s,-0.24,-0.18),(0.13,0.38,0.16),'3b2a1e')
    al=N('arm_l',(-0.28,0.48,0),torso);ar=N('arm_r',(0.28,0.48,0),torso)
    for a in(al,ar): a.box((0,-0.14,0),(0.14,0.32,0.16),tunic).box((0,-0.38,0),(0.12,0.20,0.14),skin)
    ar.box((0.04,-0.44,-0.55),(0.06,0.06,1.70),'8a5a33').box((0.04,-0.44,-1.48),(0.09,0.09,0.20),'d9dee3').box((0.04,-0.37,-1.22),(0.02,0.14,0.24),'e9c46a')
    al.box((-0.11,-0.28,-0.02),(0.06,0.42,0.36),armor)
    return r
def anims_mounted(dur,walk,lunge):
    q=[0,walk/4,walk/2,walk*3/4,walk]
    sw=lambda s,a=32:K(*zip(q,[0,a*s,0,-a*s,0]))
    return {'idle-loop':{('neck','rot'):K((0,0),(1.0,-7),(2.0,0))},
      'walk-loop':{('leg_fl','rot'):sw(1),('leg_br','rot'):sw(1),('leg_fr','rot'):sw(-1),('leg_bl','rot'):sw(-1),
        ('horse','pos'):K(*zip(q,[(0,0,0),(0,0.05,0),(0,0,0),(0,0.05,0),(0,0,0)])),('neck','rot'):sw(0.2)},
      'attack':{('arm_r','pos'):K((0,(0,0,0)),(0.08,(0,0,0.22)),(0.2,(0,0,-lunge)),(dur,(0,0,0))),
        ('torso','rot'):K((0,0),(0.08,8),(0.2,-18),(dur,0))},
      'down':{('body','rot'):K((0,(0,0,0)),(0.6,(0,0,90))),('body','pos'):K((0,(0,0,0)),(0.6,(0,0.25,0)))}}
export('soldier_cavalry',mounted('soldier_cavalry','8b5a2b','2b1b0e','2456b8','aab4be','e8b88a'),anims_mounted(0.55,0.55,0.35))

# ENEMIES
r,t,h,al,ar=humanoid('enemy_melee','6a9a3a','7a2e2e','4a3728','5b4636')
for s in(-1,1): h.box((0.25*s,0.24,0),(0.14,0.09,0.06),'6a9a3a').box((0.10*s,0.07,-0.19),(0.05,0.10,0.04),'f5f0dc')
h.box((0,0.29,-0.19),(0.30,0.05,0.03),'b00020')
ar.box((0,-0.48,-0.22),(0.08,0.08,0.45),'5a3a1e').box((0,-0.48,-0.55),(0.20,0.20,0.30),'6f4a2a')
for dx,dy in((0.13,0),(-0.13,0),(0,0.13),(0,-0.13)): ar.box((dx,-0.48+dy,-0.58),(0.06,0.06,0.06),'c0c0c0')
export('enemy_melee',r,anims_human('swing',0.6,0.8))
r,t,h,al,ar=humanoid('enemy_ranged','8aa84f','5a2a6e','3d2b45','4a3728')
h.box((0,0.42,0.02),(0.44,0.12,0.43),'3c1a4a').box((0,0.58,0.08),(0.22,0.22,0.22),'3c1a4a').box((0,0.20,0.20),(0.42,0.40,0.07),'3c1a4a')
for s in(-1,1): h.box((0.25*s,0.22,0),(0.14,0.08,0.06),'8aa84f')
t.box((-0.10,0.36,0.23),(0.18,0.52,0.13),'2b1b12',roll=-18)
bow(al,'3b2416')
export('enemy_ranged',r,anims_human('bow',0.8,0.85))

# BOSS: giant war boar + warlord (body radius 1.5 m)
r=N('enemy_boss');body=N('body',parent=r)
boar=N('horse',(0,1.35,0),body)
boar.box((0,0,0.1),(1.50,1.20,2.20),'4a2f27').box((0,0.10,-0.55),(1.70,1.35,0.90),'5c3a2e').box((0,0.66,0.25),(1.55,0.14,1.10),'8b0000').box((0,0.15,1.30),(0.18,0.55,0.18),'2b1b14')
for z in(-0.75,-0.40,-0.05): boar.box((0,0.85,z),(0.16,0.34,0.20),'1c120d')
neck=N('neck',(0,-0.05,-1.0),boar)
neck.box((0,0,-0.40),(1.05,0.95,0.85),'5c3a2e').box((0,-0.18,-0.95),(0.62,0.50,0.40),'b5736a')
for s in(-1,1):
    neck.box((0.46*s,-0.30,-0.95),(0.16,0.16,0.50),'efe6cc').box((0.46*s,-0.08,-1.16),(0.14,0.36,0.14),'efe6cc')
    neck.box((0.30*s,0.18,-0.84),(0.18,0.12,0.04),'ffb000').box((0.45*s,0.58,-0.25),(0.24,0.36,0.14),'4a2f27').box((0.15*s,-0.14,-1.16),(0.10,0.12,0.03),'3a1f1c')
for nm,x,z in(('leg_fl',-0.55,-0.65),('leg_fr',0.55,-0.65),('leg_bl',-0.55,0.85),('leg_br',0.55,0.85)):
    l=N(nm,(x,0.90,z),body);l.box((0,-0.34,0),(0.44,0.75,0.48),'3b241d').box((0,-0.80,-0.03),(0.48,0.20,0.54),'1c120d')
t=N('torso',(0,0.72,0.20),boar)
t.box((0,0.50,0),(0.95,1.00,0.60),'5b7f2e').box((0,0.60,0),(1.02,0.70,0.66),'3a3a40').box((0,0.06,0),(0.99,0.14,0.64),'c9a227')
h=N('head',(0,1.00,0),t)
h.box((0,0.36,0),(0.66,0.64,0.60),'6a9a3a').box((0,0.72,0),(0.76,0.24,0.70),'3a3a40')
for s in(-1,1):
    h.box((0.48*s,0.82,0),(0.24,0.14,0.14),'efe6cc').box((0.57*s,1.02,0),(0.12,0.30,0.12),'efe6cc')
    h.box((0.15*s,0.44,-0.31),(0.14,0.08,0.02),'ff2a2a').box((0.18*s,0.14,-0.31),(0.09,0.18,0.06),'efe6cc')
    t.box((0.66*s,0.92,0),(0.46,0.32,0.62),'8b0000').box((0.66*s,1.16,0),(0.14,0.20,0.14),'d9dee3')
al=N('arm_l',(-0.66,0.82,0),t);ar=N('arm_r',(0.66,0.82,0),t)
for a in(al,ar): a.box((0,-0.30,0),(0.32,0.62,0.36),'5b7f2e').box((0,-0.76,0),(0.28,0.40,0.32),'6a9a3a')
ar.box((0.05,-0.90,-0.75),(0.14,0.14,1.90),'3b2416').box((0.05,-0.90,-1.60),(0.14,1.00,0.52),'9aa0a6').box((0.05,-0.90,-1.90),(0.10,0.60,0.14),'d9dee3')
A=anims_mounted(0.8,1.0,0.3)
A['attack']={('arm_r','rot'):K((0,0),(0.15,145),(0.3,30),(0.8,0)),('torso','rot'):K((0,0),(0.15,10),(0.3,-20),(0.8,0))}
A['down']={('body','rot'):K((0,(0,0,0)),(0.9,(0,0,90))),('body','pos'):K((0,(0,0,0)),(0.9,(0,0.8,0)))}
export('enemy_boss',r,A)

# PROPS
def col(parent,name,c,sz): N(name+'-colonly',parent=parent).box(c,sz,'ff00ff')
r=N('arrow')
r.box((0,0,0),(0.035,0.035,0.70),'8a5a33').box((0,0,-0.39),(0.09,0.09,0.12),'c8cdd2').box((0,0,0.30),(0.14,0.015,0.16),'f1f1f1').box((0,0,0.30),(0.015,0.14,0.16),'f1f1f1')
export('arrow',r)
r=N('treasure_chest')
base=N('base',parent=r)
base.box((0,0.25,0),(0.90,0.50,0.60),'8a5a2b').box((0,0.51,0),(0.78,0.03,0.48),'ffd23f')
for x in(-0.33,0.33): base.box((x,0.25,0),(0.09,0.52,0.63),'c9a227')
lid=N('lid',(0,0.52,0.30),r)
lid.box((0,0.10,-0.30),(0.92,0.20,0.62),'9c6b34').box((0,0.02,-0.625),(0.16,0.20,0.04),'ffd23f')
for x in(-0.33,0.33): lid.box((x,0.11,-0.30),(0.09,0.22,0.65),'c9a227')
col(r,'chest',(0,0.36,0),(0.92,0.72,0.62))
export('treasure_chest',r,{'closed':{('lid','rot'):K((0,0),(0.1,0))},'open':{('lid','rot'):K((0,0),(0.4,110),(0.55,100))}})
r=N('camp_tent')
for i in range(8):
    w=2.6*(1-i/8); r.box((0,0.11+i*0.22,0),(w,0.22,2.4),'d8c9a3' if i<7 else '2456b8')
for i in range(5): r.box((0,0.10+i*0.20,-1.21),(0.9*(1-i/5.5),0.20,0.04),'4a3b28')
col(r,'tent',(0,0.7,0),(2.2,1.4,2.4))
export('camp_tent',r)
r=N('camp_fire')
for a in range(8):
    r.box((0.55*math.cos(a*math.pi/4),0.09,0.55*math.sin(a*math.pi/4)),(0.24,0.18,0.24),'7d7f82')
for y in(0,60,120): r.box((0,0.12,0),(0.85,0.12,0.14),'5a3a1e',yaw=y)
f=N('flame',(0,0.18,0),r)
f.box((0,0.14,0),(0.36,0.28,0.36),'e85d04').box((0.03,0.36,0),(0.22,0.24,0.22),'faa307').box((0,0.55,0.02),(0.11,0.16,0.11),'ffdd57')
export('camp_fire',r,{'burn-loop':{('flame','rot'):K((0,(0,0,0)),(0.15,(0,30,5)),(0.3,(0,60,-5)),(0.45,(0,90,0))),
  ('flame','pos'):K((0,(0,0,0)),(0.15,(0,0.05,0)),(0.3,(0,-0.02,0)),(0.45,(0,0,0)))}})
r=N('camp_banner')
r.box((0,1.5,0),(0.12,3.0,0.12),'6b4a2b').box((0,3.06,0),(0.20,0.14,0.20),'e0b23c').box((0.45,2.86,0),(0.90,0.07,0.07),'6b4a2b')
f=N('flag',(0.45,2.83,0),r)
f.box((0,-0.50,0),(0.80,1.00,0.04),'1f4fbf').box((0,-0.45,0),(0.30,0.30,0.06),'e0b23c',roll=45)
export('camp_banner',r,{'sway-loop':{('flag','rot'):K((0,0),(0.8,9),(1.6,0),(2.4,-9),(3.2,0))}})
r=N('camp_zone_ring')
for i in range(64):
    a=i*2*math.pi/64
    r.box((7.95*math.sin(a),0.02,7.95*math.cos(a)),(0.55,0.04,0.10),'4cc9f0',yaw=math.degrees(a))
export('camp_zone_ring',r)
r=N('monster_totem')
r.box((0,0.9,0),(0.26,1.8,0.26),'5a3a1e').box((0,1.95,0),(0.55,0.45,0.45),'e8e0c8').box((0,1.68,-0.02),(0.34,0.14,0.36),'d8cfb4')
for s in(-1,1): r.box((0.13*s,2.0,-0.23),(0.14,0.13,0.02),'b00020').box((0.38*s,2.22,0),(0.14,0.34,0.14),'3b2416',roll=-35*s)
r.box((0,1.3,0),(0.95,0.10,0.10),'5a3a1e').box((0.34,0.98,0),(0.28,0.55,0.04),'7a2e2e')
col(r,'totem',(0,0.9,0),(0.3,1.8,0.3))
export('monster_totem',r)
r=N('boss_lair')
for s in(-1,1):
    r.box((3.2*s,1.8,0),(1.6,3.6,1.6),'55545c').box((3.2*s,3.9,0),(1.2,0.6,1.2),'66656e').box((2.35*s,2.4,-0.82),(0.24,0.34,0.10),'ff7b00')
    r.box((2.2*s,4.2,0),(0.3,1.0,0.3),'efe6cc',roll=30*s)
r.box((0,4.6,0),(7.6,0.9,1.4),'4a4950').box((0,4.6,-0.85),(1.1,0.9,0.35),'e8e0c8')
for s in(-1,1): r.box((0.25*s,4.7,-1.04),(0.25,0.22,0.03),'b00020')
col(r,'pillar_left',(-3.2,2.1,0),(1.6,4.2,1.6));col(r,'pillar_right',(3.2,2.1,0),(1.6,4.2,1.6))
export('boss_lair',r)
r=N('wall_segment')
for row in range(4):
    off=0.5 if row%2 else 0
    x=-2.0
    for w in ([0.5,1,1,1,0.5] if off else [1,1,1,1]):
        r.box((x+w/2,0.25+row*0.5,0),(w-0.03,0.47,1.0),'8d8f94' if (row+int(x*2))%2 else '7b7d83');x+=w
r.box((0,1.0,0),(3.94,1.94,0.90),'5f6065')
col(r,'wall',(0,1.0,0),(4,2,1))
export('wall_segment',r)
r=N('rock')
r.box((0,0.45,0),(1.5,0.9,1.2),'7b7d83',yaw=12).box((0.35,0.95,-0.1),(0.8,0.5,0.8),'8d8f94',yaw=-20).box((-0.7,0.25,0.35),(0.7,0.5,0.6),'6c6e73',yaw=30)
col(r,'rock',(0,0.6,0),(1.6,1.2,1.3))
export('rock',r)
r=N('tree')
r.box((0,0.8,0),(0.4,1.6,0.4),'6b4a2b').box((0,1.9,0),(2.0,0.8,2.0),'2d6a4f').box((0,2.6,0),(1.4,0.7,1.4),'40916c').box((0,3.2,0),(0.8,0.6,0.8),'52b788')
col(r,'trunk',(0,0.8,0),(0.45,1.6,0.45))
export('tree',r)
r=N('ground_tile')
r.box((0,-0.1,0),(10,0.2,10),'6a994e')
for x,z in((-3,-2),(1,3),(3.5,-3.5),(-1.5,1),(2,0),(-4,4)): r.box((x,0.001,z),(0.7,0.004,0.7),'5f8d46')
col(r,'ground',(0,-0.1,0),(10,0.2,10))
export('ground_tile',r)
print(len(MODELS))

# preview
from PIL import Image, ImageDraw, ImageFont
def tris(node,off,out):
    if node.name.endswith('-colonly'): return
    p=tuple(a+b for a,b in zip(off,node.pos))
    for b in node.boxes:
        for n,q in verts(b): out.append((n,[tuple(a+c for a,c in zip(v,p)) for v in q],b[2]))
    for k in node.kids: tris(k,p,out)
def render(root,S=360):
    F=[];tris(root,(0,0,0),F)
    ay,ax=math.radians(215),math.radians(28)
    def view(v):
        x,y,z=v;x,z=x*math.cos(ay)+z*math.sin(ay),-x*math.sin(ay)+z*math.cos(ay)
        y,z=y*math.cos(ax)-z*math.sin(ax),y*math.sin(ax)+z*math.cos(ax)
        return x,y,z
    V=[(view(n),[view(v) for v in q],c) for n,q,c in F]
    xs=[v[0] for _,q,_ in V for v in q];ys=[v[1] for _,q,_ in V for v in q]
    s=(S-40)/max(max(xs)-min(xs),max(ys)-min(ys));cx=(max(xs)+min(xs))/2;cy=(max(ys)+min(ys))/2
    W=S*2;im=Image.new('RGB',(W,W),'#e9ecef')
    import numpy as np
    zb=np.full((W,W),-1e9);px=np.array(im)
    for n,q,c in V:
        if n[2]<=0: continue
        sh=0.55+0.45*max(0,(n[0]*-0.3+n[1]*0.7+n[2]*0.65))
        rgb=[min(255,int(int(c[i:i+2],16)*sh)) for i in (0,2,4)]
        P=[((v[0]-cx)*s*2+W/2,W/2-(v[1]-cy)*s*2,v[2]) for v in q]
        for tri in((P[0],P[1],P[2]),(P[0],P[2],P[3])):
            (x0,y0,z0),(x1,y1,z1),(x2,y2,z2)=tri
            d=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2)
            if abs(d)<1e-9: continue
            a0,a1=max(int(min(x0,x1,x2)),0),min(int(max(x0,x1,x2))+2,W);b0,b1=max(int(min(y0,y1,y2)),0),min(int(max(y0,y1,y2))+2,W)
            if a0>=a1 or b0>=b1: continue
            gx,gy=np.meshgrid(np.arange(a0,a1),np.arange(b0,b1))
            l0=((y1-y2)*(gx-x2)+(x2-x1)*(gy-y2))/d;l1=((y2-y0)*(gx-x2)+(x0-x2)*(gy-y2))/d;l2=1-l0-l1
            z=l0*z0+l1*z1+l2*z2
            m=(l0>=-1e-4)&(l1>=-1e-4)&(l2>=-1e-4)&(z>zb[b0:b1,a0:a1])
            zb[b0:b1,a0:a1][m]=z[m];px[b0:b1,a0:a1][m]=rgb
    return Image.fromarray(px).resize((S,S),Image.LANCZOS)
names=list(MODELS);S=360;C=4
sheet=Image.new('RGB',(S*C,S*((len(names)+C-1)//C)),'#e9ecef');d=ImageDraw.Draw(sheet)
for i,nm in enumerate(names):
    x,y=(i%C)*S,(i//C)*S;sheet.paste(render(MODELS[nm]),(x,y));d.text((x+10,y+8),nm+'.glb',fill='black',font=ImageFont.load_default(18))
sheet.save('preview.png')
