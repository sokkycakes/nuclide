#!/usr/bin/env python3
"""Draw plain, original stand-ins for the Deadlock particle textures.

usage: make_plain_textures.py [GAME_DIR]
Writes GAME_DIR/textures/particles/deadlock/*.png (GAME_DIR defaults to base).

The Deadlock effects in particles/deadlock*.cfg and scripts/deadlock_fx.shader
name textures converted from Valve's files (build_textures.py). Those can't
ship, so this script draws every one of them procedurally: same names, sizes
and layout (streaks run along S, atlases are N x N cells), white with the
shape in alpha, so each effect keeps its own colours and blend. Nothing here
is taken from Deadlock. Re-run it after changing a shape; the output is
deterministic (fixed seeds).
"""
import math
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(sys.argv[1] if len(sys.argv) > 1 else 'base',
                   'textures', 'particles', 'deadlock')


def grid(w, h):
    """pixel-centre coordinates in -1..1"""
    x = (np.arange(w) + 0.5) / w * 2 - 1
    y = (np.arange(h) + 0.5) / h * 2 - 1
    return np.meshgrid(x, y)


def noise(w, h, cells, seed, tile=True):
    """smooth value noise, tileable when tile is set"""
    rng = np.random.default_rng(seed)
    cx, cy = cells if isinstance(cells, tuple) else (cells, cells)
    g = rng.random((cy + 1, cx + 1))
    if tile:
        g[-1, :] = g[0, :]
        g[:, -1] = g[:, 0]
    u = np.linspace(0, cx, w, endpoint=False)
    v = np.linspace(0, cy, h, endpoint=False)
    U, V = np.meshgrid(u, v)
    i, j = U.astype(int), V.astype(int)
    fu, fv = U - i, V - j
    fu = fu * fu * (3 - 2 * fu)
    fv = fv * fv * (3 - 2 * fv)
    a = g[j, i] * (1 - fu) + g[j, i + 1] * fu
    b = g[j + 1, i] * (1 - fu) + g[j + 1, i + 1] * fu
    return a * (1 - fv) + b * fv


def fbm(w, h, base, seed, octaves=4, tile=True):
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        c = base * (2 ** o)
        cells = (c, c) if not isinstance(base, tuple) else (base[0] * 2 ** o, base[1] * 2 ** o)
        out += amp * noise(w, h, cells, seed + o, tile)
        total += amp
        amp *= 0.5
    return out / total


def img(alpha, rgb=(255, 255, 255)):
    a = np.clip(alpha, 0, 1)
    h, w = a.shape
    px = np.zeros((h, w, 4), np.uint8)
    px[..., 0], px[..., 1], px[..., 2] = rgb
    px[..., 3] = (a * 255 + 0.5).astype(np.uint8)
    return Image.fromarray(px, 'RGBA')


def save(im, name):
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, name + '.png'))
    print(f'{name}.png {im.size[0]}x{im.size[1]}')


def atlas(frames, n):
    cell = frames[0].size[0]
    sheet = Image.new('RGBA', (n * cell, n * cell), (255, 255, 255, 0))
    for i, f in enumerate(frames[:n * n]):
        sheet.paste(f, ((i % n) * cell, (i // n) * cell))
    return sheet


# --- shapes -----------------------------------------------------------------

def streak(w, h, width, head=0.85):
    """S along the length (tail at S=0, head at S=1), soft across T"""
    x, y = grid(w, h)
    s = (x + 1) / 2
    across = np.exp(-(y / width) ** 2)
    along = np.clip(s / head, 0, 1) ** 1.6 * np.clip((1 - s) / (1 - head), 0, 1) ** 0.5
    return across * along


def beam(w, h, width, ends=0.0):
    x, y = grid(w, h)
    a = np.exp(-(y / width) ** 2)
    if ends > 0:
        s = (x + 1) / 2
        a *= np.clip(s / ends, 0, 1) * np.clip((1 - s) / ends, 0, 1)
    return a


def plasma(w, h, width, seed, cells=6):
    x, y = grid(w, h)
    n = fbm(w, h, (cells, 2), seed)
    wob = (fbm(w, h, (cells, 1), seed + 50) - 0.5) * 0.5
    band = np.exp(-((y - wob) / width) ** 2)
    return band * (0.35 + 0.9 * n)


def glow(size, falloff):
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y)
    return np.clip(1 - r, 0, 1) ** falloff


def ring(size, radius, width, seed=None, wavy=0.0, dust=0.0):
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    if wavy:
        r = r + wavy * np.sin(ang * 9) * 0.5 + wavy * np.sin(ang * 4 + 1.3) * 0.5
    a = np.exp(-((r - radius) / width) ** 2)
    if dust and seed is not None:
        n = fbm(size, size, 6, seed, tile=False)
        a *= np.clip(1 - dust + dust * 2 * n, 0, 1)
        # soft fill inside so the pulse reads as dust kicked off the wall
        a += 0.25 * dust * np.clip(1 - r / radius, 0, 1) ** 2 * n
    return a * (r < 1)


def flare(size, rays=4, spike=0.02):
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y)
    core = np.clip(1 - r, 0, 1) ** 3
    ang = np.arctan2(y, x)
    star = np.abs(np.cos(ang * rays / 2)) ** 60 * np.clip(1 - r, 0, 1) ** 1.5
    return np.clip(core + star * 0.8, 0, 1)


def muzzle(size, seed):
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    rng = np.random.default_rng(seed)
    petals = np.zeros_like(r)
    for k in range(7):
        a0 = rng.random() * 2 * math.pi
        length = 0.6 + 0.4 * rng.random()
        d = np.angle(np.exp(1j * (ang - a0)))
        petals = np.maximum(petals, np.exp(-(d / 0.22) ** 2) * np.clip(1 - r / length, 0, 1))
    core = np.clip(1 - r / 0.45, 0, 1) ** 1.5
    return np.clip(core + petals ** 1.2, 0, 1)


def puff(size, seed, grow, soft=1.0, fade=1.0):
    x, y = grid(size, size)
    r = np.sqrt(x * x + y * y) / max(0.05, grow)
    n = fbm(size, size, 4, seed, tile=False)
    a = np.clip(1 - r + (n - 0.5) * 0.9, 0, 1) ** soft
    return a * fade


def cartoon_puff(size, seed, t):
    """flat-edged cloud: a few overlapping discs that swell and thin out"""
    x, y = grid(size, size)
    rng = np.random.default_rng(seed)
    a = np.zeros_like(x)
    grow = 0.45 + 0.45 * t
    for _ in range(6):
        cx, cy = (rng.random(2) - 0.5) * 0.7 * grow
        rad = (0.25 + 0.2 * rng.random()) * grow
        a = np.maximum(a, np.clip((rad - np.sqrt((x - cx) ** 2 + (y - cy) ** 2)) * size * 0.25, 0, 1))
    return a * (1 - t) ** 0.7


def chunk(size, seed, frame, frames):
    """a small tumbling debris fleck"""
    x, y = grid(size, size)
    rng = np.random.default_rng(seed)
    pts = rng.random((5, 2)) * 1.0 - 0.5
    rot = frame / frames * 2 * math.pi
    c, s = math.cos(rot), math.sin(rot)
    pts = pts @ np.array([[c, -s], [s, c]])
    # union of soft points = an irregular chip
    a = np.zeros_like(x)
    for px, py in pts:
        a = np.maximum(a, np.clip(1 - np.sqrt((x - px * 0.8) ** 2 + (y - py * 0.8) ** 2) / 0.45, 0, 1))
    return np.clip(a * 2.2, 0, 1)


def flame(size, seed, t):
    x, y = grid(size, size)
    n = fbm(size, size, 3, seed + int(t * 97), tile=False)
    r = np.sqrt((x * 1.3) ** 2 + ((y + 0.2) * 0.8) ** 2)
    a = np.clip(1 - r + (n - 0.5) * 1.1, 0, 1) ** 1.4
    return a


def cloud(size, seed):
    return puff(size, seed, 0.9, soft=0.8)


def main():
    S = 7
    save(img(streak(64, 64, 0.35)), 'dl_spark')
    save(img(streak(64, 64, 0.18)), 'dl_spark_thin')
    save(img(beam(128, 128, 0.32)), 'dl_beam')
    save(img(beam(128, 128, 0.55)), 'dl_beam_soft')
    save(img(plasma(64, 64, 0.4, S)), 'dl_plasma')
    save(img(plasma(256, 256, 0.55, S + 1, cells=8)), 'dl_plasma_wide')
    save(img(plasma(256, 256, 0.45, S + 2, cells=5)), 'dl_plasma_wide2')
    save(img(streak(128, 128, 0.5, head=0.5)), 'dl_flash_dir')
    save(img(glow(128, 2.2)), 'dl_glow')
    save(img(glow(128, 1.3) * 0.8), 'dl_glow_soft')
    save(img(ring(256, 0.72, 0.07, wavy=0.04)), 'dl_ring_wavy')
    save(img(ring(256, 0.75, 0.06)), 'dl_ring')
    save(img(ring(256, 0.72, 0.12, seed=S + 3, dust=0.7)), 'dl_ring_dust')
    save(img(ring(256, 0.7, 0.18)), 'dl_ring_blur')
    save(img(flare(128)), 'dl_flare')
    save(img(flare(64, rays=6), rgb=(255, 236, 170)), 'dl_yellowflare')
    save(img(cloud(256, S + 4)), 'dl_cloud')
    save(img(muzzle(128, S + 5)), 'dl_muzzle')
    # atlases for `atlas N first last` (N x N cells)
    save(atlas([img(puff(128, S + 10 + i, 0.55 + 0.08 * i, fade=1 - i * 0.1)) for i in range(6)], 3), 'dl_smoke')
    save(atlas([img(chunk(16, S + 20, i, 49)) for i in range(49)], 7), 'dl_fleks')
    save(atlas([img(flame(64, S + 30, i / 15)) for i in range(15)], 4), 'dl_plasma_flame')
    save(atlas([img(cartoon_puff(64, S + 40, i / 11)) for i in range(11)], 4), 'dl_anime_smoke')


if __name__ == '__main__':
    main()
