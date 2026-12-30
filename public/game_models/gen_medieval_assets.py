#!/usr/bin/env python3
"""
Procedural glTF 2.0 (.glb) generator for Medieval Art Refactor (Steps 3, 4, 5):
- wall_wood_post.glb: Staggered pointed round palisade logs + inner cross-rails
- gate_wood.glb: Medieval timber gatehouse with pitched shingle roof & 2 flanking wooden watchtowers (preserves Frame, Door_L, Door_R & open/closed animations)
- tree_pine_v1.glb, tree_pine_v2.glb, tree_pine_v3.glb, tree_pine.glb, resource_tree.glb: Multi-tiered asymmetric conifers
- cliff_layered_v1..v4.glb: Faceted horizontal-strata rock cliff modules with terrace ledges
"""
import json
import math
import os
import random
import struct

OUT_DIR = "/home/ba-thi/Documents/Game/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def srgb_to_lin(hex_str):
    h = hex_str.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    out.append(1.0)
    return out


def euler_to_quat(rx_deg, ry_deg, rz_deg):
    x, y, z = [math.radians(a) * 0.5 for a in (rx_deg, ry_deg, rz_deg)]
    cx, sx = math.cos(x), math.sin(x)
    cy, sy = math.cos(y), math.sin(y)
    cz, sz = math.cos(z), math.sin(z)
    return [
        sx * cy * cz + cx * sy * sz,
        cx * sy * cz - sx * cy * sz,
        cx * cy * sz + sx * sy * cz,
        cx * cy * cz - sx * sy * sz,
    ]


def rot_pt(p, yaw_deg=0.0, pitch_deg=0.0, roll_deg=0.0):
    x, y, z = p
    if roll_deg:
        a = math.radians(roll_deg)
        x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
    if pitch_deg:
        a = math.radians(pitch_deg)
        y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
    if yaw_deg:
        a = math.radians(yaw_deg)
        x, z = x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)
    return (x, y, z)


def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def v_norm(a):
    l = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    if l < 1e-8:
        return (0.0, 1.0, 0.0)
    return (a[0] / l, a[1] / l, a[2] / l)


class MeshBuilder:
    def __init__(self):
        # mat_name -> [hex_color, roughness, P, N, UV, I]
        self.surfs = {}

    def _surf(self, mat_name, hex_col, rough=0.9):
        if mat_name not in self.surfs:
            self.surfs[mat_name] = [hex_col, rough, [], [], [], []]
        return self.surfs[mat_name]

    def add_tri(self, mat_name, hex_col, p0, p1, p2, rough=0.9):
        s = self._surf(mat_name, hex_col, rough)
        P, N, I = s[2], s[3], s[5]
        n = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
        k = len(P)
        P.extend([p0, p1, p2])
        N.extend([n, n, n])
        I.extend([k, k + 1, k + 2])

    def add_quad(self, mat_name, hex_col, p0, p1, p2, p3, rough=0.9):
        s = self._surf(mat_name, hex_col, rough)
        P, N, I = s[2], s[3], s[5]
        n = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
        k = len(P)
        P.extend([p0, p1, p2, p3])
        N.extend([n, n, n, n])
        I.extend([k, k + 1, k + 2, k, k + 2, k + 3])

    def add_quad_uv(self, mat_name, hex_col, p0, p1, p2, p3, uv0, uv1, uv2, uv3, rough=0.92):
        s = self._surf(mat_name, hex_col, rough)
        P, N, UV, I = s[2], s[3], s[4], s[5]
        n = v_norm(v_cross(v_sub(p1, p0), v_sub(p2, p0)))
        k = len(P)
        P.extend([p0, p1, p2, p3])
        N.extend([n, n, n, n])
        UV.extend([uv0, uv1, uv2, uv3])
        I.extend([k, k + 1, k + 2, k, k + 2, k + 3])

    def add_box(self, mat_name, hex_col, center, size, yaw=0.0, pitch=0.0, roll=0.0, rough=0.9):
        cx, cy, cz = center
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        faces = [
            [(1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)],
            [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)],
            [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)],
            [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
            [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)],
            [(1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)],
        ]
        for q in faces:
            pts = []
            for u, v, w in q:
                rx, ry, rz = rot_pt((u * hx, v * hy, w * hz), yaw, pitch, roll)
                pts.append((cx + rx, cy + ry, cz + rz))
            self.add_quad(mat_name, hex_col, pts[0], pts[1], pts[2], pts[3], rough)

    def add_frustum(self, mat_name, hex_col, center_base, r_bot, r_top, height, sides=7, yaw=0.0, tilt_x=0.0, tilt_z=0.0, jitter=0.0, rng=None, cap_top=True):
        bx, by, bz = center_base
        bot_ring = []
        top_ring = []
        for i in range(sides):
            ang = math.radians(yaw) + (i / sides) * math.tau
            jb = 1.0 + (rng.uniform(-jitter, jitter) if rng and jitter > 0 else 0.0)
            jt = 1.0 + (rng.uniform(-jitter, jitter) if rng and jitter > 0 else 0.0)
            bot_ring.append((bx + math.cos(ang) * r_bot * jb, by, bz + math.sin(ang) * r_bot * jb))
            top_ring.append((bx + tilt_x + math.cos(ang) * r_top * jt, by + height, bz + tilt_z + math.sin(ang) * r_top * jt))
        for i in range(sides):
            ni = (i + 1) % sides
            if r_top <= 0.005:
                apex = (bx + tilt_x, by + height, bz + tilt_z)
                self.add_tri(mat_name, hex_col, bot_ring[ni], bot_ring[i], apex)
            else:
                self.add_quad(mat_name, hex_col, bot_ring[ni], bot_ring[i], top_ring[i], top_ring[ni])
        if cap_top and r_top > 0.005:
            tc = (bx + tilt_x, by + height, bz + tilt_z)
            for i in range(sides):
                ni = (i + 1) % sides
                self.add_tri(mat_name, hex_col, top_ring[ni], top_ring[i], tc)

    def add_gable_roof(self, mat_name, hex_col, center, width_x, depth_z, height_y, yaw=0.0):
        # Ridge runs along X axis
        cx, cy, cz = center
        hx, hz = width_x * 0.5, depth_z * 0.5
        # 6 corners
        fl = (-hx, 0, hz)
        fr = (hx, 0, hz)
        bl = (-hx, 0, -hz)
        br = (hx, 0, -hz)
        tl = (-hx, height_y, 0)
        tr = (hx, height_y, 0)
        def trf(p):
            rx, ry, rz = rot_pt(p, yaw)
            return (cx + rx, cy + ry, cz + rz)
        FL, FR, BL, BR, TL, TR = [trf(p) for p in (fl, fr, bl, br, tl, tr)]
        self.add_quad(mat_name, hex_col, FL, FR, TR, TL, 0.86)
        self.add_quad(mat_name, hex_col, BR, BL, TL, TR, 0.86)
        self.add_tri(mat_name, hex_col, BL, FL, TL, 0.88)
        self.add_tri(mat_name, hex_col, FR, BR, TR, 0.88)


class GlbNode:
    def __init__(self, name, pos=(0.0, 0.0, 0.0)):
        self.name = name
        self.pos = pos
        self.mb = MeshBuilder()
        self.children = []

    def child(self, name, pos=(0.0, 0.0, 0.0)):
        c = GlbNode(name, pos)
        self.children.append(c)
        return c


def export_glb(filename, root_node, animations=None):
    g = {
        "asset": {"version": "2.0", "generator": "medieval-art-gen"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [],
        "meshes": [],
        "materials": [],
        "accessors": [],
        "bufferViews": [],
    }
    buf = bytearray()
    mat_map = {}

    def get_mat_idx(mname, hex_col, rough):
        if mname in mat_map:
            return mat_map[mname]
        idx = len(g["materials"])
        g["materials"].append({
            "name": mname,
            "pbrMetallicRoughness": {
                "baseColorFactor": srgb_to_lin(hex_col),
                "metallicFactor": 0.0,
                "roughnessFactor": rough,
            },
        })
        mat_map[mname] = idx
        return idx

    def add_acc(data, typ, comp=5126, target=None, with_minmax=False):
        n_comp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[typ]
        while len(buf) % 4:
            buf.append(0)
        off = len(buf)
        flat = [v for d in data for v in (d if n_comp > 1 else [d])]
        fmt = "f" if comp == 5126 else ("I" if comp == 5125 else "H")
        buf.extend(struct.pack(f"<{len(flat)}{fmt}", *flat))
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(buf) - off}
        if target:
            bv["target"] = target
        g["bufferViews"].append(bv)
        acc = {
            "bufferView": len(g["bufferViews"]) - 1,
            "componentType": comp,
            "count": len(data),
            "type": typ,
        }
        if with_minmax and len(data) > 0:
            if n_comp == 1:
                acc["min"] = [min(data)]
                acc["max"] = [max(data)]
            else:
                acc["min"] = [min(d[i] for d in data) for i in range(n_comp)]
                acc["max"] = [max(d[i] for d in data) for i in range(n_comp)]
        g["accessors"].append(acc)
        return len(g["accessors"]) - 1

    node_indices = {}

    def visit(n):
        idx = len(g["nodes"])
        nd = {"name": n.name}
        if any(abs(v) > 1e-6 for v in n.pos):
            nd["translation"] = list(n.pos)
        g["nodes"].append(nd)
        node_indices[n.name] = idx

        if n.mb.surfs:
            prims = []
            for mname, (hex_col, rough, P, Nm, UV, Ind) in n.mb.surfs.items():
                if not P:
                    continue
                midx = get_mat_idx(mname, hex_col, rough)
                comp_i = 5125 if len(P) > 65530 else 5123
                attrs = {
                    "POSITION": add_acc(P, "VEC3", 5126, 34962, True),
                    "NORMAL": add_acc(Nm, "VEC3", 5126, 34962, False),
                }
                if len(UV) == len(P):
                    attrs["TEXCOORD_0"] = add_acc(UV, "VEC2", 5126, 34962, False)
                prims.append({
                    "attributes": attrs,
                    "indices": add_acc(Ind, "SCALAR", comp_i, 34963, False),
                    "material": midx,
                })
            if prims:
                g["meshes"].append({"name": n.name + "_mesh", "primitives": prims})
                nd["mesh"] = len(g["meshes"]) - 1

        if n.children:
            nd["children"] = [visit(ch) for ch in n.children]
        return idx

    visit(root_node)

    if animations:
        g["animations"] = []
        for anim_name, tracks in animations.items():
            samplers = []
            channels = []
            for (target_name, path), keyframes in tracks.items():
                t_acc = add_acc([k[0] for k in keyframes], "SCALAR", 5126, None, True)
                if path == "rotation":
                    o_acc = add_acc([euler_to_quat(*k[1]) for k in keyframes], "VEC4", 5126, None, False)
                else:
                    o_acc = add_acc([k[1] for k in keyframes], "VEC3", 5126, None, False)
                s_idx = len(samplers)
                samplers.append({"input": t_acc, "output": o_acc, "interpolation": "LINEAR"})
                channels.append({"sampler": s_idx, "target": {"node": node_indices[target_name], "path": path}})
            g["animations"].append({"name": anim_name, "samplers": samplers, "channels": channels})

    while len(buf) % 4:
        buf.append(0)
    g["buffers"] = [{"byteLength": len(buf)}]
    js = json.dumps(g, separators=(",", ":")).encode("utf-8")
    js += b" " * (-len(js) % 4)
    total_len = 12 + 8 + len(js) + 8 + len(buf)
    out_path = os.path.join(OUT_DIR, f"{filename}.glb")
    with open(out_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total_len))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(buf), 0x004E4942) + buf)
    print(f"Wrote {out_path} ({total_len} bytes)")


# ==============================================================================
# 1. Palisade Wooden Wall Stakes (wall_wood_post.glb)
# ==============================================================================
def build_palisade_post():
    rng = random.Random(301)
    root = GlbNode("wall_wood_post")
    mesh_n = root.child("wall_wood_post_mesh")
    # 3 tightly-packed logs spanning [-0.25 .. +0.25] so 4 instances fill 2.0m seamlessly
    specs = [
        (-0.165, 2.22, 0.088, -0.02, 0.015, "bark", "#4f3622"),
        (0.000, 2.68, 0.094, 0.015, -0.02, "wood_d", "#3d291a"),
        (0.165, 2.40, 0.086, 0.02, 0.01, "bark", "#593d27"),
    ]
    for lx, h, rad, tx, tz, mname, col in specs:
        shaft_h = h - 0.42
        mesh_n.mb.add_frustum(mname, col, (lx, 0.0, 0.0), rad * 1.06, rad * 0.94, shaft_h, sides=6, yaw=rng.uniform(0, 60), tilt_x=tx, tilt_z=tz, cap_top=False)
        mesh_n.mb.add_frustum("cut", "#805c3b", (lx + tx, shaft_h, tz), rad * 0.94, 0.0, 0.44, sides=6, yaw=rng.uniform(0, 60), tilt_x=tx * 0.3, tilt_z=tz * 0.3, cap_top=False)
    # Inner horizontal binding rails & iron nails
    for ry in (0.68, 1.68):
        mesh_n.mb.add_box("wood", "#4a3321", (0.0, ry, 0.085), (0.50, 0.13, 0.07))
    export_glb("wall_wood_post", root)


# ==============================================================================
# 2. Palisade Wooden Gatehouse with Pitched Roof & 2 Watchtowers (gate_wood.glb)
# ==============================================================================
def build_wooden_gatehouse():
    root = GlbNode("gate_wood")
    frame = root.child("Frame", (0.0, 0.0, 0.0))

    # Two flanking timber watchtowers at X = -1.62 and X = +1.62 (matching refs/cong_go.png)
    for side in (-1.0, 1.0):
        tx = side * 1.62
        # Stone footing pad
        frame.mb.add_box("stone", "#68625a", (tx, 0.16, 0.0), (0.98, 0.32, 1.16))
        # 4 heavy corner timber posts up to Y = 4.35m
        for px in (-0.40, 0.40):
            for pz in (-0.46, 0.46):
                frame.mb.add_box("wood_d", "#3b281a", (tx + px, 2.30, pz), (0.14, 4.28, 0.14))
        # Boarded lower tower shaft & diagonal X-braces
        frame.mb.add_box("bark", "#543a26", (tx, 1.85, 0.0), (0.74, 3.05, 0.84))
        for z_face in (-0.45, 0.45):
            frame.mb.add_box("wood_d", "#362417", (tx, 1.25, z_face), (0.82, 0.10, 0.06), roll=38)
            frame.mb.add_box("wood_d", "#362417", (tx, 1.25, z_face), (0.82, 0.10, 0.06), roll=-38)
        # Upper watch platform floor at Y = 3.42m + wooden parapet railings
        frame.mb.add_box("wood", "#4c3523", (tx, 3.42, 0.0), (1.06, 0.14, 1.22))
        for pz in (-0.54, 0.54):
            frame.mb.add_box("bark", "#573c28", (tx, 3.80, pz), (1.02, 0.64, 0.08))
        for px in (-0.47, 0.47):
            frame.mb.add_box("bark", "#573c28", (tx + px, 3.80, 0.0), (0.08, 0.64, 1.12))
        # Steep dark shingled watchtower gable roof (Y = 4.42 .. 5.35m)
        frame.mb.add_gable_roof("roof_d", "#453831", (tx, 4.40, 0.0), 1.26, 1.44, 0.92, yaw=90.0)

    # Central gatehouse portal beam, walkway gallery & pitched shingle roof
    frame.mb.add_box("wood_d", "#3b281a", (0.0, 2.82, 0.0), (2.48, 0.24, 0.68))
    frame.mb.add_box("wood", "#523925", (0.0, 3.16, -0.32), (2.44, 0.46, 0.08))
    frame.mb.add_box("wood", "#523925", (0.0, 3.16, 0.32), (2.44, 0.46, 0.08))
    # Angled support struts under portal lintel
    for side in (-1.0, 1.0):
        frame.mb.add_box("wood_d", "#3b281a", (side * 1.02, 2.50, 0.0), (0.14, 0.65, 0.20), roll=-side * 35)
    # Steep central roof over gate passage
    frame.mb.add_gable_roof("roof_d", "#4a3b33", (0.0, 3.38, 0.0), 2.56, 1.16, 0.88, yaw=0.0)

    # Double doors (Door_L & Door_R) preserving exact node names & open/closed animations
    door_l = root.child("Door_L", (-1.16, 0.0, 0.0))
    door_l.mb.add_box("wood", "#593e29", (0.57, 1.34, 0.0), (1.12, 2.64, 0.12))
    for iy in (0.55, 1.35, 2.15):
        door_l.mb.add_box("iron", "#26282a", (0.55, iy, 0.0), (1.06, 0.09, 0.15))

    door_r = root.child("Door_R", (1.16, 0.0, 0.0))
    door_r.mb.add_box("wood", "#593e29", (-0.57, 1.34, 0.0), (1.12, 2.64, 0.12))
    for iy in (0.55, 1.35, 2.15):
        door_r.mb.add_box("iron", "#26282a", (-0.55, iy, 0.0), (1.06, 0.09, 0.15))

    anims = {
        "closed": {
            ("Door_L", "rotation"): [(0.0, (0, 0, 0)), (0.1, (0, 0, 0))],
            ("Door_R", "rotation"): [(0.0, (0, 0, 0)), (0.1, (0, 0, 0))],
        },
        "open": {
            ("Door_L", "rotation"): [(0.0, (0, 0, 0)), (0.35, (0, 86, 0))],
            ("Door_R", "rotation"): [(0.0, (0, 0, 0)), (0.35, (0, -86, 0))],
        },
    }
    export_glb("gate_wood", root, anims)


# ==============================================================================
# 3. Realistic 3D Branch-Card Medieval Pine Trees (tree_pine_v1..v3, tree_pine, resource_tree)
# ==============================================================================
def build_pine_variant(fname, seed, total_h, base_r, tiers):
    rng = random.Random(seed)
    root = GlbNode(fname)
    lean_x = rng.uniform(-0.18, 0.18)
    lean_z = rng.uniform(-0.18, 0.18)
    # Tapered bark trunk (6-sided rough timber, slender so dense foliage covers it naturally)
    root.mb.add_frustum("bark", "#3b291d", (0.0, 0.0, 0.0), base_r * 0.095, base_r * 0.025, total_h * 0.86, sides=6, tilt_x=lean_x, tilt_z=lean_z, cap_top=False)

    start_y = total_h * 0.12
    span_y = total_h * 0.84
    for ti in range(tiers):
        frac = ti / max(1, tiers - 1)
        ty = start_y + frac * span_y
        tx_c = lean_x * frac
        tz_c = lean_z * frac
        b_len = base_r * (1.18 - frac * 0.72) * rng.uniform(0.92, 1.14)
        b_wid = b_len * 1.16
        n_boughs = 9 if ti < tiers - 3 else 6
        ang_off = rng.uniform(0.0, math.tau)
        for bi in range(n_boughs):
            ang = ang_off + (bi / n_boughs) * math.tau + rng.uniform(-0.18, 0.18)
            ca, sa = math.cos(ang), math.sin(ang)
            px, pz = -sa * (b_wid * 0.5), ca * (b_wid * 0.5)
            droop = -b_len * rng.uniform(0.28, 0.48)
            # Inner attachment near trunk, outer tip drooping downward
            iy = ty + rng.uniform(-0.12, 0.18)
            oy = iy + droop
            ox = tx_c + ca * b_len
            oz = tz_c + sa * b_len
            roll_y = rng.uniform(-0.32, 0.32) * b_wid
            p0 = (tx_c - px * 0.35, iy - roll_y * 0.2, tz_c - pz * 0.35)
            p1 = (tx_c + px * 0.35, iy + roll_y * 0.2, tz_c + pz * 0.35)
            p2 = (ox + px, oy + roll_y, oz + pz)
            p3 = (ox - px, oy - roll_y, oz - pz)
            root.mb.add_quad_uv("pine_branch", "#35452b", p0, p1, p2, p3, (0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0))

    # Crossed vertical leader tuft at top of pine crown
    top_y = total_h * 0.80
    top_h = total_h * 0.24
    top_w = base_r * 0.42
    for ang_deg in (0.0, 90.0):
        a = math.radians(ang_deg + rng.uniform(-15.0, 15.0))
        dx, dz = math.cos(a) * top_w, math.sin(a) * top_w
        root.mb.add_quad_uv(
            "pine_branch", "#3b4c2f",
            (lean_x - dx, top_y, lean_z - dz),
            (lean_x + dx, top_y, lean_z + dz),
            (lean_x + dx * 0.7, top_y + top_h, lean_z + dz * 0.7),
            (lean_x - dx * 0.7, top_y + top_h, lean_z - dz * 0.7),
            (0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)
        )
    export_glb(fname, root)


# ==============================================================================
# 4. Craggy Stratified Cliff Modules (cliff_layered_v1..v4.glb — irregular rock buttresses)
# ==============================================================================
def build_cliff_module(fname, seed, width, height, depth):
    rng = random.Random(seed)
    root = GlbNode(fname)
    n_layers = 5
    layer_h = height / n_layers
    for li in range(n_layers):
        y0 = li * layer_h
        shrink = 1.0 - (li / n_layers) * 0.28
        n_cols = 4
        col_w = (width * shrink) / n_cols
        for ci in range(n_cols):
            cx = -width * shrink * 0.5 + (ci + 0.5) * col_w + rng.uniform(-0.45, 0.45)
            cz = rng.uniform(-0.65, 0.65) - (li * 0.24)
            rx = col_w * rng.uniform(0.68, 0.92)
            rz = depth * shrink * rng.uniform(0.45, 0.65)
            bh = layer_h * rng.uniform(0.95, 1.18)
            yaw = rng.uniform(0.0, 360.0)
            mname = "cliff_rock" if (li + ci) % 2 == 0 else "cliff_dark"
            col = "#5e5a52" if mname == "cliff_rock" else "#47443f"
            # Tapered irregular 7-sided craggy rock buttress instead of rectangular boxes
            root.mb.add_frustum(
                mname, col, (cx, y0, cz),
                max(rx, rz), max(rx, rz) * rng.uniform(0.62, 0.84),
                bh, sides=7, yaw=yaw,
                tilt_x=rng.uniform(-0.22, 0.22), tilt_z=rng.uniform(-0.22, 0.22),
                jitter=0.26, rng=rng, cap_top=True
            )
            if rng.random() < 0.70:
                root.mb.add_frustum(
                    "cliff_dark", "#3f3c3a", (cx, y0 + bh * 0.78, cz + rz * 0.14),
                    max(rx, rz) * 0.92, max(rx, rz) * 0.74,
                    layer_h * 0.24, sides=6, yaw=yaw + 22.0,
                    jitter=0.24, rng=rng, cap_top=True
                )
    export_glb(fname, root)


# ==============================================================================
# 5. Alpha-Tested Crossed Grass & Reed Cards + Organic Meadow Shrubs
# ==============================================================================
def _add_crossed_cards(mb, mat_name, hex_col, width, height, rng):
    for ang_deg in (0.0, 60.0, 120.0):
        ang = math.radians(ang_deg + rng.uniform(-10.0, 10.0))
        hw = width * 0.5 * rng.uniform(0.90, 1.12)
        h = height * rng.uniform(0.90, 1.12)
        dx = math.cos(ang) * hw
        dz = math.sin(ang) * hw
        lean_x = rng.uniform(-0.06, 0.06)
        lean_z = rng.uniform(-0.06, 0.06)
        p0 = (-dx, -0.04, -dz)
        p1 = (dx, -0.04, dz)
        p2 = (dx + lean_x, h, dz + lean_z)
        p3 = (-dx + lean_x, h, -dz + lean_z)
        mb.add_quad_uv(mat_name, hex_col, p0, p1, p2, p3, (0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0))


def build_grass_tuft():
    rng = random.Random(601)
    root = GlbNode("deco_grass")
    _add_crossed_cards(root.mb, "grass_card", "#636e3b", 1.15, 0.85, rng)
    export_glb("deco_grass", root)


def build_meadow_shrub():
    rng = random.Random(602)
    root = GlbNode("deco_bush")
    # Soft irregular multi-mound leafy shrub (high jitter 7-sided organic cushions)
    mounds = [
        (0.0, 0.0, 0.65, 0.72),
        (-0.34, 0.20, 0.50, 0.52),
        (0.36, -0.16, 0.52, 0.56),
        (0.14, 0.34, 0.45, 0.48),
        (-0.22, -0.30, 0.46, 0.48),
    ]
    for idx, (mx, mz, rad, mh) in enumerate(mounds):
        col = "#43502a" if idx % 2 == 0 else "#515e33"
        mname = "pine_d" if idx % 2 == 0 else "pine"
        root.mb.add_frustum(mname, col, (mx, -0.04, mz), rad * 0.94, rad * 0.68, mh * 0.55, sides=7, yaw=rng.uniform(0, 60), jitter=0.22, rng=rng, cap_top=False)
        root.mb.add_frustum(mname, col, (mx, mh * 0.51, mz), rad * 0.68, rad * 0.16, mh * 0.45, sides=7, yaw=rng.uniform(0, 60), jitter=0.22, rng=rng, cap_top=True)
    export_glb("deco_bush", root)


def build_shoreline_reeds():
    rng = random.Random(603)
    root = GlbNode("reeds")
    _add_crossed_cards(root.mb, "reeds_card", "#5a6337", 1.25, 1.48, rng)
    export_glb("reeds", root)


if __name__ == "__main__":
    build_palisade_post()
    build_wooden_gatehouse()
    build_pine_variant("tree_pine_v1", 401, 8.6, 2.35, 11)
    build_pine_variant("tree_pine_v2", 402, 7.2, 2.05, 10)
    build_pine_variant("tree_pine_v3", 403, 9.6, 2.55, 12)
    build_pine_variant("tree_pine", 404, 8.2, 2.20, 11)
    build_pine_variant("resource_tree", 405, 5.2, 1.62, 9)
    build_cliff_module("cliff_layered_v1", 501, 10.5, 9.2, 5.2)
    build_cliff_module("cliff_layered_v2", 502, 11.5, 10.0, 5.6)
    build_cliff_module("cliff_layered_v3", 503, 9.5, 8.5, 4.8)
    build_cliff_module("cliff_layered_v4", 504, 12.0, 9.6, 5.4)
    build_grass_tuft()
    build_meadow_shrub()
    build_shoreline_reeds()
