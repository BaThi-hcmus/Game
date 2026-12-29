#!/usr/bin/env python3
"""
Generates smooth, eye-friendly, seamless (toroidal wrap-around) 512x512 RGBA8 medieval textures:
- Soft multi-octave painterly color variation + Gaussian smoothing (ZERO harsh 1-pixel black dots or high-frequency noise!)
- Low micro-contrast (gentle ±10-14% natural tone modulation) so zooming in to 22m looks calm, velvety, and realistic like refs/cong_go.png & refs/dem_trai_linh.png.
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/home/ba-thi/Documents/Game/assets/textures"
os.makedirs(OUT_DIR, exist_ok=True)
SZ = 512


def clamp_u8(v):
    return 0 if v <= 0 else (255 if v >= 255 else int(v))


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(t):
    return t * t * (3.0 - 2.0 * t)


def make_grid(seed, period):
    rng = random.Random(seed)
    return [[rng.random() for _ in range(period)] for _ in range(period)]


def sample_periodic(grid, period, u, v):
    x = (u * period) % period
    y = (v * period) % period
    ix = int(x)
    iy = int(y)
    fx = smooth(x - ix)
    fy = smooth(y - iy)
    nx = (ix + 1) % period
    ny = (iy + 1) % period
    return lerp(
        lerp(grid[iy][ix], grid[iy][nx], fx),
        lerp(grid[ny][ix], grid[ny][nx], fx),
        fy,
    )


def make_fbm_field(seed, base_period=4, octaves=4, persistence=0.5):
    grids = [(make_grid(seed + o * 97, base_period * (1 << o)), base_period * (1 << o), persistence ** o) for o in range(octaves)]
    norm = sum(w for _, _, w in grids)
    field = [[0.0] * SZ for _ in range(SZ)]
    for py in range(SZ):
        v = py / SZ
        row = field[py]
        for px in range(SZ):
            u = px / SZ
            acc = 0.0
            for g, per, w in grids:
                acc += sample_periodic(g, per, u, v) * w
            row[px] = acc / norm
    return field


def blur_toroidal(im, radius=1.2):
    # Tile 3x3 crop around borders so GaussianBlur stays 100% seamless across UV wrap!
    pad = int(math.ceil(radius * 4)) + 2
    w, h = im.size
    big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            big.paste(im, (pad + dx * w, pad + dy * h))
    blurred = big.filter(ImageFilter.GaussianBlur(radius=radius))
    return blurred.crop((pad, pad, pad + w, pad + h))


def save_rgba(name, buf, blur_r=1.15):
    im = Image.frombytes("RGBA", (SZ, SZ), bytes(buf))
    if blur_r > 0.05:
        im = blur_toroidal(im, blur_r)
    path = os.path.join(OUT_DIR, name)
    im.save(path, "PNG")
    print(f"Saved {path}")


def gen_noise_pack():
    f_low = make_fbm_field(10, 3, 4, 0.5)
    f_mid = make_fbm_field(40, 6, 4, 0.5)
    f_hi = make_fbm_field(80, 12, 3, 0.45)
    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        for x in range(SZ):
            buf[idx] = clamp_u8(f_low[y][x] * 255.0)
            buf[idx + 1] = clamp_u8(f_mid[y][x] * 255.0)
            buf[idx + 2] = clamp_u8(f_hi[y][x] * 255.0)
            buf[idx + 3] = 255
            idx += 4
    save_rgba("medieval_noise.png", buf, blur_r=0.8)


def gen_velvet_grass(fname, base_rgb, light_rgb, shadow_rgb, seed):
    # Soft painterly meadow patches + gentle directional grass brush waves (NO dark black dots!)
    f_patch = make_fbm_field(seed, 4, 4, 0.52)
    f_tuft = make_fbm_field(seed + 100, 14, 3, 0.45)
    f_wave = make_fbm_field(seed + 200, 8, 3, 0.5)
    rng = random.Random(seed + 300)

    # Soft multi-pixel painterly grass brush strokes
    strokes = [[0.5] * SZ for _ in range(SZ)]
    for _ in range(2600):
        bx = rng.randrange(SZ)
        by = rng.randrange(SZ)
        ang = rng.uniform(-0.45, 0.45) - math.pi * 0.42
        length = rng.randint(7, 15)
        delta = rng.uniform(-0.14, 0.18)
        dx = math.cos(ang)
        dy = math.sin(ang)
        for s in range(length):
            t = math.sin((s / max(1, length - 1)) * math.pi)
            px = int(bx + dx * s) % SZ
            py = int(by + dy * s) % SZ
            strokes[py][px] = max(0.22, min(0.88, strokes[py][px] + delta * t))
            strokes[py][(px + 1) % SZ] = max(0.22, min(0.88, strokes[py][(px + 1) % SZ] + delta * t * 0.6))

    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        for x in range(SZ):
            p = f_patch[y][x]
            tf = f_tuft[y][x]
            st = strokes[y][x]
            wv = f_wave[y][x]
            # Gentle harmonious blend strictly within [shadow_rgb .. light_rgb] (narrow comfortable dynamic range)
            blend = max(0.0, min(1.0, p * 0.45 + tf * 0.25 + st * 0.30))
            if blend < 0.5:
                k = blend * 2.0
                r = lerp(shadow_rgb[0], base_rgb[0], k)
                g = lerp(shadow_rgb[1], base_rgb[1], k)
                b = lerp(shadow_rgb[2], base_rgb[2], k)
            else:
                k = (blend - 0.5) * 2.0
                r = lerp(base_rgb[0], light_rgb[0], k)
                g = lerp(base_rgb[1], light_rgb[1], k)
                b = lerp(base_rgb[2], light_rgb[2], k)
            # Subtle warm dry-blade variation
            r = lerp(r, r * 1.06, wv * 0.35)
            h = max(0.15, min(0.92, blend * 0.7 + wv * 0.3))
            buf[idx] = clamp_u8(r)
            buf[idx + 1] = clamp_u8(g)
            buf[idx + 2] = clamp_u8(b)
            buf[idx + 3] = clamp_u8(h * 255.0)
            idx += 4
    save_rgba(fname, buf, blur_r=1.35)


def gen_smooth_dirt():
    # Softly packed medieval earth road with gentle cart-track undulations & subtle warm loam (NO harsh black gravel dots!)
    f_loam = make_fbm_field(510, 4, 4, 0.52)
    f_soft = make_fbm_field(560, 12, 3, 0.42)
    f_stone = make_fbm_field(610, 20, 2, 0.38)

    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        rut = math.sin((y / SZ) * math.tau * 2.0 + f_loam[y][0] * 1.8) * 0.05
        for x in range(SZ):
            lm = f_loam[y][x]
            sf = f_soft[y][x]
            st = f_stone[y][x]
            # Keep shade gently within [0.84 .. 1.14] around neutral (128, 110, 90) so zero black speckles ever appear!
            shade = 0.85 + 0.28 * (lm * 0.55 + sf * 0.30 + st * 0.15) + rut
            warm = (lm - 0.5) * 8.0
            r = 128.0 * shade + warm
            g = 110.0 * shade + warm * 0.5
            b = 90.0 * shade
            h = max(0.2, min(0.9, 0.5 + (shade - 1.0) * 1.2))
            buf[idx] = clamp_u8(r)
            buf[idx + 1] = clamp_u8(g)
            buf[idx + 2] = clamp_u8(b)
            buf[idx + 3] = clamp_u8(h * 255.0)
            idx += 4
    save_rgba("medieval_dirt.png", buf, blur_r=1.45)


def gen_rock():
    f_warp = make_fbm_field(710, 4, 4, 0.5)
    f_det = make_fbm_field(750, 12, 3, 0.42)
    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        v = y / SZ
        for x in range(SZ):
            wp = f_warp[y][x]
            dt = f_det[y][x]
            strata = 0.5 + 0.5 * math.sin((v * 5.0 + wp * 0.85) * math.tau)
            shelf = 0.5 + 0.5 * math.sin((v * 2.0 + wp * 0.45) * math.tau)
            h = max(0.15, min(0.92, strata * 0.45 + shelf * 0.35 + dt * 0.20))
            tone = 104.0 + 44.0 * h
            buf[idx] = clamp_u8(tone * 1.02)
            buf[idx + 1] = clamp_u8(tone * 0.99)
            buf[idx + 2] = clamp_u8(tone * 0.94)
            buf[idx + 3] = clamp_u8(h * 255.0)
            idx += 4
    save_rgba("medieval_rock.png", buf, blur_r=1.25)


def gen_stone_masonry():
    # Soft weathered ashlar blocks with warm-grey mortar (mortar is 80% of stone brightness, never black!)
    f_grain = make_fbm_field(820, 8, 3, 0.45)
    rng = random.Random(850)
    rows = 8
    row_h = SZ // rows
    row_cols = [5 + (r % 2) for r in range(rows)]
    row_offs = [rng.randint(0, SZ - 1) for _ in range(rows)]

    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        ry = y // row_h
        ly = (y % row_h) / row_h
        ncols = row_cols[ry % rows]
        x_shift = row_offs[ry % rows]
        for x in range(SZ):
            sx = (x + x_shift + int((f_grain[y][x] - 0.5) * 6.0)) % SZ
            col_w = SZ / ncols
            cx = int(sx / col_w)
            lx = (sx - cx * col_w) / col_w

            edge_y = min(ly, 1.0 - ly) * row_h
            edge_x = min(lx, 1.0 - lx) * col_w
            edge_px = min(edge_x, edge_y) + (f_grain[y][x] - 0.5) * 2.2
            mortar_t = max(0.0, min(1.0, (edge_px - 2.0) / 4.5))

            blk_hash = ((ry * 131 + cx * 257) % 199) / 199.0
            grain = f_grain[y][x]
            stone_v = (114.0 + 26.0 * blk_hash) * (0.93 + 0.14 * grain)
            mortar_v = 94.0 + 14.0 * grain
            val = lerp(mortar_v, stone_v, mortar_t)
            h = 0.35 + 0.55 * mortar_t

            buf[idx] = clamp_u8(val * 1.03)
            buf[idx + 1] = clamp_u8(val * 0.99)
            buf[idx + 2] = clamp_u8(val * 0.93)
            buf[idx + 3] = clamp_u8(h * 255.0)
            idx += 4
    save_rgba("medieval_stone.png", buf, blur_r=1.35)


def gen_wood():
    f_low = make_fbm_field(910, 4, 3, 0.45)
    f_fib = make_fbm_field(940, 14, 2, 0.4)
    buf = bytearray(SZ * SZ * 4)
    idx = 0
    for y in range(SZ):
        for x in range(SZ):
            u = x / SZ
            plank_x = (u * 4.0) % 1.0
            seam = min(plank_x, 1.0 - plank_x) * (SZ / 4.0)
            seam_t = max(0.0, min(1.0, (seam - 1.5) / 3.5))
            fiber = 0.5 + 0.5 * math.sin((u * 22.0 + f_low[y][x] * 1.8) * math.tau)
            grain = f_fib[(y // 4) % SZ][x]
            h = 0.35 + 0.55 * seam_t * (0.55 + 0.25 * fiber + 0.20 * grain)
            plank_id = int(u * 4.0)
            p_var = 0.93 + 0.14 * (((plank_id * 97) % 17) / 17.0)
            val = lerp(86.0, (116.0 + 22.0 * h) * p_var, seam_t)
            buf[idx] = clamp_u8(val * 1.08)
            buf[idx + 1] = clamp_u8(val * 0.84)
            buf[idx + 2] = clamp_u8(val * 0.62)
            buf[idx + 3] = clamp_u8(h * 255.0)
            idx += 4
    save_rgba("medieval_wood.png", buf, blur_r=1.25)


def gen_grass_card():
    sz = 256
    im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    rng = random.Random(611)
    blades = []
    for i in range(22):
        bx = rng.uniform(sz * 0.24, sz * 0.76)
        tip_dx = (bx - sz * 0.5) * rng.uniform(0.9, 1.8) + rng.uniform(-28.0, 28.0)
        h = rng.uniform(sz * 0.42, sz * 0.88)
        w_base = rng.uniform(5.5, 9.5)
        tone = rng.uniform(0.85, 1.15)
        blades.append((h, bx, tip_dx, w_base, tone, i % 3 == 0))
    # Draw taller back blades first, shorter front blades last
    blades.sort(key=lambda b: -b[0])
    for h, bx, tip_dx, w_base, tone, is_straw in blades:
        segs = 10
        left_pts = []
        right_pts = []
        for s in range(segs + 1):
            t = s / segs
            y = sz - 1 - t * h
            curve = (t * t) * tip_dx
            cx = bx + curve
            half_w = w_base * (1.0 - t * 0.92)
            left_pts.append((cx - half_w, y))
            right_pts.append((cx + half_w, y))
        poly = left_pts + list(reversed(right_pts))
        if is_straw:
            col = (clamp_u8(122 * tone), clamp_u8(110 * tone), clamp_u8(54 * tone), 255)
        else:
            col = (clamp_u8(88 * tone), clamp_u8(102 * tone), clamp_u8(50 * tone), 255)
        draw.polygon(poly, fill=col)
    # Soft root ambient-occlusion darkening at bottom 24%
    px = im.load()
    for y in range(int(sz * 0.72), sz):
        ao = 0.52 + 0.48 * ((sz - y) / (sz * 0.28))
        for x in range(sz):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (clamp_u8(r * ao), clamp_u8(g * ao), clamp_u8(b * ao), a)
    im.save(os.path.join(OUT_DIR, "medieval_grass_card.png"), "PNG")
    print("Saved medieval_grass_card.png")


def gen_reeds_card():
    sz = 256
    im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    rng = random.Random(612)
    for i in range(16):
        bx = rng.uniform(sz * 0.22, sz * 0.78)
        tip_dx = (bx - sz * 0.5) * rng.uniform(0.7, 1.4) + rng.uniform(-22.0, 22.0)
        h = rng.uniform(sz * 0.55, sz * 0.94)
        w_base = rng.uniform(4.0, 6.5)
        tone = rng.uniform(0.86, 1.14)
        segs = 10
        left_pts = []
        right_pts = []
        for s in range(segs + 1):
            t = s / segs
            y = sz - 1 - t * h
            cx = bx + (t * t) * tip_dx
            half_w = w_base * (1.0 - t * 0.88)
            left_pts.append((cx - half_w, y))
            right_pts.append((cx + half_w, y))
        col = (clamp_u8(84 * tone), clamp_u8(96 * tone), clamp_u8(50 * tone), 255)
        draw.polygon(left_pts + list(reversed(right_pts)), fill=col)
        if i in (3, 7, 12):
            tx = bx + 0.72 * tip_dx
            ty = sz - 1 - 0.82 * h
            draw.rounded_rectangle([tx - 4, ty - 14, tx + 4, ty + 14], radius=3, fill=(88, 66, 44, 255))
    px = im.load()
    for y in range(int(sz * 0.75), sz):
        ao = 0.50 + 0.50 * ((sz - y) / (sz * 0.25))
        for x in range(sz):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (clamp_u8(r * ao), clamp_u8(g * ao), clamp_u8(b * ao), a)
    im.save(os.path.join(OUT_DIR, "medieval_reeds_card.png"), "PNG")
    print("Saved medieval_reeds_card.png")


if __name__ == "__main__":
    gen_noise_pack()
    gen_velvet_grass("medieval_grass.png", (96, 108, 58), (112, 122, 66), (80, 90, 48), 101)
    gen_velvet_grass("medieval_dry_grass.png", (128, 112, 58), (144, 126, 66), (108, 94, 48), 202)
    gen_smooth_dirt()
    gen_rock()
    gen_stone_masonry()
    gen_wood()
    gen_grass_card()
    gen_reeds_card()
