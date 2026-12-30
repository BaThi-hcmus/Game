#!/usr/bin/env python3
"""Sinh model cay la nhuyen (alpha-tested foliage cards + UV + vertex AO) & da tang .glb.

Chay:  python3 docs/scripts/gen_nature_models.py
Ra:    assets/models/tree_oak_v{1,2}.glb, tree_birch_v{1,2}.glb,
       tree_spruce_v{1,2}.glb, rock_boulder_v{1,2,3}.glb
"""
import json, math, os, random, struct

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models")


def sub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(v):
    l = math.sqrt(v[0]**2+v[1]**2+v[2]**2) or 1.0
    return (v[0]/l, v[1]/l, v[2]/l)


class Mesh:
    """Tap hop tam giac theo material; ho tro UV va COLOR_0 cho foliage cards."""
    def __init__(self): self.mats = {}

    def _buf(self, mat):
        return self.mats.setdefault(mat, ([], [], [], []))

    def tri(self, mat, a, b, c, uva=(0,0), uvb=(1,0), uvc=(1,1), ca=(1,1,1,1), cb=(1,1,1,1), cc=(1,1,1,1)):
        n = norm(cross(sub(b, a), sub(c, a)))
        pos, nor, uv, col = self._buf(mat)
        for p, u, cl in ((a, uva, ca), (b, uvb, cb), (c, uvc, cc)):
            pos.append(p); nor.append(n); uv.append(u); col.append(cl)

    def quad(self, mat, a, b, c, d, uva=(0,0), uvb=(1,0), uvc=(1,1), uvd=(0,1),
             ca=(1,1,1,1), cb=(1,1,1,1), cc=(1,1,1,1), cd=(1,1,1,1)):
        self.tri(mat, a, b, c, uva, uvb, uvc, ca, cb, cc)
        self.tri(mat, a, c, d, uva, uvc, uvd, ca, cc, cd)


def canopy_ao(p, center, radius):
    dx, dy, dz = p[0]-center[0], p[1]-center[1], p[2]-center[2]
    d = math.sqrt(dx*dx + dy*dy + dz*dz) or 1.0
    nx, ny, nz = dx/d, dy/d, dz/d
    radial = min(1.0, d / max(0.5, radius))
    sun = -0.45 * nx + 0.80 * ny + 0.35 * nz
    k = max(0.36, min(1.22, 0.48 + 0.36 * radial + 0.34 * sun))
    return (min(1.3, k * 1.04), min(1.3, k * 1.02), min(1.3, k * 0.90), 1.0)


def add_curved_shell(m, mat, cx, cy, cz, rx, ry, rz, yaw, pitch, center, radius, rng, grid=3):
    """Them 1 vom la cong 3D (grid x grid quad uon cong lồi ra ngoai), khong bi lat mong khi zoom gan."""
    cy_a, sy_a = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    pts = []
    uvs = []
    cols = []
    for iy in range(grid + 1):
        v = iy / float(grid)
        ly = (v - 0.5) * 2.0  # -1..1
        row_p, row_u, row_c = [], [], []
        for ix in range(grid + 1):
            u = ix / float(grid)
            lx = (u - 0.5) * 2.0  # -1..1
            # Convex dome curvature + organic ruffle
            r2 = min(1.35, lx * lx + ly * ly)
            lz = (1.0 - r2 * 0.65) * 0.85 + rng.uniform(-0.10, 0.10)
            px0, py0, pz0 = lx * rx, ly * ry, lz * rz
            # Pitch around X then Yaw around Y
            py1 = py0 * cp - pz0 * sp
            pz1 = py0 * sp + pz0 * cp
            px2 = px0 * cy_a + pz1 * sy_a
            pz2 = -px0 * sy_a + pz1 * cy_a
            p = (cx + px2, cy + py1, cz + pz2)
            row_p.append(p)
            row_u.append((u, 1.0 - v))
            row_c.append(canopy_ao(p, center, radius))
        pts.append(row_p); uvs.append(row_u); cols.append(row_c)
    for iy in range(grid):
        for ix in range(grid):
            m.quad(mat,
                   pts[iy][ix], pts[iy][ix+1], pts[iy+1][ix+1], pts[iy+1][ix],
                   uvs[iy][ix], uvs[iy][ix+1], uvs[iy+1][ix+1], uvs[iy+1][ix],
                   cols[iy][ix], cols[iy][ix+1], cols[iy+1][ix+1], cols[iy+1][ix])


def add_bough_skirt(m, mat, oy, r_in, r_out, drop, segs, center, radius, rng):
    """Them 1 tang vay la kim 3D luon song quanh than (khong dung mat phang det)."""
    ring_in, ring_mid, ring_out = [], [], []
    for i in range(segs + 1):
        a = (i / float(segs)) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        pleat = math.sin(a * 5.0 + oy * 1.7) * 0.14 * r_out + rng.uniform(-0.06, 0.06) * r_out
        r_m = (r_in + r_out) * 0.52
        p_in = (ca * r_in, oy + 0.12 * r_out, sa * r_in)
        p_mid = (ca * r_m, oy - drop * 0.35 + pleat * 0.6, sa * r_m)
        p_out = (ca * r_out * rng.uniform(0.92, 1.08), oy - drop + pleat, sa * r_out * rng.uniform(0.92, 1.08))
        ring_in.append(p_in); ring_mid.append(p_mid); ring_out.append(p_out)
    for i in range(segs):
        u0 = 0.18 + ((i % 4) / 4.0) * 0.64
        u1 = u0 + 0.16
        c_in0, c_in1 = canopy_ao(ring_in[i], center, radius), canopy_ao(ring_in[i+1], center, radius)
        c_m0, c_m1 = canopy_ao(ring_mid[i], center, radius), canopy_ao(ring_mid[i+1], center, radius)
        c_o0, c_o1 = canopy_ao(ring_out[i], center, radius), canopy_ao(ring_out[i+1], center, radius)
        m.quad(mat, ring_in[i], ring_in[i+1], ring_mid[i+1], ring_mid[i],
               (u0, 0.92), (u1, 0.92), (u1, 0.48), (u0, 0.48), c_in0, c_in1, c_m1, c_m0)
        m.quad(mat, ring_mid[i], ring_mid[i+1], ring_out[i+1], ring_out[i],
               (u0, 0.48), (u1, 0.48), (u1, 0.05), (u0, 0.05), c_m0, c_m1, c_o1, c_o0)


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


def blob(m, mat, cx, cy, cz, rx, ry, rz, rng, jitter=0.22, lvl=1):
    v, f = icosphere(lvl)
    pts = [(cx+p[0]*rx*(1+rng.uniform(-jitter, jitter)),
            cy+p[1]*ry*(1+rng.uniform(-jitter, jitter)),
            cz+p[2]*rz*(1+rng.uniform(-jitter, jitter))) for p in v]
    for a, b, c in f:
        m.tri(mat, pts[a], pts[b], pts[c])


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


def branch(m, mat, x0, y0, z0, x1, y1, z1, r):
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
        pos, nor, uv, col = m.mats[name]
        n = len(pos)
        pb = b"".join(struct.pack("<3f", *p) for p in pos)
        nb = b"".join(struct.pack("<3f", *p) for p in nor)
        ub = b"".join(struct.pack("<2f", *u) for u in uv)
        cb = b"".join(struct.pack("<4f", *c) for c in col)
        ib = struct.pack("<%dI" % n, *range(n))
        mn = [min(p[i] for p in pos) for i in range(3)]
        mx = [max(p[i] for p in pos) for i in range(3)]
        v0 = add_view(pb, 34962); accs.append({"bufferView": v0, "componentType": 5126, "count": n, "type": "VEC3", "min": mn, "max": mx})
        v1 = add_view(nb, 34962); accs.append({"bufferView": v1, "componentType": 5126, "count": n, "type": "VEC3"})
        v2 = add_view(ub, 34962); accs.append({"bufferView": v2, "componentType": 5126, "count": n, "type": "VEC2"})
        v3 = add_view(cb, 34962); accs.append({"bufferView": v3, "componentType": 5126, "count": n, "type": "VEC4"})
        v4 = add_view(ib, 34963); accs.append({"bufferView": v4, "componentType": 5125, "count": n, "type": "SCALAR"})
        a = len(accs)-5
        prims.append({"attributes": {"POSITION": a, "NORMAL": a+1, "TEXCOORD_0": a+2, "COLOR_0": a+3}, "indices": a+4, "material": mi})
    materials = []
    for name in mats:
        c = mat_colors.get(name, (0.3, 0.5, 0.2))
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


COL = {
    "bark": (0.20, 0.12, 0.07), "birch_bark": (0.80, 0.78, 0.70),
    "foliage_oak": (0.95, 0.98, 0.92), "foliage_birch": (0.98, 0.98, 0.90),
    "foliage_spruce": (0.95, 0.98, 0.96), "foliage_olive_pine": (0.96, 0.95, 0.88),
    "foliage_bush": (0.90, 0.96, 0.82), "boulder": (0.45, 0.43, 0.40),
}


def oak(seed):
    rng = random.Random(seed); m = Mesh()
    h = 2.7 + rng.uniform(-0.2, 0.3)
    frustum(m, "bark", 0, 0, -0.1, h, 0.42, 0.25, 7, rng, 0.08)
    for i in range(4):
        a = i * math.pi/2 + rng.uniform(0, 0.5)
        branch(m, "bark", 0, 0.45, 0, math.cos(a)*0.8, -0.05, math.sin(a)*0.8, 0.13)
    sub_centers = [(0, h + 1.8, 0, 1.35)]
    for k in range(5):
        a = k * math.tau / 5.0 + rng.uniform(-0.25, 0.25)
        r = rng.uniform(1.1, 1.65)
        cx, cy, cz = math.cos(a)*r, h + rng.uniform(0.7, 1.5), math.sin(a)*r
        branch(m, "bark", 0, h*0.68, 0, cx, cy - 0.3, cz, 0.14)
        sub_centers.append((cx, cy, cz, 1.05))
    canopy_c = (0.0, h + 1.4, 0.0)
    for scx, scy, scz, rad in sub_centers:
        # 4 overlapping convex 3D leafy domes facing outward/upward (zero flat slices!)
        for s_idx in range(4):
            ang = s_idx * math.tau / 4.0 + rng.uniform(-0.3, 0.3)
            pt = rng.uniform(-0.65, -0.15) if s_idx < 3 else -1.15
            add_curved_shell(m, "foliage_oak", scx, scy, scz, rad * 1.15, rad * 0.95, rad * 0.85,
                             ang, pt, canopy_c, 3.0, rng, grid=3)
    return m


def birch(seed):
    rng = random.Random(seed); m = Mesh()
    h = 5.4 + rng.uniform(-0.4, 0.5)
    frustum(m, "birch_bark", 0, 0, -0.1, h, 0.21, 0.09, 6, rng, 0.05)
    for i in range(8):
        y = 0.45 + i * 0.62
        frustum(m, "bark", 0, 0, y, y+0.11, 0.21 - i*0.013, 0.21 - i*0.013, 6, None, 0, cap=False)
    sub_centers = [(0, h + 0.45, 0, 1.05)]
    for k in range(5):
        a = k * 1.35 + rng.uniform(-0.2, 0.4)
        y = h * (0.50 + 0.09 * k)
        cx, cy, cz = math.cos(a)*1.05, y + 0.95, math.sin(a)*1.05
        branch(m, "birch_bark", 0, y, 0, cx, cy - 0.15, cz, 0.06)
        sub_centers.append((cx, cy, cz, 0.85))
    canopy_c = (0.0, h * 0.85, 0.0)
    for scx, scy, scz, rad in sub_centers:
        for s_idx in range(3):
            ang = s_idx * math.tau / 3.0 + rng.uniform(-0.3, 0.3)
            pt = rng.uniform(-0.6, -0.15) if s_idx < 2 else -1.1
            add_curved_shell(m, "foliage_birch", scx, scy, scz, rad * 1.1, rad * 0.95, rad * 0.8,
                             ang, pt, canopy_c, 2.6, rng, grid=3)
    return m


def spruce(seed, mat_name="foliage_spruce"):
    rng = random.Random(seed); m = Mesh()
    h = 9.2 + rng.uniform(-0.8, 1.0)
    frustum(m, "bark", 0, 0, -0.1, h * 0.65, 0.30, 0.04, 6, rng, 0.06)
    canopy_c = (0.0, h * 0.50, 0.0)
    tiers = 11
    for ti in range(tiers):
        t = ti / (tiers - 1)
        y = 1.25 + t * (h - 2.2)
        r_out = (3.15 - t * 2.20) * rng.uniform(0.94, 1.06)
        r_in = max(0.05, 0.22 - t * 0.16)
        drop = r_out * rng.uniform(0.34, 0.48)
        add_bough_skirt(m, mat_name, y, r_in, r_out, drop, 16, canopy_c, 3.6, rng)
    add_curved_shell(m, mat_name, 0.0, h - 0.75, 0.0, 0.95, 1.15, 0.85, 0.0, -0.6, canopy_c, 3.6, rng, grid=2)
    add_curved_shell(m, mat_name, 0.0, h - 0.75, 0.0, 0.95, 1.15, 0.85, math.pi*0.5, -0.6, canopy_c, 3.6, rng, grid=2)
    return m


def bush(seed):
    rng = random.Random(seed); m = Mesh()
    canopy_c = (0.0, 0.65, 0.0)
    puffs = [(0.0, 0.62, 0.0, 0.85), (0.48, 0.42, 0.22, 0.62), (-0.45, 0.44, -0.25, 0.65), (0.12, 0.40, -0.48, 0.58)]
    for px, py, pz, rad in puffs:
        for s_idx in range(3):
            ang = s_idx * math.tau / 3.0 + rng.uniform(-0.3, 0.3)
            pt = rng.uniform(-0.65, -0.20) if s_idx < 2 else -1.15
            add_curved_shell(m, "foliage_bush", px, py, pz, rad * 1.1, rad * 0.95, rad * 0.85,
                             ang, pt, canopy_c, 1.4, rng, grid=2)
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
            ("tree_spruce_v1", spruce(3, "foliage_spruce")),
            ("tree_spruce_v2", spruce(41, "foliage_olive_pine")),
            ("deco_bush", bush(77)),
            ("rock_boulder_v1", boulder(2, 2)), ("rock_boulder_v2", boulder(9, 3)),
            ("rock_boulder_v3", boulder(23, 1))]
    for name, mesh in jobs:
        write_glb(os.path.join(OUT, name + ".glb"), mesh, COL)
