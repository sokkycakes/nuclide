#!/usr/bin/env python3
"""Original melee slash/impact textures for Stiletto (no game-derived art).

The melee trail (src/client/senko_weapon_trail.qc) and impact
(src/client/senko_melee_impact.qc) renderers sample fixed UV rectangles that
were written for an atlas that never shipped. This script paints original
images whose content sits in those rectangles, so the renderers need no UV
changes:

  trail_strip.png  any u; v .0078-.164 is the blade/afterimage gradient
  hit_atlas.png    flash/shard u .5625-.6875 v 0-.375 (pivot at the middle)
                   ray        u .1875-.3125 v .5-.875  (pivot 28% from v0)
  fragment         uses $whiteimage (vertex colour does the tint)

Usage: python3 -I Tools/vfx/make_melee_vfx.py   (from the repo root)
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "base/textures/vfx"


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def save(path, rgb, a):
    img = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]])
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(path, optimize=True)
    print("wrote", path.relative_to(ROOT))


def trail():
    # 8 x 256: constant across u, gradient along v. v=.164 is the leading
    # (inner/first) edge, v=.0078 the trailing end that fades out.
    h = 256
    v = (np.arange(h) + 0.5) / h
    t = np.clip((v - 0.0078) / (0.164 - 0.0078), 0, 1)
    a = 0.12 + 0.88 * t ** 1.6
    a *= 1 - 0.55 * smooth(0.985, 1.0, t)  # soften the very edge
    a[v > 0.172] = 0
    a[v < 0.004] = 0
    rgb = np.ones((h, 3))
    rgb[:, 0] = 0.82 + 0.18 * t  # faint cool tint toward the tail
    rgb[:, 1] = 0.90 + 0.10 * t
    a2 = np.repeat(a[:, None], 8, 1)
    rgb2 = np.repeat(rgb[:, None, :], 8, 1)
    save(BASE / "senko_weapon/trail_strip.png", rgb2, a2)


def region(size, u0, u1, v0, v1):
    x0, x1 = int(round(u0 * size)), int(round(u1 * size))
    y0, y1 = int(round(v0 * size)), int(round(v1 * size))
    ys, xs = np.mgrid[y0:y1, x0:x1]
    s = (xs + 0.5 - x0) / (x1 - x0) * 2 - 1   # -1..1 across
    t = (ys + 0.5 - y0) / (y1 - y0)           # 0..1 along
    return (slice(y0, y1), slice(x0, x1)), s, t


def tint(core):
    # white-hot core to electric cyan rim
    rim = np.array([0.30, 0.80, 1.00])
    c = core[..., None]
    return rim * (1 - c) + np.array([1.0, 1.0, 1.0]) * c


def hit_atlas():
    size = 512
    rgb = np.zeros((size, size, 3))
    a = np.zeros((size, size))
    # Flash: a slim lens, brightest at the centre, tapering to points. The
    # renderer stretches it from wide and short to long and thin, so most of
    # the cell stays empty or the early frames turn into a blob.
    sl, s, t = region(size, 0.5625, 0.6875, 0.0, 0.375)
    d = np.abs(t - 0.5) * 2               # 0 at the pivot, 1 at the ends
    taper = (1 - d) ** 0.8 + 1e-4
    halo = np.exp(-(s / (0.30 * taper)) ** 2) * (1 - d) ** 1.2
    core = np.exp(-(s / (0.09 * taper)) ** 2) * (1 - d) ** 0.6
    edge = 1 - smooth(0.90, 1.0, np.maximum(np.abs(s), d))
    a[sl] = np.clip(halo * 0.55 + core, 0, 1) * edge
    rgb[sl] = tint(np.clip(core * 1.2, 0, 1))
    # Ray: a spike from its pivot outward with a short tail behind.
    sl, s, t = region(size, 0.1875, 0.3125, 0.5, 0.875)
    pivot = 0.28
    along = np.where(t >= pivot, (t - pivot) / (1 - pivot), (pivot - t) / pivot)
    width = np.where(t >= pivot, 0.75 * (1 - along) ** 1.2, 0.75 * (1 - along) ** 0.6) + 1e-4
    body = np.clip(1 - np.abs(s) / width, 0, 1) ** 1.5
    fade = np.where(t >= pivot, 1 - along ** 2, 1 - along)
    core = np.clip(1 - np.abs(s) / (width * 0.3), 0, 1) * fade
    edge = 1 - smooth(0.94, 1.0, np.maximum(np.abs(s), np.abs(t - 0.5) * 2))
    a[sl] = np.clip(body * fade * 0.9 + core * 0.5, 0, 1) * edge
    rgb[sl] = tint(np.clip(core * 1.3, 0, 1))
    save(BASE / "senko_melee/hit_atlas.png", rgb, a)


MATS = {
    "senko_weapon/trail.mat": ("textures/vfx/senko_weapon/trail_strip.png", "GL_SRC_ALPHA GL_ONE"),
    "senko_melee/flash.mat": ("textures/vfx/senko_melee/hit_atlas.png", "GL_SRC_ALPHA GL_ONE"),
    "senko_melee/shard.mat": ("textures/vfx/senko_melee/hit_atlas.png", "GL_SRC_ALPHA GL_ONE_MINUS_SRC_ALPHA"),
    "senko_melee/fragment.mat": ("$whiteimage", "GL_SRC_ALPHA GL_ONE"),
}


def materials():
    for name, (image, blend) in MATS.items():
        path = BASE / name
        path.write_text(
            "{\n\tcull disable\n\tsurfaceparm trans\n\tnomipmaps\n\t{\n"
            f"\t\tclampmap {image}\n\t\tblendFunc {blend}\n"
            "\t\trgbGen vertex\n\t\talphaGen vertex\n\t}\n}\n")
        print("wrote", path.relative_to(ROOT))


if __name__ == "__main__":
    trail()
    hit_atlas()
    materials()
