#!/usr/bin/env python3
"""Convert the extracted Deadlock particle textures into Bulwark particle textures.

usage: build_textures.py EXTRACT_DIR [GAME_DIR]
Writes GAME_DIR/textures/particles/deadlock/*.png (GAME_DIR defaults to
deadlock_private, a gitignored overlay: add `-game deadlock_private` to
game/launch-local.txt to load it over the plain stand-ins in base).

Bulwark draws beams and (textured) sparks with texture S running along the
length (S=0 at the tail, S=1 at the head) and T across. Source 2 trail and
rope renderers run the texture along V, so streak/beam textures are transposed.
Textures whose alpha is flat white carry their shape in RGB; for those the
alpha is rebuilt from luminance so additive and alpha blends both work.
"""
import os
import sys

from PIL import Image, ImageChops

SRC = sys.argv[1] if len(sys.argv) > 1 else 'extract'
OUT = os.path.join(sys.argv[2] if len(sys.argv) > 2 else 'deadlock_private', 'textures', 'particles', 'deadlock')
M = os.path.join(SRC, 'materials')


def load(rel):
    return Image.open(os.path.join(M, rel)).convert('RGBA')


def lum_alpha(im):
    """Alpha from luminance, colour normalised so additive output is unchanged."""
    a = im.convert('L')
    out = Image.new('RGBA', im.size, (255, 255, 255, 0))
    out.putalpha(a)
    # keep the hue: divide colour by alpha (premultiplied -> straight)
    r, g, b, _ = im.split()
    px_a = a.load()
    rr, gg, bb = r.load(), g.load(), b.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            k = px_a[x, y]
            if k:
                rr[x, y] = min(255, rr[x, y] * 255 // k)
                gg[x, y] = min(255, gg[x, y] * 255 // k)
                bb[x, y] = min(255, bb[x, y] * 255 // k)
    return Image.merge('RGBA', (r, g, b, a))


def flat_alpha(im):
    return im.getchannel('A').getextrema()[0] >= 250


def fit(im, size):
    if max(im.size) > size:
        im = im.resize((size, size) if im.size[0] == im.size[1] else
                       (size * im.size[0] // max(im.size), size * im.size[1] // max(im.size)),
                       Image.LANCZOS)
    return im


def streak(im):
    """V-along-length (Source trail) -> S-along-length (Bulwark), top=tail."""
    return im.transpose(Image.TRANSPOSE)


def atlas(frames, n, cell):
    sheet = Image.new('RGBA', (n * cell, n * cell), (0, 0, 0, 0))
    for i, f in enumerate(frames[:n * n]):
        f = f.resize((cell, cell), Image.LANCZOS)
        sheet.paste(f, ((i % n) * cell, (i // n) * cell))
    return sheet


def save(im, name):
    os.makedirs(OUT, exist_ok=True)
    if flat_alpha(im):
        im = lum_alpha(im)
    im.save(os.path.join(OUT, name + '.png'))
    print(f'{name}.png {im.size[0]}x{im.size[1]}')


def main():
    # streaks / trails (sparks.vtex sequences 4..8 are the trail shapes Deadlock picks)
    save(streak(fit(load('particle/sparks/sparks_seq4.png'), 64)), 'dl_spark')
    save(streak(fit(load('particle/sparks/sparks_seq7.png'), 64)), 'dl_spark_thin')
    save(streak(fit(load('particle/beam_generic_2.png'), 128)), 'dl_beam')
    save(streak(fit(load('particle/beams/beam_generic04.png'), 128)), 'dl_beam_soft')
    save(streak(fit(load('particle/beam_plasma_03.png'), 64)), 'dl_plasma')
    save(streak(fit(load('particle/beam_plasma_06.png'), 256)), 'dl_plasma_wide')
    save(streak(fit(load('particle/beam_plasma_04.png'), 256)), 'dl_plasma_wide2')
    save(streak(fit(load('particle/particle_glow_irregular1_brightmod.png'), 128)), 'dl_flash_dir')
    # sprites
    save(fit(load('particle/glows/glow04.png'), 128), 'dl_glow')
    save(fit(load('particle/glows/glow07.png'), 128), 'dl_glow_soft')
    save(fit(load('particle/particle_ring_wavy6.png'), 256), 'dl_ring_wavy')
    save(fit(load('particle/particle_ring_wave.png'), 256), 'dl_ring')
    save(fit(load('particle/particle_ring_wave_8.png'), 256), 'dl_ring_dust')
    save(fit(load('particle/particle_ring_blur.png'), 256), 'dl_ring_blur')
    save(fit(load('particle/particle_flares/particle_flare_004b_mod.png'), 128), 'dl_flare')
    save(fit(load('effects/yellowflare.png'), 64), 'dl_yellowflare')
    save(fit(load('particle/smoke/clouds/cartoon_cloud.png'), 256), 'dl_cloud')
    save(fit(load('particle/muzzle/muzzle_flash.png'), 128), 'dl_muzzle')
    # sheets -> square atlases for `atlas N first last`
    save(atlas([load(f'particle/smoke1/smoke1_seq{i}.png') for i in range(6)], 3, 128), 'dl_smoke')
    save(atlas([load(f'particle/impact/fleks3_seq{i}.png') for i in range(15, 64)], 7, 16), 'dl_fleks')
    save(atlas([load(f'particle/lanaya/plasma_flame_seq0_{i}.png') for i in range(0, 60, 4)], 4, 64), 'dl_plasma_flame')
    save(atlas([load(f'particle/anime/anime_smoke/anime_smoke_seq0_{i}.png') for i in range(0, 22, 2)], 4, 64), 'dl_anime_smoke')


if __name__ == '__main__':
    main()
