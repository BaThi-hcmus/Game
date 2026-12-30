#!/usr/bin/env python3
"""Sinh 4 texture tan la nhuyen (512x512 RGBA, alpha sac net cho ALPHA_SCISSOR):
  - foliage_oak.png        : chum la soi day, xanh dam -> xanh la tuoi -> vang chanh
  - foliage_birch.png      : chum la bach duong thoang, vang xanh ruc
  - foliage_spruce.png     : canh la kim van sam xanh lam (blue-green spruce)
  - foliage_olive_pine.png : canh la kim thong nau-oliu am (nhu cay vang-nau trong new.png)
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def leaf_poly(cx, cy, length, width, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    # Almond / ovate leaf shape with pointed tip
    for i in range(10):
        t = (i / 10.0) * math.tau
        lx = math.cos(t) * length * 0.5
        # taper tip
        w_scale = 1.0 - 0.35 * max(0.0, math.cos(t))
        ly = math.sin(t) * width * 0.5 * w_scale
        pts.append((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca))
    return pts


def make_broadleaf(name, seed, pal_dark, pal_mid, pal_bright, density=1100, leaf_len=(14, 26), spread=0.44):
    rng = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Organic cluster boundary: 7 overlapping sub-blobs so silhouette is irregular & fluffy
    centers = [(S * 0.5, S * 0.5, S * spread)]
    for k in range(6):
        a = k * math.tau / 6.0 + rng.uniform(-0.3, 0.3)
        dist = S * spread * rng.uniform(0.35, 0.55)
        centers.append((S * 0.5 + math.cos(a) * dist, S * 0.5 + math.sin(a) * dist, S * spread * rng.uniform(0.45, 0.62)))

    def sample_pos():
        cx0, cy0, rad = rng.choice(centers)
        r = rad * (rng.random() ** 0.6)
        a = rng.uniform(0, math.tau)
        return cx0 + math.cos(a) * r, cy0 + math.sin(a) * r

    # Subtle dark twigs in center
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        r = S * spread * rng.uniform(0.4, 0.75)
        d.line([(S * 0.5, S * 0.5), (S * 0.5 + math.cos(a) * r, S * 0.5 + math.sin(a) * r)],
               fill=(58, 42, 26, 255), width=rng.randint(2, 4))

    # Layer 1: Deep shadow inner leaves
    for _ in range(int(density * 0.35)):
        x, y = sample_pos()
        L = rng.uniform(*leaf_len) * 1.05
        W = L * rng.uniform(0.48, 0.66)
        col = rng.choice(pal_dark) + (255,)
        d.polygon(leaf_poly(x, y, L, W, rng.uniform(0, math.tau)), fill=col)

    # Layer 2: Rich mid-tone leaves
    for _ in range(int(density * 0.42)):
        x, y = sample_pos()
        L = rng.uniform(*leaf_len)
        W = L * rng.uniform(0.45, 0.64)
        col = rng.choice(pal_mid) + (255,)
        d.polygon(leaf_poly(x, y, L, W, rng.uniform(0, math.tau)), fill=col)

    # Layer 3: Sunlit highlight leaves (biased slightly toward top-left & outer tips)
    for _ in range(int(density * 0.25)):
        x, y = sample_pos()
        x -= S * 0.04
        y -= S * 0.05
        L = rng.uniform(*leaf_len) * 0.88
        W = L * rng.uniform(0.44, 0.60)
        col = rng.choice(pal_bright) + (255,)
        d.polygon(leaf_poly(x, y, L, W, rng.uniform(0, math.tau)), fill=col)

    img.save(os.path.join(OUT, name))
    print("wrote", name)


def make_conifer(name, seed, pal_dark, pal_mid, pal_bright):
    """Canh la kim day dac xoe ra tu goc duoi, nhieu tang dam-nhat."""
    rng = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    root = (S * 0.5, S * 0.88)
    branches = []
    for i in range(17):
        ang = -math.pi * 0.5 + (i - 8) * 0.14 + rng.uniform(-0.05, 0.05)
        length = S * rng.uniform(0.55, 0.80) * (1.0 - 0.15 * abs(i - 8) / 8.0)
        ex = root[0] + math.cos(ang) * length
        ey = root[1] + math.sin(ang) * length
        branches.append((root, (ex, ey), ang))
        d.line([root, (ex, ey)], fill=(48, 34, 22, 255), width=3)

    for pass_idx, pal in enumerate((pal_dark, pal_mid, pal_bright)):
        count = (1350, 1500, 900)[pass_idx]
        for _ in range(count):
            _, (ex, ey), bang = rng.choice(branches)
            t = rng.uniform(0.06, 1.02)
            spread = 22.0 + 18.0 * (1.0 - t)
            bx = root[0] + (ex - root[0]) * t + rng.uniform(-spread, spread)
            by = root[1] + (ey - root[1]) * t + rng.uniform(-spread, spread)
            if pass_idx == 2:
                by -= 8
                bx -= 5
            n_ang = bang + rng.uniform(-0.95, 0.95)
            n_len = rng.uniform(13, 24) * (1.0 - 0.12 * pass_idx)
            n_wid = rng.uniform(4.5, 7.5)
            col = rng.choice(pal) + (255,)
            d.polygon(leaf_poly(bx, by, n_len, n_wid, n_ang), fill=col)

    img.save(os.path.join(OUT, name))
    print("wrote", name)


if __name__ == "__main__":
    make_broadleaf(
        "foliage_oak.png", 11,
        pal_dark=[(26, 56, 16), (34, 68, 20), (20, 44, 14)],
        pal_mid=[(62, 108, 30), (76, 124, 36), (52, 94, 26)],
        pal_bright=[(124, 166, 52), (146, 184, 64), (104, 148, 44)],
        density=1250, leaf_len=(14, 24), spread=0.42
    )
    make_broadleaf(
        "foliage_birch.png", 23,
        pal_dark=[(54, 84, 22), (66, 98, 26), (44, 70, 18)],
        pal_mid=[(108, 144, 38), (124, 160, 44), (92, 128, 34)],
        pal_bright=[(168, 194, 62), (186, 206, 74), (150, 178, 52)],
        density=950, leaf_len=(12, 21), spread=0.40
    )
    make_conifer(
        "foliage_spruce.png", 37,
        pal_dark=[(18, 44, 32), (24, 54, 40), (14, 34, 24)],
        pal_mid=[(38, 82, 62), (48, 96, 72), (32, 70, 52)],
        pal_bright=[(74, 126, 96), (90, 142, 108), (62, 112, 84)],
    )
    make_conifer(
        "foliage_olive_pine.png", 53,
        pal_dark=[(36, 44, 16), (46, 54, 20), (28, 34, 12)],
        pal_mid=[(70, 82, 30), (84, 94, 36), (58, 70, 26)],
        pal_bright=[(116, 122, 48), (132, 134, 56), (102, 110, 42)],
    )
