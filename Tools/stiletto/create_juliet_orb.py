"""Draw the textures of Juliet's charged ball (base/textures/juliet_orb).

Everything is computed here, nothing is traced or converted from other games.
src/client/juliet_charge_fx.qc places the layers; the edge of body.png sits at
0.8 of the picture so the ball's drawn edge can match its hit radius exactly.
Usage: python3 Tools/stiletto/create_juliet_orb.py   (needs numpy, Pillow)
"""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / 'base/textures/juliet_orb'
N = 256
S = 2  # supersampling
EDGE = 0.8
rng = np.random.default_rng(1830)
axis = (np.arange(N * S) + 0.5) / (N * S / 2) - 1
x, y = np.meshgrid(axis, axis)
r = np.hypot(x, y)
theta = np.arctan2(y, x)


def save(name, rgb, alpha):
    img = np.dstack([np.broadcast_to(c, r.shape) for c in rgb] + [alpha]).clip(0, 1)
    # average premultiplied so transparent texels don't darken the rim
    img[..., :3] *= img[..., 3:]
    img = img.reshape(N, S, N, S, 4).mean((1, 3))
    img[..., :3] /= np.maximum(img[..., 3:], 1e-4)
    Image.fromarray((img.clip(0, 1) * 255 + 0.5).astype('uint8')).save(OUT / (name + '.png'))


def wave(angle, octaves, phase_rng):
    """Periodic noise around the circle, about -1..1."""
    total = np.zeros_like(angle)
    for k, amp in octaves:
        total += amp * np.sin(k * angle + phase_rng.uniform(0, 2 * np.pi))
    return total / sum(a for _, a in octaves)


def body():
    q = r / EDGE
    swirl = wave(theta + 2.2 * q, ((3, 1), (5, .8), (8, .5)), rng)
    s = (q + 0.09 * swirl * np.clip(q * (1 - q) * 4, 0, 1)).clip(0, 1)
    stops = [0, .22, .45, .7, .9, 1]
    red = np.interp(s, stops, [.95, .70, .16, .03, .02, .03])
    green = np.interp(s, stops, [1, .96, .62, .26, .14, .20])
    blue = np.interp(s, stops, [1, 1, 1, .92, .62, .75])
    rim = np.exp(-((q - .955) / .035) ** 2)
    red, green, blue = red + .35 * rim, green + .75 * rim, blue + .5 * rim
    save('body', (red, green, blue), 1 / (1 + np.exp((q - 1) / .008)))


def aura():
    rays = np.clip(wave(theta, ((9, 1), (14, 1), (23, .8), (37, .5)), rng), 0, 1) ** 1.4
    fall = np.clip(1 - r, 0, 1)
    save('aura', (1, 1, 1), fall ** 1.6 * (.45 + .9 * rays) * np.clip(r / .3, 0, 1))


def arcs(name):
    jag = np.zeros_like(theta)
    turn = (theta / (2 * np.pi)) % 1
    for count, amp in ((17, .075), (41, .045), (89, .02)):
        knots = rng.uniform(-1, 1, count)
        p = turn * count
        i = p.astype(int) % count
        f = p % 1
        jag += amp * (knots[i] * (1 - f) + knots[(i + 1) % count] * f)
    gate = np.clip(wave(theta, ((2, 1), (3, 1), (5, .6)), rng) * 3 + .5, 0, 1)
    d = np.abs(r - .72 - jag)
    save(name, (1, 1, 1), gate * (np.exp(-(d / .012) ** 2) + .35 * np.exp(-d / .045)) * np.clip((1 - r) / .08, 0, 1))


def burst():
    a = .9 * np.exp(-(r / .12) ** 2)
    for i in range(22):
        ang = 2 * np.pi * (i + rng.uniform(-.35, .35)) / 22
        length = rng.uniform(.4, .98) if i % 3 else rng.uniform(.8, .98)
        along = x * np.cos(ang) + y * np.sin(ang)
        across = np.abs(-x * np.sin(ang) + y * np.cos(ang))
        width = .035 * np.clip(1 - along / length, 0, 1) + 1e-4
        a = np.maximum(a, (along > 0) * np.clip(1 - along / length, 0, 1) ** .6 * np.exp(-(across / width) ** 2))
    save('burst', (1, 1, 1), a)


def spark():
    save('spark', (1, 1, 1), np.exp(-(x * x * 18 + y * y * 4)) * np.clip(1 - r * r, 0, 1))


def trail():
    save('trail', (1, 1, 1), np.clip(1 - r, 0, 1) ** 1.5)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    body()
    aura()
    for n in '123':
        arcs('arcs' + n)
    burst()
    spark()
    trail()
