#!/usr/bin/env python3
"""Sinh cac model kien truc Thanh Dich phuc tap (.glb) theo refs/anh_thanh_dich:
  - citadel_tower_round.glb : thap tron 10 canh co de loe, hanh lang lo chau mai, 4 gai nga, mai non 2 tang
  - citadel_wall_segment.glb: doan tuong dai 1m (scale theo chieu dai canh) co loi di tren dinh & lo chau mai
  - citadel_gatehouse.glb   : cong doi rong 21m (cua mo 8m cho 500 quan), 2 thap lon, co do, dau lau mat do, canh sat
  - citadel_inner_stair.glb : bac thang da rong 11m len nen noi thanh +2.5m
  - citadel_main_hall.glb   : Nha Chinh nhieu canh phuc tap (22x18x17m): dien chinh 3 tang, 2 canh ben, 4 thap goc, 2 thap tien sanh, co do, cua so sang
"""
import json, math, os, struct

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "citadel")


def sub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(v):
    l = math.sqrt(v[0]**2+v[1]**2+v[2]**2) or 1.0
    return (v[0]/l, v[1]/l, v[2]/l)


class Mesh:
    def __init__(self): self.mats = {}

    def tri(self, mat, a, b, c):
        n = norm(cross(sub(b, a), sub(c, a)))
        pos, nor = self.mats.setdefault(mat, ([], []))
        for p in (a, b, c):
            pos.append(p); nor.append(n)

    def quad(self, mat, a, b, c, d):
        self.tri(mat, a, b, c); self.tri(mat, a, c, d)


def box(m, mat, cx, cy, cz, sx, sy, sz, rot_y=0.0):
    hx, hy, hz = sx*0.5, sy*0.5, sz*0.5
    ca, sa = math.cos(rot_y), math.sin(rot_y)
    def pt(lx, ly, lz):
        return (cx + lx*ca + lz*sa, cy + ly, cz - lx*sa + lz*ca)
    p000, p100, p101, p001 = pt(-hx,-hy,-hz), pt(hx,-hy,-hz), pt(hx,-hy,hz), pt(-hx,-hy,hz)
    p010, p110, p111, p011 = pt(-hx,hy,-hz), pt(hx,hy,-hz), pt(hx,hy,hz), pt(-hx,hy,hz)
    m.quad(mat, p001, p101, p111, p011)  # +Z
    m.quad(mat, p100, p000, p010, p110)  # -Z
    m.quad(mat, p101, p100, p110, p111)  # +X
    m.quad(mat, p000, p001, p011, p010)  # -X
    m.quad(mat, p011, p111, p110, p010)  # +Y
    m.quad(mat, p000, p100, p101, p001)  # -Y


def cyl(m, mat, cx, cz, y0, y1, r0, r1, sides=10, cap_top=True, cap_bot=True):
    r_b, r_t = [], []
    for i in range(sides):
        a = i * math.tau / sides
        ca, sa = math.cos(a), math.sin(a)
        r_b.append((cx + ca*r0, y0, cz + sa*r0))
        r_t.append((cx + ca*r1, y1, cz + sa*r1))
    for i in range(sides):
        j = (i+1) % sides
        m.quad(mat, r_b[j], r_b[i], r_t[i], r_t[j])
    if cap_top and r1 > 0.001:
        top = (cx, y1, cz)
        for i in range(sides):
            m.tri(mat, r_t[(i+1)%sides], r_t[i], top)
    if cap_bot and r0 > 0.001:
        bot = (cx, y0, cz)
        for i in range(sides):
            m.tri(mat, r_b[i], r_b[(i+1)%sides], bot)


def cone(m, mat, cx, cz, y0, y1, r, sides=10):
    apex = (cx, y1, cz)
    ring = [(cx + math.cos(i*math.tau/sides)*r, y0, cz + math.sin(i*math.tau/sides)*r) for i in range(sides)]
    for i in range(sides):
        j = (i+1) % sides
        m.tri(mat, ring[j], ring[i], apex)
    bot = (cx, y0, cz)
    for i in range(sides):
        m.tri(mat, ring[i], ring[(i+1)%sides], bot)


def gable_roof(m, mat, cx, y0, cz, sx, sy, sz, axis="x"):
    """Mai nha doc 2 mai (axis='x' -> dinh chay doc truc X)."""
    hx, hz = sx*0.5, sz*0.5
    if axis == "x":
        l0, l1 = (cx-hx, y0+sy, cz), (cx+hx, y0+sy, cz)
        fl, fr, bl, br = (cx-hx, y0, cz+hz), (cx+hx, y0, cz+hz), (cx-hx, y0, cz-hz), (cx+hx, y0, cz-hz)
        m.quad(mat, fl, fr, l1, l0)
        m.quad(mat, br, bl, l0, l1)
        m.tri(mat, bl, fl, l0)
        m.tri(mat, fr, br, l1)
    else:
        l0, l1 = (cx, y0+sy, cz-hz), (cx, y0+sy, cz+hz)
        fl, fr, bl, br = (cx-hx, y0, cz+hz), (cx+hx, y0, cz+hz), (cx-hx, y0, cz-hz), (cx+hx, y0, cz-hz)
        m.quad(mat, bl, fl, l1, l0)
        m.quad(mat, fr, br, l0, l1)
        m.tri(mat, fl, fr, l1)
        m.tri(mat, br, bl, l0)


def write_glb(path, m, mat_colors):
    mats = list(m.mats.keys())
    bin_data = bytearray()
    views, accs, prims = [], [], []

    def add_view(data, target):
        while len(bin_data) % 4: bin_data.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_data), "byteLength": len(data), "target": target})
        bin_data.extend(data)
        return len(views)-1

    for mi, name in enumerate(mats):
        pos, nor = m.mats[name]
        n = len(pos)
        pb = b"".join(struct.pack("<3f", *p) for p in pos)
        nb = b"".join(struct.pack("<3f", *p) for p in nor)
        ib = struct.pack("<%dI" % n, *range(n))
        mn = [min(p[i] for p in pos) for i in range(3)]
        mx = [max(p[i] for p in pos) for i in range(3)]
        v0 = add_view(pb, 34962); accs.append({"bufferView": v0, "componentType": 5126, "count": n, "type": "VEC3", "min": mn, "max": mx})
        v1 = add_view(nb, 34962); accs.append({"bufferView": v1, "componentType": 5126, "count": n, "type": "VEC3"})
        v2 = add_view(ib, 34963); accs.append({"bufferView": v2, "componentType": 5125, "count": n, "type": "SCALAR"})
        a = len(accs)-3
        prims.append({"attributes": {"POSITION": a, "NORMAL": a+1}, "indices": a+2, "material": mi})
    materials = []
    for name in mats:
        c = mat_colors.get(name, (0.5, 0.5, 0.5))
        materials.append({"name": name, "doubleSided": True,
                          "pbrMetallicRoughness": {"baseColorFactor": [c[0], c[1], c[2], 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.90}})
    base = os.path.splitext(os.path.basename(path))[0]
    gltf = {"asset": {"version": "2.0", "generator": "gen_citadel_models.py"},
            "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": base}],
            "meshes": [{"name": base + "_mesh", "primitives": prims}],
            "materials": materials, "accessors": accs, "bufferViews": views,
            "buffers": [{"byteLength": len(bin_data)}]}
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4: js += b" "
    while len(bin_data) % 4: bin_data.append(0)
    total = 12 + 8 + len(js) + 8 + len(bin_data)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(js), b"JSON")); f.write(js)
        f.write(struct.pack("<I4s", len(bin_data), b"BIN\0")); f.write(bin_data)
    tris = sum(len(v[0]) for v in m.mats.values()) // 3
    print("wrote", os.path.basename(path), tris, "tris")


COL = {
    "stone": (0.42, 0.41, 0.39),
    "stone_dark": (0.26, 0.25, 0.24),
    "floor": (0.34, 0.33, 0.31),
    "roof": (0.22, 0.11, 0.10),
    "wood": (0.32, 0.21, 0.13),
    "iron": (0.16, 0.17, 0.19),
    "cloth": (0.62, 0.10, 0.09),
    "bone": (0.82, 0.78, 0.68),
    "red_eye": (1.0, 0.22, 0.10),
    "window": (0.95, 0.62, 0.20),
    "plaster": (0.68, 0.62, 0.52),
    "roof_jp": (0.18, 0.23, 0.27),
    "roof_thai": (0.48, 0.20, 0.13),
    "rice_green": (0.31, 0.48, 0.16),
    "rice_gold": (0.72, 0.57, 0.18),
    "water_mud": (0.22, 0.27, 0.17),
    "thatch": (0.61, 0.49, 0.24),
    "cloth_white": (0.86, 0.84, 0.80),
    "water_lake": (0.10, 0.34, 0.40),
    "boulder": (0.45, 0.43, 0.40),
}


def add_round_tower(m, cx, cz, r=2.6, h=7.2, roof_h=4.0, has_flag=False, has_spikes=True):
    # Flared stone plinth
    cyl(m, "stone_dark", cx, cz, 0.0, 1.3, r*1.26, r*1.04, 10)
    # Main tower shaft
    cyl(m, "stone", cx, cz, 1.3, h, r, r*0.97, 10)
    # Stone buttress ribs (4 vertical ribs)
    for k in range(4):
        a = k * math.pi * 0.5 + 0.4
        box(m, "stone_dark", cx + math.cos(a)*r*0.95, 1.3 + (h-1.3)*0.48, cz + math.sin(a)*r*0.95, 0.45, h-1.5, 0.45, -a)
    # Arrow-slit glowing windows
    for yw in (3.2, 5.2):
        for k in range(4):
            a = k * math.pi * 0.5
            box(m, "window", cx + math.cos(a)*(r*0.98), yw, cz + math.sin(a)*(r*0.98), 0.22, 0.65, 0.22, -a)
    # Corbelled parapet gallery
    cyl(m, "stone_dark", cx, cz, h, h+0.5, r*0.98, r*1.18, 10)
    cyl(m, "stone", cx, cz, h+0.5, h+1.35, r*1.18, r*1.18, 10)
    cyl(m, "floor", cx, cz, h+1.25, h+1.38, r*1.12, r*1.12, 10)
    # Battlements (merlons) & bone spikes
    for i in range(8):
        a = i * math.tau / 8.0
        mx, mz = cx + math.cos(a)*(r*1.10), cz + math.sin(a)*(r*1.10)
        box(m, "stone", mx, h+1.68, mz, 0.72, 0.68, 0.42, -a + math.pi*0.5)
        if has_spikes and i % 2 == 0:
            cone(m, "bone", mx, mz, h+2.02, h+3.05, 0.14, 5)
    # Two-tier dark red conical roof
    cone(m, "roof", cx, cz, h+1.38, h+1.38+roof_h*0.55, r*1.24, 10)
    cone(m, "roof", cx, cz, h+1.38+roof_h*0.42, h+1.38+roof_h, r*0.76, 10)
    if has_flag:
        top_y = h + 1.38 + roof_h
        cyl(m, "wood", cx, cz, top_y - 0.3, top_y + 2.2, 0.08, 0.06, 6)
        box(m, "cloth", cx + 0.85, top_y + 1.65, cz, 1.6, 0.85, 0.08)


def build_tower_round():
    m = Mesh()
    add_round_tower(m, 0.0, 0.0, r=2.6, h=7.2, roof_h=4.0, has_flag=False, has_spikes=True)
    return m


def build_wall_segment():
    """Unit length 1.0m along X (-0.5..0.5), height 5.5m, thickness 2.3m."""
    m = Mesh()
    # Flared stone base
    box(m, "stone_dark", 0.0, 0.65, 0.0, 1.0, 1.3, 2.7)
    # Main stone wall body
    box(m, "stone", 0.0, 3.0, 0.0, 1.0, 3.5, 2.2)
    # Walkway floor
    box(m, "floor", 0.0, 4.78, 0.0, 1.0, 0.18, 2.15)
    # Outer & inner crenelated parapets (scaled cleanly; merlons spaced 0.5m)
    box(m, "stone", 0.0, 5.15, 0.92, 1.0, 0.65, 0.36)
    box(m, "stone", 0.0, 5.15, -0.92, 1.0, 0.65, 0.36)
    for mx in (-0.25, 0.25):
        box(m, "stone_dark", mx, 5.72, 0.92, 0.28, 0.52, 0.38)
    # Wooden support beam under inner walkway edge
    box(m, "wood", 0.0, 4.35, -1.05, 1.0, 0.28, 0.28)
    return m


def build_gatehouse():
    """Cong doi khong lo: cua rong 8m (+Z la phia ngoai, -Z la trong thanh)."""
    m = Mesh()
    # Twin massive round towers flanking the 8m gate opening (at x = +-6.8)
    add_round_tower(m, -6.8, 0.4, r=3.3, h=8.8, roof_h=4.8, has_flag=True, has_spikes=True)
    add_round_tower(m, 6.8, 0.4, r=3.3, h=8.8, roof_h=4.8, has_flag=True, has_spikes=True)
    # Vertical red heraldic banners on outer faces of gate towers
    box(m, "cloth", -6.8, 5.2, 3.72, 1.6, 4.2, 0.14)
    box(m, "cloth", 6.8, 5.2, 3.72, 1.6, 4.2, 0.14)
    # Gatehouse bridge above the 8m passage (y = 5.4..8.4)
    box(m, "stone", 0.0, 6.9, 0.0, 9.6, 3.0, 3.6)
    box(m, "floor", 0.0, 8.45, 0.0, 9.6, 0.2, 3.5)
    for bx in (-3.6, -1.8, 0.0, 1.8, 3.6):
        box(m, "stone_dark", bx, 8.95, 1.62, 0.95, 0.90, 0.42)
        box(m, "stone_dark", bx, 8.95, -1.62, 0.95, 0.90, 0.42)
    # Heavy stone arch pillars flanking 8m opening
    box(m, "stone_dark", -4.2, 2.8, 0.0, 1.0, 5.6, 3.8)
    box(m, "stone_dark", 4.2, 2.8, 0.0, 1.0, 5.6, 3.8)
    # Wooden portcullis / double gate with iron bars (open/breakable visual)
    box(m, "wood", 0.0, 2.7, 0.3, 7.6, 5.2, 0.45)
    for ix in range(-3, 4):
        box(m, "iron", ix * 1.05, 2.7, 0.56, 0.16, 5.1, 0.18)
    for iy in (1.2, 2.6, 4.0):
        box(m, "iron", 0.0, iy, 0.56, 7.6, 0.18, 0.18)
    # Horned bull skull with glowing red eyes above the arch
    box(m, "bone", 0.0, 6.65, 1.98, 2.0, 1.55, 0.75)
    box(m, "bone", 0.0, 5.85, 1.95, 1.2, 0.65, 0.65)
    cone(m, "bone", -1.15, 2.05, 7.0, 8.45, 0.28, 6)
    cone(m, "bone", 1.15, 2.05, 7.0, 8.45, 0.28, 6)
    box(m, "red_eye", -0.45, 6.75, 2.38, 0.34, 0.28, 0.12)
    box(m, "red_eye", 0.45, 6.75, 2.38, 0.34, 0.28, 0.12)
    # Torch sconces flanking the 8m gate
    for tx in (-4.8, 4.8):
        box(m, "iron", tx, 2.8, 2.1, 0.3, 0.9, 0.3)
        cone(m, "red_eye", tx, 2.1, 3.25, 3.85, 0.25, 6)
    return m


def build_inner_stair():
    """Bac thang da rong 11m dan len nen noi thanh +2.5m (z: 0 -> -6.5)."""
    m = Mesh()
    steps = 10
    for i in range(steps):
        t = (i + 1) / float(steps)
        h = 2.5 * t
        z = - (i + 0.5) * (6.5 / steps)
        box(m, "stone" if i % 2 == 0 else "floor", 0.0, h * 0.5, z, 11.0, h, 6.5 / steps + 0.05)
    # Flared stone balustrades on left & right
    box(m, "stone_dark", -5.9, 1.5, -3.25, 0.9, 3.0, 6.8)
    box(m, "stone_dark", 5.9, 1.5, -3.25, 0.9, 3.0, 6.8)
    return m


def build_main_hall():
    """Nha Chinh phuc tap (24x18x18m): dien chinh 3 tang, 2 canh ben, 4 thap goc, 2 thap tien sanh, cua so sang, co do."""
    m = Mesh()
    # Grand stone foundation terrace
    box(m, "stone_dark", 0.0, 0.8, 0.0, 22.0, 1.6, 15.0)
    # Central 3-story keep hall
    box(m, "stone", 0.0, 5.8, -0.5, 11.5, 8.8, 9.6)
    gable_roof(m, "roof", 0.0, 10.2, -0.5, 12.2, 4.4, 10.4, axis="x")
    # Upper crown belfry / spire
    box(m, "stone_dark", 0.0, 13.6, -0.5, 4.6, 3.2, 4.6)
    gable_roof(m, "roof", 0.0, 15.2, -0.5, 5.2, 2.8, 5.2, axis="x")
    cyl(m, "wood", 0.0, -0.5, 17.5, 20.5, 0.1, 0.07, 6)
    box(m, "cloth", 1.1, 19.6, -0.5, 2.1, 1.1, 0.1)

    # Left & Right lower wings (making an imposing multi-wing silhouette)
    for sx in (-8.2, 8.2):
        box(m, "stone", sx, 4.0, 0.2, 5.8, 5.2, 8.2)
        gable_roof(m, "roof", sx, 6.6, 0.2, 6.4, 2.6, 8.8, axis="z")
        # Wing windows
        for wz in (-1.8, 1.8):
            box(m, "window", sx + (2.95 if sx > 0 else -2.95), 4.4, wz + 0.2, 0.16, 1.1, 0.7)

    # 4 corner towers anchored into the keep
    for tx, tz in ((-5.8, -5.2), (5.8, -5.2), (-5.8, 4.2), (5.8, 4.2)):
        add_round_tower(m, tx, tz, r=2.1, h=11.0, roof_h=3.8, has_flag=(tz < 0), has_spikes=True)
    # 2 taller facade spires flanking main entrance (+Z)
    add_round_tower(m, -3.2, 4.9, r=1.55, h=12.4, roof_h=3.4, has_flag=False, has_spikes=False)
    add_round_tower(m, 3.2, 4.9, r=1.55, h=12.4, roof_h=3.4, has_flag=False, has_spikes=False)

    # Front grand portico & arched wooden portal (+Z)
    box(m, "stone_dark", 0.0, 3.2, 5.3, 5.2, 4.8, 2.2)
    gable_roof(m, "roof", 0.0, 5.6, 5.3, 5.6, 1.8, 2.6, axis="z")
    box(m, "wood", 0.0, 2.6, 6.42, 2.6, 3.6, 0.3)
    box(m, "iron", 0.0, 2.6, 6.58, 0.18, 3.5, 0.1)

    # Glowing facade windows (2 rows x 3 cols) + vertical red banners
    for wy in (6.4, 8.3):
        for wx in (-1.4, 0.0, 1.4):
            box(m, "window", wx, wy, 4.35, 0.75, 1.15, 0.16)
    box(m, "cloth", -3.2, 7.4, 6.48, 1.1, 3.8, 0.12)
    box(m, "cloth", 3.2, 7.4, 6.48, 1.1, 3.8, 0.12)
    return m


def hip_roof(m, mat, cx, y0, cz, sx, sy, sz, ridge_ratio=0.45):
    """Mai 4 doc kieu Nhat (hip roof)."""
    hx, hz = sx*0.5, sz*0.5
    rx = hx * ridge_ratio
    l0, l1 = (cx-rx, y0+sy, cz), (cx+rx, y0+sy, cz)
    fl, fr, bl, br = (cx-hx, y0, cz+hz), (cx+hx, y0, cz+hz), (cx-hx, y0, cz-hz), (cx+hx, y0, cz-hz)
    m.quad(mat, fl, fr, l1, l0)
    m.quad(mat, br, bl, l0, l1)
    m.tri(mat, bl, fl, l0)
    m.tri(mat, fr, br, l1)


def build_house_japanese():
    """Nha dan mai Nhat 2 tang chong mai, hien go quanh nha va cua so am."""
    m = Mesh()
    # Stone foundation & wooden engawa veranda
    box(m, "stone_dark", 0.0, 0.35, 0.0, 7.6, 0.7, 6.2)
    box(m, "wood", 0.0, 0.78, 0.0, 7.8, 0.16, 6.4)
    # Ground floor plaster + timber posts
    box(m, "plaster", 0.0, 2.0, 0.0, 6.0, 2.4, 4.8)
    for px in (-3.4, 0.0, 3.4):
        for pz in (-2.8, 2.8):
            box(m, "wood", px, 1.9, pz, 0.22, 2.3, 0.22)
    # Lower flared Japanese hip roof (deep eaves)
    hip_roof(m, "roof_jp", 0.0, 3.15, 0.0, 8.8, 1.4, 7.4, 0.62)
    # Upper 2nd tier room + top hip roof
    box(m, "plaster", 0.0, 4.4, 0.0, 4.2, 1.5, 3.4)
    hip_roof(m, "roof_jp", 0.0, 5.1, 0.0, 5.6, 1.65, 4.6, 0.45)
    box(m, "wood", 0.0, 6.75, 0.0, 2.4, 0.22, 0.22)
    # Glowing shoji windows & front wood door
    box(m, "wood", 0.0, 1.75, 2.45, 1.2, 1.8, 0.15)
    for wx in (-1.8, 1.8):
        box(m, "window", wx, 2.0, 2.44, 0.9, 0.9, 0.12)
        box(m, "window", wx, 2.0, -2.44, 0.9, 0.9, 0.12)
    box(m, "window", 0.0, 4.45, 1.74, 1.2, 0.7, 0.12)
    return m


def build_house_thai():
    """Nha dan mai Thai 2 tang mai nhon vuon cao, san nang va cau thang go."""
    m = Mesh()
    # Raised stilts & wooden deck
    box(m, "wood", 0.0, 1.1, 0.0, 6.6, 0.25, 7.6)
    for px in (-2.9, 0.0, 2.9):
        for pz in (-3.4, 0.0, 3.4):
            box(m, "wood", px, 0.55, pz, 0.26, 1.1, 0.26)
    # Front wooden stair
    for si in range(4):
        box(m, "wood", 0.0, 0.2 + si*0.24, 4.3 - si*0.28, 1.8, 0.22, 0.35)
    # Main body + front wing (stepped Thai gable)
    box(m, "plaster", 0.0, 2.6, -0.5, 5.4, 2.8, 5.4)
    gable_roof(m, "roof_thai", 0.0, 4.0, -0.5, 6.6, 3.2, 6.4, axis="z")
    # Front lower porch gable
    box(m, "plaster", 0.0, 2.2, 2.6, 3.8, 2.0, 2.0)
    gable_roof(m, "roof_thai", 0.0, 3.2, 2.6, 4.6, 2.3, 2.8, axis="z")
    # Ornate ridge peaks & glowing windows
    box(m, "wood", 0.0, 7.2, 2.65, 0.24, 0.7, 0.24)
    box(m, "wood", 0.0, 5.5, 3.95, 0.20, 0.6, 0.20)
    box(m, "wood", 0.0, 2.0, 3.64, 1.1, 1.6, 0.14)
    for wz in (-1.5, 0.5):
        box(m, "window", -2.74, 2.5, wz, 0.14, 0.9, 0.75)
        box(m, "window", 2.74, 2.5, wz, 0.14, 0.9, 0.75)
    return m


def build_house_l():
    """Nha dan chu L phuc tap (2 canh vuong goc + san hien + ong khoi da)."""
    m = Mesh()
    box(m, "stone_dark", 0.0, 0.4, -0.8, 8.2, 0.8, 4.6)
    box(m, "stone_dark", -2.0, 0.4, 2.2, 4.2, 0.8, 4.4)
    # Wing A (East-West)
    box(m, "plaster", 0.0, 2.1, -0.8, 7.6, 2.6, 4.0)
    gable_roof(m, "roof", 0.0, 3.4, -0.8, 8.4, 2.2, 4.8, axis="x")
    # Wing B (North-South L-arm)
    box(m, "plaster", -2.0, 2.0, 2.2, 3.8, 2.4, 4.0)
    gable_roof(m, "roof_thai", -2.0, 3.2, 2.2, 4.6, 2.1, 4.6, axis="z")
    # Stone chimney & wooden porch in L-courtyard
    box(m, "stone", 2.6, 3.6, -2.1, 1.0, 5.6, 1.0)
    box(m, "wood", 1.8, 0.8, 2.0, 3.4, 0.18, 2.8)
    box(m, "wood", 1.2, 1.7, 1.24, 1.0, 1.6, 0.14)
    for wx in (-0.8, 2.4):
        box(m, "window", wx, 2.1, 1.24, 0.8, 0.85, 0.12)
    box(m, "window", -0.06, 2.0, 2.6, 0.12, 0.85, 0.8)
    return m


def build_watchtower_tall():
    """Thap canh cao 15m bat giac thuon dan, san go loi va mai nhon 2 tang."""
    m = Mesh()
    cyl(m, "stone_dark", 0.0, 0.0, 0.0, 2.2, 2.5, 2.0, 8)
    cyl(m, "stone", 0.0, 0.0, 2.2, 9.5, 1.9, 1.55, 8)
    for yw in (4.0, 6.2, 8.2):
        for k in range(4):
            a = k * math.pi * 0.5
            box(m, "window", math.cos(a)*1.68, yw, math.sin(a)*1.68, 0.25, 0.7, 0.25, -a)
    # Corbelled wooden lookout gallery
    box(m, "wood", 0.0, 9.7, 0.0, 4.4, 0.35, 4.4)
    for px in (-1.9, 1.9):
        for pz in (-1.9, 1.9):
            box(m, "wood", px, 10.9, pz, 0.24, 2.2, 0.24)
    box(m, "wood", 0.0, 10.2, 2.05, 4.2, 0.7, 0.16)
    box(m, "wood", 0.0, 10.2, -2.05, 4.2, 0.7, 0.16)
    box(m, "wood", 2.05, 10.2, 0.0, 0.16, 0.7, 4.2)
    box(m, "wood", -2.05, 10.2, 0.0, 0.16, 0.7, 4.2)
    cone(m, "roof", 0.0, 0.0, 11.9, 14.8, 3.1, 8)
    cyl(m, "wood", 0.0, 0.0, 14.5, 16.5, 0.08, 0.05, 6)
    box(m, "cloth", 0.85, 15.9, 0.0, 1.6, 0.85, 0.08)
    return m


def build_barracks_u():
    """Doanh trai chu U lon (12x9m): sanh giua + 2 canh dai + gia vu khi."""
    m = Mesh()
    box(m, "stone_dark", 0.0, 0.4, -2.8, 12.0, 0.8, 4.0)
    box(m, "stone_dark", -4.2, 0.4, 1.2, 3.6, 0.8, 5.2)
    box(m, "stone_dark", 4.2, 0.4, 1.2, 3.6, 0.8, 5.2)
    # Main back hall
    box(m, "wood", 0.0, 2.2, -2.8, 11.4, 2.8, 3.6)
    gable_roof(m, "roof", 0.0, 3.6, -2.8, 12.2, 2.2, 4.4, axis="x")
    # Two U-wings extending South
    for sx in (-4.2, 4.2):
        box(m, "wood", sx, 2.0, 1.2, 3.2, 2.4, 4.8)
        gable_roof(m, "roof", sx, 3.2, 1.2, 3.8, 1.8, 5.4, axis="z")
        box(m, "window", sx + (-1.65 if sx > 0 else 1.65), 2.1, 1.5, 0.12, 0.8, 1.0)
    box(m, "cloth", 0.0, 2.6, -0.96, 1.8, 2.0, 0.12)
    for wx in (-2.6, 2.6):
        box(m, "window", wx, 2.2, -0.96, 0.9, 0.9, 0.12)
    return m


def build_forge_l():
    """Lo ren chu L co 2 lo nung ruc lua, ong khoi cao va de sat."""
    m = Mesh()
    box(m, "stone_dark", 0.0, 0.4, 0.0, 9.6, 0.8, 8.2)
    # Main workshop wing
    box(m, "stone", -1.6, 2.0, -1.6, 6.0, 2.4, 4.2)
    gable_roof(m, "roof", -1.6, 3.2, -1.6, 6.6, 2.0, 4.8, axis="x")
    # L-arm open smithy roof + 2 glowing furnaces
    box(m, "wood", 2.6, 2.0, 1.2, 3.6, 2.4, 4.6)
    gable_roof(m, "roof", 2.6, 3.2, 1.2, 4.2, 1.6, 5.2, axis="z")
    for fx in (-2.8, -0.4):
        cyl(m, "stone_dark", fx, -3.4, 0.8, 5.8, 0.85, 0.55, 8)
        cone(m, "red_eye", fx, -3.4, 5.8, 6.5, 0.45, 6)
        box(m, "red_eye", fx, 1.5, -2.5, 0.8, 0.8, 0.3)
    box(m, "iron", 0.5, 1.15, 2.2, 0.9, 0.65, 0.55)
    return m


def build_stable_l():
    """Chuong ngua chu L co mai hien mo, rao go va dong rom vang."""
    m = Mesh()
    box(m, "stone_dark", 0.0, 0.3, -1.8, 9.8, 0.6, 4.2)
    box(m, "stone_dark", -3.0, 0.3, 1.8, 3.8, 0.6, 4.6)
    # Main stable wing
    box(m, "wood", 0.0, 1.7, -1.8, 9.2, 2.2, 3.6)
    gable_roof(m, "roof", 0.0, 2.8, -1.8, 9.8, 1.8, 4.4, axis="x")
    # Hayloft L-wing
    box(m, "wood", -3.0, 1.7, 1.8, 3.4, 2.2, 4.2)
    gable_roof(m, "roof_thai", -3.0, 2.8, 1.8, 4.0, 1.9, 4.8, axis="z")
    # Paddock fence & hay bales
    box(m, "wood", 2.0, 0.8, 3.6, 5.6, 0.16, 0.16)
    box(m, "wood", 4.7, 0.8, 1.8, 0.16, 0.16, 3.8)
    box(m, "thatch", 2.8, 0.85, 2.2, 1.4, 0.9, 1.1)
    box(m, "thatch", 1.2, 0.8, 2.6, 1.1, 0.8, 1.0)
    return m


def build_altar():
    """Den te co 4 cot da, chop nga va pha le do khong lo phat sang."""
    m = Mesh()
    box(m, "stone_dark", 0.0, 0.4, 0.0, 10.5, 0.8, 10.5)
    box(m, "stone", 0.0, 1.1, 0.0, 7.8, 0.6, 7.8)
    box(m, "floor", 0.0, 1.6, 0.0, 4.4, 0.4, 4.4)
    for cx in (-3.2, 3.2):
        for cz in (-3.2, 3.2):
            cyl(m, "stone_dark", cx, cz, 1.4, 5.6, 0.55, 0.45, 8)
            cone(m, "bone", cx, cz, 5.6, 7.2, 0.55, 6)
    # Floating / central red crystal
    cone(m, "red_eye", 0.0, 0.0, 3.4, 5.8, 1.15, 6)
    cone(m, "red_eye", 0.0, 0.0, 3.4, 2.0, 1.15, 6)
    return m


def build_rice_field():
    """Thua ruong lua 12x10m co bo dat, nuoc bun va cac hang lua xanh/vang."""
    m = Mesh()
    # Earth bunds around paddy
    box(m, "wood", 0.0, 0.25, -4.8, 12.0, 0.5, 0.6)
    box(m, "wood", 0.0, 0.25, 4.8, 12.0, 0.5, 0.6)
    box(m, "wood", -5.8, 0.25, 0.0, 0.6, 0.5, 10.0)
    box(m, "wood", 5.8, 0.25, 0.0, 0.6, 0.5, 10.0)
    # Shallow paddy water bed
    box(m, "water_mud", 0.0, 0.12, 0.0, 11.2, 0.15, 9.2)
    # Rows of rice stalks (green & golden)
    for zi in range(-3, 4):
        mat_r = "rice_gold" if (zi % 3 == 0) else "rice_green"
        for xi in range(-4, 5):
            box(m, mat_r, xi * 1.15, 0.55, zi * 1.15, 0.72, 0.78, 0.48)
    # Haystack at corner
    cone(m, "thatch", 4.6, 3.6, 0.3, 1.7, 0.9, 7)
    return m


def build_catapult():
    m = Mesh()
    box(m, "wood", -0.95, 0.45, 0.0, 0.35, 0.35, 3.8)
    box(m, "wood", 0.95, 0.45, 0.0, 0.35, 0.35, 3.8)
    box(m, "wood", 0.0, 0.45, 1.4, 2.2, 0.35, 0.35)
    box(m, "wood", 0.0, 0.45, -1.4, 2.2, 0.35, 0.35)
    for wx in (-1.25, 1.25):
        for wz in (-1.3, 1.3):
            cyl(m, "wood", wx, wz, 0.0, 0.7, 0.42, 0.42, 8)
    box(m, "wood", -0.95, 1.45, 0.3, 0.32, 1.9, 0.35)
    box(m, "wood", 0.95, 1.45, 0.3, 0.32, 1.9, 0.35)
    box(m, "wood", 0.0, 2.15, 0.3, 2.2, 0.35, 0.35)
    box(m, "wood", 0.0, 1.75, -0.7, 0.28, 0.28, 3.4)
    box(m, "iron", 0.0, 2.0, -2.2, 0.85, 0.35, 0.85)
    return m


def build_well():
    m = Mesh()
    cyl(m, "stone", 0.0, 0.0, 0.0, 1.15, 1.3, 1.2, 8)
    cyl(m, "water_mud", 0.0, 0.0, 0.0, 0.85, 0.9, 0.9, 8)
    box(m, "wood", -1.05, 1.85, 0.0, 0.2, 1.8, 0.2)
    box(m, "wood", 1.05, 1.85, 0.0, 0.2, 1.8, 0.2)
    gable_roof(m, "roof", 0.0, 2.75, 0.0, 2.8, 1.1, 2.2, axis="x")
    return m


def build_tent_red():
    m = Mesh()
    cyl(m, "cloth", 0.0, 0.0, 0.0, 1.4, 2.4, 2.2, 8)
    cone(m, "cloth", 0.0, 0.0, 1.4, 3.4, 2.45, 8)
    cyl(m, "wood", 0.0, 0.0, 3.2, 4.3, 0.07, 0.05, 6)
    return m


def build_tent_white():
    m = Mesh()
    cyl(m, "cloth_white", 0.0, 0.0, 0.0, 1.5, 2.5, 2.3, 8)
    cone(m, "cloth_white", 0.0, 0.0, 1.5, 3.6, 2.55, 8)
    box(m, "wood", 0.0, 0.85, 2.25, 1.1, 1.7, 0.25)
    cyl(m, "wood", 0.0, 0.0, 3.4, 4.5, 0.07, 0.05, 6)
    return m


def build_center_lake():
    """Ho nuoc giua san (20x16m) co bo da tang xep quanh ho."""
    import random
    rng = random.Random(515)
    m = Mesh()
    # Recessed dark lake bed + clear turquoise-teal water disc
    cyl(m, "water_mud", 0.0, 0.0, 0.02, 0.14, 9.2, 8.8, 24)
    cyl(m, "water_lake", 0.0, 0.0, 0.14, 0.26, 8.8, 8.8, 24)
    # Stone boulders ringing the shore
    for i in range(34):
        a = i * math.tau / 34.0 + rng.uniform(-0.08, 0.08)
        rx = 9.0 + rng.uniform(-0.4, 0.6)
        rz = 7.4 + rng.uniform(-0.4, 0.6)
        cx, cz = math.cos(a) * rx, math.sin(a) * rz
        sx = rng.uniform(1.1, 2.3)
        sy = rng.uniform(0.65, 1.35)
        sz = rng.uniform(1.0, 2.0)
        box(m, "boulder" if i % 2 == 0 else "stone_dark", cx, sy * 0.42, cz, sx, sy, sz, rng.uniform(0, math.tau))
        if i % 4 == 0:
            box(m, "boulder", cx * 1.07, sy * 0.25, cz * 1.07, sx * 0.6, sy * 0.5, sz * 0.6, rng.uniform(0, math.tau))
    return m


def build_supply_pile():
    m = Mesh()
    box(m, "wood", -0.8, 0.55, 0.0, 1.1, 1.1, 1.1)
    box(m, "wood", 0.6, 0.45, 0.4, 0.9, 0.9, 0.9)
    box(m, "wood", -0.2, 1.45, 0.1, 0.85, 0.85, 0.85)
    cyl(m, "wood", 0.8, -0.7, 0.0, 1.05, 0.45, 0.42, 8)
    box(m, "thatch", -0.7, 0.35, -1.1, 1.1, 0.7, 0.8)
    return m


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, mesh in [
        ("citadel_tower_round", build_tower_round()),
        ("citadel_wall_segment", build_wall_segment()),
        ("citadel_gatehouse", build_gatehouse()),
        ("citadel_inner_stair", build_inner_stair()),
        ("citadel_main_hall", build_main_hall()),
        ("citadel_house_japanese", build_house_japanese()),
        ("citadel_house_thai", build_house_thai()),
        ("citadel_house_l", build_house_l()),
        ("citadel_watchtower_tall", build_watchtower_tall()),
        ("citadel_barracks_u", build_barracks_u()),
        ("citadel_forge_l", build_forge_l()),
        ("citadel_stable_l", build_stable_l()),
        ("citadel_altar", build_altar()),
        ("citadel_rice_field", build_rice_field()),
        ("citadel_catapult", build_catapult()),
        ("citadel_well", build_well()),
        ("citadel_tent_red", build_tent_red()),
        ("citadel_tent_white", build_tent_white()),
        ("citadel_center_lake", build_center_lake()),
        ("citadel_supply_pile", build_supply_pile()),
    ]:
        write_glb(os.path.join(OUT, name + ".glb"), mesh, COL)
