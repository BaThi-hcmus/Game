#!/usr/bin/env python3
"""Sinh 2 texture tileable 512px cho duong mon kieu Age of Empires II DE (new.png):
  - medieval_gravel.png : soi da vun nhieu goc canh (xam, da voi, nau, trang duc)
                          co highlight tren-trai va bong duoi-phai, chen dat bui.
  - medieval_dirt.png   : dat cat vang am (golden-ochre) pha hat min, loang tu nhien.
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def wrap_poly(draw, pts, fill, outline=None):
    for dx in (-S, 0, S):
        for dy in (-S, 0, S):
            p = [(x + dx, y + dy) for x, y in pts]
            draw.polygon(p, fill=fill, outline=outline)


def tiled_blur(img, radius):
    big = Image.new(img.mode, (S * 3, S * 3))
    for i in range(3):
        for j in range(3):
            big.paste(img, (i * S, j * S))
    big = big.filter(ImageFilter.GaussianBlur(radius))
    return big.crop((S, S, 2 * S, 2 * S))


def mottle(rng, base, var, n=500, rmin=16, rmax=54, blur=12):
    layer = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(layer)
    for _ in range(n):
        k = rng.uniform(-var, var)
        col = tuple(max(0, min(255, int(c * (1.0 + k)))) for c in base)
        x, y, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(rmin, rmax)
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - r, y + dy - r, x + dx + r, y + dy + r), fill=col)
    return tiled_blur(layer, blur)


def angular_stone(rng, cx, cy, rx, ry):
    n = rng.randint(5, 8)
    rot = rng.uniform(0, math.tau)
    pts = []
    for i in range(n):
        a = rot + (i / n) * math.tau + rng.uniform(-0.22, 0.22)
        rr = rng.uniform(0.72, 1.15)
        pts.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr))
    return pts


def make_gravel():
    rng = random.Random(101)
    # Dusty warm-grey/tan earth bed between stones
    img = mottle(rng, (124, 108, 86), 0.20, 650, 14, 48, 10)
    height = Image.new("L", (S, S), 85)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(height)

    # Natural crushed stone palette: limestone grey, warm buff, pale quartz, slate, ochre-brown
    stone_cols = [
        (168, 162, 150), (144, 138, 128), (190, 182, 166), (118, 114, 108),
        (156, 138, 112), (176, 156, 126), (132, 124, 112), (202, 194, 178),
        (102, 96, 88),
    ]

    # 1. Medium-large crushed stones (clusters)
    clusters = [(rng.uniform(0, S), rng.uniform(0, S)) for _ in range(42)]
    for _ in range(950):
        if rng.random() < 0.72:
            cx0, cy0 = rng.choice(clusters)
            cx = (cx0 + rng.gauss(0, 28)) % S
            cy = (cy0 + rng.gauss(0, 28)) % S
        else:
            cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(3.2, 8.5)
        ry = rx * rng.uniform(0.60, 0.95)
        pts = angular_stone(rng, cx, cy, rx, ry)
        col = rng.choice(stone_cols)
        shade = rng.uniform(0.88, 1.12)
        col = tuple(max(0, min(255, int(c * shade))) for c in col)

        # Drop shadow (bottom-right)
        sh_pts = [(x + 1.8, y + 2.2) for x, y in pts]
        sh_col = (58, 50, 42)
        wrap_poly(d, sh_pts, sh_col)

        # Main stone body
        wrap_poly(d, pts, col)
        wrap_poly(dh, pts, int(155 + rx * 8))

        # Top-left highlight facet
        hl_pts = [(cx + (x - cx) * 0.58 - rx * 0.16, cy + (y - cy) * 0.58 - ry * 0.16) for x, y in pts[:len(pts)//2 + 1]]
        if len(hl_pts) >= 3:
            hl_col = tuple(min(255, int(c * 1.24)) for c in col)
            wrap_poly(d, hl_pts, hl_col)

    # 2. Fine crushed grit & sand grains
    for _ in range(3600):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(1.0, 2.6)
        pts = angular_stone(rng, cx, cy, rx, rx * 0.8)
        col = rng.choice(stone_cols)
        k = rng.uniform(0.75, 1.20)
        col = tuple(max(0, min(255, int(c * k))) for c in col)
        wrap_poly(d, pts, col)
        wrap_poly(dh, pts, 135)

    img = img.filter(ImageFilter.SMOOTH_MORE)
    # Subtle micro-contrast boost
    out = img.convert("RGBA")
    out.putalpha(height)
    out.save(os.path.join(OUT, "medieval_gravel.png"))
    print("wrote medieval_gravel.png")


def make_golden_dirt():
    rng = random.Random(202)
    # Warm golden-ochre sandy earth (matches the outer trail border in new.png)
    base = (188, 146, 86)
    img = mottle(rng, base, 0.18, 700, 14, 52, 11)
    height = Image.new("L", (S, S), 115)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(height)

    # Subtle sandy streaks & warm soil clods
    for _ in range(2600):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(1.0, 3.2)
        col = rng.choice([(164, 122, 68), (206, 166, 102), (146, 108, 62), (216, 180, 118), (154, 136, 104)])
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - r, y + dy - r * 0.8, x + dx + r, y + dy + r * 0.8), fill=col)
                dh.ellipse((x + dx - r, y + dy - r * 0.8, x + dx + r, y + dy + r * 0.8), fill=140)

    # Sparse stray pebbles on the golden dirt shoulder
    for _ in range(140):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(2.0, 4.2)
        pts = angular_stone(rng, cx, cy, rx, rx * 0.78)
        wrap_poly(d, [(x + 1.0, y + 1.2) for x, y in pts], (110, 86, 54))
        wrap_poly(d, pts, rng.choice([(162, 152, 134), (180, 164, 138), (138, 126, 108)]))

    img = img.filter(ImageFilter.SMOOTH)
    out = img.convert("RGBA")
    out.putalpha(height)
    out.save(os.path.join(OUT, "medieval_dirt.png"))
    print("wrote medieval_dirt.png")


if __name__ == "__main__":
    make_gravel()
    make_golden_dirt()
