#!/usr/bin/env python3
"""Sinh model cay/da low-poly (flat shading) thanh .glb, khong can thu vien ngoai.

Chay:  python3 docs/scripts/gen_nature_models.py
Ra:    assets/models/tree_oak_v{1,2}.glb, tree_birch_v{1,2}.glb,
       tree_spruce_v{1,2}.glb, rock_boulder_v{1,2,3}.glb
Ten material (bark, birch_bark, leaf_oak, leaf_oak_d, leaf_birch, leaf_spruce,
leaf_spruce_d, boulder) duoc medieval_material_library.gd nhan dien de re-skin.
"""
import json, math, os, random, struct

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models")


def sub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(v):
    l = math.sqrt(v[0]**2+v[1]**2+v[2]**2) or 1.0
    return (v[0]/l, v[1]/l, v[2]/l)


class Mesh:
    """Tap hop tam giac theo material; moi tam giac co normal rieng (flat)."""
    def __init__(self): self.mats = {}

    def tri(self, mat, a, b, c):
        n = norm(cross(sub(b, a), sub(c, a)))
        d = self.mats.setdefault(mat, ([], []))
        for p in (a, b, c):
            d[0].append(p); d[1].append(n)

    def quad(self, mat, a, b, c, d):
        self.tri(mat, a, b, c); self.tri(mat, a, c, d)


def icosphere(sub_levels=1):
    t = (1 + 5 ** 0.5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
         (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    v = [norm(p) for p in v]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4),
         (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8),
         (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub_levels):
        cache, nf = {}, []
        def mid(i, j):
            k = (min(i, j), max(i, j))
            if k not in cache:
                m = norm(tuple((v[i][x]+v[j][x])/2 for x in range(3)))
                v.append(m); cache[k] = len(v)-1
            return cache[k]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        f = nf
    return v, f


def blob(m, mat, cx, cy, cz, rx, ry, rz, rng, jitter=0.22, lvl=1, mat2=None):
    """Khoi cau meo (tan la / da). mat2: nua duoi dung material toi hon."""
    v, f = icosphere(lvl)
    pts = []
    for p in v:
        j = 1.0 + rng.uniform(-jitter, jitter)
        pts.append((cx+p[0]*rx*j, cy+p[1]*ry*j, cz+p[2]*rz*j))
    for a, b, c in f:
        use = mat
        if mat2 and (pts[a][1]+pts[b][1]+pts[c][1]) / 3 < cy - ry * 0.15:
            use = mat2
        m.tri(use, pts[a], pts[b], pts[c])


def frustum(m, mat, cx, cz, y0, y1, r0, r1, sides, rng=None, wob=0.0, cap=True):
    ring0, ring1 = [], []
    for i in range(sides):
        a = 2*math.pi*i/sides
        w0 = 1 + (rng.uniform(-wob, wob) if rng else 0)
        w1 = 1 + (rng.uniform(-wob, wob) if rng else 0)
        ring0.append((cx+math.cos(a)*r0*w0, y0, cz+math.sin(a)*r0*w0))
        ring1.append((cx+math.cos(a)*r1*w1, y1, cz+math.sin(a)*r1*w1))
    for i in range(sides):
        j = (i+1) % sides
        m.quad(mat, ring0[i], ring0[j], ring1[j], ring1[i])
    if cap and r1 > 0.001:
        top = (cx, y1, cz)
        for i in range(sides):
            m.tri(mat, ring1[i], ring1[(i+1) % sides], top)
    elif r1 <= 0.001:
        pass


def cone(m, mat, cx, cz, y0, y1, r, sides, rng, wob=0.12, droop=0.0):
    """Hinh non co day chum xuong (tang canh thong)."""
    apex = (cx, y1, cz)
    ring = []
    for i in range(sides):
        a = 2*math.pi*i/sides
        w = 1 + rng.uniform(-wob, wob)
        ring.append((cx+math.cos(a)*r*w, y0 - droop*r*rng.uniform(0, 1), cz+math.sin(a)*r*w))
    for i in range(sides):
        m.tri(mat, ring[i], ring[(i+1) % sides], apex)
    c = (cx, y0 + 0.05, cz)
    for i in range(sides):
        m.tri(mat, ring[(i+1) % sides], ring[i], c)


def branch(m, mat, x0, y0, z0, x1, y1, z1, r):
    # canh nho: hinh hop thon
    dx, dy, dz = x1-x0, y1-y0, z1-z0
    px, pz = -dz, dx
    l = math.hypot(px, pz) or 1
    px, pz = px/l*r, pz/l*r
    a = (x0-px, y0, z0-pz); b = (x0+px, y0, z0+pz)
    c = (x1+px*0.4, y1, z1+pz*0.4); d = (x1-px*0.4, y1, z1-pz*0.4)
    m.quad(mat, a, b, c, d); m.quad(mat, b, a, d, c)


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
        c = mat_colors[name]
        materials.append({"name": name, "doubleSided": True,
                          "pbrMetallicRoughness": {"baseColorFactor": [c[0], c[1], c[2], 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.92}})
    base = os.path.splitext(os.path.basename(path))[0]
    gltf = {"asset": {"version": "2.0", "generator": "gen_nature_models.py"},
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


COL = {  # linear-ish, se bi map_material ghi de; chi la du phong
    "bark": (0.2, 0.12, 0.07), "birch_bark": (0.8, 0.78, 0.7),
    "leaf_oak": (0.2, 0.4, 0.1), "leaf_oak_d": (0.12, 0.28, 0.08),
    "leaf_birch": (0.4, 0.55, 0.15), "leaf_spruce": (0.08, 0.25, 0.14),
    "leaf_spruce_d": (0.05, 0.17, 0.1), "boulder": (0.45, 0.43, 0.4),
}


def oak(seed):
    rng = random.Random(seed); m = Mesh()
    h = 2.6 + rng.uniform(-0.2, 0.3)
    frustum(m, "bark", 0, 0, -0.1, h, 0.42, 0.26, 7, rng, 0.08)
    # goc re
    for i in range(4):
        a = i * math.pi/2 + rng.uniform(0, 0.5)
        branch(m, "bark", 0, 0.5, 0, math.cos(a)*0.75, -0.05, math.sin(a)*0.75, 0.13)
    # canh to
    for a in (0.4, 2.5, 4.4):
        a += rng.uniform(-0.3, 0.3)
        branch(m, "bark", 0, h*0.7, 0, math.cos(a)*1.4, h+0.7, math.sin(a)*1.4, 0.14)
    centers = [(0, h+1.5, 0, 2.2, 1.8), (1.5, h+0.9, 0.4, 1.6, 1.3), (-1.3, h+1.0, -0.6, 1.7, 1.35),
               (0.2, h+0.9, -1.5, 1.5, 1.2), (-0.3, h+0.8, 1.5, 1.5, 1.2), (0.3, h+2.6, 0.2, 1.4, 1.1)]
    for cx, cy, cz, rx, ry in centers:
        s = rng.uniform(0.9, 1.1)
        blob(m, "leaf_oak", cx, cy, cz, rx*s, ry*s, rx*s, rng, 0.2, 1, "leaf_oak_d")
    return m


def birch(seed):
    rng = random.Random(seed); m = Mesh()
    h = 5.2 + rng.uniform(-0.4, 0.6)
    frustum(m, "birch_bark", 0, 0, -0.1, h, 0.2, 0.09, 6, rng, 0.05)
    # van toi tren than
    for i in range(7):
        y = 0.5 + i * 0.7
        frustum(m, "bark", 0, 0, y, y+0.12, 0.205 - i*0.014, 0.205 - i*0.014, 6, None, 0, cap=False)
    for k in range(4):
        a = k * 1.7 + rng.uniform(0, 0.6)
        y = h * (0.55 + 0.1 * k)
        branch(m, "birch_bark", 0, y, 0, math.cos(a)*0.9, y+0.9, math.sin(a)*0.9, 0.06)
        blob(m, "leaf_birch", math.cos(a)*0.95, y+1.0, math.sin(a)*0.95, 0.95, 0.8, 0.95, rng, 0.25, 1)
    blob(m, "leaf_birch", 0, h+0.5, 0, 1.15, 1.0, 1.15, rng, 0.25, 1)
    return m


def spruce(seed):
    rng = random.Random(seed); m = Mesh()
    h = 9.0 + rng.uniform(-1.0, 1.2)
    frustum(m, "bark", 0, 0, -0.1, h*0.35, 0.34, 0.14, 6, rng, 0.06)
    tiers = 6
    for i in range(tiers):
        t = i / (tiers-1)
        y0 = 1.3 + t * (h-3.6)
        r = (2.5 - t * 1.75) * rng.uniform(0.92, 1.06)
        mat = "leaf_spruce" if i % 2 == 0 else "leaf_spruce_d"
        cone(m, mat, 0, 0, y0, y0 + 2.6 - t*0.6, r, 9, rng, 0.14, droop=0.12)
    cone(m, "leaf_spruce", 0, 0, h-2.0, h, 0.55, 7, rng, 0.05)
    return m


def boulder(seed, n_extra):
    rng = random.Random(seed); m = Mesh()
    blob(m, "boulder", 0, 0.55, 0, 1.5, 1.0, 1.25, rng, 0.2, 2)
    for _ in range(n_extra):
        a = rng.uniform(0, 2*math.pi); d = rng.uniform(1.2, 1.9)
        s = rng.uniform(0.35, 0.6)
        blob(m, "boulder", math.cos(a)*d, s*0.55, math.sin(a)*d, s*1.3, s, s*1.1, rng, 0.25, 1)
    return m


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jobs = [("tree_oak_v1", oak(11)), ("tree_oak_v2", oak(29)),
            ("tree_birch_v1", birch(5)), ("tree_birch_v2", birch(17)),
            ("tree_spruce_v1", spruce(3)), ("tree_spruce_v2", spruce(41)),
            ("rock_boulder_v1", boulder(2, 2)), ("rock_boulder_v2", boulder(9, 3)),
            ("rock_boulder_v3", boulder(23, 1))]
    for name, mesh in jobs:
        write_glb(os.path.join(OUT, name + ".glb"), mesh, COL)
