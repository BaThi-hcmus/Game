"""Model làng cho UC48. Cần gen_swamp.py cùng thư mục. Chạy: python3 gen_village.py [thư_mục]"""
import math, random, os, sys, json
import numpy as np
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"gen_swamp.py")).read().replace('__name__ == "__main__"','False')
     .replace('OUT = sys.argv[1] if len(sys.argv) > 1 else "models"','OUT = sys.argv[1] if len(sys.argv) > 1 else "village"'))
C.update({"thatch":"#b39a55","thatch_d":"#8c753c","wall":"#a58a66","wall_d":"#836a4a","cloth_g":"#7d8c6a",
 "robe":"#6b5a7a","hair":"#d9d6cc","straw":"#d8bd6a","clay":"#9c5b3c","path":"#8d7450","veg":"#5f8f3a","fire":"#f28a2e","rope":"#c2ad7d"})

# ---------- người ----------
def person(name, shirt, pants, old=False, sit=False):
    root = Node(name); rig = root.child("rig"); hip = .5 if sit else .65
    body = rig.child("body",(0,hip,0))
    def b(n,col,x,y,z,w,d,h): n.box(col,x,y,z,w,d,h)
    b(body,shirt,0,0,0,.58,.36,.65); b(body,"rope",0,0,0,.61,.39,.08)
    head = body.child("head",(0,.65,0)); b(head,"skin",0,0,0,.42,.4,.4)
    for x in (-.1,.1): b(head,"dark",x,.24,-.205,.07,.02,.06)
    if old:
        b(head,"hair",0,.34,.03,.45,.43,.12); b(head,"hair",0,.02,.19,.44,.08,.34)
        b(head,"hair",0,-.28,-.21,.3,.07,.38); b(head,"hair",0,.11,-.22,.36,.05,.07)
        for x in (-.1,.1): b(head,"hair",x,.31,-.21,.13,.04,.04)
        b(head,"wood_d",0,.46,.03,.2,.2,.12)
    else:  # nón lá
        head.box("straw",0,.34,0,.86,.86,.13,.5,.5); head.box("straw",0,.47,0,.5,.5,.13,.06,.06)
        b(head,"dark",0,.28,.2,.4,.04,.1)
    for nm,x in (("leg_l",-.15),("leg_r",.15)):
        l = rig.child(nm,(x,hip,0))
        if sit: b(l,pants,0,-.14,-.22,.24,.66,.24); b(l,pants,0,-.5,-.45,.22,.22,.38); b(l,"skin",0,-.5,-.5,.22,.32,.08)
        else: b(l,pants,0,-.5,0,.24,.28,.5); b(l,"skin",0,-.65,-.03,.22,.34,.16)
    for nm,x in (("arm_l",-.4),("arm_r",.4)):
        a = body.child(nm,(x,.57,0)); b(a,shirt,0,-.3,0,.2,.24,.36); b(a,"skin",0,-.56,0,.17,.2,.27)
        if old and nm=="arm_r":
            b(a,"wood",0,-.5 if not sit else -.55,-.3,.08,.08,1.15); b(a,"wood_d",0,.62,-.3,.16,.16,.14)
        if name=="farmer" and nm=="arm_r":
            rod = a.child("fishing_rod",(0,-.54,0))
            rod.beam("wood_d",(0,0,0),(0,.75,-1.9),.04)
            rod.beam("rope",(0,.75,-1.9),(0,-.65,-1.95),.015)
    return root
def clips(specs):
    out = []
    for name,times,d in specs:
        full = {(n,a):[0]*len(times) for n,a in (("leg_l","x"),("leg_r","x"),("arm_l","x"),("arm_r","x"),("arm_r","z"),("body","x"),("head","y"))}
        full.pop(("arm_r","x") if ("arm_r","z") in d else ("arm_r","z"))
        full.update(d); out.append((name,times,full))
    return out
def farmer():
    w=[0,30,0,-30,0]; wn=[-v for v in w]
    return person("farmer","cloth_g","pants"), clips([
     ("idle",[0,1,2],{("arm_l","x"):[0,5,0],("arm_r","x"):[0,5,0],("head","y"):[-8,8,-8]}),
     ("sit_fish",[0,1.2,2.4],{("leg_l","x"):[82,82,82],("leg_r","x"):[82,82,82],("body","x"):[8,11,8],("arm_l","x"):[35,38,35],("arm_r","x"):[58,64,58],("head","y"):[-5,6,-5]}),
     ("walk",[0,.2,.4,.6,.8],{("leg_l","x"):w,("leg_r","x"):wn,("arm_l","x"):wn,("arm_r","x"):w}),
     ("talk",[0,.4,.8,1.2],{("arm_r","x"):[20,55,30,20],("head","y"):[0,6,-6,0]}),
     ("wave",[0,.3,.6,.9],{("arm_r","z"):[150,120,160,150]})])
def elder():
    legs={("leg_l","x"):[0,0,0],("leg_r","x"):[0,0,0]}
    return person("village_elder","robe","pants",old=True,sit=True), clips([
     ("sit_idle",[0,1.5,3],{**legs,("body","x"):[-4,-7,-4],("arm_l","x"):[30,32,30],("arm_r","x"):[10,10,10]}),
     ("sit_talk",[0,.7,1.4],{**legs,("body","x"):[-4,-2,-4],("arm_l","x"):[35,75,35],("arm_r","x"):[10,10,10],("head","y"):[-6,8,-6]})])

# ---------- nhà cửa ----------
def thatch_roof(n, y, w, d, h, seed):
    """Mái tranh dốc hai phía, nóc theo trục X."""
    rnd = random.Random(seed)
    for i in range(5):
        k = 1-i*.19
        n.box("thatch" if i%2==0 else "thatch_d",0,y+i*h/5,0,w-i*.12,d*k,h/5+.02,w-i*.12-.1,d*(k-.19)+.05)
    n.box("thatch_d",0,y+h,0,w-.5,.22,.14)
    for _ in range(14):  # tua rơm rủ, mái cũ lởm chởm
        x = rnd.uniform(-w/2+.2,w/2-.2); s = rnd.choice((-1,1))
        n.box("thatch_d",x,y-rnd.uniform(.08,.22),s*(d/2-.06),.22,.1,.26)
def hut(name, w, d, h, wall, seed, porch=False):
    n = Node(name); rnd = random.Random(seed)
    n.box("wall_d",0,0,0,w+.3,d+.3,.22)
    n.box(wall,0,.22,0,w,d,h)
    for x in (-w/2,0,w/2):
        for z in (-d/2,d/2): n.box("wood_d",x,.22,z,.16,.16,h)
    for y in (.22+h*.5, .22+h-.1): n.box("wood_d",0,y,-d/2-.02,w,.06,.08)
    for _ in range(7):  # vách trát bùn loang lổ
        side = rnd.choice((-1,1)); n.box("wall_d",side*(w/2+.011),rnd.uniform(.4,h-.4),rnd.uniform(-d/3,d/3),.02,rnd.uniform(.3,.7),rnd.uniform(.25,.5))
    n.box("wood_d",-w*.2,.22,-d/2-.04,1.06,.06,1.62); n.box("dark",-w*.2,.22,-d/2-.07,.86,.04,1.5)
    n.box("wood_d",w*.25,1.0,-d/2-.04,.74,.06,.62); n.box("dark",w*.25,1.07,-d/2-.07,.6,.04,.48)
    for dx in (-.14,.14): n.box("bamboo_d",w*.25+dx,1.07,-d/2-.1,.05,.04,.48)
    thatch_roof(n,.22+h,w+.9,d+1.0,1.3,seed)
    if porch:
        for x in (-w/2,w/2): n.box("bamboo",x,.0,-d/2-1.2,.12,.12,1.9)
        n.box("thatch",0,1.9,-d/2-.75,w+.5,1.2,.14)
    return n
def storehouse():
    n = Node("storehouse"); w,d = 5.6,3.8
    for x in (-2.6,0,2.6):
        for z in (-1.7,1.7): n.box("stone_d",x,0,z,.4,.4,.4)
    n.box("wood_d",0,.4,0,w,d,.14)
    for i in range(14):
        x = -w/2+.2+i*.4
        if not 5 <= i <= 8: n.box("wood" if i%3 else "wood_rot",x,.54,-d/2+.08,.38,.14,1.9)
        n.box("wood" if i%4 else "wood_rot",x,.54,d/2-.08,.38,.14,1.9)
    for x in (-w/2+.07,w/2-.07): n.box("wood",x,.54,0,.14,d-.3,1.9)
    n.box("dark",0,.54,-d/2+.3,1.6,.1,1.7)
    for x in (-.86,.86): n.box("wood_d",x,.54,-d/2,.12,.18,1.85)
    n.box("wood_l",0,.2,-d/2-.45,1.5,.7,.16); thatch_roof(n,2.44,w+.8,d+.9,1.4,11)
    return n
def big_tree():
    n = Node("big_tree")
    n.box("wood_d",0,0,0,1.5,1.5,3.4,1.0,1.0)
    for a in range(6):  # rễ nổi
        t = a*math.pi/3+.3; n.beam("wood_d",(math.cos(t)*.5,.5,math.sin(t)*.5),(math.cos(t)*1.7,.02,math.sin(t)*1.7),.34)
    for a,b in (((0,2.6,0),(2.2,4.4,.3)),((0,2.8,0),(-2.1,4.6,-.4)),((0,3.0,0),(.3,5.0,1.9)),((0,3.2,0),(-.2,5.2,-1.7))):
        n.beam("wood_d",a,b,.4)
    rnd = random.Random(4)
    for x,y,z,s in ((0,5.0,0,3.6),(2.4,4.2,.4,2.4),(-2.3,4.5,-.4,2.5),(.3,4.8,2.1,2.3),(-.2,5.0,-1.9,2.3),(0,6.3,0,2.2)):
        n.box("leaf",x,y,z,s,s,s*.45,s*.75,s*.75); n.box("croc",x+.2,y+s*.45,z-.1,s*.62,s*.62,s*.18,s*.35,s*.35)
    for _ in range(12):  # rễ phụ rủ
        x,z = rnd.uniform(-2.8,2.8), rnd.uniform(-2.2,2.2)
        if abs(x)+abs(z) > 1.8: n.box("wood_rot",x,4.3-rnd.uniform(.6,1.6),z,.05,.05,1.6)
    return n
def gate():
    n = Node("village_gate")  # lối đi rộng 5 m
    for x in (-2.8,2.8):
        n.box("stone_d",x,0,0,.7,.7,.4); n.box("wood_d",x,.4,0,.42,.42,3.2)
    n.box("wood",0,3.2,0,6.6,.3,.28); n.box("wood_d",0,2.65,0,5.6,.16,.18)
    n.box("wood_l",0,2.8,-.12,2.2,.1,.55)
    for i in range(5): n.box("dark",-.7+i*.35,2.95,-.19,.18,.03,.24)
    thatch_roof(n,3.5,7.0,1.4,.6,21)
    for x in (-2.2,2.2): n.beam("rope",(x,2.65,0),(x,2.2,0),.04); n.box("meat",x,1.9,0,.34,.34,.34,.2,.2)
    return n
def weapon_crate():
    n = Node("weapon_crate"); n.box("wood",0,0,0,1.6,.8,.6)
    for x in (-.7,.7): n.box("iron",x,0,0,.1,.84,.62)
    for i,x in enumerate((-.5,-.2,.1,.4)):
        n.beam("wood_l",(x,.3,0),(x+.12,1.0,.05),.06); n.box("tooth",x+.13,1.0,.05,.1,.06,.3,.02,.02)
    lid = n.child("lid",(0,.6,.4)); lid.box("wood_d",0,0,-.4,1.66,.86,.1); lid.box("iron",0,.1,-.8,.2,.06,.04)
    return n, [("open",[0,.6],{("lid","x"):[0,105]})]
# ---------- binh khí Nanh Phá Giáp (gốc ở chỗ tay cầm, mũi hướng -Z) ----------
def fang_weapon(name, back, front, tip, guard=False):
    n = Node(name); n.box("wood_d",0,-.03,(back-front)/2,.06,back+front,.06)
    n.beam("tooth",(0,0,-front),(0,.02,-front-tip*.6),.1); n.beam("tooth",(0,.02,-front-tip*.6),(0,.07,-front-tip),.05)
    n.box("rope",0,-.05,-front+.04,.11,.12,.1)
    if guard: n.box("iron",0,-.12,-.3,.24,.05,.24,.1,.02)
    return n
# ---------- đồ trong làng ----------
def well():
    n = Node("well")
    for x,z,w,d in ((0,-.6,1.4,.22),(0,.6,1.4,.22),(-.6,0,.22,1.0),(.6,0,.22,1.0)): n.box("stone",x,0,z,w,d,.75); n.box("stone_d",x,.75,z,w+.06,d+.06,.1)
    n.box("water",0,0,0,1.0,1.0,.35)
    for x in (-.62,.62): n.box("wood_d",x,.85,0,.14,.14,1.3)
    n.box("wood",0,1.95,0,1.5,.12,.12); n.beam("rope",(0,1.95,0),(0,1.2,0),.03); n.box("wood",0,.95,0,.3,.3,.28,.36,.36)
    return n
def fence():
    n = Node("fence_bamboo")  # dài 2 m theo X
    for i in range(8): n.box("bamboo_d" if i%3 else "straw",-.875+i*.25,0,0,.09,.09,.95+(i*5%3)*.09)
    for y in (.3,.75): n.box("wood_rot",0,y,.06,2.0,.06,.07)
    return n
def haystack():
    n = Node("hay_stack")
    for y,w,h in ((0,2.0,.7),(.7,1.9,.6),(1.3,1.4,.5),(1.8,.8,.4)):
        n.box("straw",0,y,0,w,w,h,w*.75,w*.75); n.box("thatch_d",0,y,0,w+.04,w*.6,.07)
    n.box("wood_d",0,2.1,0,.1,.1,.5)
    return n
def net_rack():
    n = Node("net_rack")
    for x in (-1.3,1.3): n.box("bamboo",x,0,0,.12,.12,1.8)
    n.box("bamboo_d",0,1.7,0,2.8,.1,.1)
    for i in range(9): n.beam("rope",(-1.1+i*.27,1.72,0),(-1.2+i*.3,.45,.08),.025)
    for y in (.6,.9,1.2,1.45): n.beam("rope",(-1.15,y,.05),(1.15,y-.05,.05),.025)
    for x in (-.6,.4): n.box("stone_l" if "stone_l" in C else "stone",x,.75,-.04,.34,.08,.14)
    return n
def jar():
    n = Node("water_jar")
    for x,z,s in ((0,0,1.0),(.75,.2,.7)):
        n.box("clay",x,0,z,.4*s,.4*s,.3*s,.66*s,.66*s); n.box("clay",x,.3*s,z,.66*s,.66*s,.35*s,.36*s,.36*s); n.box("dark",x,.65*s,z,.34*s,.34*s,.04)
    return n
def cart():
    n = Node("cart"); n.box("wood",0,.55,0,1.3,2.0,.12)
    for x in (-.65,.65):
        n.box("wood_d",x,.67,0,.08,2.0,.35)
        for a in range(4):
            t = a*math.pi/4; dy,dz = math.sin(t)*.5, math.cos(t)*.5
            n.beam("wood_rot",(x*1.2,.5-dy,.2-dz),(x*1.2,.5+dy,.2+dz),.1)
    for x in (-.45,.45): n.beam("wood_d",(x,.6,-1.0),(x,.15,-2.0),.09)
    n.box("straw",0,.67,.2,1.0,1.2,.35,.6,.8)
    return n
def garden():
    n = Node("vegetable_patch"); n.box("mud",0,0,0,3.0,2.2,.1)
    rnd = random.Random(12)
    for i in range(5):
        for j in range(3):
            if rnd.random() < .85:
                x,z = -1.2+i*.6, -.65+j*.65; n.box("veg",x,.1,z,.28,.28,rnd.uniform(.12,.3),.42,.42)
    return n
def firewood():
    n = Node("firewood_pile")
    for row,cnt in ((0,5),(1,4),(2,3)):
        for i in range(cnt):
            x = (i-(cnt-1)/2)*.27; n.box("wood",x,row*.23,0,.25,.9,.23); n.box("wood_l",x,row*.23+.04,-.46,.17,.02,.15)
    return n
def lantern():
    n = Node("lantern_post"); n.box("wood_d",0,0,0,.14,.14,2.3); n.box("wood_d",.25,2.15,0,.6,.1,.1)
    n.beam("rope",(.48,2.15,0),(.48,1.95,0),.03); n.box("fire",.48,1.6,0,.28,.28,.34); n.box("dark",.48,1.94,0,.34,.34,.08,.14,.14)
    return n
def seat():
    n = Node("elder_seat")  # mặt ngồi cao 0,36 m
    n.box("wood_d",0,0,0,.9,.8,.28,.8,.7); n.box("wood_l",0,.28,0,.78,.68,.08); return n
def path_tile():
    n = Node("path_tile"); rnd = random.Random(14); n.box("path",0,0,0,3,3,.03)
    for _ in range(12): n.box(rnd.choice(("stone_d","wall_d")),rnd.uniform(-1.3,1.3),.0,rnd.uniform(-1.3,1.3),.18,.14,.045)
    return n
def chicken():
    n = Node("chicken"); rig = n.child("rig"); rig.box("white",0,.18,0,.24,.34,.22); rig.box("clay",0,.3,.2,.1,.1,.2)
    h = rig.child("head",(0,.34,-.14)); h.box("white",0,0,-.02,.14,.14,.2); h.box("red",0,.2,-.02,.05,.1,.06); h.box("gold",0,.06,-.12,.06,.08,.05)
    for x in (-.06,.06): rig.box("gold",x,0,0,.04,.04,.18)
    return n, [("peck",[0,.25,.5,1.4],{("head","x"):[0,-75,0,0]})]

def build():
    out = [farmer(), elder(), weapon_crate(), chicken()]
    out += [(m,[]) for m in (big_tree(), gate(), storehouse(), hut("house_a",4.4,3.4,2.0,"wall",1,True),
        hut("house_b",5.2,3.6,2.1,"wood_rot",2), hut("house_small",3.2,2.8,1.8,"wall",3), well(), fence(), haystack(),
        net_rack(), jar(), cart(), garden(), firewood(), lantern(), seat(), path_tile(),
        fang_weapon("fang_spear",.6,1.0,.45), fang_weapon("fang_arrow",.3,.3,.16), fang_weapon("fang_lance",.8,1.5,.55,True))]
    return out

# ---------- bố cục: [model, x, z, rot_y độ]; cổng ở phía +Z ----------
def layout():
    L = [["village_gate",0,14,0],["big_tree",-6.5,16.5,0],["elder_seat",-4.6,15.6,180],["village_elder",-4.6,15.6,180],
     ["house_a",-10,6,-90],["house_b",10,6,90],["house_small",-11,-2,-90],["house_a",-10,-10,180],["house_b",0,-11,180],
     ["house_small",9,-11,180],["storehouse",11,-3,90],["weapon_crate",7.4,-3,90],["well",0,0,0],["net_rack",-5.5,9,25],
     ["water_jar",-6.6,4,0],["water_jar",6.8,8.4,0],["cart",6,11,-35],["hay_stack",13.5,11,0],["hay_stack",-14,11,0],
     ["vegetable_patch",-5,-5,0],["vegetable_patch",5,4,90],["firewood_pile",-13.6,-6,90],["firewood_pile",5,-12,0],
     ["lantern_post",-3.6,13,0],["lantern_post",3.6,13,180],["chicken",-3,3,40],["chicken",-2.2,4,-70],["chicken",3.5,-5,150]]
    L += [["path_tile",0,z,0] for z in (-6,-3,0,3,6,9,12,15,18)] + [["path_tile",x,-3,0] for x in (3,6)]
    L += [["fence_bamboo",x,14,0] for x in (-16,-14,-12,-10,-8,-6,-4,4,6,8,10,12,14,16)]
    L += [["fence_bamboo",x,-16,0] for x in range(-16,17,2)]
    L += [["fence_bamboo",x,z,90] for x in (-17,17) for z in range(-15,14,2)]
    return L
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ms = build()
    for m,a in ms: write_glb(m,a)
    json.dump({"note":"Toa do cuc bo (m), tam lang (0,0), cong o +Z. rot_y theo do.",
      "objects":[{"model":a,"x":b,"z":c,"rot_y":d} for a,b,c,d in layout()]}, open(f"{OUT}/village_layout.json","w"), indent=1)
    print(len(ms), sorted(m.name for m,_ in ms))
