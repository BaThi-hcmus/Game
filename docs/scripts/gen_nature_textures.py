#!/usr/bin/env python3
"""Sinh texture tileable (512px, RGBA; alpha = height) bang PIL, khong can numpy.

  medieval_dirt.png   : dat + soi nhieu mau (xam, nau, vang, do) co bong/do sang
  medieval_rock.png   : da phan tang, nut ran, dom reu/dia y
  leaf_mottle.png     : hoa van tan la (nhan voi vertex color cua cay)

Trung binh mau giu gan hang so ma terrain_medieval.gdshader dang chia
(dirt 0.50/0.43/0.35 ; rock 0.49/0.47/0.44) de khong lech tong mau.
Chay: python3 docs/scripts/gen_nature_textures.py
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageStat, ImageChops

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def wrap_draw(fn):
    def inner(x, y, *a):
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                fn(x + dx, y + dy, *a)
    return inner


def tiled_blur(img, radius):
    big = Image.new(img.mode, (S * 3, S * 3))
    for i in range(3):
        for j in range(3):
            big.paste(img, (i * S, j * S))
    big = big.filter(ImageFilter.GaussianBlur(radius))
    return big.crop((S, S, 2 * S, 2 * S))


def mottle(rng, base, var, n=500, rmin=18, rmax=60, blur=14):
    """Lop mau loang lo nhe (tileable)."""
    layer = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(layer)

    def blob(x, y, r, col):
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    wb = wrap_draw(blob)
    for _ in range(n):
        k = rng.uniform(-var, var)
        col = tuple(max(0, min(255, int(c * (1 + k)))) for c in base)
        wb(rng.uniform(0, S), rng.uniform(0, S), rng.uniform(rmin, rmax), col)
    return tiled_blur(layer, blur)


def normalize_mean(img, target):
    st = ImageStat.Stat(img.convert("RGB")).mean
    mul = [target[i] * 255 / max(st[i], 1) for i in range(3)]
    r, g, b = img.convert("RGB").split()
    r = r.point(lambda v: min(255, int(v * mul[0] / 1)))
    g = g.point(lambda v: min(255, int(v * mul[1] / 1)))
    b = b.point(lambda v: min(255, int(v * mul[2] / 1)))
    return Image.merge("RGB", (r, g, b))


def save_rgba(name, rgb, height):
    out = rgb.convert("RGBA")
    out.putalpha(height.convert("L"))
    out.save(os.path.join(OUT, name))
    print("wrote", name)


# ---------------------------------------------------------------- dirt + gravel
def make_dirt():
    rng = random.Random(7)
    base = (128, 110, 90)  # ~ (0.50,0.43,0.35)
    img = mottle(rng, base, 0.22, 600, 14, 50, 10)
    height = Image.new("L", (S, S), 110)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(height)

    palette = [(150, 146, 138), (120, 116, 108), (176, 152, 118), (138, 108, 80),
               (166, 120, 84), (96, 88, 80), (188, 176, 150), (150, 100, 70), (110, 120, 112)]

    def pebble(x, y, r, col, ry):
        sh = tuple(int(c * 0.45) for c in col)
        d.ellipse((x - r + 2, y - ry + 3, x + r + 3, y + ry + 4), fill=sh)  # bong do
        dh.ellipse((x - r, y - ry, x + r, y + ry), fill=170 + int(r * 4) % 60)
        d.ellipse((x - r, y - ry, x + r, y + ry), fill=col)
        hl = tuple(min(255, int(c * 1.28)) for c in col)
        d.ellipse((x - r * 0.7, y - ry * 0.8, x + r * 0.2, y + ry * 0.1), fill=hl)
        lo = tuple(int(c * 0.78) for c in col)
        d.arc((x - r, y - ry, x + r, y + ry), 20, 160, fill=lo, width=2)
    wp = wrap_draw(pebble)
    for _ in range(520):  # soi lon
        r = rng.uniform(4, 11)
        wp(rng.uniform(0, S), rng.uniform(0, S), r, rng.choice(palette), r * rng.uniform(0.65, 0.95))
    for _ in range(1500):  # soi nho / cat
        r = rng.uniform(1.4, 3.6)
        c = rng.choice(palette)
        c = tuple(max(0, min(255, int(v * rng.uniform(0.8, 1.15)))) for v in c)
        wp(rng.uniform(0, S), rng.uniform(0, S), r, c, r * 0.8)
    # vet banh xe: 2 dai toi nhe (tileable theo X)
    for cy in (150, 330):
        band = Image.new("L", (S, S), 0)
        ImageDraw.Draw(band).rectangle((0, cy - 10, S, cy + 10), fill=60)
        band = tiled_blur(band, 8)
        dark = Image.new("RGB", (S, S), (70, 55, 40))
        img = Image.composite(dark, img, band)
    img = normalize_mean(img, (0.50, 0.43, 0.35))
    save_rgba("medieval_dirt.png", img, height)


# ---------------------------------------------------------------- rock
def make_rock():
    rng = random.Random(21)
    base = (128, 122, 114)
    img = mottle(rng, base, 0.22, 750, 14, 52, 8)
    height = Image.new("L", (S, S), 135)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(height)
    # Cac tang da khoi lon (nhu vach da trong refs/cong_go.png)
    y = 0.0
    while y < S:
        th = rng.uniform(34, 78)
        tone = rng.uniform(0.70, 1.24)
        warm = rng.uniform(-10, 10)
        col = (int(base[0] * tone + warm), int(base[1] * tone), int(base[2] * tone - warm))
        band = Image.new("L", (S, S), 0)
        bd = ImageDraw.Draw(band)
        pts = [(x, y + math.sin(x / S * 2 * math.pi * rng.choice([1, 2, 3]) + y * 0.3) * 8) for x in range(0, S + 1, 16)]
        bd.polygon(pts + [(S, y + th), (0, y + th)], fill=150)
        band = tiled_blur(band, 4)
        img = Image.composite(Image.new("RGB", (S, S), col), img, band)
        d = ImageDraw.Draw(img)
        # Khe tang toi sau + vien sang o mep duoi tang
        d.line([(px, py) for px, py in pts], fill=(32, 29, 26), width=5)
        d.line([(px, py + 4) for px, py in pts], fill=(164, 156, 144), width=2)
        dh.line([(px, py) for px, py in pts], fill=20, width=5)
        y += th
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(height)
    # Khe nut doc phan khoi da tang
    for _ in range(72):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = math.pi / 2 + rng.uniform(-0.55, 0.55)
        pts = []
        for _s in range(rng.randint(5, 12)):
            pts.append((x, y))
            ang += rng.uniform(-0.45, 0.45)
            x += math.cos(ang) * rng.uniform(6, 15)
            y += math.sin(ang) * rng.uniform(6, 15)
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                sp = [(px + dx, py + dy) for px, py in pts]
                d.line(sp, fill=(28, 25, 22), width=3)
                dh.line(sp, fill=14, width=3)
    # Hoc toi va mat da loi sang
    for _ in range(90):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        rx, ry = rng.uniform(10, 32), rng.uniform(6, 18)
        is_dark = rng.random() < 0.48
        col = (44, 40, 36) if is_dark else (162, 154, 142)
        hv = 50 if is_dark else 210
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - rx, y + dy - ry, x + dx + rx, y + dy + ry), fill=col)
                dh.ellipse((x + dx - rx, y + dy - ry, x + dx + rx, y + dy + ry), fill=hv)
    # Dia y & reu bam khe da
    for _ in range(130):
        x, y, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(3, 13)
        col = rng.choice([(82, 98, 52), (62, 78, 40), (118, 126, 70), (50, 62, 34)])
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                d.ellipse((x + dx - r, y + dy - r * 0.7, x + dx + r, y + dy + r * 0.7), fill=col)
    for _ in range(3600):
        x, y = rng.randrange(S), rng.randrange(S)
        v = rng.randint(-28, 28)
        px = img.getpixel((x, y))
        img.putpixel((x, y), tuple(max(0, min(255, c + v)) for c in px))
    img = img.filter(ImageFilter.SMOOTH)
    height = ImageChops.add(height, img.convert("L").point(lambda v: int(v * 0.55)), 0.7, 0)
    img = normalize_mean(img, (0.49, 0.47, 0.44))
    save_rgba("medieval_rock.png", img, height)


# ---------------------------------------------------------------- leaves
def make_leaf():
    rng = random.Random(5)
    img = Image.new("RGB", (S, S), (200, 200, 200))
    d = ImageDraw.Draw(img)

    def leaf(x, y, r, v, ang):
        ca, sa = math.cos(ang), math.sin(ang)
        pts = []
        for t in range(0, 360, 30):
            a = math.radians(t)
            lx, ly = math.cos(a) * r, math.sin(a) * r * 0.45
            pts.append((x + lx * ca - ly * sa, y + lx * sa + ly * ca))
        d.polygon(pts, fill=(v, v, v))
    wl = wrap_draw(leaf)
    for _ in range(2400):
        v = rng.randint(120, 255)
        wl(rng.uniform(0, S), rng.uniform(0, S), rng.uniform(6, 14), v, rng.uniform(0, math.pi))
    img = img.filter(ImageFilter.SMOOTH)
    img = ImageChops.multiply(img, Image.new("RGB", (S, S), (255, 255, 255)))
    img.convert("RGBA").save(os.path.join(OUT, "leaf_mottle.png"))
    print("wrote leaf_mottle.png")


if __name__ == "__main__":
    make_dirt(); make_rock(); make_leaf()
