#!/usr/bin/env python3
"""Sinh 4 texture tileable 512px cho cong trinh Thanh Dich (khong con be mat tron nhu khoi hop):
  - medieval_roof_tile.png  : ngoi vay ca / ngoi am duong co khe bong toi va vien sang
  - medieval_plaster.png    : vua trat tuong tho pha rom, vet nut va xa go ngang doc
  - medieval_cloth.png      : vai bat/leu det soi ngang doc co nep gap tu nhien
  - medieval_rice_paddy.png : luong nuoc bun va cum lua xanh-vang nhuyen
Chay: python3 docs/scripts/gen_citadel_textures.py
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def tiled_blur(img, radius):
    big = Image.new(img.mode, (S * 3, S * 3))
    for i in range(3):
        for j in range(3):
            big.paste(img, (i * S, j * S))
    big = big.filter(ImageFilter.GaussianBlur(radius))
    return big.crop((S, S, 2 * S, 2 * S))


def make_roof_tile():
    rng = random.Random(301)
    img = Image.new("RGB", (S, S), (128, 128, 128))
    d = ImageDraw.Draw(img)
    rows, cols = 16, 16
    tw, th = S / cols, S / rows
    for r in range(rows + 1):
        y0 = r * th
        off = (tw * 0.5) if (r % 2 == 1) else 0.0
        for c in range(-1, cols + 1):
            x0 = c * tw + off
            v = rng.randint(105, 162)
            warm = rng.randint(-10, 10)
            col = (min(255, v + warm), v, max(0, v - warm))
            # Tile body
            d.rectangle((x0 + 1, y0 + 1, x0 + tw - 1, y0 + th - 1), fill=col)
            # Bottom overlap shadow
            d.line([(x0, y0 + th - 2), (x0 + tw, y0 + th - 2)], fill=(54, 52, 52), width=3)
            # Side mortar/gap & top highlight
            d.line([(x0 + 1, y0 + 1), (x0 + 1, y0 + th)], fill=(68, 66, 66), width=2)
            d.line([(x0 + 2, y0 + 2), (x0 + tw - 2, y0 + 2)], fill=(min(255, v + 32), min(255, v + 30), min(255, v + 28)), width=2)
    # Weathering moss/soot patches
    for _ in range(90):
        x, y, rad = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(8, 28)
        v = rng.randint(70, 100)
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - rad, y + dy - rad, x + dx + rad, y + dy + rad), fill=(v, v + 6, v - 4))
    img = Image.blend(img, tiled_blur(img, 3), 0.32)
    img.convert("RGBA").save(os.path.join(OUT, "medieval_roof_tile.png"))
    print("wrote medieval_roof_tile.png")


def make_plaster():
    rng = random.Random(302)
    img = Image.new("RGB", (S, S), (186, 174, 152))
    d = ImageDraw.Draw(img)
    for _ in range(700):
        x, y, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(10, 38)
        k = rng.uniform(-0.14, 0.14)
        col = tuple(max(0, min(255, int(c * (1 + k)))) for c in (186, 174, 152))
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - r, y + dy - r, x + dx + r, y + dy + r), fill=col)
    img = tiled_blur(img, 6)
    d = ImageDraw.Draw(img)
    # Half-timbering / weathered cracks & straw flecks
    for _ in range(28):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        pts = [(x, y)]
        ang = rng.uniform(0, math.tau)
        for _s in range(6):
            ang += rng.uniform(-0.6, 0.6)
            x += math.cos(ang) * rng.uniform(6, 16)
            y += math.sin(ang) * rng.uniform(6, 16)
            pts.append((x, y))
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.line([(px + dx, py + dy) for px, py in pts], fill=(115, 104, 88), width=2)
    for _ in range(1800):
        x, y = rng.randrange(S), rng.randrange(S)
        v = rng.randint(-18, 18)
        px = img.getpixel((x, y))
        img.putpixel((x, y), tuple(max(0, min(255, c + v)) for c in px))
    img.convert("RGBA").save(os.path.join(OUT, "medieval_plaster.png"))
    print("wrote medieval_plaster.png")


def make_cloth():
    rng = random.Random(303)
    img = Image.new("RGB", (S, S), (195, 190, 182))
    d = ImageDraw.Draw(img)
    # Woven canvas grid
    for y in range(0, S, 4):
        v = rng.randint(175, 215)
        d.line([(0, y), (S, y)], fill=(v, v - 3, v - 6), width=2)
    for x in range(0, S, 4):
        v = rng.randint(175, 215)
        d.line([(x, 0), (x, S)], fill=(v, v - 3, v - 6), width=1)
    # Soft fabric fold shadows
    for k in range(8):
        x = k * (S / 8.0)
        d.rectangle((x, 0, x + 18, S), fill=(155, 150, 142))
    img = tiled_blur(img, 4)
    img.convert("RGBA").save(os.path.join(OUT, "medieval_cloth.png"))
    print("wrote medieval_cloth.png")


def make_rice_paddy():
    rng = random.Random(304)
    img = Image.new("RGB", (S, S), (120, 138, 74))
    d = ImageDraw.Draw(img)
    for _ in range(3200):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(2, 6)
        col = rng.choice([(82, 124, 48), (112, 152, 56), (176, 154, 62), (196, 174, 74), (62, 86, 42)])
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - r, y + dy - r * 0.7, x + dx + r, y + dy + r * 0.7), fill=col)
    img = img.filter(ImageFilter.SMOOTH)
    img.convert("RGBA").save(os.path.join(OUT, "medieval_rice_paddy.png"))
    print("wrote medieval_rice_paddy.png")


if __name__ == "__main__":
    make_roof_tile()
    make_plaster()
    make_cloth()
    make_rice_paddy()
